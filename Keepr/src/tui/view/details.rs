use ratatui::Frame;
use ratatui::layout::Rect;
use ratatui::style::{Modifier, Style};
use ratatui::text::{Line, Span};
use ratatui::widgets::Paragraph;

use super::text::wrap;
use super::{dim, panel};
use crate::model::{Commits, PullRequest, RepoReport, RepoState, Work, Worktree, WorktreeState};
use crate::tui::app::{App, Panel};

/// Shows the selected entry of the focused list.
pub fn draw(frame: &mut Frame, app: &App, area: Rect) {
    let block = panel(app, app.texts.details, false);
    let inner = block.inner(area);
    let content = Content {
        app,
        width: inner.width.into(),
        height: inner.height.into(),
        lines: vec![],
    };
    let index = app.selected_index(app.focus);
    let lines = match (app.focus, index) {
        (_, None) | (Panel::Storage, _) => vec![],
        (Panel::Repos, Some(index)) => content.repo(app.visible_repos()[index]),
        (Panel::Worktrees, Some(index)) => {
            content.worktree(app.visible_worktrees()[index].worktree)
        }
    };
    frame.render_widget(Paragraph::new(lines).block(block), area);
}

/// A headline with its full count and the entries that are available for display.
struct Section {
    title: &'static str,
    count: usize,
    entries: Vec<Line<'static>>,
}

struct Content<'a> {
    app: &'a App,
    width: usize,
    height: usize,
    lines: Vec<Line<'static>>,
}

impl Content<'_> {
    fn repo(mut self, report: &RepoReport) -> Vec<Line<'static>> {
        self.text(&report.path.display().to_string(), bold());
        let repo = match &report.state {
            RepoState::Scanned(repo) => repo,
            RepoState::Failed { error } => {
                self.text(error, self.app.palette.alert());
                return self.lines;
            }
        };
        if repo.remotes.is_empty() {
            self.text(self.app.texts.no_remote, self.app.palette.warning());
        } else {
            let remotes = format!("{}: {}", self.app.texts.remotes, repo.remotes.join(", "));
            self.text(&remotes, dim());
        }
        let mut sections = vec![];
        if let Some(main) = repo.worktrees.first() {
            let branch = main.branch.as_deref().unwrap_or(self.app.texts.detached);
            let checkout = format!("{}: {branch}", self.app.texts.main_checkout);
            self.text(&checkout, dim());
            sections.extend(main.work().map(|work| self.files(work)));
        }
        sections.push(self.commits(&repo.unpushed));
        sections.push(Section {
            title: self.app.texts.stashes,
            count: repo.stashes.len(),
            entries: repo.stashes.iter().cloned().map(Line::raw).collect(),
        });
        self.sections(sections)
    }

    fn worktree(mut self, worktree: &Worktree) -> Vec<Line<'static>> {
        let texts = self.app.texts;
        self.text(&worktree.path.display().to_string(), bold());
        let branch = worktree.branch.as_deref().unwrap_or(texts.detached);
        self.text(&format!("{}: {branch}", texts.branch), Style::new());
        match &worktree.pull_request {
            Some(PullRequest::Merged { url, .. }) => {
                self.text(&format!("{}: {url}", texts.merged), self.app.palette.good());
            }
            Some(PullRequest::NotMerged) => self.text(texts.refusals.not_merged, dim()),
            Some(PullRequest::Unknown { reason }) => {
                let reason = crate::texts::fill(texts.refusals.unknown_merge, reason);
                self.text(&reason, self.app.palette.warning());
            }
            None => {}
        }
        if let Some(reason) = &worktree.locked {
            let reason = format!("{}: {reason}", texts.locked);
            self.text(&reason, self.app.palette.warning());
        }
        let work = match &worktree.state {
            WorktreeState::Scanned(work) => work,
            WorktreeState::Failed { error } => {
                self.text(error, self.app.palette.alert());
                return self.lines;
            }
        };
        let sections = vec![self.files(work), self.commits(&work.unpushed)];
        self.sections(sections)
    }

    fn files(&self, work: &Work) -> Section {
        let entries = work.files.iter().map(|file| {
            Line::from(vec![
                Span::styled(file.code.clone(), self.app.palette.warning()),
                Span::raw(format!(" {}", file.path)),
            ])
        });
        Section {
            title: self.app.texts.files,
            count: work.changed + work.untracked,
            entries: entries.collect(),
        }
    }

    fn commits(&self, commits: &Commits) -> Section {
        let entries = commits.latest.iter().map(|commit| {
            Line::from(vec![
                Span::styled(commit.id.clone(), self.app.palette.accent()),
                Span::raw(format!(" {}", commit.subject)),
            ])
        });
        Section {
            title: self.app.texts.commits,
            count: commits.count,
            entries: entries.collect(),
        }
    }

    fn text(&mut self, text: &str, style: Style) {
        let lines = wrap(text, self.width);
        self.lines
            .extend(lines.into_iter().map(|line| Line::styled(line, style)));
    }

    /// Divides the remaining height, so that a long section cannot hide the others.
    fn sections(mut self, sections: Vec<Section>) -> Vec<Line<'static>> {
        let free = self
            .height
            .saturating_sub(self.lines.len() + sections.len());
        let counts: Vec<_> = sections.iter().map(|section| section.count).collect();
        for (mut section, space) in sections.into_iter().zip(share(free, &counts)) {
            self.lines.push(headline(section.title, section.count));
            if section.count > space {
                section.entries.truncate(space.saturating_sub(1));
            }
            let hidden = section.count - section.entries.len();
            self.lines.append(&mut section.entries);
            if hidden > 0 && space > 0 {
                self.lines.push(Line::styled(format!("… +{hidden}"), dim()));
            }
        }
        self.lines
    }
}

/// Serves the smallest request first and passes its unused space on to the larger ones.
fn share(mut free: usize, requests: &[usize]) -> Vec<usize> {
    let mut order: Vec<_> = (0..requests.len()).collect();
    order.sort_by_key(|&index| requests[index]);
    let mut shares = vec![0; requests.len()];
    for (position, index) in order.into_iter().enumerate() {
        shares[index] = requests[index].min(free / (requests.len() - position));
        free -= shares[index];
    }
    shares
}

fn headline(title: &str, count: usize) -> Line<'static> {
    let style = if count == 0 { dim() } else { bold() };
    Line::styled(format!("{title} {count}"), style)
}

fn bold() -> Style {
    Style::new().add_modifier(Modifier::BOLD)
}
