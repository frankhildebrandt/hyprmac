use std::cell::Cell;
use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use super::installed::{Installed, system_components};
use super::temporary::entries;
use super::{Candidate, Kind, Places, Protection, name};

/// Folders of macOS itself that have neither an app nor a service with the same name.
const SYSTEM_DATA: [&str; 19] = [
    "addressbook",
    "animoji",
    "apple",
    "callhistorydb",
    "callhistorytransactions",
    "clouddocs",
    "com.apple",
    "crashreporter",
    "differentialprivacy",
    "diskimages",
    "fileprovider",
    "ilifemediabrowser",
    "intelligenceflow",
    "knowledge",
    "livefsd",
    "mobilesync",
    "proapps",
    "sesstorage",
    "syncservices",
];

/// Lists the data of apps and looks for data without any owner.
pub fn find(
    places: &Places,
    projects: &[PathBuf],
    add: &mut dyn FnMut(Candidate),
    warn: &dyn Fn(String),
) {
    let installed = Installed::read(places)
        .inspect_err(|error| warn(format!("{error:#}")))
        .ok();
    let owners = Owners::read(places, projects, warn);
    let system = system_components();
    for entry in entries(&places.app_support, warn) {
        let path = entry.path();
        let name = name(&path).to_owned();
        let is_folder = entry.file_type().is_ok_and(|kind| kind.is_dir());
        if is_folder && !is_system_data(&name.to_lowercase(), &system) {
            add(candidate(path, &name, installed.as_ref(), &owners));
        }
    }
}

fn candidate(
    path: PathBuf,
    name: &str,
    installed: Option<&Installed>,
    owners: &Owners,
) -> Candidate {
    let data = |protection| Candidate::new(Kind::AppData, path.clone()).protected(protection);
    if installed.is_some_and(|installed| installed.owns(name)) {
        data(Protection::Installed)
    } else if let Some(owner) = owners.find(name) {
        data(Protection::Owned { owner })
    } else if installed.is_none() || !owners.is_complete || name.is_empty() {
        data(Protection::Unchecked)
    } else if name.starts_with('.') {
        data(Protection::Unproven)
    } else {
        Candidate::new(Kind::Residue, path)
    }
}

fn is_system_data(name: &str, system: &BTreeSet<String>) -> bool {
    SYSTEM_DATA.contains(&name) || name.starts_with("com.apple.") || system.contains(name)
}

/// Names of command line tools, background services and known projects in lower case.
struct Owners {
    names: BTreeSet<String>,
    /// An unreadable folder may hide the owner of any data.
    is_complete: bool,
}

impl Owners {
    fn read(places: &Places, projects: &[PathBuf], warn: &dyn Fn(String)) -> Self {
        let is_complete = Cell::new(true);
        let report = |warning| {
            is_complete.set(false);
            warn(warning);
        };
        let files = |folders: &[PathBuf]| -> Vec<PathBuf> {
            let entries = folders.iter().flat_map(|folder| entries(folder, &report));
            entries.map(|entry| entry.path()).collect()
        };
        let mut names: BTreeSet<_> = files(&places.tool_folders)
            .iter()
            .chain(projects)
            .map(|path| name(path).to_lowercase())
            .collect();
        for path in files(&places.launch_agents) {
            names.extend(service_names(&path));
        }
        names.retain(|name| name.len() >= 3);
        Self {
            names,
            is_complete: is_complete.get(),
        }
    }

    /// Versions and copies often add a suffix to the name of their owner.
    fn find(&self, folder: &str) -> Option<String> {
        let folder = folder.to_lowercase();
        let product = folder.rsplit('.').next().unwrap_or_default();
        let owns = |owner: &&String| has_prefix(&folder, owner) || has_prefix(product, owner);
        let owners = self.names.iter().filter(owns);
        owners.max_by_key(|owner| owner.len()).cloned()
    }
}

fn has_prefix(name: &str, owner: &str) -> bool {
    name.strip_prefix(owner)
        .is_some_and(|rest| !rest.starts_with(char::is_alphanumeric))
}

/// `com.example.syncer.plist` belongs to both `syncer` and `com.example.syncer`.
fn service_names(path: &Path) -> Vec<String> {
    let label = name(path).to_lowercase();
    let label = label.strip_suffix(".plist").unwrap_or(&label);
    let last = label.rsplit('.').next().unwrap_or(label);
    vec![label.to_owned(), last.to_owned()]
}
