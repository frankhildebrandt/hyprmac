use ratatui::style::Style;
use ratatui::text::{Line, Span};

/// Breaks text at spaces and splits longer words, so that paths are always complete.
pub fn wrap(text: &str, width: usize, style: Style) -> Vec<Line<'static>> {
    let width = width.max(1);
    let mut lines = Vec::new();
    for paragraph in text.lines() {
        let mut line = String::new();
        for word in paragraph.split_inclusive(' ') {
            if columns(&line) + columns(word.trim_end()) > width && !line.is_empty() {
                lines.push(std::mem::take(&mut line));
            }
            for character in word.chars() {
                if columns(&line) >= width {
                    lines.push(std::mem::take(&mut line));
                }
                line.push(character);
            }
        }
        lines.push(line);
    }
    lines
        .into_iter()
        .map(|line| Line::styled(line, style))
        .collect()
}

/// Keeps the end of a name, which usually distinguishes it best.
pub fn shorten(text: &str, width: usize) -> String {
    if columns(text) <= width {
        return text.to_owned();
    }
    let mut end = text.chars();
    while columns(end.as_str()) >= width && end.next().is_some() {}
    format!("…{}", end.as_str())
}

pub fn columns(text: &str) -> usize {
    Span::raw(text).width()
}

/// Decimal units like in the Finder.
pub fn bytes(size: u64, decimal: &str) -> String {
    let (unit, name) = match size {
        0..1_000_000 => (1_000, "kB"),
        1_000_000..1_000_000_000 => (1_000_000, "MB"),
        _ => (1_000_000_000, "GB"),
    };
    let text = format!("{:.1} {name}", size as f64 / f64::from(unit));
    text.replace('.', decimal)
}
