use std::fmt;

use anyhow::{Result, bail, ensure};
use ratatui::crossterm::event::{KeyCode, KeyModifiers};

/// A key combination as terminals report it.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Shortcut {
    pub code: KeyCode,
    pub modifiers: KeyModifiers,
}

impl Shortcut {
    /// Reads names like `ctrl+d` and rejects combinations that never reach a terminal program.
    pub fn parse(text: &str) -> Result<Self> {
        let invalid = format!("Invalid shortcut {text}");
        let lower = text.to_lowercase();
        let (prefix, name) = lower.rsplit_once('+').unwrap_or(("", &lower));
        let Some(code) = key(name) else {
            bail!(invalid);
        };
        let mut modifiers = KeyModifiers::NONE;
        for name in prefix.split('+').filter(|_| !prefix.is_empty()) {
            let modifier = match name {
                "ctrl" => KeyModifiers::CONTROL,
                "alt" | "option" => KeyModifiers::ALT,
                "shift" => KeyModifiers::SHIFT,
                "cmd" => bail!("{invalid}: cmd does not reach terminal programs"),
                _ => bail!(invalid),
            };
            ensure!(!modifiers.contains(modifier), invalid);
            modifiers |= modifier;
        }
        if let Some(problem) = problem(code, modifiers) {
            bail!("{invalid}: {problem}");
        }
        Ok(Self { code, modifiers })
    }
}

/// Uses the notation of the configuration file.
impl fmt::Display for Shortcut {
    fn fmt(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
        for (modifier, name) in [
            (KeyModifiers::CONTROL, "ctrl+"),
            (KeyModifiers::ALT, "alt+"),
            (KeyModifiers::SHIFT, "shift+"),
        ] {
            if self.modifiers.contains(modifier) {
                formatter.write_str(name)?;
            }
        }
        match (NAMED.iter().find(|(_, code)| *code == self.code), self.code) {
            (Some((name, _)), _) => formatter.write_str(name),
            (None, KeyCode::Char(character)) => write!(formatter, "{character}"),
            (None, code) => write!(formatter, "{code}"),
        }
    }
}

const NAMED: [(&str, KeyCode); 12] = [
    ("return", KeyCode::Enter),
    ("tab", KeyCode::Tab),
    ("space", KeyCode::Char(' ')),
    ("escape", KeyCode::Esc),
    ("left", KeyCode::Left),
    ("right", KeyCode::Right),
    ("up", KeyCode::Up),
    ("down", KeyCode::Down),
    ("home", KeyCode::Home),
    ("end", KeyCode::End),
    ("pageup", KeyCode::PageUp),
    ("pagedown", KeyCode::PageDown),
];

fn key(name: &str) -> Option<KeyCode> {
    if let Some((_, code)) = NAMED.iter().find(|(known, _)| *known == name) {
        return Some(*code);
    }
    let mut characters = name.chars();
    match (characters.next(), characters.next()) {
        (Some(character), None) if character.is_ascii_graphic() => Some(KeyCode::Char(character)),
        _ => None,
    }
}

fn problem(code: KeyCode, modifiers: KeyModifiers) -> Option<&'static str> {
    const AMBIGUOUS: &str = "a terminal cannot tell this combination apart";
    let control = modifiers.contains(KeyModifiers::CONTROL);
    let shift = modifiers.contains(KeyModifiers::SHIFT);
    match code {
        KeyCode::Char('c') if modifiers == KeyModifiers::CONTROL => {
            Some("reserved for closing the program")
        }
        KeyCode::Char('i') if control => Some("same signal as tab"),
        KeyCode::Char('m') if control => Some("same signal as return"),
        KeyCode::Char('h') if control => Some("same signal as backspace"),
        KeyCode::Char('a'..='z') if control && shift => Some(AMBIGUOUS),
        KeyCode::Char('a'..='z') => None,
        KeyCode::Char(_) if control || shift => Some(AMBIGUOUS),
        KeyCode::Tab if control || modifiers.contains(KeyModifiers::ALT) => Some(AMBIGUOUS),
        KeyCode::Enter | KeyCode::Esc if !modifiers.is_empty() => Some(AMBIGUOUS),
        _ => None,
    }
}
