use ratatui::Frame;
use ratatui::layout::{Constraint, Layout, Rect};
use ratatui::text::Line;
use ratatui::widgets::Paragraph;

use super::meter::{Meter, label_width};
use super::panel;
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
    .map(|(label, value)| Meter::count(label, value, totals.repos));
    let done = format!("{} {}", texts.worktrees, texts.done);
    let others = [
        Meter::count(texts.no_remote, totals.no_remote, totals.repos),
        Meter::count(&done, totals.done, totals.linked),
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
    let scanned = app.inventory.scanned();
    Meter::count(app.texts.scan, scanned, app.inventory.found.max(scanned))
}

/// The same symbols as in the list headers, with the scan while it is running.
fn compact(app: &App, totals: Totals) -> Line<'static> {
    let mut text = format!(
        "Δ{} ↑{} ≡{} ✓{}/{}",
        totals.changes, totals.commits, totals.stashes, totals.done, totals.linked
    );
    if app.is_scanning() {
        let scan = scan(app);
        text += &format!("  {} {}", scan.label, scan.number);
    }
    Line::raw(text)
}
