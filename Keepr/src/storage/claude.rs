use std::collections::HashSet;
use std::fs::{self, DirEntry};
use std::path::Path;

use anyhow::Result;
use serde::Deserialize;

use super::open_files::OpenFiles;
use super::temporary::entries;
use super::{Candidate, Kind, Protection, name};

/// The sessions with a living process, or nothing if this cannot be determined.
pub struct Sessions(Option<HashSet<String>>);

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Registration {
    pid: u32,
    session_id: String,
}

impl Sessions {
    pub fn read(register: &Path, open_files: Option<&OpenFiles>) -> Self {
        Self(open_files.and_then(|open_files| running(register, open_files).ok()))
    }

    fn has_ended(&self, session: &str) -> bool {
        self.0
            .as_ref()
            .is_some_and(|running| !running.contains(session))
    }
}

fn running(register: &Path, open_files: &OpenFiles) -> Result<HashSet<String>> {
    let mut running = HashSet::new();
    for entry in fs::read_dir(register)? {
        let path = entry?.path();
        if path.extension().is_none_or(|extension| extension != "json") {
            continue;
        }
        let registration: Registration = serde_json::from_slice(&fs::read(path)?)?;
        if open_files.is_running(registration.pid) {
            running.insert(registration.session_id);
        }
    }
    Ok(running)
}

/// Claude Code stores temporary files below `claude-<user>/<project>/<session>`.
pub fn is_session_folder(entry: &DirEntry) -> bool {
    let path = entry.path();
    let user = name(&path).strip_prefix("claude-").unwrap_or_default();
    path.is_dir() && !user.is_empty() && user.bytes().all(|digit| digit.is_ascii_digit())
}

/// Adds each session on its own. Everything else is only shown.
pub fn find(
    folder: &Path,
    sessions: &Sessions,
    add: &mut dyn FnMut(Candidate),
    warn: &dyn Fn(String),
) {
    for project in entries(folder, warn) {
        let is_folder = project.file_type().is_ok_and(|kind| kind.is_dir());
        let content = if is_folder {
            entries(&project.path(), warn)
        } else {
            vec![]
        };
        let (found, other): (Vec<_>, Vec<_>) = content.iter().partition(|entry| is_session(entry));
        if found.is_empty() {
            add(unproven(&project));
            continue;
        }
        other.into_iter().map(unproven).for_each(&mut *add);
        for session in found {
            let candidate = Candidate::new(Kind::ClaudeSession, session.path());
            add(if sessions.has_ended(name(&candidate.path)) {
                candidate
            } else {
                candidate.protected(Protection::RunningSession)
            });
        }
    }
}

fn unproven(entry: &DirEntry) -> Candidate {
    Candidate::new(Kind::Temporary, entry.path()).protected(Protection::Unproven)
}

/// Sessions are folders with a UUID as their name.
fn is_session(entry: &DirEntry) -> bool {
    let path = entry.path();
    let groups: Vec<_> = name(&path).split('-').collect();
    entry.file_type().is_ok_and(|kind| kind.is_dir())
        && groups.iter().map(|group| group.len()).eq([8, 4, 4, 4, 12])
        && groups
            .iter()
            .all(|group| group.bytes().all(|digit| digit.is_ascii_hexdigit()))
}
