mod app_support;
mod builds;
mod claude;
mod git_work;
mod installed;
mod measure;
mod model;
mod open_files;
mod places;
mod report;
mod temporary;
mod volume;

use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use crate::pool;
use measure::Measure;
use open_files::OpenFiles;

pub use model::{Assessment, Category, Finding, Kind, Protection};
pub use places::{Limits, Places};
pub use report::{Small, Storage};
pub use volume::Volume;

/// Smaller entries are only counted.
const LISTED_SIZE: u64 = 1_000_000;
const DAY: Duration = Duration::from_secs(86_400);

#[derive(Debug)]
pub enum StorageEvent {
    Volume(Volume),
    Found(Finding),
    /// An entry that is too small for the list.
    Small {
        category: Category,
        allocated: u64,
    },
    Warning(String),
}

/// A path that belongs on the list as soon as its size is known.
struct Candidate {
    kind: Kind,
    path: PathBuf,
    /// Processes working in this folder also use the path.
    project: Option<PathBuf>,
    /// Separate findings inside of the path, whose size does not count.
    nested: Vec<PathBuf>,
    /// A known reason against offering the path, which makes further checks unnecessary.
    protection: Option<Protection>,
}

impl Candidate {
    fn new(kind: Kind, path: PathBuf) -> Self {
        Self {
            kind,
            path,
            project: None,
            nested: vec![],
            protection: None,
        }
    }

    fn protected(self, protection: Protection) -> Self {
        Self {
            protection: Some(protection),
            ..self
        }
    }
}

/// Finds entries that use a lot of space. It changes nothing.
///
/// The projects are all known checkouts. Data with their names counts as their property.
pub fn scan(
    places: &Places,
    limits: &Limits,
    projects: &[PathBuf],
    now: SystemTime,
    report: &(impl Fn(StorageEvent) + Sync),
) {
    let limits = &limits.resolved();
    let warn = |warning| report(StorageEvent::Warning(warning));
    match Volume::of(&places.volume) {
        Ok(volume) => report(StorageEvent::Volume(volume)),
        Err(error) => warn(format!("{error:#}")),
    }
    let open_files = OpenFiles::read(&places.open_files)
        .inspect_err(|error| warn(format!("{error:#}")))
        .ok();
    let check = Check {
        limits,
        now,
        open_files: open_files.as_ref(),
    };
    let find = |queue: &mut dyn FnMut(Candidate)| {
        let mut add = |candidate: Candidate| {
            if !limits.excludes(&candidate.path) {
                queue(candidate);
            }
        };
        temporary::find(places, open_files.as_ref(), &mut add, &warn);
        app_support::find(places, projects, &mut add, &warn);
        builds::find(places, projects, limits, &mut add);
    };
    pool::run(find, &|candidate| report(check.measure(candidate)));
}

struct Check<'a> {
    limits: &'a Limits,
    now: SystemTime,
    open_files: Option<&'a OpenFiles>,
}

impl Check<'_> {
    fn measure(&self, candidate: Candidate) -> StorageEvent {
        let measure = Measure::of(&candidate.path, &candidate.nested);
        let category = candidate.kind.category();
        if measure.allocated < LISTED_SIZE {
            return StorageEvent::Small {
                category,
                allocated: measure.allocated,
            };
        }
        let protections = match &candidate.protection {
            Some(protection) => vec![protection.clone()],
            None => self.protections(&candidate, &measure),
        };
        StorageEvent::Found(Finding {
            category,
            kind: candidate.kind,
            assessment: candidate.kind.assessment(),
            path: candidate.path,
            allocated: measure.allocated,
            modified: seconds(measure.modified),
            protections,
        })
    }

    fn protections(&self, candidate: &Candidate, measure: &Measure) -> Vec<Protection> {
        let found = [
            self.usage(candidate),
            self.recent(candidate.kind.category(), measure.modified),
            git_work::protection(measure),
            measure.incomplete.then_some(Protection::Incomplete),
        ];
        found.into_iter().flatten().collect()
    }

    fn usage(&self, candidate: &Candidate) -> Option<Protection> {
        let Some(open_files) = self.open_files else {
            return Some(Protection::Unchecked);
        };
        let project = candidate.project.as_deref();
        open_files
            .usage(&candidate.path)
            .or_else(|| open_files.workers(project?))
    }

    /// Changes in the future count as recent too.
    fn recent(&self, category: Category, modified: SystemTime) -> Option<Protection> {
        let days = self.limits.days(category);
        let age = self.now.duration_since(modified).unwrap_or_default();
        (age < days * DAY).then_some(Protection::Recent { days })
    }
}

fn seconds(time: SystemTime) -> u64 {
    time.duration_since(UNIX_EPOCH)
        .map_or(0, |age| age.as_secs())
}

/// The name as text. Names that are not valid UTF-8 never match anything.
fn name(path: &Path) -> &str {
    path.file_name()
        .and_then(|name| name.to_str())
        .unwrap_or_default()
}
