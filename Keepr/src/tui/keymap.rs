use std::collections::HashMap;

use ratatui::crossterm::event::{KeyCode, KeyEvent, KeyModifiers};

use crate::command::Command;
use crate::shortcut::Shortcut;

/// Keys that keep the interface usable without a configuration file.
const BUILT_IN: [(&str, Command); 22] = [
    ("j", Command::Next),
    ("k", Command::Previous),
    ("down", Command::Next),
    ("up", Command::Previous),
    ("g", Command::First),
    ("shift+g", Command::Last),
    ("home", Command::First),
    ("end", Command::Last),
    ("ctrl+d", Command::PageDown),
    ("ctrl+u", Command::PageUp),
    ("pagedown", Command::PageDown),
    ("pageup", Command::PageUp),
    ("l", Command::NextPanel),
    ("h", Command::PreviousPanel),
    ("tab", Command::NextPanel),
    ("shift+tab", Command::PreviousPanel),
    ("1", Command::ShowRepos),
    ("2", Command::ShowStorage),
    ("/", Command::Filter),
    ("?", Command::Help),
    ("escape", Command::Cancel),
    ("q", Command::Quit),
];

/// Configured shortcuts on top of the built-in ones.
#[derive(Debug)]
pub struct Keymap(HashMap<Shortcut, Command>);

impl Keymap {
    pub fn new(configured: &HashMap<Shortcut, Command>) -> Self {
        let built_in = BUILT_IN.iter().map(|(key, command)| {
            let shortcut = Shortcut::parse(key).expect("built-in shortcuts are valid");
            (shortcut, *command)
        });
        Self(
            built_in
                .chain(configured.iter().map(|(key, command)| (*key, *command)))
                .collect(),
        )
    }

    pub fn command(&self, event: KeyEvent) -> Option<Command> {
        self.0.get(&shortcut(event)).copied()
    }

    /// All keys for a command, the shortest first.
    pub fn labels(&self, command: Command) -> Vec<String> {
        let mut labels: Vec<_> = self
            .0
            .iter()
            .filter(|(_, bound)| **bound == command)
            .map(|(key, _)| key.to_string())
            .collect();
        labels.sort_by_key(|label| (label.len(), label.clone()));
        labels
    }
}

/// Terminals report Shift either as a capital letter, as a modifier or both.
fn shortcut(event: KeyEvent) -> Shortcut {
    let mut modifiers =
        event.modifiers & (KeyModifiers::CONTROL | KeyModifiers::ALT | KeyModifiers::SHIFT);
    let code = match event.code {
        KeyCode::BackTab => {
            modifiers |= KeyModifiers::SHIFT;
            KeyCode::Tab
        }
        KeyCode::Char(character) if character.is_ascii_uppercase() => {
            modifiers |= KeyModifiers::SHIFT;
            KeyCode::Char(character.to_ascii_lowercase())
        }
        KeyCode::Char(character) if !character.is_ascii_lowercase() => {
            modifiers -= KeyModifiers::SHIFT;
            event.code
        }
        code => code,
    };
    Shortcut { code, modifiers }
}
