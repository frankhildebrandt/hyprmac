use std::path::{Path, PathBuf};

use anyhow::{Error, Result, anyhow};
use serde::Serialize;

use crate::config::ConfigFile;
use crate::discovery::Search;
use crate::github::GitHub;
use crate::language::Language;
use crate::removal::{self, Outcome, Plan, Refusal};
use crate::report::Report;
use crate::storage::Places;
use crate::texts::Texts;

/// The commands that the command line and MCP share.
pub struct Control {
    home: PathBuf,
    file: ConfigFile,
    github: GitHub,
}

/// A removal plan together with the value that confirms it.
#[derive(Debug, Serialize)]
pub struct Checked {
    #[serde(flatten)]
    plan: Plan,
    confirmation: String,
}

impl Control {
    pub fn new(home: PathBuf, github: GitHub) -> Self {
        Self {
            file: ConfigFile::in_home(&home),
            home,
            github,
        }
    }

    /// Reads the configured roots unless others are given. This never changes anything.
    pub fn scan(&self, roots: &[PathBuf], storage: bool) -> Result<Report> {
        let config = self.file.read()?;
        let roots = if roots.is_empty() {
            &config.roots
        } else {
            roots
        };
        let search = Search::new(roots, &config.exclude)?;
        let mut report = Report::collect(&search, &self.github);
        if storage {
            let places = Places::of_user(&self.home, search.roots);
            report.add_storage(&places, &config.storage_limits());
        }
        Ok(report)
    }

    pub fn check(&self, path: &Path) -> Result<Checked> {
        let plan = removal::check(path, &self.github).map_err(explain)?;
        Ok(Checked {
            confirmation: plan.confirmation(),
            plan,
        })
    }

    pub fn remove(&self, path: &Path, confirmation: &str) -> Result<Outcome> {
        removal::remove(path, confirmation, &self.github).map_err(explain)
    }
}

fn explain(refusal: Refusal) -> Error {
    anyhow!(Texts::of(Language::En).refusal(&refusal))
}
