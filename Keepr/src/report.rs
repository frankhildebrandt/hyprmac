use std::path::PathBuf;
use std::sync::{Mutex, PoisonError};
use std::time::SystemTime;

use serde::Serialize;

use crate::discovery::Search;
use crate::github::GitHub;
use crate::model::{RepoReport, RepoState};
use crate::scan::{ScanEvent, scan_all};
use crate::storage::{Limits, Places, Storage, StorageEvent, scan};

/// The complete result of `hyprkeepr scan --json`.
#[derive(Debug, Serialize)]
pub struct Report {
    pub roots: Vec<PathBuf>,
    pub repos: Vec<RepoReport>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub storage: Option<Storage>,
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
            storage: None,
        }
    }

    /// Adds the storage findings. They depend on the names and folders of the repositories.
    pub fn add_storage(&mut self, places: &Places, limits: &Limits) {
        let projects: Vec<_> = self.repos.iter().flat_map(RepoReport::checkouts).collect();
        let storage = Mutex::new(Storage::default());
        scan(places, limits, &projects, SystemTime::now(), &|event| {
            if let StorageEvent::Warning(warning) = &event {
                eprintln!("hyprkeepr: {warning}");
            }
            let mut storage = storage.lock().unwrap_or_else(PoisonError::into_inner);
            storage.apply(event);
        });
        let storage = storage.into_inner();
        self.storage = Some(storage.unwrap_or_else(PoisonError::into_inner));
    }
}
