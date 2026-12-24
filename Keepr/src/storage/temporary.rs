use std::fs::{self, DirEntry};
use std::io::{Error, ErrorKind};
use std::os::unix::fs::MetadataExt;
use std::path::Path;

use super::claude::{self, Sessions};
use super::open_files::OpenFiles;
use super::{Candidate, Kind, Places};

/// Finds files and folders that belong to the owner of the home folder.
pub fn find(
    places: &Places,
    open_files: Option<&OpenFiles>,
    add: &mut dyn FnMut(Candidate),
    warn: &dyn Fn(String),
) {
    let Ok(owner) = fs::metadata(&places.volume).map(|metadata| metadata.uid()) else {
        warn(format!("cannot open {}", places.volume.display()));
        return;
    };
    let sessions = Sessions::read(&places.claude_sessions, open_files, warn);
    for folder in &places.temporary {
        for entry in entries(folder, warn) {
            if !is_own_content(&entry, owner) {
                continue;
            }
            if claude::is_session_folder(&entry) {
                claude::find(&entry.path(), &sessions, add, warn);
            } else {
                add(Candidate::new(Kind::Temporary, entry.path()));
            }
        }
    }
}

/// Symbolic links and sockets use no space of their own.
fn is_own_content(entry: &DirEntry, owner: u32) -> bool {
    entry
        .metadata()
        .is_ok_and(|metadata| metadata.uid() == owner && (metadata.is_dir() || metadata.is_file()))
}

/// Lists what can be read of a folder. A missing one counts as empty, because other programs
/// may remove temporary folders at any time. Other failures go to `warn`.
pub fn entries(folder: &Path, warn: &dyn Fn(String)) -> Vec<DirEntry> {
    let report = |error: Error| {
        if error.kind() != ErrorKind::NotFound {
            warn(format!("{}: {error}", folder.display()));
        }
    };
    fs::read_dir(folder)
        .map_err(&report)
        .into_iter()
        .flatten()
        .filter_map(|entry| entry.map_err(&report).ok())
        .collect()
}
