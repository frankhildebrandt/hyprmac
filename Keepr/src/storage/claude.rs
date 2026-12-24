use std::collections::HashSet;
use std::fs::{self, DirEntry};
use std::io::ErrorKind;
use std::path::Path;

use anyhow::{Context, Result};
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
    pub fn read(register: &Path, open_files: Option<&OpenFiles>, warn: &dyn Fn(String)) -> Self {
        let running = open_files.and_then(|open_files| {
            running(register, open_files)
                .inspect_err(|error| warn(format!("{error:#}")))
                .ok()?
        });
        Self(running)
    }

    fn has_ended(&self, session: &str) -> bool {
        self.0
            .as_ref()
            .is_some_and(|running| !running.contains(session))
    }
}

/// Returns nothing without a register, because not everyone uses Claude Code.
fn running(register: &Path, open_files: &OpenFiles) -> Result<Option<HashSet<String>>> {
    let entries = match fs::read_dir(register) {
        Err(error) if error.kind() == ErrorKind::NotFound => return Ok(None),
        entries => entries.with_context(|| format!("cannot open {}", register.display()))?,
    };
    let mut running = HashSet::new();
    for entry in entries {
        let path = entry?.path();
        if path.extension().is_none_or(|extension| extension != "json") {
            continue;
        }
        let registration =
            registration(&path).with_context(|| format!("cannot read {}", path.display()))?;
        if open_files.is_running(registration.pid) {
            running.insert(registration.session_id);
        }
    }
    Ok(Some(running))
}

fn registration(path: &Path) -> Result<Registration> {
    Ok(serde_json::from_slice(&fs::read(path)?)?)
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
