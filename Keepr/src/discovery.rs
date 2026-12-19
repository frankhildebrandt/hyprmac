use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::{Context, Result};

use crate::process::git;

/// Where to look for repositories.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Search {
    pub roots: Vec<PathBuf>,
    pub exclude: Vec<PathBuf>,
}

impl Search {
    /// Resolves symbolic links, so that roots and exclusions are comparable. Each root must exist.
    pub fn new(roots: &[PathBuf], exclude: &[PathBuf]) -> Result<Self> {
        let resolve = |root: &PathBuf| {
            root.canonicalize()
                .with_context(|| format!("cannot open {}", root.display()))
        };
        Ok(Self {
            roots: roots.iter().map(resolve).collect::<Result<_>>()?,
            exclude: exclude
                .iter()
                .map(|path| path.canonicalize().unwrap_or_else(|_| path.clone()))
                .collect(),
        })
    }
}

/// Reports each repository once, without searching inside repositories or following symbolic links.
pub fn find_repos(search: &Search, found: &mut dyn FnMut(PathBuf), warn: &mut dyn FnMut(String)) {
    let mut walk = Walk {
        exclude: &search.exclude,
        seen: HashSet::new(),
        found,
        warn,
    };
    for root in &search.roots {
        walk.visit(root);
    }
}

struct Walk<'a> {
    exclude: &'a [PathBuf],
    seen: HashSet<PathBuf>,
    found: &'a mut dyn FnMut(PathBuf),
    warn: &'a mut dyn FnMut(String),
}

impl Walk<'_> {
    fn visit(&mut self, dir: &Path) {
        if self.exclude.iter().any(|path| path == dir) {
            return;
        }
        if dir.join(".git").exists() {
            if self.seen.insert(identity(dir)) {
                (self.found)(dir.to_owned());
            }
            return;
        }
        match subfolders(dir) {
            Ok(folders) => folders.iter().for_each(|folder| self.visit(folder)),
            Err(error) => (self.warn)(format!("{}: {error}", dir.display())),
        }
    }
}

fn subfolders(dir: &Path) -> std::io::Result<Vec<PathBuf>> {
    let mut folders = Vec::new();
    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        if entry.file_type()?.is_dir() {
            folders.push(entry.path());
        }
    }
    folders.sort();
    Ok(folders)
}

/// Linked worktrees share the Git directory of their repository. Broken ones count on their own.
fn identity(dir: &Path) -> PathBuf {
    let marker = dir.join(".git");
    let shared = if marker.is_file() {
        git(
            dir,
            &["rev-parse", "--path-format=absolute", "--git-common-dir"],
        )
        .map(|path| PathBuf::from(path.trim_end()))
        .unwrap_or(marker)
    } else {
        marker
    };
    shared.canonicalize().unwrap_or(shared)
}
