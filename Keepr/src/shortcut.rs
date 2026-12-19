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

fn key(name: &str) -> Option<KeyCode> {
    Some(match name {
        "return" => KeyCode::Enter,
        "tab" => KeyCode::Tab,
        "space" => KeyCode::Char(' '),
        "escape" => KeyCode::Esc,
        "left" => KeyCode::Left,
        "right" => KeyCode::Right,
        "up" => KeyCode::Up,
        "down" => KeyCode::Down,
        "home" => KeyCode::Home,
        "end" => KeyCode::End,
        "pageup" => KeyCode::PageUp,
        "pagedown" => KeyCode::PageDown,
        _ => {
            let mut characters = name.chars();
            let character = characters.next().filter(char::is_ascii_graphic)?;
            characters
                .next()
                .is_none()
                .then_some(KeyCode::Char(character))?
        }
    })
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
