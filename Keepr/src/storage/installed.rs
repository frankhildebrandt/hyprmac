use std::collections::BTreeSet;
use std::ffi::OsStr;
use std::fs;
use std::path::{Path, PathBuf};

use anyhow::{Context, Result, ensure};

use super::{Places, name};
use crate::process::run;

/// Apps, extensions and plug-ins can all keep data in Application Support.
const BUNDLES: [&str; 9] = [
    "app",
    "appex",
    "component",
    "vst",
    "vst3",
    "aaxplugin",
    "clap",
    "plugin",
    "bundle",
];
const NESTED: [&str; 5] = [
    "Contents/Applications",
    "Contents/Helpers",
    "Contents/Library/LoginItems",
    "Contents/PlugIns",
    "Contents/Extensions",
];
const APP_QUERY: &str = "kMDItemContentType == 'com.apple.application-bundle'";

/// Parts of bundle identifiers that say nothing about the product.
const GENERIC_LABELS: [&str; 22] = [
    "agent",
    "application",
    "apps",
    "client",
    "desktop",
    "electron",
    "extension",
    "github",
    "gitlab",
    "googlecode",
    "helper",
    "launcher",
    "mac",
    "macos",
    "osx",
    "plugin",
    "plugins",
    "service",
    "share",
    "shared",
    "sourceforge",
    "widget",
];
const GENERIC_WORDS: [&str; 6] = ["app", "my", "new", "open", "pro", "the"];

/// What the names of all installed apps reveal about their data folders.
#[derive(Debug, Default)]
pub struct Installed {
    ids: BTreeSet<String>,
    names: BTreeSet<String>,
    vendors: BTreeSet<String>,
    /// Product names and parts of identifiers for similar folder names.
    tokens: BTreeSet<String>,
    first_words: BTreeSet<String>,
    seen: BTreeSet<PathBuf>,
}

impl Installed {
    /// An incomplete list is an error, because it would turn app data into residues.
    pub fn read(places: &Places) -> Result<Self> {
        let mut installed = Self::default();
        for folder in &places.app_folders {
            installed.search(folder)?;
        }
        if let Some(program) = &places.spotlight {
            for path in spotlight(program)? {
                if is_installation(&path, &places.app_support) && installed.is_new(&path) {
                    installed.bundle(&path)?;
                }
            }
        }
        ensure!(!installed.ids.is_empty(), "cannot find any installed apps");
        Ok(installed)
    }

    /// Similar names count as well, because a wrong match only hides a possible residue.
    pub fn owns(&self, folder: &str) -> bool {
        let id = folder.to_lowercase();
        let name = normalized(folder);
        let has_id = |app: &String| {
            id.strip_prefix(app.as_str())
                .is_some_and(|rest| rest.is_empty() || rest.starts_with('.'))
        };
        let is_similar = |token: &String| {
            name.starts_with(token.as_str()) || (name.len() >= 5 && token.contains(&name))
        };
        self.ids.iter().any(has_id)
            || self.names.contains(&name)
            || self.vendors.contains(&name)
            || first_word(folder).is_some_and(|word| self.first_words.contains(&word))
            || self.tokens.iter().any(is_similar)
    }

    fn is_new(&mut self, path: &Path) -> bool {
        path.canonicalize().is_ok_and(|path| self.seen.insert(path))
    }

    fn search(&mut self, folder: &Path) -> Result<()> {
        if !folder.exists() || !self.is_new(folder) {
            return Ok(());
        }
        let entries = fs::read_dir(folder)
            .with_context(|| format!("cannot search {} for apps", folder.display()))?;
        for entry in entries {
            let entry = entry?;
            let path = entry.path();
            if is_bundle(&path) && path.is_dir() {
                if self.is_new(&path) {
                    self.bundle(&path)?;
                }
            } else if entry.file_type()?.is_dir() {
                self.search(&path)?;
            }
        }
        Ok(())
    }

    /// Reads the description of a bundle without starting it.
    fn bundle(&mut self, path: &Path) -> Result<()> {
        let info = path.join("Contents/Info.plist");
        // Bundles without a description are placeholders.
        if !info.exists() {
            return Ok(());
        }
        let info = plist::Value::from_file(&info)
            .with_context(|| format!("cannot read {}", info.display()))?;
        let text = |key| info.as_dictionary()?.get(key)?.as_string();
        let stem = path.file_stem().and_then(OsStr::to_str);
        let names = [text("CFBundleName"), text("CFBundleDisplayName"), stem];
        let id = text("CFBundleIdentifier").map(str::to_lowercase);
        let is_system = id.as_ref().is_some_and(|id| id.starts_with("com.apple."));
        for name in names.into_iter().flatten() {
            self.names.insert(normalized(name));
            if !is_system {
                self.add_token(name);
                self.first_words.extend(first_word(name));
            }
        }
        if let Some(id) = id {
            if !is_system {
                self.add_parts(&id);
            }
            self.ids.insert(id);
        }
        for nested in NESTED {
            self.search(&path.join(nested))?;
        }
        Ok(())
    }

    fn add_parts(&mut self, id: &str) {
        let parts: Vec<_> = id.split('.').skip(1).collect();
        parts.iter().for_each(|part| self.add_token(part));
        if let [vendor, _, ..] = parts[..] {
            let vendor = normalized(vendor);
            if vendor.len() >= 3 {
                self.vendors.insert(vendor);
            }
        }
    }

    fn add_token(&mut self, text: &str) {
        let token = normalized(text);
        if token.len() >= 4 && !GENERIC_LABELS.contains(&token.as_str()) {
            self.tokens.insert(token);
        }
    }
}

/// Finds apps anywhere on the disk. No result at all means that the index is switched off.
fn spotlight(program: &OsStr) -> Result<Vec<PathBuf>> {
    let paths = run(program, Path::new("/"), &["-0", APP_QUERY])
        .context("cannot search for installed apps")?;
    let paths: Vec<_> = paths
        .split('\0')
        .filter(|path| !path.is_empty())
        .map(PathBuf::from)
        .collect();
    ensure!(!paths.is_empty(), "Spotlight finds no installed apps");
    Ok(paths)
}

/// An app inside of the examined data would otherwise justify its own folder.
fn is_installation(path: &Path, app_support: &Path) -> bool {
    let is_waste = |part: &OsStr| {
        [".Trash", ".Trashes", "node_modules"]
            .iter()
            .any(|waste| part == *waste)
    };
    !path.starts_with(app_support) && !path.iter().any(is_waste) && path.is_dir()
}

fn is_bundle(path: &Path) -> bool {
    path.extension()
        .is_some_and(|extension| BUNDLES.iter().any(|known| extension == *known))
}

/// Names of Apple services and frameworks, which store data without having an app.
pub fn system_components() -> BTreeSet<String> {
    let names = |folder: &str| {
        let entries = fs::read_dir(folder).into_iter().flatten().flatten();
        entries
            .map(|entry| name(&entry.path()).to_lowercase())
            .collect::<Vec<_>>()
    };
    let mut components = BTreeSet::new();
    for folder in [
        "/System/Library/LaunchAgents",
        "/System/Library/LaunchDaemons",
    ] {
        for name in names(folder) {
            let label = name.strip_suffix(".plist").unwrap_or(&name);
            if let Some(label) = label.strip_prefix("com.apple.") {
                components.extend(label.split('.').map(str::to_owned));
            }
        }
    }
    for folder in [
        "/usr/libexec",
        "/usr/sbin",
        "/System/Library/Frameworks",
        "/System/Library/PrivateFrameworks",
    ] {
        for name in names(folder) {
            components.insert(name.strip_suffix(".framework").unwrap_or(&name).to_owned());
        }
    }
    components
}

fn normalized(text: &str) -> String {
    text.chars()
        .filter(|character| character.is_alphanumeric())
        .flat_map(char::to_lowercase)
        .collect()
}

fn first_word(text: &str) -> Option<String> {
    let word: String = text
        .chars()
        .take_while(|character| character.is_alphanumeric())
        .flat_map(char::to_lowercase)
        .collect();
    (word.chars().count() >= 3 && !GENERIC_WORDS.contains(&word.as_str())).then_some(word)
}
