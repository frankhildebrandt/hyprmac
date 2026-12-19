use ratatui::style::Style;
use ratatui::text::{Line, Span};

use super::dim;
use super::text::columns;

/// One labeled bar with its exact value. Its filled part is also visible without color.
pub struct Meter<'a> {
    pub label: &'a str,
    pub value: u64,
    pub total: u64,
    pub number: String,
}

impl<'a> Meter<'a> {
    pub fn count(label: &'a str, value: usize, total: usize) -> Self {
        Self {
            label,
            value: value as u64,
            total: total as u64,
            number: format!("{value}/{total}"),
        }
    }

    pub fn line(&self, width: usize, label: usize, color: impl Fn(f32) -> Style) -> Line<'static> {
        let number = format!(" {}", self.number);
        let padding = " ".repeat(label.saturating_sub(columns(self.label)) + 1);
        let bar = width.saturating_sub(label + 1 + columns(&number));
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

    pub fn percentage(&self) -> u64 {
        (self.value * 100).checked_div(self.total).unwrap_or(0)
    }

    /// Any value above zero fills at least one cell.
    fn filled(&self, width: usize) -> usize {
        if self.value == 0 || self.total == 0 {
            return 0;
        }
        let filled = width as f64 * self.value as f64 / self.total as f64;
        (filled as usize).clamp(1, width.max(1)).min(width)
    }
}

pub fn label_width(meters: &[Meter]) -> usize {
    let widths = meters.iter().map(|meter| columns(meter.label));
    widths.max().unwrap_or(0)
}
