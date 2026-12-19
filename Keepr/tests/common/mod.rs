#![allow(dead_code)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use tempfile::TempDir;

/// A temporary root with real Git repositories and a substitute for `gh`.
pub struct Sandbox {
    _temp: TempDir,
    base: PathBuf,
}

impl Sandbox {
    pub fn new() -> Self {
        let temp = TempDir::new().unwrap();
        let base = temp.path().canonicalize().unwrap();
        for folder in ["root", "outside", "remotes", "gh"] {
            fs::create_dir(base.join(folder)).unwrap();
        }
        let sandbox = Self { _temp: temp, base };
        sandbox.install_gh();
        sandbox
    }

    pub fn root(&self) -> PathBuf {
        self.base.join("root")
    }

    pub fn outside(&self, name: &str) -> PathBuf {
        self.base.join("outside").join(name)
    }

    pub fn gh(&self) -> PathBuf {
        self.base.join("gh/gh")
    }

    /// Answers only the exact read-only query that HyprKeepr is allowed to send.
    fn install_gh(&self) {
        let script = r#"#!/bin/sh
case "$*" in
  "pr list --head "*" --state merged --json number,headRefOid,url --limit 100") ;;
  *) echo "unexpected arguments: $*" >&2; exit 2 ;;
esac
file="$(dirname "$0")/$(echo "$4" | tr / _).json"
if [ -f "$file" ]; then cat "$file"; else echo '[]'; fi
"#;
        fs::write(self.gh(), script).unwrap();
        fs::set_permissions(self.gh(), fs::Permissions::from_mode(0o755)).unwrap();
    }

    pub fn merged_pr(&self, branch: &str, number: u64, head: &str) {
        let file = self
            .base
            .join("gh")
            .join(branch.replace('/', "_") + ".json");
        let json = format!(
            r#"[{{"number":{number},"headRefOid":"{head}","url":"https://github.com/o/r/pull/{number}"}}]"#
        );
        fs::write(file, json).unwrap();
    }

    /// Creates a repository with one commit and no remote.
    pub fn local_repo(&self, name: &str) -> PathBuf {
        let path = self.root().join(name);
        fs::create_dir_all(&path).unwrap();
        git(&path, &["init", "-q", "-b", "main"]);
        commit(&path, "start.txt");
        path
    }

    /// Creates a repository whose `main` branch is pushed to a bare origin.
    pub fn repo(&self, name: &str) -> PathBuf {
        let path = self.local_repo(name);
        let origin = self.base.join("remotes").join(name.replace('/', "_"));
        git(
            &self.base,
            &["init", "-q", "--bare", origin.to_str().unwrap()],
        );
        git(
            &path,
            &["remote", "add", "origin", origin.to_str().unwrap()],
        );
        git(&path, &["push", "-qu", "origin", "main"]);
        path
    }

    /// Adds a linked worktree outside the root with one pushed commit on a new branch.
    pub fn worktree(&self, repo: &Path, branch: &str) -> PathBuf {
        let path = self.outside(&branch.replace('/', "-"));
        git(
            repo,
            &[
                "worktree",
                "add",
                "-q",
                "-b",
                branch,
                path.to_str().unwrap(),
            ],
        );
        commit(&path, "feature.txt");
        git(&path, &["push", "-qu", "origin", branch]);
        path
    }

    /// Adds a worktree whose pull request was squashed into `main`.
    pub fn squashed_worktree(&self, repo: &Path, branch: &str, number: u64) -> PathBuf {
        let path = self.worktree(repo, branch);
        self.merged_pr(branch, number, &head(&path));
        git(repo, &["merge", "-q", "--squash", branch]);
        git(repo, &["commit", "-qm", "squashed"]);
        git(repo, &["push", "-q"]);
        path
    }
}

pub fn git(dir: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .args(["-c", "user.name=Test", "-c", "user.email=test@example.com"])
        .args(args)
        .current_dir(dir)
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap().trim().to_owned()
}

pub fn commit(dir: &Path, file: &str) {
    fs::write(dir.join(file), file).unwrap();
    git(dir, &["add", file]);
    git(dir, &["commit", "-qm", &format!("add {file}")]);
}

pub fn head(dir: &Path) -> String {
    git(dir, &["rev-parse", "HEAD"])
}

/// The real program with the substitute `gh` first in the search path and a temporary home folder.
pub fn program(sandbox: &Sandbox) -> Command {
    let path = std::env::var("PATH").unwrap();
    let stub = sandbox.gh().parent().unwrap().to_owned();
    let mut command = Command::new(env!("CARGO_BIN_EXE_hyprkeepr"));
    command
        .env("PATH", format!("{}:{path}", stub.display()))
        .env("HOME", sandbox.outside("home"));
    command
}

pub fn hyprkeepr(sandbox: &Sandbox, args: &[&str]) -> Output {
    program(sandbox).args(args).output().unwrap()
}
