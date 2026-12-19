use std::time::{SystemTime, UNIX_EPOCH};

use ratatui::Frame;
use ratatui::layout::{Constraint, Layout, Rect};
use ratatui::style::{Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::{Cell, Paragraph, Row, Table};

use super::lists::draw_list;
use super::meter::{Meter, label_width};
use super::text::{bytes, columns, shorten, wrap};
use super::{dim, panel};
use crate::storage::{Assessment, Category, Finding};
use crate::texts::fill;
use crate::tui::app::{App, Panel};

const SIZE: u16 = 9;
const DAYS: u16 = 5;

pub fn draw_summary(frame: &mut Frame, app: &App, area: Rect) {
    let texts = app.texts.storage;
    let state = if app.storage.is_scanning() {
        format!(" {} … ", app.texts.scan)
    } else {
        String::new()
    };
    let block = panel(app, &format!("hyprkeepr · {}", texts.title), false)
        .title(Line::raw(state).right_aligned());
    let inner = block.inner(area);
    frame.render_widget(block, area);
    let (space, categories) = meters(app);
    if inner.height < 3 {
        let mut parts = vec![format!("{} %", space[0].percentage())];
        parts.extend(
            categories
                .iter()
                .map(|meter| format!("{} {}", meter.label, meter.number)),
        );
        frame.render_widget(Line::raw(parts.join("  ")), inner);
        return;
    }
    let [left, right] = Layout::horizontal([Constraint::Fill(1), Constraint::Fill(1)])
        .spacing(3)
        .areas(inner);
    let load = |position| app.palette.load(position);
    let progress = |position| app.palette.progress(position);
    let width = label_width(&space);
    let lines = [
        space[0].line(left.width.into(), width, load),
        space[1].line(left.width.into(), width, progress),
    ];
    frame.render_widget(Paragraph::new(lines.to_vec()), left);
    let width = label_width(&categories);
    let lines = categories.map(|meter| meter.line(right.width.into(), width, load));
    frame.render_widget(Paragraph::new(lines.to_vec()), right);
}

/// The volume with the candidates, and the share of each category in all results.
fn meters(app: &App) -> ([Meter<'static>; 2], [Meter<'static>; 3]) {
    let texts = app.texts.storage;
    let found = &app.storage.found;
    let size = |size| bytes(size, texts.decimal);
    let (used, total) = found
        .volume
        .map_or((0, 0), |volume| (volume.used(), volume.total));
    let sizes = Category::ALL.map(|category| found.total(category));
    let sum = sizes.iter().sum();
    let space = [
        Meter {
            label: texts.used,
            value: used,
            total,
            number: format!("{} / {}", size(used), size(total)),
        },
        Meter {
            label: texts.candidates,
            value: found.offered(),
            total: sum,
            number: size(found.offered()),
        },
    ];
    let categories = Category::ALL.map(|category| {
        let value = sizes[category as usize];
        Meter {
            label: texts.categories[category as usize],
            value,
            total: sum,
            number: size(value),
        }
    });
    (space, categories)
}

pub fn draw_list_panel(frame: &mut Frame, app: &mut App, area: Rect) {
    let texts = app.texts.storage;
    let small: usize = app
        .storage
        .found
        .small
        .values()
        .map(|small| small.count)
        .sum();
    let footer = fill(texts.small, &small.to_string());
    let block =
        panel(app, texts.title, true).title_bottom(Line::styled(format!(" {footer} "), dim()));
    let labels = [Standing::Candidate, Standing::Caution, Standing::Protected];
    let status = labels.map(|standing| columns(&label(app, standing)));
    let status = status.into_iter().max().unwrap_or_default();
    let fixed = status + usize::from(SIZE + DAYS) + 4;
    let name = usize::from(block.inner(area).width).saturating_sub(fixed);
    let rows: Vec<_> = app
        .visible_findings()
        .into_iter()
        .map(|finding| row(app, finding, name))
        .collect();
    let header = [
        Line::raw(app.texts.status),
        Line::raw(texts.size).right_aligned(),
        Line::raw(texts.days).right_aligned(),
        Line::raw(app.texts.path),
    ];
    let widths = [
        Constraint::Length(u16::try_from(status).unwrap_or(u16::MAX)),
        Constraint::Length(SIZE),
        Constraint::Length(DAYS),
        Constraint::Fill(1),
    ];
    let table = Table::new(rows, widths).header(Row::new(header).style(dim()));
    let index = app.selected_index(Panel::Storage);
    let empty = (!app.storage.is_scanning()).then_some(app.texts.nothing);
    let list = &mut app.storage.list;
    draw_list(frame, list, table, (block, area), (index, true), empty);
}

fn row(app: &App, finding: &Finding, width: usize) -> Row<'static> {
    let standing = Standing::of(finding);
    let size = bytes(finding.allocated, app.texts.storage.decimal);
    Row::new([
        Cell::from(Span::styled(label(app, standing), style(app, standing))),
        Cell::from(Line::raw(size).right_aligned()),
        Cell::from(Line::raw(age(finding).to_string()).right_aligned()),
        Cell::from(shorten(&finding.path.display().to_string(), width)),
    ])
}

#[derive(Clone, Copy)]
enum Standing {
    Candidate,
    Caution,
    Protected,
}

impl Standing {
    fn of(finding: &Finding) -> Self {
        match finding.assessment {
            _ if !finding.is_offered() => Self::Protected,
            Assessment::Caution => Self::Caution,
            Assessment::Safe | Assessment::Review => Self::Candidate,
        }
    }
}

/// The symbol keeps each status readable without color.
fn label(app: &App, standing: Standing) -> String {
    let texts = app.texts.storage;
    let (symbol, text) = match standing {
        Standing::Candidate => ("✓", texts.candidate),
        Standing::Caution => ("!", texts.caution),
        Standing::Protected => ("·", texts.protected),
    };
    format!("{symbol} {text}")
}

fn style(app: &App, standing: Standing) -> Style {
    match standing {
        Standing::Candidate => app.palette.good(),
        Standing::Caution => app.palette.warning(),
        Standing::Protected => dim(),
    }
}

/// Full days since the last change.
fn age(finding: &Finding) -> u64 {
    let now = SystemTime::now().duration_since(UNIX_EPOCH);
    now.map_or(0, |now| {
        now.as_secs().saturating_sub(finding.modified) / 86_400
    })
}

pub fn draw_details(frame: &mut Frame, app: &App, area: Rect) {
    let block = panel(app, app.texts.details, false);
    let width = block.inner(area).width.into();
    let index = app.selected_index(Panel::Storage);
    let lines = index.map_or_else(Vec::new, |index| {
        details(app, app.visible_findings()[index], width)
    });
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

fn details(app: &App, finding: &Finding, width: usize) -> Vec<Line<'static>> {
    let texts = app.texts.storage;
    let mut lines = vec![];
    let mut add = |text: &str, style: Style| {
        let wrapped = wrap(text, width).into_iter();
        lines.extend(wrapped.map(|line| Line::styled(line, style)));
    };
    let bold = Style::new().add_modifier(Modifier::BOLD);
    add(&finding.path.display().to_string(), bold);
    let size = bytes(finding.allocated, texts.decimal);
    add(&format!("{}: {size}", texts.size), Style::new());
    add(
        &fill(texts.modified, &age(finding).to_string()),
        Style::new(),
    );
    add(texts.kinds[finding.kind as usize], Style::new());
    add(texts.assessments[finding.assessment as usize], Style::new());
    for protection in &finding.protections {
        let text = format!("· {}", texts.protection(protection));
        add(&text, app.palette.warning());
    }
    add(texts.display_only, dim());
    lines
}
