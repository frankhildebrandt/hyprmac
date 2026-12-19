use ratatui::Frame;
use ratatui::layout::{Constraint, Layout, Rect};
use ratatui::style::{Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, BorderType, Clear, Paragraph};

use super::key_style;
use super::text::{columns, wrap};
use crate::command::Command;
use crate::removal::Plan;
use crate::texts::fill;
use crate::tui::app::App;

const WIDTH: u16 = 78;

pub fn draw_confirmation(frame: &mut Frame, app: &App, plan: &Plan, remove: bool, scroll: u16) {
    let texts = app.texts;
    let width = inner_width(frame);
    let bold = Style::new().add_modifier(Modifier::BOLD);
    let mut lines = vec![];
    let mut add = |text: &str, style: Style| {
        let wrapped = wrap(text, width);
        lines.extend(wrapped.into_iter().map(|line| Line::styled(line, style)));
    };
    add(&format!("{}: {}", texts.path, plan.path.display()), bold);
    add(&format!("{}: {}", texts.branch, plan.branch), bold);
    add(&format!("{}: #{}", texts.pull_request, plan.number), bold);
    add(texts.confirm_note, Style::new());
    if plan.ignored.is_empty() {
        add(texts.no_ignored, app.palette.good());
    } else {
        let title = format!("{}: {}", texts.ignored, plan.ignored.len());
        add(&title, app.palette.alert().add_modifier(Modifier::BOLD));
        for path in &plan.ignored {
            add(path, Style::new());
        }
    }
    let buttons = Line::from(vec![
        button(texts.cancel, !remove, Style::new()),
        Span::raw("  "),
        button(texts.remove, remove, app.palette.alert()),
    ]);
    draw(
        frame,
        app,
        texts.confirm_title,
        lines,
        scroll,
        Some(buttons),
    );
}

/// The marks show the selected button without color.
fn button(label: &str, selected: bool, style: Style) -> Span<'static> {
    if selected {
        let style = style.add_modifier(Modifier::REVERSED | Modifier::BOLD);
        Span::styled(format!("▸ {label} ◂"), style)
    } else {
        Span::styled(format!("  {label}  "), style)
    }
}

pub fn draw_busy(frame: &mut Frame, app: &App, text: &'static str) {
    draw(
        frame,
        app,
        app.texts.worktrees,
        vec![Line::raw(text)],
        0,
        None,
    );
}

pub fn draw_help(frame: &mut Frame, app: &App, scroll: u16) {
    let keys = Command::ALL.map(|command| {
        let labels = app.keymap.labels(command);
        if labels.is_empty() {
            app.texts.unbound.to_owned()
        } else {
            labels.join(" ")
        }
    });
    let widest = keys.iter().map(|key| columns(key)).max().unwrap_or(0);
    let mut lines: Vec<_> = keys
        .iter()
        .zip(app.texts.commands)
        .map(|(key, text)| {
            let padding = " ".repeat(widest - columns(key) + 2);
            Line::from(vec![
                Span::styled(key.clone(), key_style(app)),
                Span::raw(format!("{padding}{text}")),
            ])
        })
        .collect();
    lines.push(Line::default());
    lines.push(Line::raw("~/.config/hyprkeepr/config.lua"));
    draw(frame, app, app.texts.help, lines, scroll, None);
}

fn inner_width(frame: &Frame) -> usize {
    usize::from(frame.area().width.min(WIDTH)).saturating_sub(4)
}

/// Draws a centered box. The footer stays visible while the content scrolls.
fn draw(
    frame: &mut Frame,
    app: &App,
    title: &str,
    lines: Vec<Line>,
    scroll: u16,
    footer: Option<Line>,
) {
    let footer_height = if footer.is_some() { 2 } else { 0 };
    let content = u16::try_from(lines.len()).unwrap_or(u16::MAX);
    let height = content.saturating_add(footer_height + 2);
    let area = centered(frame.area(), height);
    let block = Block::bordered()
        .border_type(BorderType::Double)
        .border_style(app.palette.alert())
        .title(Line::styled(
            format!(" {title} "),
            Style::new().add_modifier(Modifier::BOLD),
        ))
        .padding(ratatui::widgets::Padding::horizontal(1));
    let [body, footer_area] = Layout::vertical([
        Constraint::Fill(1),
        Constraint::Length(footer_height.min(2)),
    ])
    .areas(block.inner(area));
    let hidden = content.saturating_sub(body.height);
    let scroll = scroll.min(hidden);
    let block = if hidden > 0 {
        let position = fill(" ↑↓ {} ", &format!("{}/{content}", scroll + body.height));
        block.title_bottom(Line::raw(position).right_aligned())
    } else {
        block
    };
    frame.render_widget(Clear, area);
    frame.render_widget(block, area);
    frame.render_widget(Paragraph::new(lines).scroll((scroll, 0)), body);
    if let Some(footer) = footer {
        let [_, buttons] =
            Layout::vertical([Constraint::Fill(1), Constraint::Length(1)]).areas(footer_area);
        frame.render_widget(footer.centered(), buttons);
    }
}

fn centered(area: Rect, height: u16) -> Rect {
    area.centered(
        Constraint::Length(area.width.min(WIDTH)),
        Constraint::Length(area.height.min(height)),
    )
}
