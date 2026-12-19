use std::path::PathBuf;
use std::sync::{Mutex, PoisonError};

use serde::Serialize;

use crate::discovery::Search;
use crate::github::GitHub;
use crate::model::{RepoReport, RepoState};
use crate::scan::{ScanEvent, scan_all};

/// The complete result of `hyprkeepr scan --json`.
#[derive(Debug, Serialize)]
pub struct Report {
    pub roots: Vec<PathBuf>,
    pub repos: Vec<RepoReport>,
}

impl Report {
    /// Scans all repositories, sorts them by path and prints problems to standard error.
    pub fn collect(search: &Search, github: &GitHub) -> Self {
        let repos = Mutex::new(Vec::new());
        scan_all(search, github, &|event| match event {
            ScanEvent::Found(_) => {}
            ScanEvent::Warning(warning) => eprintln!("hyprkeepr: {warning}"),
            ScanEvent::Scanned(repo) => {
                if let RepoState::Failed { error } = &repo.state {
                    eprintln!("hyprkeepr: {}: {error}", repo.path.display());
                }
                repos
                    .lock()
                    .unwrap_or_else(PoisonError::into_inner)
                    .push(repo);
            }
        });
        let mut repos = repos.into_inner().unwrap_or_else(PoisonError::into_inner);
        repos.sort_by(|a, b| a.path.cmp(&b.path));
        Self {
            roots: search.roots.clone(),
            repos,
        }
    }
}
