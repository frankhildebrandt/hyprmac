use std::cmp::Reverse;
use std::collections::HashSet;
use std::path::{Path, PathBuf};

use crate::command::Sort;
use crate::model::{Repo, RepoReport, Worktree};
use crate::scan::ScanEvent;

/// All known repositories and the progress of the running scan.
#[derive(Debug, Default)]
pub struct Inventory {
    repos: Vec<RepoReport>,
    seen: HashSet<PathBuf>,
    pub found: usize,
}

/// A linked worktree together with its repository.
#[derive(Clone, Copy, Debug)]
pub struct Linked<'a> {
    pub repo: &'a RepoReport,
    pub worktree: &'a Worktree,
}

/// Numbers of repositories and worktrees for the summary.
#[derive(Clone, Copy, Debug, Default)]
pub struct Totals {
    pub repos: usize,
    pub changes: usize,
    pub commits: usize,
    pub stashes: usize,
    pub no_remote: usize,
    pub linked: usize,
    pub done: usize,
}

impl Inventory {
    /// Old results stay visible until the new scan replaces them.
    pub fn start_scan(&mut self) {
        self.seen.clear();
        self.found = 0;
    }

    pub fn apply(&mut self, event: ScanEvent) {
        match event {
            ScanEvent::Found(_) => self.found += 1,
            ScanEvent::Warning(_) => {}
            ScanEvent::Scanned(repo) => {
                self.seen.insert(repo.path.clone());
                self.replace(repo);
            }
        }
    }

    pub fn finish_scan(&mut self) {
        self.repos.retain(|repo| self.seen.contains(&repo.path));
    }

    pub fn replace(&mut self, repo: RepoReport) {
        match self.repos.iter_mut().find(|old| old.path == repo.path) {
            Some(old) => *old = repo,
            None => self.repos.push(repo),
        }
    }

    pub fn all(&self) -> &[RepoReport] {
        &self.repos
    }

    pub fn scanned(&self) -> usize {
        self.seen.len()
    }

    /// Repositories whose name or a branch contains the filter.
    pub fn repos(&self, sort: Sort, filter: &Filter) -> Vec<&RepoReport> {
        let mut repos: Vec<_> = self
            .repos
            .iter()
            .filter(|report| {
                let branches = report.repo().map_or(&[][..], |repo| &repo.worktrees);
                filter.name(&report.path) || branches.iter().any(|entry| filter.branch(entry))
            })
            .collect();
        let count = |report: &RepoReport, count: fn(&Repo) -> usize| {
            Reverse(report.repo().map_or(0, count))
        };
        repos.sort_by(|a, b| a.path.cmp(&b.path));
        match sort {
            Sort::Name => {}
            Sort::Work => {
                repos.sort_by_key(|report| !report.repo().is_none_or(Repo::has_open_work));
            }
            Sort::Changes => repos.sort_by_key(|report| count(report, Repo::files)),
            Sort::Commits => repos.sort_by_key(|report| count(report, |repo| repo.unpushed.count)),
            Sort::Stashes => repos.sort_by_key(|report| count(report, |repo| repo.stashes.len())),
        }
        repos
    }

    /// Finished worktrees first, then merged ones that still need attention.
    pub fn linked(&self, filter: &Filter) -> Vec<Linked<'_>> {
        let mut linked: Vec<_> = self
            .repos
            .iter()
            .flat_map(|repo| {
                let worktrees = repo.repo().map_or(&[][..], Repo::linked);
                worktrees
                    .iter()
                    .map(move |worktree| Linked { repo, worktree })
            })
            .filter(|entry| filter.name(&entry.repo.path) || filter.branch(entry.worktree))
            .collect();
        linked.sort_by_key(|entry| (entry.standing(), &entry.repo.path, &entry.worktree.path));
        linked
    }

    pub fn totals(&self) -> Totals {
        let mut totals = Totals {
            repos: self.repos.len(),
            ..Totals::default()
        };
        for repo in self.repos.iter().filter_map(RepoReport::repo) {
            totals.changes += usize::from(repo.files() > 0);
            totals.commits += usize::from(repo.unpushed.count > 0);
            totals.stashes += usize::from(!repo.stashes.is_empty());
            totals.no_remote += usize::from(repo.remotes.is_empty());
            totals.linked += repo.linked().len();
            totals.done += repo.linked().iter().filter(|entry| entry.is_done()).count();
        }
        totals
    }
}

/// What the last scan says about a linked worktree, in display order.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Standing {
    Done,
    Merged,
    Open,
    Unknown,
    Detached,
    Failed,
}

impl Linked<'_> {
    pub fn standing(&self) -> Standing {
        use crate::model::PullRequest::{Merged, NotMerged, Unknown};
        match &self.worktree.pull_request {
            _ if self.worktree.work().is_none() => Standing::Failed,
            _ if self.worktree.is_done() => Standing::Done,
            Some(Merged { .. }) => Standing::Merged,
            Some(NotMerged) => Standing::Open,
            Some(Unknown { .. }) => Standing::Unknown,
            None => Standing::Detached,
        }
    }
}

/// Case-insensitive search text with the folders that names omit.
#[derive(Debug)]
pub struct Filter<'a> {
    text: String,
    roots: &'a [PathBuf],
}

impl<'a> Filter<'a> {
    pub fn new(text: &str, roots: &'a [PathBuf]) -> Self {
        Self {
            text: text.to_lowercase(),
            roots,
        }
    }

    fn name(&self, path: &Path) -> bool {
        display_name(path, self.roots)
            .to_lowercase()
            .contains(&self.text)
    }

    fn branch(&self, worktree: &Worktree) -> bool {
        let branch = worktree.branch.as_deref().unwrap_or_default();
        branch.to_lowercase().contains(&self.text)
    }
}

/// The path below its root, or the full path outside of all roots.
pub fn display_name(path: &Path, roots: &[PathBuf]) -> String {
    let relative = roots
        .iter()
        .filter_map(|root| path.strip_prefix(root).ok())
        .find(|relative| !relative.as_os_str().is_empty());
    relative.unwrap_or(path).display().to_string()
}
