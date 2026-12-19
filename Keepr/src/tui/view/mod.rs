mod areas;
mod details;
mod dialog;
mod lists;
mod meter;
mod storage;
mod summary;
mod text;

use ratatui::Frame;
use ratatui::layout::Rect;
use ratatui::style::{Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, BorderType, Paragraph, Wrap};

use super::app::{App, Panel};
use super::overlay::Overlay;
use crate::command::Command;
use crate::texts::fill;
use areas::Areas;

/// Draws the complete interface and remembers the visible rows for paging and the mouse.
pub fn draw(frame: &mut Frame, app: &mut App) {
    app.repos.rows = Rect::default();
    app.worktrees.rows = Rect::default();
    app.storage.list.rows = Rect::default();
    let message = message_lines(app, frame.area().width);
    let Some(areas) = Areas::new(frame.area(), app.focus, message.len()) else {
        let minimum = format!("{}×{}", areas::MIN_WIDTH, areas::MIN_HEIGHT);
        let hint = Paragraph::new(fill(app.texts.too_small, &minimum)).wrap(Wrap { trim: true });
        frame.render_widget(hint, frame.area());
        return;
    };
    if app.focus == Panel::Storage {
        storage::draw_summary(frame, app, areas.summary);
    } else {
        summary::draw(frame, app, areas.summary);
    }
    if let Some(area) = areas.repos {
        lists::draw_repos(frame, app, area);
    }
    match areas.details {
        Some(area) if app.focus == Panel::Storage => storage::draw_details(frame, app, area),
        Some(area) => details::draw(frame, app, area),
        None => {}
    }
    if let Some(area) = areas.storage {
        storage::draw_list_panel(frame, app, area);
    }
    if let Some(area) = areas.worktrees {
        lists::draw_worktrees(frame, app, area);
    }
    frame.render_widget(Paragraph::new(message), areas.message);
    frame.render_widget(hints(app), areas.hints);
    match &app.overlay {
        Overlay::None => {}
        Overlay::Help { scroll } => dialog::draw_help(frame, app, *scroll),
        Overlay::Checking => dialog::draw_busy(frame, app, app.texts.checking),
        Overlay::Removing => dialog::draw_busy(frame, app, app.texts.removing),
        Overlay::Confirm {
            plan,
            remove,
            scroll,
        } => dialog::draw_confirmation(frame, app, plan, *remove, *scroll),
    }
}

/// A configuration error stays visible until the file is valid again.
fn message_lines(app: &App, width: u16) -> Vec<Line<'static>> {
    let (text, problem) = match (&app.config_error, &app.notice) {
        (_, Some(notice)) => (notice.text.clone(), notice.problem),
        (Some(error), None) => (fill(app.texts.config_error, error), true),
        (None, None) => return vec![],
    };
    let (mark, style) = if problem {
        ("!", app.palette.alert())
    } else {
        ("✓", app.palette.good())
    };
    let mut lines = text::wrap(&format!("{mark} {text}"), width.into());
    lines.truncate(4);
    lines
        .into_iter()
        .map(|line| Line::styled(line, style))
        .collect()
}

fn hints(app: &App) -> Line<'static> {
    if app.editing_filter || !app.filter.is_empty() {
        let cursor = if app.editing_filter { "▏" } else { "" };
        return Line::from(vec![
            Span::styled(format!("{}: ", app.texts.filter), app.palette.accent()),
            Span::raw(format!("{}{cursor}", app.filter)),
        ]);
    }
    let mut spans = vec![];
    let page = match app.focus {
        Panel::Storage => (Command::ShowRepos, app.texts.repos),
        Panel::Repos | Panel::Worktrees => (Command::ShowStorage, app.texts.storage.title),
    };
    for (command, label) in [
        (Command::Help, app.texts.help),
        page,
        (Command::Filter, app.texts.filter),
        (Command::Refresh, app.texts.scan),
    ]
    .into_iter()
    .chain(other_panel(app))
    {
        spans.extend(hint(app, command, label));
    }
    Line::from(spans)
}

fn other_panel(app: &App) -> Option<(Command, &'static str)> {
    let label = match app.focus {
        Panel::Repos => app.texts.worktrees,
        Panel::Worktrees => app.texts.repos,
        Panel::Storage => return None,
    };
    Some((Command::NextPanel, label))
}

/// A highlighted key with its label. Commands without a key are omitted.
fn hint(app: &App, command: Command, label: &str) -> Vec<Span<'static>> {
    let labels = app.keymap.labels(command);
    let Some(key) = labels.into_iter().next() else {
        return vec![];
    };
    vec![
        Span::styled(format!(" {key}"), key_style(app)),
        Span::raw(format!(" {label} ")),
    ]
}

fn key_style(app: &App) -> Style {
    app.palette.alert().add_modifier(Modifier::BOLD)
}

fn panel(app: &App, title: &str, focused: bool) -> Block<'static> {
    let border = if focused {
        app.palette.accent().add_modifier(Modifier::BOLD)
    } else {
        Style::new().add_modifier(Modifier::DIM)
    };
    Block::bordered()
        .border_type(BorderType::Rounded)
        .border_style(border)
        .title(Line::styled(
            format!(" {title} "),
            Style::new().add_modifier(Modifier::BOLD),
        ))
}

fn dim() -> Style {
    Style::new().add_modifier(Modifier::DIM)
}
