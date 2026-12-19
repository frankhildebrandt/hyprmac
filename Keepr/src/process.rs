use std::ffi::OsStr;
use std::path::Path;
use std::process::{Command, Stdio};

use anyhow::{Context, Result, bail};

/// Runs Git at the top level of a checkout without optional writes, prompts or parent repositories.
pub fn git(dir: &Path, args: &[&str]) -> Result<String> {
    let mut command = Command::new("git");
    command
        .args(["-c", "status.showUntrackedFiles=normal"])
        .args(args)
        .current_dir(dir)
        .env("GIT_OPTIONAL_LOCKS", "0")
        .env("GIT_TERMINAL_PROMPT", "0")
        .env("GIT_CEILING_DIRECTORIES", dir.parent().unwrap_or(dir));
    for inherited in [
        "GIT_DIR",
        "GIT_WORK_TREE",
        "GIT_INDEX_FILE",
        "GIT_COMMON_DIR",
    ] {
        command.env_remove(inherited);
    }
    output(command)
}

/// Runs another program without terminal access and returns its standard output.
pub fn run(program: &OsStr, dir: &Path, args: &[&str]) -> Result<String> {
    let mut command = Command::new(program);
    command.args(args).current_dir(dir);
    output(command)
}

/// Returns the standard output, or standard error as the reason for a failure.
pub fn output(mut command: Command) -> Result<String> {
    let name = command.get_program().to_string_lossy().into_owned();
    let output = command
        .stdin(Stdio::null())
        .output()
        .with_context(|| format!("cannot run {name}"))?;
    if !output.status.success() {
        let message = String::from_utf8_lossy(&output.stderr);
        match message.trim() {
            "" => bail!("{name} failed: {}", output.status),
            message => bail!("{message}"),
        }
    }
    Ok(String::from_utf8_lossy(&output.stdout).into_owned())
}
