pub mod app;
mod inventory;
mod keymap;
mod overlay;
pub mod palette;
mod storage;
pub mod view;
mod worker;

use std::io::{IsTerminal, stdout};
use std::path::{Path, PathBuf};
use std::sync::mpsc::{self, Receiver};
use std::time::{Duration, Instant};

use anyhow::{Result, ensure};
use ratatui::DefaultTerminal;
use ratatui::crossterm::event::{self, DisableMouseCapture, EnableMouseCapture, Event};
use ratatui::crossterm::{SynchronizedUpdate, execute, style};

use crate::config::{ColorMode, Config, ConfigFile};
use crate::github::GitHub;
use crate::language::Language;
use app::{App, Effect, Message, System};
use palette::{Depth, Environment};
use worker::Worker;

const INPUT_WAIT: Duration = Duration::from_millis(60);
const CONFIG_WAIT: Duration = Duration::from_millis(500);

/// Runs the interface until the user quits. Root arguments take precedence over the file.
pub fn run(home: &Path, roots: &[PathBuf], file: ConfigFile, github: GitHub) -> Result<()> {
    ensure!(
        stdout().is_terminal(),
        "the interface needs a terminal, use `hyprkeepr scan --json` instead"
    );
    // The palette already respects NO_COLOR and the configuration.
    style::force_color_output(true);
    let mut terminal = ratatui::try_init()?;
    let result = execute!(stdout(), EnableMouseCapture)
        .map_err(Into::into)
        .and_then(|()| {
            let (sender, messages) = mpsc::channel();
            let worker = Worker::new(sender, github, home.to_owned());
            run_loop(&mut terminal, roots, file, &worker, &messages)
        });
    // Restoring the screen matters even if the mouse mode cannot be reset.
    let _ = execute!(stdout(), DisableMouseCapture);
    ratatui::try_restore()?;
    result
}

fn run_loop(
    terminal: &mut DefaultTerminal,
    roots: &[PathBuf],
    mut file: ConfigFile,
    worker: &Worker,
    messages: &Receiver<Message>,
) -> Result<()> {
    let system = System {
        language: Language::system(),
        depth: Depth::detect(ColorMode::Auto, &Environment::current()),
    };
    let mut app = App::new(Config::defaults(&PathBuf::new()), system);
    let mut next_check = Instant::now();
    let mut redraw = true;
    loop {
        let mut pending = Vec::new();
        if Instant::now() >= next_check {
            next_check = Instant::now() + CONFIG_WAIT;
            pending.extend(file.poll().map(|config| config_message(config, roots)));
        }
        pending.extend(messages.try_iter());
        for message in pending {
            redraw = true;
            if let Some(effect) = app.message(message) {
                perform(effect, &mut app, &file, roots, worker);
            }
        }
        if redraw {
            // Ratatui clears the terminal before laying out a resized frame.
            stdout().sync_update(|_| terminal.draw(|frame| view::draw(frame, &mut app)))??;
        }
        redraw = event::poll(INPUT_WAIT)?;
        if !redraw {
            continue;
        }
        let effect = match event::read()? {
            Event::Key(key) => app.key(key),
            Event::Mouse(mouse) => {
                app.mouse(mouse);
                None
            }
            _ => None,
        };
        match effect {
            Some(Effect::Quit) => return Ok(()),
            Some(effect) => perform(effect, &mut app, &file, roots, worker),
            None => {}
        }
    }
}

fn perform(effect: Effect, app: &mut App, file: &ConfigFile, roots: &[PathBuf], worker: &Worker) {
    match effect {
        Effect::Scan(folders) => worker.scan(folders),
        Effect::ScanStorage {
            roots,
            projects,
            limits,
        } => worker.scan_storage(roots, projects, limits),
        Effect::Prepare { repo, path } => worker.prepare(repo, path),
        Effect::Remove(plan) => worker.remove(plan),
        Effect::ReloadConfig => {
            if let Some(effect) = app.message(config_message(file.read(), roots)) {
                perform(effect, app, file, roots, worker);
            }
        }
        Effect::Quit => {}
    }
}

fn config_message(config: Result<Config>, roots: &[PathBuf]) -> Message {
    Message::Config(
        config
            .map(|mut config| {
                if !roots.is_empty() {
                    config.roots = roots.to_vec();
                }
                config
            })
            .map_err(|error| format!("{error:#}")),
    )
}
