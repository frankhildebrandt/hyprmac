mod de;
mod en;
mod es;
mod fr;
mod it;
mod storage;

use crate::command::{Command, Sort};
use crate::language::Language;
use crate::removal::Refusal;
use storage::StorageTexts;

/// All interface texts of one language. `{}` marks the place for a value.
#[derive(Debug)]
pub struct Texts {
    pub repos: &'static str,
    pub worktrees: &'static str,
    pub details: &'static str,
    pub help: &'static str,
    pub name: &'static str,
    pub branch: &'static str,
    pub status: &'static str,
    pub changes: &'static str,
    pub commits: &'static str,
    pub stashes: &'static str,
    pub files: &'static str,
    pub remotes: &'static str,
    pub no_remote: &'static str,
    pub scan: &'static str,
    pub filter: &'static str,
    pub nothing: &'static str,
    pub clean: &'static str,
    pub done: &'static str,
    pub merged: &'static str,
    pub open: &'static str,
    pub unknown: &'static str,
    pub detached: &'static str,
    pub error: &'static str,
    pub locked: &'static str,
    pub main_checkout: &'static str,
    pub too_small: &'static str,
    pub config_error: &'static str,
    pub config_loaded: &'static str,
    pub select_worktree: &'static str,
    pub checking: &'static str,
    pub removing: &'static str,
    pub removed: &'static str,
    pub branch_kept: &'static str,
    pub confirm_title: &'static str,
    pub path: &'static str,
    pub pull_request: &'static str,
    pub ignored: &'static str,
    pub no_ignored: &'static str,
    pub confirm_note: &'static str,
    pub cancel: &'static str,
    pub remove: &'static str,
    pub unbound: &'static str,
    pub sorts: [&'static str; 5],
    pub refusals: Refusals,
    pub storage: &'static StorageTexts,
    /// In the order of `Command::ALL`.
    pub commands: [&'static str; Command::ALL.len()],
}

#[derive(Debug)]
pub struct Refusals {
    pub main_checkout: &'static str,
    pub missing: &'static str,
    pub no_branch: &'static str,
    pub locked: &'static str,
    pub dirty: &'static str,
    pub not_merged: &'static str,
    pub unknown_merge: &'static str,
    pub changed: &'static str,
    pub git: &'static str,
}

impl Texts {
    pub fn of(language: Language) -> &'static Self {
        match language {
            Language::De => &de::TEXTS,
            Language::En => &en::TEXTS,
            Language::Fr => &fr::TEXTS,
            Language::Es => &es::TEXTS,
            Language::It => &it::TEXTS,
        }
    }

    pub fn sort(&self, sort: Sort) -> &'static str {
        self.sorts[sort as usize]
    }

    pub fn refusal(&self, refusal: &Refusal) -> String {
        let texts = &self.refusals;
        match refusal {
            Refusal::MainCheckout => texts.main_checkout.to_owned(),
            Refusal::Missing => texts.missing.to_owned(),
            Refusal::NoBranch => texts.no_branch.to_owned(),
            Refusal::Locked(reason) => fill(texts.locked, reason),
            Refusal::Dirty => texts.dirty.to_owned(),
            Refusal::NotMerged => texts.not_merged.to_owned(),
            Refusal::UnknownMerge(reason) => fill(texts.unknown_merge, reason),
            Refusal::Changed => texts.changed.to_owned(),
            Refusal::Git(message) => fill(texts.git, message),
        }
    }
}

pub fn fill(template: &str, value: &str) -> String {
    template.replacen("{}", value, 1)
}
