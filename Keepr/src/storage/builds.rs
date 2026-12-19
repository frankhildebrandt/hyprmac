use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

use super::{Candidate, Kind, Limits, Places, Protection, name};

/// These never contain projects of their own.
const SKIPPED: [&str; 5] = [".git", ".swiftpm", ".venv", "node_modules", "vendor"];
const SKIPPED_PACKAGES: [&str; 2] = [".app", ".xcarchive"];
const GENERIC: [&str; 3] = ["build", "dist", "out"];

/// Finds debug builds whose project or structure proves what they are.
pub fn find(
    places: &Places,
    projects: &[PathBuf],
    limits: &Limits,
    add: &mut dyn FnMut(Candidate),
) {
    let mut search = Search {
        limits,
        seen: HashSet::new(),
        builds: vec![],
        add,
    };
    for root in places.build_roots.iter().chain(projects) {
        search.visit(root);
    }
    search.visit(&places.derived_data);
}

struct Search<'a> {
    limits: &'a Limits,
    seen: HashSet<PathBuf>,
    /// All proven builds so far.
    builds: Vec<PathBuf>,
    add: &'a mut dyn FnMut(Candidate),
}

impl Search<'_> {
    fn visit(&mut self, folder: &Path) {
        let excluded = |path: &PathBuf| folder.starts_with(path);
        if self.limits.exclude.iter().any(excluded) || !self.seen.insert(folder.to_owned()) {
            return;
        }
        for path in subfolders(folder) {
            match name(&path) {
                "target" if folder.join("Cargo.toml").is_file() => self.cargo(folder, &path),
                ".build" if folder.join("Package.swift").is_file() => self.swift(folder, &path),
                "Build" if is_xcode_build(&path) => self.xcode(&path),
                name if GENERIC.contains(&name) => self.generic(path),
                name if is_skipped(name) => {}
                _ => self.visit(&path),
            }
        }
    }

    /// Cargo stores builds for other platforms one level deeper.
    fn cargo(&mut self, project: &Path, target: &Path) {
        for path in with_subfolders(target) {
            let debug = path.join("debug");
            if is_folder(&debug) && has_cargo_mark(&debug) {
                self.debug(Kind::CargoDebug, project, debug);
            }
        }
    }

    fn swift(&mut self, project: &Path, build: &Path) {
        let mut folders: Vec<_> = with_subfolders(build)
            .iter()
            .map(|path| path.join("debug"))
            .collect();
        folders.push(build.join("out/Products/Debug"));
        for debug in folders.into_iter().filter(|path| is_folder(path)) {
            self.debug(Kind::SwiftDebug, project, debug);
        }
        self.nested_xcode(build, 1);
    }

    fn xcode(&mut self, build: &Path) {
        let project = build.parent().unwrap_or(build);
        for products in subfolders(&build.join("Products")) {
            if name(&products).starts_with("Debug") {
                self.debug(Kind::XcodeDebug, project, products);
            }
        }
    }

    /// Scripts often choose a build folder inside of the project for Xcode.
    fn nested_xcode(&mut self, folder: &Path, depth: usize) {
        for path in subfolders(folder) {
            if name(&path) == "Build" && is_xcode_build(&path) {
                self.xcode(&path);
            } else if depth > 0 && !is_skipped(name(&path)) {
                self.nested_xcode(&path, depth - 1);
            }
        }
    }

    /// Proven builds inside of the folder are separate findings.
    fn generic(&mut self, path: PathBuf) {
        let known = self.builds.len();
        self.nested_xcode(&path, 2);
        let nested = self.builds[known..].to_vec();
        (self.add)(Candidate {
            nested,
            ..Candidate::new(Kind::GenericBuild, path).protected(Protection::Unproven)
        });
    }

    /// Roots can overlap, so the same build may appear twice.
    fn debug(&mut self, kind: Kind, project: &Path, path: PathBuf) {
        if self.seen.insert(path.clone()) {
            self.builds.push(path.clone());
            (self.add)(Candidate {
                project: Some(project.to_owned()),
                ..Candidate::new(kind, path)
            });
        }
    }
}

fn is_xcode_build(build: &Path) -> bool {
    is_folder(&build.join("Intermediates.noindex"))
}

/// Newer Cargo versions no longer create `.fingerprint`.
fn has_cargo_mark(debug: &Path) -> bool {
    is_folder(&debug.join(".fingerprint")) || debug.join(".cargo-lock").is_file()
}

fn is_skipped(name: &str) -> bool {
    SKIPPED.contains(&name) || SKIPPED_PACKAGES.iter().any(|end| name.ends_with(end))
}

fn with_subfolders(folder: &Path) -> Vec<PathBuf> {
    let mut folders = subfolders(folder);
    folders.push(folder.to_owned());
    folders
}

/// Unreadable folders count as empty. Symbolic links are not followed.
fn subfolders(folder: &Path) -> Vec<PathBuf> {
    let entries = fs::read_dir(folder).into_iter().flatten().flatten();
    entries
        .filter(|entry| entry.file_type().is_ok_and(|kind| kind.is_dir()))
        .map(|entry| entry.path())
        .collect()
}

fn is_folder(path: &Path) -> bool {
    fs::symlink_metadata(path).is_ok_and(|metadata| metadata.is_dir())
}
