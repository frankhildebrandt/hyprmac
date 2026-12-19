use ratatui::crossterm::event::KeyCode;

use crate::command::Command;
use crate::removal::Plan;

/// A dialog above the panels. Only one is open at a time.
#[derive(Debug)]
pub enum Overlay {
    None,
    Help {
        scroll: u16,
    },
    /// The conditions for a removal are being checked.
    Checking,
    Confirm {
        plan: Plan,
        remove: bool,
        scroll: u16,
    },
    Removing,
}

pub enum Answer {
    Open,
    Close,
    Remove(Plan),
}

impl Overlay {
    /// Cancel is always selected first.
    pub fn confirm(plan: Plan) -> Self {
        Self::Confirm {
            plan,
            remove: false,
            scroll: 0,
        }
    }

    /// Enter and the arrow keys are fixed, so that no configuration can skip the confirmation.
    pub fn key(&mut self, code: KeyCode, command: Option<Command>) -> Answer {
        if code == KeyCode::Esc || command == Some(Command::Quit) {
            return Answer::Close;
        }
        match self {
            Self::Help { scroll } => {
                if code == KeyCode::Enter || command == Some(Command::Help) {
                    return Answer::Close;
                }
                scroll_by(scroll, code);
            }
            Self::Confirm {
                plan,
                remove,
                scroll,
            } => match code {
                KeyCode::Enter if *remove => return Answer::Remove(plan.clone()),
                KeyCode::Enter => return Answer::Close,
                KeyCode::Tab | KeyCode::BackTab | KeyCode::Left | KeyCode::Right => {
                    *remove = !*remove;
                }
                _ => scroll_by(scroll, code),
            },
            Self::None | Self::Checking | Self::Removing => {}
        }
        Answer::Open
    }
}

fn scroll_by(scroll: &mut u16, code: KeyCode) {
    match code {
        KeyCode::Down | KeyCode::Char('j') => *scroll = scroll.saturating_add(1),
        KeyCode::Up | KeyCode::Char('k') => *scroll = scroll.saturating_sub(1),
        KeyCode::PageDown => *scroll = scroll.saturating_add(10),
        KeyCode::PageUp => *scroll = scroll.saturating_sub(10),
        _ => {}
    }
}
