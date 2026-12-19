use ratatui::style::Style;
use ratatui::text::{Line, Span};

use super::dim;
use super::text::columns;

/// One labeled bar with exact numbers. Its filled part is also visible without color.
pub struct Meter<'a> {
    pub label: &'a str,
    pub value: usize,
    pub total: usize,
}

impl Meter<'_> {
    pub fn line(&self, width: usize, label: usize, color: impl Fn(f32) -> Style) -> Line<'static> {
        let number = format!(" {}/{}", self.value, self.total);
        let padding = " ".repeat(label.saturating_sub(columns(self.label)) + 1);
        let bar = width.saturating_sub(label + 1 + number.len());
        let filled = self.filled(bar);
        let mut spans = vec![Span::raw(format!("{}{padding}", self.label))];
        spans.extend((0..filled).map(|cell| {
            let position = cell as f32 / bar.max(1) as f32;
            Span::styled("■", color(position))
        }));
        spans.push(Span::styled("·".repeat(bar - filled), dim()));
        spans.push(Span::raw(number));
        Line::from(spans)
    }

    /// Any value above zero fills at least one cell.
    fn filled(&self, width: usize) -> usize {
        if self.value == 0 || self.total == 0 {
            return 0;
        }
        (self.value * width / self.total)
            .clamp(1, width.max(1))
            .min(width)
    }
}
