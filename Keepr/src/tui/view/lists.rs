use ratatui::Frame;
use ratatui::layout::{Constraint, Rect};
use ratatui::style::{Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Block, Cell, HighlightSpacing, Paragraph, Row, Table};

use super::text::{columns, shorten};
use super::{dim, hint, panel};
use crate::command::Command;
use crate::model::{PullRequest, RepoReport};
use crate::tui::app::{App, List, Panel};
use crate::tui::inventory::{Linked, Standing, display_name};

const MARKER: &str = "▌";
const COUNT: u16 = 4;
const LOCAL: &str = "local";
const LOCAL_WIDTH: u16 = 5;
const REMOTE_FROM: u16 = 50;

pub fn draw_repos(frame: &mut Frame, app: &mut App, area: Rect) {
    let focused = app.focus == Panel::Repos;
    let sort = hint(app, Command::Sort(None), app.texts.sort(app.sort));
    let block = panel(app, app.texts.repos, focused).title_bottom(Line::from(sort));
    let width = block.inner(area).width;
    let mut header = vec![app.texts.name, "Δ", "↑", "≡", "✓"];
    let mut widths = vec![Constraint::Fill(1)];
    widths.extend([Constraint::Length(COUNT); 4]);
    let mut fixed = 4 * (COUNT + 1) + 1;
    if width >= REMOTE_FROM {
        header.push("");
        widths.push(Constraint::Length(LOCAL_WIDTH));
        fixed += LOCAL_WIDTH + 1;
    }
    let name = width.saturating_sub(fixed).into();
    let rows: Vec<_> = app
        .visible_repos()
        .into_iter()
        .map(|repo| repo_row(app, repo, name))
        .collect();
    let table = Table::new(rows, widths).header(Row::new(header).style(dim()));
    let index = app.selected_index(Panel::Repos);
    let empty = (!app.is_scanning()).then_some(app.texts.nothing);
    draw_list(
        frame,
        &mut app.repos,
        table,
        (block, area),
        (index, focused),
        empty,
    );
}

/// Narrow lists cut off the last cell. The details still name a missing remote.
fn repo_row<'a>(app: &App, report: &RepoReport, width: usize) -> Row<'a> {
    let name = shorten(&display_name(&report.path, app.roots()), width);
    let Some(repo) = report.repo() else {
        let mark = Span::styled("!", app.palette.alert());
        return Row::new([Cell::from(name), Cell::from(mark)]);
    };
    let count = |number: usize, style: Style| match number {
        0 => Cell::from(Span::styled("·", dim())),
        number => Cell::from(Span::styled(compact(number), style)),
    };
    let done = repo.linked().iter().filter(|entry| entry.is_done()).count();
    let remote = if repo.remotes.is_empty() { LOCAL } else { "" };
    let row = Row::new([
        Cell::from(name),
        count(repo.files(), app.palette.warning()),
        count(repo.unpushed.count, app.palette.alert()),
        count(repo.stashes.len(), app.palette.accent()),
        count(done, app.palette.good()),
        Cell::from(Span::styled(remote, app.palette.warning())),
    ]);
    if repo.has_open_work() {
        row
    } else {
        row.style(dim())
    }
}

fn compact(number: usize) -> String {
    if number > 999 {
        format!("{}k", number / 1000)
    } else {
        number.to_string()
    }
}

pub fn draw_worktrees(frame: &mut Frame, app: &mut App, area: Rect) {
    let focused = app.focus == Panel::Worktrees;
    let remove = hint(app, Command::RemoveWorktree, app.texts.remove);
    let block = panel(app, app.texts.worktrees, focused).title_bottom(Line::from(remove));
    let worktrees = app.visible_worktrees();
    let labels = [
        Standing::Done,
        Standing::Merged,
        Standing::Open,
        Standing::Unknown,
        Standing::Detached,
        Standing::Failed,
    ];
    let status = labels.map(|standing| columns(&label(app, standing)));
    let status = status.into_iter().max().unwrap_or_default();
    let pull_request = 6;
    let free = usize::from(block.inner(area).width).saturating_sub(status + pull_request + 5);
    let wide = free >= 46;
    let branch = if wide { free * 3 / 5 } else { free };
    let rows: Vec<_> = worktrees
        .iter()
        .map(|entry| worktree_row(app, entry, branch, wide.then_some(free - branch)))
        .collect();
    let mut header = vec![app.texts.status, "PR", app.texts.branch];
    let mut widths = vec![
        Constraint::Length(u16::try_from(status).unwrap_or(u16::MAX)),
        Constraint::Length(pull_request as u16),
        Constraint::Fill(3),
    ];
    if wide {
        header.push(app.texts.repos);
        widths.push(Constraint::Fill(2));
    }
    let table = Table::new(rows, widths).header(Row::new(header).style(dim()));
    let index = app.selected_index(Panel::Worktrees);
    let empty = (!app.is_scanning()).then_some(app.texts.nothing);
    draw_list(
        frame,
        &mut app.worktrees,
        table,
        (block, area),
        (index, focused),
        empty,
    );
}

fn worktree_row<'a>(app: &App, entry: &Linked, branch: usize, repo: Option<usize>) -> Row<'a> {
    let standing = entry.standing();
    let name = match &entry.worktree.branch {
        Some(branch) => branch.clone(),
        None => display_name(&entry.worktree.path, app.roots()),
    };
    let number = match entry.worktree.pull_request {
        Some(PullRequest::Merged { number, .. }) => format!("#{number}"),
        _ => String::new(),
    };
    let mut cells = vec![
        Cell::from(Span::styled(label(app, standing), style(app, standing))),
        Cell::from(number),
        Cell::from(shorten(&name, branch)),
    ];
    if let Some(width) = repo {
        let name = display_name(&entry.repo.path, app.roots());
        cells.push(Cell::from(Span::styled(shorten(&name, width), dim())));
    }
    Row::new(cells)
}

/// The symbol keeps each status readable without color.
fn label(app: &App, standing: Standing) -> String {
    let texts = app.texts;
    let (symbol, text) = match standing {
        Standing::Done => ("✓", texts.done),
        Standing::Merged => ("!", texts.merged),
        Standing::Open => ("·", texts.open),
        Standing::Unknown => ("?", texts.unknown),
        Standing::Detached => ("-", texts.detached),
        Standing::Failed => ("×", texts.error),
    };
    format!("{symbol} {text}")
}

fn style(app: &App, standing: Standing) -> Style {
    match standing {
        Standing::Done => app.palette.good().add_modifier(Modifier::BOLD),
        Standing::Merged => app.palette.warning(),
        Standing::Open => app.palette.accent(),
        Standing::Unknown | Standing::Detached => Style::new(),
        Standing::Failed => app.palette.alert(),
    }
}

/// Draws a table and stores where its rows are.
pub fn draw_list(
    frame: &mut Frame,
    list: &mut List,
    table: Table,
    (block, area): (Block, Rect),
    (index, focused): (Option<usize>, bool),
    empty: Option<&str>,
) {
    let inner = block.inner(area);
    list.rows = Rect {
        y: inner.y + 1,
        height: inner.height.saturating_sub(1),
        ..inner
    };
    list.state.select(index);
    if let (None, Some(text)) = (index, empty) {
        frame.render_widget(Paragraph::new(text).style(dim()).block(block), area);
        return;
    }
    let selection = if focused {
        Style::new().add_modifier(Modifier::REVERSED)
    } else {
        Style::new()
    };
    let table = table
        .block(block)
        .row_highlight_style(selection)
        .highlight_symbol(if focused { MARKER } else { " " })
        .highlight_spacing(HighlightSpacing::Always);
    frame.render_stateful_widget(table, area, &mut list.state);
}
