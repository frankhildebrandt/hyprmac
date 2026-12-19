use std::collections::HashSet;
use std::ffi::OsStr;
use std::path::Path;
use std::process::Command;

use anyhow::{Context, Result, ensure};

use super::Protection;
use crate::process::output;

/// macOS also shows the user volume below this path.
const DATA_VOLUME: &str = "/System/Volumes/Data";

/// All open files and working folders that the user may see.
#[derive(Debug)]
pub struct OpenFiles {
    /// Sorted by path.
    files: Vec<Entry>,
    folders: Vec<Entry>,
    processes: HashSet<u32>,
}

#[derive(Debug, PartialEq, Eq, PartialOrd, Ord)]
struct Entry {
    path: String,
    process: String,
}

impl OpenFiles {
    pub fn read(program: &OsStr) -> Result<Self> {
        let mut command = Command::new(program);
        // Other locales replace letters outside of ASCII.
        command
            .args(["-w", "-nP", "-F0pcfn"])
            .env("LC_ALL", "en_US.UTF-8");
        let open_files = Self::parse(&output(command).context("cannot check open files")?);
        ensure!(
            open_files.is_running(std::process::id()),
            "cannot check open files: the list is incomplete"
        );
        Ok(open_files)
    }

    fn parse(text: &str) -> Self {
        let mut open_files = Self {
            files: vec![],
            folders: vec![],
            processes: HashSet::new(),
        };
        let (mut process, mut is_folder) = (String::new(), false);
        for field in text.split('\0') {
            let field = field.trim_start_matches('\n');
            let Some((key, value)) = field.split_at_checked(1) else {
                continue;
            };
            match key {
                "p" => open_files.processes.extend(value.parse::<u32>()),
                "c" => value.clone_into(&mut process),
                "f" => is_folder = value == "cwd",
                "n" if value.starts_with('/') => {
                    let entry = Entry {
                        path: value.strip_prefix(DATA_VOLUME).unwrap_or(value).to_owned(),
                        process: process.clone(),
                    };
                    if is_folder {
                        open_files.folders.push(entry);
                    } else {
                        open_files.files.push(entry);
                    }
                }
                _ => {}
            }
        }
        open_files.files.sort();
        open_files.folders.sort();
        open_files
    }

    pub fn is_running(&self, process: u32) -> bool {
        self.processes.contains(&process)
    }

    /// Any open file or working folder at the path or below it.
    pub fn usage(&self, path: &Path) -> Option<Protection> {
        find(&self.files, path).or_else(|| find(&self.folders, path))
    }

    /// Any working folder at the path or below it.
    pub fn workers(&self, path: &Path) -> Option<Protection> {
        find(&self.folders, path)
    }
}

/// `lsof` escapes unusual characters, so such paths are not comparable.
fn find(entries: &[Entry], path: &Path) -> Option<Protection> {
    let path = path.to_str().filter(|path| {
        !path.contains(|character: char| character.is_control() || character == '\\')
    });
    let Some(path) = path else {
        return Some(Protection::Unchecked);
    };
    let below = format!("{path}/");
    let first = |prefix: &str| {
        let index = entries.partition_point(|entry| entry.path.as_str() < prefix);
        entries.get(index)
    };
    let entry = first(path)
        .filter(|entry| entry.path == path)
        .or_else(|| first(&below).filter(|entry| entry.path.starts_with(&below)))?;
    Some(Protection::InUse {
        process: entry.process.clone(),
    })
}
