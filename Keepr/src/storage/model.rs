use std::path::PathBuf;

use serde::Serialize;

#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Category {
    Temporary,
    Builds,
    AppSupport,
}

impl Category {
    pub const ALL: [Self; 3] = [Self::Temporary, Self::Builds, Self::AppSupport];
}

/// What an entry is, which is also the reason why it is listed.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Kind {
    Temporary,
    ClaudeSession,
    CargoDebug,
    SwiftDebug,
    XcodeDebug,
    /// A folder that is only named like build output.
    GenericBuild,
    /// Data of an installed app or another known program.
    AppData,
    /// Data without any known owner.
    Residue,
}

/// How much care removing an entry needs.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "snake_case")]
pub enum Assessment {
    /// Can be built again.
    Safe,
    Review,
    /// May be the only copy of personal data.
    Caution,
}

impl Kind {
    pub fn category(self) -> Category {
        match self {
            Self::Temporary | Self::ClaudeSession => Category::Temporary,
            Self::CargoDebug | Self::SwiftDebug | Self::XcodeDebug | Self::GenericBuild => {
                Category::Builds
            }
            Self::AppData | Self::Residue => Category::AppSupport,
        }
    }

    pub fn assessment(self) -> Assessment {
        match self {
            Self::CargoDebug | Self::SwiftDebug | Self::XcodeDebug => Assessment::Safe,
            Self::Temporary | Self::ClaudeSession | Self::GenericBuild => Assessment::Review,
            Self::AppData | Self::Residue => Assessment::Caution,
        }
    }
}

/// A reason against removing an entry. No configuration can switch one off.
#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
#[serde(tag = "reason", rename_all = "snake_case")]
pub enum Protection {
    /// A process works in the folder or has a file open.
    InUse {
        process: String,
    },
    /// The check for open files or installed apps was not possible.
    Unchecked,
    /// Changed within this number of days.
    Recent {
        days: u32,
    },
    /// A repository with unfinished or unverifiable work.
    GitWork,
    /// A linked worktree, which only `git worktree remove` may remove.
    Worktree,
    /// The Claude session is running or its end is not proven.
    RunningSession,
    Installed,
    /// A command line tool, background service or project has this name.
    Owned {
        owner: String,
    },
    /// Nothing but the name indicates what the folder contains.
    Unproven,
    /// Some content is unreadable or on another volume.
    Incomplete,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize)]
pub struct Finding {
    pub category: Category,
    pub kind: Kind,
    pub path: PathBuf,
    /// Used space in bytes.
    pub allocated: u64,
    /// The latest change of any content in Unix seconds.
    pub modified: u64,
    pub assessment: Assessment,
    pub protections: Vec<Protection>,
}

impl Finding {
    pub fn is_offered(&self) -> bool {
        self.protections.is_empty()
    }
}
