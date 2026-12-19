use std::path::Path;

use anyhow::Result;

use super::Protection;
use super::measure::Measure;
use crate::git;
use crate::process;

/// Settings that Git writes itself and that start no programs.
const PLAIN_SETTINGS: [&str; 5] = ["branch.", "remote.", "user.", "init.", "submodule.active"];
const PLAIN_CORE_SETTINGS: [&str; 7] = [
    "core.bare",
    "core.filemode",
    "core.ignorecase",
    "core.logallrefupdates",
    "core.precomposeunicode",
    "core.repositoryformatversion",
    "core.symlinks",
];

/// Protects everything in Git that exists nowhere else or cannot be checked.
pub fn protection(measure: &Measure) -> Option<Protection> {
    if measure.has_worktree {
        return Some(Protection::Worktree);
    }
    // Git also enters nested repositories, so the settings of all of them matter first.
    let finished = !measure.has_bare_repo
        && measure.repos.iter().all(|repo| has_plain_settings(repo))
        && measure
            .repos
            .iter()
            .all(|repo| is_finished(repo).unwrap_or(false));
    (!finished).then_some(Protection::GitWork)
}

/// A downloaded repository can name programs that `git status` would start.
fn has_plain_settings(repo: &Path) -> bool {
    let settings = process::git(repo, &["config", "--local", "--name-only", "--list"]);
    settings.is_ok_and(|names| {
        names.lines().all(|name| {
            PLAIN_CORE_SETTINGS.contains(&name)
                || PLAIN_SETTINGS.iter().any(|plain| name.starts_with(plain))
        })
    })
}

/// Everything is pushed and no other folder depends on the repository.
fn is_finished(repo: &Path) -> Result<bool> {
    let checkouts = git::checkouts(repo)?;
    let heads = checkouts.iter().filter_map(git::Checkout::commit);
    let revisions: Vec<_> = std::iter::once("--branches").chain(heads).collect();
    Ok(checkouts.len() == 1
        && git::changes(repo)?.is_empty()
        && git::stashes(repo)?.is_empty()
        && git::unpushed(repo, &revisions)?.count == 0)
}
