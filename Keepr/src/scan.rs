use std::path::{Path, PathBuf};

use anyhow::{Context, Result, bail};

use crate::discovery::{Search, find_repos};
use crate::git::{self, Checkout};
use crate::github::GitHub;
use crate::model::{PullRequest, Repo, RepoReport, RepoState, Work, Worktree, WorktreeState};
use crate::pool;

const LISTED_FILES: usize = 200;

#[derive(Debug)]
pub enum ScanEvent {
    Found(PathBuf),
    Scanned(RepoReport),
    Warning(String),
}

/// Searches and reads repositories in parallel. Events arrive as soon as a result is ready.
pub fn scan_all(search: &Search, github: &GitHub, report: &(impl Fn(ScanEvent) + Sync)) {
    let find = |queue: &mut dyn FnMut(PathBuf)| {
        let mut found = |dir: PathBuf| {
            report(ScanEvent::Found(dir.clone()));
            queue(dir);
        };
        find_repos(search, &mut found, &mut |warning| {
            report(ScanEvent::Warning(warning));
        });
    };
    pool::run(find, &|dir: PathBuf| {
        report(ScanEvent::Scanned(scan_repo(&dir, github)));
    });
}

/// Reads one repository with all its worktrees. Failures become part of the report.
pub fn scan_repo(dir: &Path, github: &GitHub) -> RepoReport {
    match read_repo(dir, github) {
        Ok(repo) => RepoReport {
            path: repo.worktrees[0].path.clone(),
            state: RepoState::Scanned(repo),
        },
        Err(error) => RepoReport {
            path: dir.to_owned(),
            state: RepoState::Failed {
                error: format!("{error:#}"),
            },
        },
    }
}

fn read_repo(dir: &Path, github: &GitHub) -> Result<Repo> {
    let checkouts = git::checkouts(dir)?;
    let (main, linked) = checkouts.split_first().context("no main checkout")?;
    let remotes = git::remotes(dir)?;
    let heads = checkouts.iter().filter_map(Checkout::commit);
    let revisions: Vec<_> = std::iter::once("--branches").chain(heads).collect();
    let mut worktrees = vec![read_worktree(main, true, None)];
    for checkout in linked {
        let pull_request = find_pull_request(dir, checkout, &remotes, github);
        worktrees.push(read_worktree(checkout, false, pull_request));
    }
    Ok(Repo {
        stashes: git::stashes(dir)?,
        unpushed: git::unpushed(dir, &revisions)?,
        remotes,
        worktrees,
    })
}

fn find_pull_request(
    dir: &Path,
    checkout: &Checkout,
    remotes: &[String],
    github: &GitHub,
) -> Option<PullRequest> {
    let branch = checkout.branch.as_ref()?;
    if remotes.is_empty() {
        return Some(PullRequest::Unknown {
            reason: "no remote".into(),
        });
    }
    Some(github.pull_request(dir, branch, &checkout.head))
}

fn read_worktree(checkout: &Checkout, main: bool, pull_request: Option<PullRequest>) -> Worktree {
    Worktree {
        path: checkout.path.clone(),
        main,
        branch: checkout.branch.clone(),
        head: checkout.head.clone(),
        locked: checkout.locked.clone(),
        pull_request,
        state: match read_work(checkout) {
            Ok(work) => WorktreeState::Scanned(work),
            Err(error) => WorktreeState::Failed {
                error: format!("{error:#}"),
            },
        },
    }
}

fn read_work(checkout: &Checkout) -> Result<Work> {
    if let Some(reason) = &checkout.prunable {
        bail!("{reason}");
    }
    if checkout.bare {
        return Ok(Work::default());
    }
    let mut files = git::changes(&checkout.path)?;
    let untracked = files.iter().filter(|file| file.code == "??").count();
    let changed = files.len() - untracked;
    files.truncate(LISTED_FILES);
    let revisions: Vec<_> = checkout.commit().into_iter().collect();
    Ok(Work {
        changed,
        untracked,
        unpushed: git::unpushed(&checkout.path, &revisions)?,
        files,
    })
}
