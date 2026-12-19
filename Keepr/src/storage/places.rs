use std::ffi::{OsStr, OsString};
use std::path::{Path, PathBuf};

use super::Category;
use crate::process::run;

/// Where to look and which programs to ask.
#[derive(Clone, Debug)]
pub struct Places {
    pub temporary: Vec<PathBuf>,
    /// One JSON file for each running Claude Code session.
    pub claude_sessions: PathBuf,
    pub build_roots: Vec<PathBuf>,
    pub derived_data: PathBuf,
    pub app_support: PathBuf,
    pub app_folders: Vec<PathBuf>,
    /// Executables in these folders own the data with their name.
    pub tool_folders: Vec<PathBuf>,
    pub launch_agents: Vec<PathBuf>,
    /// Finds apps outside of the app folders.
    pub spotlight: Option<OsString>,
    pub open_files: OsString,
    pub volume: PathBuf,
}

impl Places {
    /// The usual places on macOS for one user.
    pub fn of_user(home: &Path, build_roots: Vec<PathBuf>) -> Self {
        let in_home = |names: &[&str]| names.iter().map(|name| home.join(name)).collect::<Vec<_>>();
        let system = |names: &[&str]| names.iter().map(PathBuf::from).collect::<Vec<_>>();
        Self {
            temporary: [Some("/private/tmp".into()), user_temporary()]
                .into_iter()
                .flatten()
                .collect(),
            claude_sessions: home.join(".claude/sessions"),
            build_roots,
            derived_data: home.join("Library/Developer/Xcode/DerivedData"),
            app_support: home.join("Library/Application Support"),
            app_folders: [
                in_home(&["Applications", "Library/Audio/Plug-Ins"]),
                system(&[
                    "/Applications",
                    "/System/Applications",
                    "/System/Library/CoreServices",
                    "/Library/Audio/Plug-Ins",
                    "/Library/Application Support/Avid/Audio/Plug-Ins",
                    "/Library/Internet Plug-Ins",
                ]),
            ]
            .concat(),
            tool_folders: [
                in_home(&[".local/bin", ".cargo/bin", "go/bin", "bin", ".bun/bin"]),
                system(&["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin"]),
            ]
            .concat(),
            launch_agents: [
                in_home(&["Library/LaunchAgents"]),
                system(&["/Library/LaunchAgents", "/Library/LaunchDaemons"]),
            ]
            .concat(),
            spotlight: Some("/usr/bin/mdfind".into()),
            open_files: "/usr/sbin/lsof".into(),
            volume: home.to_owned(),
        }
    }
}

/// Asks macOS, because `TMPDIR` often points to another folder.
fn user_temporary() -> Option<PathBuf> {
    let program = OsStr::new("/usr/bin/getconf");
    let path = run(program, Path::new("/"), &["DARWIN_USER_TEMP_DIR"]).ok()?;
    Path::new(path.trim_end()).canonicalize().ok()
}

/// The configurable conditions for storage. Each limit is at least one day.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Limits {
    pub tmp_days: u32,
    pub build_days: u32,
    pub app_days: u32,
    pub exclude: Vec<PathBuf>,
}

impl Default for Limits {
    fn default() -> Self {
        Self {
            tmp_days: 7,
            build_days: 2,
            app_days: 30,
            exclude: vec![],
        }
    }
}

impl Limits {
    pub fn days(&self, category: Category) -> u32 {
        match category {
            Category::Temporary => self.tmp_days,
            Category::Builds => self.build_days,
            Category::AppSupport => self.app_days,
        }
    }

    /// Follows symbolic links in the exclusions, because `/tmp` is one of them.
    pub fn resolved(&self) -> Self {
        let resolve = |path: &PathBuf| path.canonicalize().unwrap_or_else(|_| path.clone());
        Self {
            exclude: self.exclude.iter().map(resolve).collect(),
            ..self.clone()
        }
    }

    /// Protects the path as well if it only contains something excluded.
    pub fn excludes(&self, path: &Path) -> bool {
        self.exclude
            .iter()
            .any(|excluded| path.starts_with(excluded) || excluded.starts_with(path))
    }
}
