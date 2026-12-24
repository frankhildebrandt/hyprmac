use std::path::PathBuf;

use super::app::{App, Effect, List, ScanState};
use crate::model::RepoReport;
use crate::storage::{Finding, Limits, Storage, StorageEvent};

/// The second page with temporary files, debug builds and the data of apps.
#[derive(Debug)]
pub struct StoragePage {
    pub found: Storage,
    pub list: List,
    pub(super) limits: Limits,
    /// Nothing until the page is open for the first time.
    pub(super) scan: Option<ScanState>,
}

impl StoragePage {
    pub fn new(limits: Limits) -> Self {
        Self {
            found: Storage::default(),
            list: List::default(),
            limits,
            scan: None,
        }
    }

    pub fn is_open(&self) -> bool {
        self.scan.is_some()
    }
}

impl App {
    /// A waiting page only counts while the repositories are being scanned.
    pub fn is_scanning_storage(&self) -> bool {
        match self.storage.scan {
            Some(ScanState::Waiting) => self.is_scanning(),
            Some(scan) => scan != ScanState::Finished,
            None => false,
        }
    }

    pub fn visible_findings(&self) -> Vec<&Finding> {
        let filter = self.filter.to_lowercase();
        let matches = |finding: &&Finding| {
            let path = finding.path.to_string_lossy();
            path.to_lowercase().contains(&filter)
        };
        self.storage.found.findings.iter().filter(matches).collect()
    }

    pub(super) fn add_finding(&mut self, event: StorageEvent) {
        if let StorageEvent::Warning(warning) = &event {
            self.report_problem(warning.clone());
        }
        self.storage.found.apply(event);
    }

    /// Waits for all repositories, because data with their names is not a residue.
    pub(super) fn scan_storage(&mut self) -> Option<Effect> {
        if matches!(
            self.storage.scan,
            Some(ScanState::Running | ScanState::Queued)
        ) {
            self.storage.scan = Some(ScanState::Queued);
            return None;
        }
        self.storage.scan = Some(ScanState::Waiting);
        match self.scan {
            ScanState::Finished => Some(self.start_storage_scan()),
            ScanState::Failed => self.start_scan(),
            ScanState::Waiting | ScanState::Running | ScanState::Queued => None,
        }
    }

    pub(super) fn start_waiting_storage_scan(&mut self) -> Option<Effect> {
        let is_waiting = self.storage.scan == Some(ScanState::Waiting);
        (is_waiting && self.scan == ScanState::Finished).then(|| self.start_storage_scan())
    }

    pub(super) fn finish_storage_scan(&mut self) -> Option<Effect> {
        let is_queued = self.storage.scan == Some(ScanState::Queued);
        self.storage.scan = Some(ScanState::Finished);
        if is_queued { self.scan_storage() } else { None }
    }

    fn start_storage_scan(&mut self) -> Effect {
        self.storage.scan = Some(ScanState::Running);
        self.storage.found = Storage::default();
        Effect::ScanStorage {
            roots: self.roots().to_vec(),
            projects: self.projects(),
            limits: self.storage.limits.clone(),
        }
    }

    fn projects(&self) -> Vec<PathBuf> {
        let repos = self.inventory.all().iter();
        repos.flat_map(RepoReport::checkouts).collect()
    }
}
