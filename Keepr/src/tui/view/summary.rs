use ratatui::Frame;
use ratatui::layout::{Constraint, Layout, Rect};
use ratatui::text::Line;
use ratatui::widgets::Paragraph;

use super::meter::Meter;
use super::panel;
use super::text::columns;
use crate::tui::app::App;
use crate::tui::inventory::Totals;

pub fn draw(frame: &mut Frame, app: &App, area: Rect) {
    let totals = app.inventory.totals();
    let count = format!(" {} {} ", totals.repos, app.texts.repos);
    let block = panel(app, "hyprkeepr", false).title(Line::raw(count).right_aligned());
    let inner = block.inner(area);
    frame.render_widget(block, area);
    if inner.height < 3 {
        frame.render_widget(compact(app, totals), inner);
        return;
    }
    let [left, right] = Layout::horizontal([Constraint::Fill(1), Constraint::Fill(1)])
        .spacing(3)
        .areas(inner);
    let texts = app.texts;
    let load = |position| app.palette.load(position);
    let progress = |position| app.palette.progress(position);
    let problems = [
        (texts.changes, totals.changes),
        (texts.commits, totals.commits),
        (texts.stashes, totals.stashes),
    ]
    .map(|(label, value)| Meter {
        label,
        value,
        total: totals.repos,
    });
    let done = format!("{} {}", texts.worktrees, texts.done);
    let others = [
        Meter {
            label: texts.no_remote,
            value: totals.no_remote,
            total: totals.repos,
        },
        Meter {
            label: &done,
            value: totals.done,
            total: totals.linked,
        },
        scan(app),
    ];
    let width = label_width(&problems);
    let lines = problems.map(|meter| meter.line(left.width.into(), width, load));
    frame.render_widget(Paragraph::new(lines.to_vec()), left);

    let width = label_width(&others);
    let [no_remote, done, scan] = &others;
    let lines = vec![
        no_remote.line(right.width.into(), width, load),
        done.line(right.width.into(), width, progress),
        scan.line(right.width.into(), width, progress),
    ];
    frame.render_widget(Paragraph::new(lines), right);
}

fn scan(app: &App) -> Meter<'static> {
    Meter {
        label: app.texts.scan,
        value: app.inventory.scanned(),
        total: app.inventory.found.max(app.inventory.scanned()),
    }
}

fn label_width(meters: &[Meter]) -> usize {
    let widths = meters.iter().map(|meter| columns(meter.label));
    widths.max().unwrap_or(0)
}

/// The same symbols as in the list headers, with the scan while it is running.
fn compact(app: &App, totals: Totals) -> Line<'static> {
    let mut text = format!(
        "Δ{} ↑{} ≡{} ✓{}/{}",
        totals.changes, totals.commits, totals.stashes, totals.done, totals.linked
    );
    if app.is_scanning() {
        let scan = scan(app);
        text += &format!("  {} {}/{}", scan.label, scan.value, scan.total);
    }
    Line::raw(text)
}
