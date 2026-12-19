use std::collections::HashSet;
use std::ffi::OsStr;
use std::fs::{self, DirEntry, Metadata};
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

/// The size, the latest change and the Git data of a path.
#[derive(Debug)]
pub struct Measure {
    pub allocated: u64,
    pub modified: SystemTime,
    pub incomplete: bool,
    /// Folders with their own `.git` folder.
    pub repos: Vec<PathBuf>,
    pub has_worktree: bool,
    pub has_bare_repo: bool,
    links: HashSet<u64>,
}

impl Measure {
    /// Follows no symbolic links and stays on one volume. Hard links count once.
    pub fn of(path: &Path, without: &[PathBuf]) -> Self {
        let mut measure = Self {
            allocated: 0,
            modified: UNIX_EPOCH,
            incomplete: false,
            repos: vec![],
            has_worktree: false,
            has_bare_repo: false,
            links: HashSet::new(),
        };
        let Ok(metadata) = fs::symlink_metadata(path) else {
            measure.incomplete = true;
            return measure;
        };
        measure.add(&metadata);
        let mut pending = if metadata.is_dir() {
            vec![path.to_owned()]
        } else {
            vec![]
        };
        while let Some(folder) = pending.pop() {
            if without.contains(&folder) {
                continue;
            }
            measure.visit(&folder, metadata.dev(), &mut pending);
        }
        measure
    }

    fn visit(&mut self, folder: &Path, device: u64, pending: &mut Vec<PathBuf>) {
        let Ok(entries) = fs::read_dir(folder) else {
            self.incomplete = true;
            return;
        };
        let mut bare_parts = 0;
        for entry in entries {
            let Ok((entry, metadata)) = entry.and_then(|entry| {
                let metadata = entry.metadata()?;
                Ok((entry, metadata))
            }) else {
                self.incomplete = true;
                continue;
            };
            if metadata.dev() != device {
                self.incomplete = true;
                continue;
            }
            self.add(&metadata);
            self.add_git(folder, &entry, &metadata);
            bare_parts += usize::from(is_bare_part(&entry.file_name()));
            if metadata.is_dir() {
                pending.push(entry.path());
            }
        }
        let is_checkout_data = folder.file_name() == Some(OsStr::new(".git"));
        self.has_bare_repo |= bare_parts == BARE_PARTS.len() && !is_checkout_data;
    }

    /// The change time also reveals files that were copied with their old modification time.
    fn add(&mut self, metadata: &Metadata) {
        let changed = UNIX_EPOCH + Duration::from_secs(metadata.ctime().try_into().unwrap_or(0));
        let modified = metadata.modified().unwrap_or(changed);
        self.modified = self.modified.max(modified).max(changed);
        let linked = !metadata.is_dir() && metadata.nlink() > 1;
        if !linked || self.links.insert(metadata.ino()) {
            self.allocated += metadata.blocks() * 512;
        }
    }

    fn add_git(&mut self, folder: &Path, entry: &DirEntry, metadata: &Metadata) {
        if entry.file_name() != ".git" {
            return;
        }
        if metadata.is_dir() {
            self.repos.push(folder.to_owned());
        } else {
            self.has_worktree = true;
        }
    }
}

const BARE_PARTS: [&str; 3] = ["HEAD", "objects", "refs"];

fn is_bare_part(name: &OsStr) -> bool {
    BARE_PARTS.iter().any(|part| name == *part)
}
