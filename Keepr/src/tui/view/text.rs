use ratatui::text::Span;

/// Breaks text at spaces and splits longer words, so that paths are always complete.
pub fn wrap(text: &str, width: usize) -> Vec<String> {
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
}

/// Keeps the end of a name, which usually distinguishes it best.
pub fn shorten(text: &str, width: usize) -> String {
    let total = columns(text);
    if total <= width {
        return text.to_owned();
    }
    let skipped = text.chars().count() - width.saturating_sub(1).min(text.chars().count());
    format!("…{}", text.chars().skip(skipped).collect::<String>())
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
