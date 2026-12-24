use std::path::PathBuf;

use serde::Serialize;

/// The result for one repository. A broken repository keeps its own error message.
#[derive(Clone, Debug, Serialize)]
pub struct RepoReport {
    pub path: PathBuf,
    #[serde(flatten)]
    pub state: RepoState,
}

#[derive(Clone, Debug, Serialize)]
#[serde(untagged)]
pub enum RepoState {
    Scanned(Repo),
    Failed { error: String },
}

#[derive(Clone, Debug, Serialize)]
pub struct Repo {
    pub remotes: Vec<String>,
    pub stashes: Vec<String>,
    /// Commits on any local branch or checked-out HEAD that no remote-tracking branch contains.
    pub unpushed: Commits,
    /// The main checkout comes first, followed by linked worktrees.
    pub worktrees: Vec<Worktree>,
}

/// The full number of commits with the latest ones for display.
#[derive(Clone, Debug, Default, Serialize)]
pub struct Commits {
    pub count: usize,
    pub latest: Vec<Commit>,
}

#[derive(Clone, Debug, Serialize)]
pub struct Commit {
    pub id: String,
    pub subject: String,
}

#[derive(Clone, Debug, Serialize)]
pub struct Worktree {
    pub path: PathBuf,
    pub main: bool,
    pub branch: Option<String>,
    pub head: String,
    /// The lock reason, which may be empty.
    pub locked: Option<String>,
    /// Missing for the main checkout and for a detached HEAD.
    pub pull_request: Option<PullRequest>,
    #[serde(flatten)]
    pub state: WorktreeState,
}

#[derive(Clone, Debug, Serialize)]
#[serde(untagged)]
pub enum WorktreeState {
    Scanned(Work),
    Failed { error: String },
}

#[derive(Clone, Debug, Default, Serialize)]
pub struct Work {
    pub changed: usize,
    pub untracked: usize,
    /// The first files for display. The counts include all of them.
    pub files: Vec<FileChange>,
    pub unpushed: Commits,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct FileChange {
    /// The two-letter status code from `git status --porcelain`.
    pub code: String,
    pub path: String,
}

/// Whether a merged pull request has exactly the local branch commit as its head.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
#[serde(tag = "status", rename_all = "snake_case")]
pub enum PullRequest {
    Merged { number: u64, url: String },
    NotMerged,
    Unknown { reason: String },
}

impl Worktree {
    pub fn work(&self) -> Option<&Work> {
        match &self.state {
            WorktreeState::Scanned(work) => Some(work),
            WorktreeState::Failed { .. } => None,
        }
    }

    /// Whether the last scan found nothing that prevents the removal.
    pub fn is_done(&self) -> bool {
        !self.main
            && self.locked.is_none()
            && matches!(self.pull_request, Some(PullRequest::Merged { .. }))
            && self.work().is_some_and(Work::is_clean)
    }
}

impl Work {
    pub fn is_clean(&self) -> bool {
        self.changed + self.untracked == 0
    }
}

impl RepoReport {
    /// The folders of all worktrees, or the repository alone if it is unreadable.
    pub fn checkouts(&self) -> Vec<PathBuf> {
        self.repo().map_or_else(
            || vec![self.path.clone()],
            |repo| {
                repo.worktrees
                    .iter()
                    .map(|worktree| worktree.path.clone())
                    .collect()
            },
        )
    }

    pub fn repo(&self) -> Option<&Repo> {
        match &self.state {
            RepoState::Scanned(repo) => Some(repo),
            RepoState::Failed { .. } => None,
        }
    }
}

impl Repo {
    /// Changed and untracked files in the main checkout.
    pub fn files(&self) -> usize {
        let main = self.worktrees.first().and_then(Worktree::work);
        main.map_or(0, |work| work.changed + work.untracked)
    }

    pub fn linked(&self) -> &[Worktree] {
        self.worktrees.get(1..).unwrap_or_default()
    }

    pub fn has_open_work(&self) -> bool {
        let dirty = |worktree: &Worktree| worktree.work().is_none_or(|work| !work.is_clean());
        self.unpushed.count > 0 || !self.stashes.is_empty() || self.worktrees.iter().any(dirty)
    }
}
