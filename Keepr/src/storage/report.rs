use std::cmp::Reverse;
use std::collections::BTreeMap;

use serde::Serialize;

use super::{Category, Finding, StorageEvent, Volume};

/// All results of a storage scan.
#[derive(Debug, Default, Serialize)]
pub struct Storage {
    pub volume: Option<Volume>,
    pub findings: Vec<Finding>,
    pub small: BTreeMap<Category, Small>,
}

/// The entries of a category that are too small for the list.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize)]
pub struct Small {
    pub count: usize,
    pub allocated: u64,
}

impl Storage {
    /// Keeps the largest findings first.
    pub fn apply(&mut self, event: StorageEvent) {
        match event {
            StorageEvent::Volume(volume) => self.volume = Some(volume),
            StorageEvent::Found(finding) => {
                let key = |finding: &Finding| (Reverse(finding.allocated), finding.path.clone());
                let new = key(&finding);
                let index = self.findings.partition_point(|old| key(old) < new);
                self.findings.insert(index, finding);
            }
            StorageEvent::Small {
                category,
                allocated,
            } => {
                let small = self.small.entry(category).or_default();
                small.count += 1;
                small.allocated += allocated;
            }
            StorageEvent::Warning(_) => {}
        }
    }

    /// The size of everything in a category, including small entries.
    pub fn total(&self, category: Category) -> u64 {
        let findings = self
            .findings
            .iter()
            .filter(|found| found.category == category);
        let small = self.small.get(&category).map_or(0, |small| small.allocated);
        findings.map(|found| found.allocated).sum::<u64>() + small
    }

    /// The size of all findings without any protection.
    pub fn offered(&self) -> u64 {
        let offered = self.findings.iter().filter(|found| found.is_offered());
        offered.map(|found| found.allocated).sum()
    }
}
