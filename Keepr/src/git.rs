use std::path::{Path, PathBuf};

use anyhow::{Context, Result};

use crate::model::{Commit, Commits, FileChange};
use crate::process::git;

const LATEST_COMMITS: &str = "--max-count=50";

/// One entry from `git worktree list`. The main checkout is always the first one.
#[derive(Debug, Default)]
pub struct Checkout {
    pub path: PathBuf,
    pub head: String,
    pub branch: Option<String>,
    pub bare: bool,
    pub locked: Option<String>,
    pub prunable: Option<String>,
}

pub fn checkouts(dir: &Path) -> Result<Vec<Checkout>> {
    let text = git(dir, &["worktree", "list", "--porcelain", "-z"])?;
    Ok(parse_checkouts(&text))
}

fn parse_checkouts(text: &str) -> Vec<Checkout> {
    let mut checkouts: Vec<Checkout> = Vec::new();
    for line in text.split('\0').filter(|line| !line.is_empty()) {
        let (key, value) = line.split_once(' ').unwrap_or((line, ""));
        if key == "worktree" {
            checkouts.push(Checkout {
                path: value.into(),
                ..Checkout::default()
            });
        } else if let Some(checkout) = checkouts.last_mut() {
            match key {
                "HEAD" => checkout.head = value.to_owned(),
                "branch" => {
                    checkout.branch = value.strip_prefix("refs/heads/").map(str::to_owned);
                }
                "bare" => checkout.bare = true,
                "locked" => checkout.locked = Some(value.to_owned()),
                "prunable" => checkout.prunable = Some(value.to_owned()),
                _ => {}
            }
        }
    }
    checkouts
}

impl Checkout {
    /// The commit to inspect, unless the branch is unborn or the folder is missing.
    pub fn commit(&self) -> Option<&str> {
        let exists = self.head.bytes().any(|digit| digit != b'0');
        (exists && self.prunable.is_none()).then_some(&self.head)
    }
}

pub fn remotes(dir: &Path) -> Result<Vec<String>> {
    Ok(lines(&git(dir, &["remote"])?))
}

/// Reads the reflog because `git stash` does not work in bare repositories.
pub fn stashes(dir: &Path) -> Result<Vec<String>> {
    const STASH: &str = "refs/stash";
    if git(dir, &["for-each-ref", STASH])?.is_empty() {
        return Ok(vec![]);
    }
    Ok(lines(&git(
        dir,
        &["reflog", "show", "--format=%gs", STASH],
    )?))
}

/// Changed and untracked files. Renames appear as one added and one deleted file.
pub fn changes(dir: &Path) -> Result<Vec<FileChange>> {
    status(dir, &[])
}

/// Ignored files and folders, which `git worktree remove` deletes without asking.
pub fn ignored(dir: &Path) -> Result<Vec<String>> {
    let files = status(dir, &["--ignored"])?;
    Ok(files
        .into_iter()
        .filter(|file| file.code == "!!")
        .map(|file| file.path)
        .collect())
}

fn status(dir: &Path, extra: &[&str]) -> Result<Vec<FileChange>> {
    let mut args = vec![
        "status",
        "--porcelain",
        "-z",
        "--no-renames",
        "--ignore-submodules=none",
    ];
    args.extend(extra);
    let text = git(dir, &args)?;
    Ok(text
        .split('\0')
        .filter_map(|entry| entry.split_at_checked(3))
        .map(|(code, path)| FileChange {
            code: code[..2].to_owned(),
            path: path.to_owned(),
        })
        .collect())
}

/// Commits reachable from the revisions but from no remote-tracking branch.
pub fn unpushed(dir: &Path, revisions: &[&str]) -> Result<Commits> {
    if revisions.is_empty() {
        return Ok(Commits::default());
    }
    let query = |options: &[&str]| {
        let mut args = vec!["rev-list"];
        args.extend(options);
        args.extend(revisions);
        args.extend(["--not", "--remotes"]);
        git(dir, &args)
    };
    let count = query(&["--count"])?.trim().parse()?;
    let latest = query(&["--no-commit-header", "--format=%h%x09%s", LATEST_COMMITS])?;
    Ok(Commits {
        count,
        latest: latest
            .lines()
            .filter_map(|line| line.split_once('\t'))
            .map(|(id, subject)| Commit {
                id: id.to_owned(),
                subject: subject.to_owned(),
            })
            .collect(),
    })
}

/// Unpushed work of a whole repository, on any local branch or checked-out commit.
pub fn unpushed_anywhere(dir: &Path, checkouts: &[Checkout]) -> Result<Commits> {
    let heads = checkouts.iter().filter_map(Checkout::commit);
    let revisions: Vec<_> = std::iter::once("--branches").chain(heads).collect();
    unpushed(dir, &revisions)
}

/// Git refuses on its own if the worktree is dirty or locked.
pub fn remove_worktree(repo: &Path, path: &Path) -> Result<()> {
    let path = path.to_str().context("the path is not valid UTF-8")?;
    git(repo, &["worktree", "remove", "--", path])?;
    Ok(())
}

/// Git refuses on its own if the branch is not merged into its upstream or HEAD.
pub fn delete_branch(repo: &Path, branch: &str) -> Result<()> {
    git(repo, &["branch", "-d", "--", branch])?;
    Ok(())
}

fn lines(text: &str) -> Vec<String> {
    text.lines().map(str::to_owned).collect()
}
