use std::path::{Path, PathBuf};

use anyhow::{Context, Result};
use serde::Deserialize;

use crate::model::PullRequest;
use crate::process::run;

/// Looks up pull requests with the GitHub CLI.
#[derive(Clone, Debug)]
pub struct GitHub {
    program: PathBuf,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct MergedPullRequest {
    number: u64,
    head_ref_oid: String,
    url: String,
}

impl GitHub {
    pub fn new(program: impl Into<PathBuf>) -> Self {
        Self {
            program: program.into(),
        }
    }

    /// Any failure yields an unknown status, so that only a confirmed merge counts as done.
    pub fn pull_request(&self, dir: &Path, branch: &str, commit: &str) -> PullRequest {
        match self.merged(dir, branch) {
            Ok(merged) => merged
                .into_iter()
                .find(|pr| pr.head_ref_oid == commit)
                .map_or(PullRequest::NotMerged, |pr| PullRequest::Merged {
                    number: pr.number,
                    url: pr.url,
                }),
            Err(error) => PullRequest::Unknown {
                reason: format!("{error:#}"),
            },
        }
    }

    fn merged(&self, dir: &Path, branch: &str) -> Result<Vec<MergedPullRequest>> {
        let args = [
            "pr",
            "list",
            "--head",
            branch,
            "--state",
            "merged",
            "--json",
            "number,headRefOid,url",
            "--limit",
            "100",
        ];
        let json = run(self.program.as_os_str(), dir, &args)?;
        serde_json::from_str(&json).context("unexpected output from gh")
    }
}
