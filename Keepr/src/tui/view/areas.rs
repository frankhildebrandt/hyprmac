use ratatui::layout::{Constraint, Layout, Rect};

use crate::tui::app::Panel;

pub const MIN_WIDTH: u16 = 36;
pub const MIN_HEIGHT: u16 = 10;
const WIDE: u16 = 90;

/// The visible parts of the window. Tiled windows are often narrow or low.
pub struct Areas {
    pub summary: Rect,
    pub repos: Option<Rect>,
    pub details: Option<Rect>,
    pub worktrees: Option<Rect>,
    pub storage: Option<Rect>,
    pub message: Rect,
    pub hints: Rect,
}

impl Areas {
    /// Returns nothing if the window is too small for a usable interface.
    pub fn new(area: Rect, focus: Panel, message: usize) -> Option<Self> {
        if area.width < MIN_WIDTH || area.height < MIN_HEIGHT {
            return None;
        }
        let summary = if area.height >= 24 && area.width >= 70 {
            5
        } else {
            3
        };
        let message = u16::try_from(message).unwrap_or(0).min(area.height - 9);
        let [summary, body, message, hints] = Layout::vertical([
            Constraint::Length(summary),
            Constraint::Min(5),
            Constraint::Length(message),
            Constraint::Length(1),
        ])
        .areas(area);
        let mut areas = Self {
            summary,
            repos: None,
            details: None,
            worktrees: None,
            storage: None,
            message,
            hints,
        };
        if focus == Panel::Storage {
            areas.divide_storage(body);
        } else {
            areas.divide(body, focus);
        }
        Some(areas)
    }

    fn divide(&mut self, body: Rect, focus: Panel) {
        let wide = body.width >= WIDE;
        if wide && body.height >= 17 {
            let [top, bottom] =
                Layout::vertical([Constraint::Fill(3), Constraint::Fill(2)]).areas(body);
            let [left, right] = halves(top);
            self.repos = Some(left);
            self.details = Some(right);
            self.worktrees = Some(bottom);
        } else if body.height >= 26 {
            let [top, middle, bottom] = Layout::vertical([Constraint::Fill(1); 3]).areas(body);
            self.repos = Some(top);
            self.details = Some(middle);
            self.worktrees = Some(bottom);
        } else if wide {
            let [left, right] = halves(body);
            self.details = Some(right);
            self.show_list(left, focus);
        } else {
            self.show_list(body, focus);
        }
    }

    fn divide_storage(&mut self, body: Rect) {
        let (list, details) = if body.width >= WIDE {
            let [left, right] =
                Layout::horizontal([Constraint::Fill(3), Constraint::Fill(2)]).areas(body);
            (left, Some(right))
        } else if body.height >= 22 {
            let [top, bottom] =
                Layout::vertical([Constraint::Fill(1), Constraint::Length(12)]).areas(body);
            (top, Some(bottom))
        } else {
            (body, None)
        };
        self.storage = Some(list);
        self.details = details;
    }

    fn show_list(&mut self, area: Rect, focus: Panel) {
        match focus {
            Panel::Repos => self.repos = Some(area),
            Panel::Worktrees => self.worktrees = Some(area),
            Panel::Storage => self.storage = Some(area),
        }
    }
}

fn halves(area: Rect) -> [Rect; 2] {
    Layout::horizontal([Constraint::Fill(1), Constraint::Fill(1)]).areas(area)
}
