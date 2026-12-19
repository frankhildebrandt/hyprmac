use std::path::{Path, PathBuf};

use crate::git;
use crate::github::GitHub;
use crate::model::PullRequest;

/// Everything the user confirms before a worktree is removed.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Plan {
    pub repo: PathBuf,
    pub path: PathBuf,
    pub branch: String,
    pub head: String,
    pub number: u64,
    /// Ignored files, which Git deletes together with the worktree.
    pub ignored: Vec<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Refusal {
    MainCheckout,
    Missing,
    NoBranch,
    Locked(String),
    Dirty,
    NotMerged,
    UnknownMerge(String),
    /// The worktree no longer matches the confirmed plan.
    Changed,
    Git(String),
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Outcome {
    Removed {
        branch: String,
    },
    /// The worktree is gone, but Git declined to delete the branch.
    BranchKept {
        message: String,
    },
}

impl From<anyhow::Error> for Refusal {
    fn from(error: anyhow::Error) -> Self {
        Self::Git(format!("{error:#}"))
    }
}

/// Checks every condition against the current state. This never changes anything.
pub fn prepare(repo: &Path, path: &Path, github: &GitHub) -> Result<Plan, Refusal> {
    let checkouts = git::checkouts(repo)?;
    let position = checkouts.iter().position(|checkout| checkout.path == path);
    let checkout = match position {
        Some(0) => return Err(Refusal::MainCheckout),
        Some(index) => &checkouts[index],
        None => return Err(Refusal::Missing),
    };
    if checkout.prunable.is_some() {
        return Err(Refusal::Missing);
    }
    if let Some(reason) = &checkout.locked {
        return Err(Refusal::Locked(reason.clone()));
    }
    let branch = checkout.branch.clone().ok_or(Refusal::NoBranch)?;
    if !git::changes(path)?.is_empty() {
        return Err(Refusal::Dirty);
    }
    let number = match github.pull_request(repo, &branch, &checkout.head) {
        PullRequest::Merged { number, .. } => number,
        PullRequest::NotMerged => return Err(Refusal::NotMerged),
        PullRequest::Unknown { reason } => return Err(Refusal::UnknownMerge(reason)),
    };
    Ok(Plan {
        repo: repo.to_owned(),
        path: path.to_owned(),
        branch,
        head: checkout.head.clone(),
        number,
        ignored: git::ignored(path)?,
    })
}

/// Repeats all checks, then removes the worktree and its local branch without forcing Git.
pub fn execute(plan: &Plan, github: &GitHub) -> Result<Outcome, Refusal> {
    if prepare(&plan.repo, &plan.path, github)? != *plan {
        return Err(Refusal::Changed);
    }
    git::remove_worktree(&plan.repo, &plan.path)?;
    Ok(match git::delete_branch(&plan.repo, &plan.branch) {
        Ok(()) => Outcome::Removed {
            branch: plan.branch.clone(),
        },
        Err(error) => Outcome::BranchKept {
            message: format!("{error:#}"),
        },
    })
}
