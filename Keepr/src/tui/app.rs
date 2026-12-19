use std::path::PathBuf;

use ratatui::crossterm::event::{
    KeyCode, KeyEvent, KeyEventKind, KeyModifiers, MouseButton, MouseEvent, MouseEventKind,
};
use ratatui::layout::{Position, Rect};
use ratatui::widgets::TableState;

use super::inventory::{Filter, Inventory, Linked};
use super::keymap::Keymap;
use super::overlay::{Answer, Overlay};
use super::palette::{Depth, Palette};
use crate::command::{Command, Sort};
use crate::config::{ColorMode, Config};
use crate::language::Language;
use crate::model::RepoReport;
use crate::removal::{Outcome, Plan, Refusal};
use crate::scan::ScanEvent;
use crate::texts::{Texts, fill};

/// Defaults that the configuration can override.
#[derive(Clone, Copy, Debug)]
pub struct System {
    pub language: Language,
    pub depth: Depth,
}

/// Work for the event loop. The app itself starts no processes.
#[derive(Debug, PartialEq, Eq)]
pub enum Effect {
    Scan(Folders),
    ReloadConfig,
    Prepare { repo: PathBuf, path: PathBuf },
    Remove(Plan),
    Quit,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Folders {
    pub roots: Vec<PathBuf>,
    pub exclude: Vec<PathBuf>,
}

/// Results from the event loop.
#[derive(Debug)]
pub enum Message {
    Config(Result<Config, String>),
    Scan(ScanEvent),
    ScanFinished(Result<(), String>),
    Planned(Result<Plan, Refusal>),
    Removed(Result<Outcome, Refusal>),
    Rescanned(RepoReport),
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Panel {
    Repos,
    Worktrees,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum ScanState {
    /// Waits for the first valid configuration.
    Waiting,
    Running,
    /// Another scan starts as soon as the running one ends.
    Queued,
    Finished,
}

/// A selectable list with its rows from the last drawing.
#[derive(Debug, Default)]
pub struct List {
    pub selected: Option<PathBuf>,
    pub state: TableState,
    pub rows: Rect,
}

#[derive(Debug)]
pub struct Notice {
    pub text: String,
    pub problem: bool,
}

#[derive(Debug)]
pub struct App {
    pub texts: &'static Texts,
    pub palette: Palette,
    pub keymap: Keymap,
    pub inventory: Inventory,
    pub focus: Panel,
    pub sort: Sort,
    pub filter: String,
    pub editing_filter: bool,
    pub overlay: Overlay,
    pub notice: Option<Notice>,
    pub config_error: Option<String>,
    pub repos: List,
    pub worktrees: List,
    system: System,
    folders: Folders,
    scan: ScanState,
}

impl App {
    pub fn new(config: Config, system: System) -> Self {
        Self {
            texts: Texts::of(config.language.unwrap_or(system.language)),
            palette: palette(&config, system),
            keymap: Keymap::new(&config.bindings),
            inventory: Inventory::default(),
            focus: Panel::Repos,
            sort: Sort::default(),
            filter: String::new(),
            editing_filter: false,
            overlay: Overlay::None,
            notice: None,
            config_error: None,
            repos: List::default(),
            worktrees: List::default(),
            system,
            folders: Folders {
                roots: config.roots,
                exclude: config.exclude,
            },
            scan: ScanState::Waiting,
        }
    }

    pub fn message(&mut self, message: Message) -> Option<Effect> {
        match message {
            Message::Config(Ok(config)) => return self.apply_config(config),
            Message::Config(Err(error)) => {
                self.config_error = Some(error);
                self.notice = None;
            }
            Message::Scan(event) => {
                if let ScanEvent::Warning(warning) = &event {
                    self.report_problem(warning.clone());
                }
                self.inventory.apply(event);
            }
            Message::ScanFinished(result) => return self.finish_scan(result),
            Message::Planned(result) => self.show_plan(result),
            Message::Removed(result) => self.show_outcome(result),
            Message::Rescanned(repo) => self.inventory.replace(repo),
        }
        None
    }

    pub fn key(&mut self, event: KeyEvent) -> Option<Effect> {
        if event.kind == KeyEventKind::Release || matches!(self.overlay, Overlay::Removing) {
            return None;
        }
        self.notice = None;
        if event.code == KeyCode::Char('c') && event.modifiers == KeyModifiers::CONTROL {
            return Some(Effect::Quit);
        }
        if self.editing_filter {
            self.edit_filter(event.code);
            return None;
        }
        let command = self.keymap.command(event);
        if matches!(self.overlay, Overlay::None) {
            return self.run(command?);
        }
        match self.overlay.key(event.code, command) {
            Answer::Open => None,
            Answer::Close => {
                self.overlay = Overlay::None;
                None
            }
            Answer::Remove(plan) => {
                self.overlay = Overlay::Removing;
                Some(Effect::Remove(plan))
            }
        }
    }

    pub fn mouse(&mut self, event: MouseEvent) {
        if !matches!(self.overlay, Overlay::None) {
            return;
        }
        let position = Position::new(event.column, event.row);
        let panel = if self.repos.rows.contains(position) {
            Panel::Repos
        } else if self.worktrees.rows.contains(position) {
            Panel::Worktrees
        } else {
            return;
        };
        match event.kind {
            MouseEventKind::ScrollDown => self.move_in(panel, 1),
            MouseEventKind::ScrollUp => self.move_in(panel, -1),
            MouseEventKind::Down(MouseButton::Left) => {
                self.focus = panel;
                let list = self.list(panel);
                let row = usize::from(event.row - list.rows.y) + list.state.offset();
                if let Some(path) = self.paths(panel).get(row) {
                    self.list(panel).selected = Some(path.clone());
                }
            }
            _ => {}
        }
    }

    pub fn focus(&mut self, panel: Panel) {
        self.focus = panel;
    }

    pub fn sort(&mut self, sort: Sort) {
        self.sort = sort;
    }

    pub fn roots(&self) -> &[PathBuf] {
        &self.folders.roots
    }

    pub fn is_scanning(&self) -> bool {
        matches!(self.scan, ScanState::Running | ScanState::Queued)
    }

    pub fn visible_repos(&self) -> Vec<&RepoReport> {
        let filter = Filter::new(&self.filter, &self.folders.roots);
        self.inventory.repos(self.sort, &filter)
    }

    pub fn visible_worktrees(&self) -> Vec<Linked<'_>> {
        let filter = Filter::new(&self.filter, &self.folders.roots);
        self.inventory.linked(&filter)
    }

    /// The position of the selected path, or the first row if it is gone.
    pub fn selected_index(&self, panel: Panel) -> Option<usize> {
        let paths = self.paths(panel);
        let selected = match panel {
            Panel::Repos => &self.repos.selected,
            Panel::Worktrees => &self.worktrees.selected,
        };
        let index = paths
            .iter()
            .position(|path| Some(path) == selected.as_ref());
        index.or((!paths.is_empty()).then_some(0))
    }

    fn run(&mut self, command: Command) -> Option<Effect> {
        let page = isize::try_from(self.list(self.focus).rows.height).unwrap_or(1);
        match command {
            Command::Next => self.move_in(self.focus, 1),
            Command::Previous => self.move_in(self.focus, -1),
            Command::First => self.move_in(self.focus, isize::MIN),
            Command::Last => self.move_in(self.focus, isize::MAX),
            Command::PageDown => self.move_in(self.focus, page),
            Command::PageUp => self.move_in(self.focus, -page),
            Command::NextPanel | Command::PreviousPanel => {
                self.focus = match self.focus {
                    Panel::Repos => Panel::Worktrees,
                    Panel::Worktrees => Panel::Repos,
                };
            }
            Command::Filter => self.editing_filter = true,
            Command::Sort(sort) => self.sort = sort.unwrap_or(self.sort.next()),
            Command::Refresh => return self.start_scan(),
            Command::ReloadConfig => return Some(Effect::ReloadConfig),
            Command::RemoveWorktree => return self.check_worktree(),
            Command::Help => self.overlay = Overlay::Help { scroll: 0 },
            Command::Cancel => self.filter.clear(),
            Command::Quit => return Some(Effect::Quit),
        }
        None
    }

    fn check_worktree(&mut self) -> Option<Effect> {
        let target = match self.focus {
            Panel::Repos => None,
            Panel::Worktrees => self.selected_index(Panel::Worktrees).map(|index| {
                let entry = self.visible_worktrees()[index];
                (entry.repo.path.clone(), entry.worktree.path.clone())
            }),
        };
        let Some((repo, path)) = target else {
            self.report_problem(self.texts.select_worktree.to_owned());
            return None;
        };
        self.overlay = Overlay::Checking;
        Some(Effect::Prepare { repo, path })
    }

    fn show_plan(&mut self, result: Result<Plan, Refusal>) {
        if !matches!(self.overlay, Overlay::Checking) {
            return;
        }
        self.overlay = match result {
            Ok(plan) => Overlay::confirm(plan),
            Err(refusal) => {
                self.report_problem(self.texts.refusal(&refusal));
                Overlay::None
            }
        };
    }

    fn show_outcome(&mut self, result: Result<Outcome, Refusal>) {
        self.overlay = Overlay::None;
        match result {
            Ok(Outcome::Removed { branch }) => {
                self.notice = Some(Notice {
                    text: fill(self.texts.removed, &branch),
                    problem: false,
                });
            }
            Ok(Outcome::BranchKept { message }) => {
                self.report_problem(fill(self.texts.branch_kept, &message));
            }
            Err(refusal) => self.report_problem(self.texts.refusal(&refusal)),
        }
    }

    fn apply_config(&mut self, config: Config) -> Option<Effect> {
        self.config_error = None;
        self.texts = Texts::of(config.language.unwrap_or(self.system.language));
        self.palette = palette(&config, self.system);
        self.keymap = Keymap::new(&config.bindings);
        let folders = Folders {
            roots: config.roots,
            exclude: config.exclude,
        };
        if self.scan != ScanState::Waiting {
            self.notice = Some(Notice {
                text: self.texts.config_loaded.to_owned(),
                problem: false,
            });
            if folders == self.folders {
                return None;
            }
        }
        self.folders = folders;
        self.start_scan()
    }

    fn start_scan(&mut self) -> Option<Effect> {
        if self.is_scanning() {
            self.scan = ScanState::Queued;
            return None;
        }
        self.scan = ScanState::Running;
        self.inventory.start_scan();
        Some(Effect::Scan(self.folders.clone()))
    }

    fn finish_scan(&mut self, result: Result<(), String>) -> Option<Effect> {
        match result {
            Ok(()) => self.inventory.finish_scan(),
            Err(error) => self.report_problem(error),
        }
        let queued = self.scan == ScanState::Queued;
        self.scan = ScanState::Finished;
        if queued { self.start_scan() } else { None }
    }

    fn report_problem(&mut self, text: String) {
        self.notice = Some(Notice {
            text,
            problem: true,
        });
    }

    fn edit_filter(&mut self, code: KeyCode) {
        match code {
            KeyCode::Char(character) => self.filter.push(character),
            KeyCode::Backspace => {
                self.filter.pop();
            }
            KeyCode::Enter => self.editing_filter = false,
            KeyCode::Esc => {
                self.filter.clear();
                self.editing_filter = false;
            }
            KeyCode::Down => self.move_in(self.focus, 1),
            KeyCode::Up => self.move_in(self.focus, -1),
            _ => {}
        }
    }

    fn move_in(&mut self, panel: Panel, steps: isize) {
        let Some(index) = self.selected_index(panel) else {
            return;
        };
        let paths = self.paths(panel);
        let target = index.saturating_add_signed(steps).min(paths.len() - 1);
        self.list(panel).selected = Some(paths[target].clone());
    }

    fn paths(&self, panel: Panel) -> Vec<PathBuf> {
        match panel {
            Panel::Repos => self
                .visible_repos()
                .iter()
                .map(|repo| repo.path.clone())
                .collect(),
            Panel::Worktrees => self
                .visible_worktrees()
                .iter()
                .map(|entry| entry.worktree.path.clone())
                .collect(),
        }
    }

    fn list(&mut self, panel: Panel) -> &mut List {
        match panel {
            Panel::Repos => &mut self.repos,
            Panel::Worktrees => &mut self.worktrees,
        }
    }
}

fn palette(config: &Config, system: System) -> Palette {
    let depth = match config.color_mode {
        ColorMode::Auto => system.depth,
        mode => Depth::detect(mode, &super::palette::Environment::default()),
    };
    Palette::new(depth, config.colors)
}
