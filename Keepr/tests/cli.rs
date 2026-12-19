mod common;

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};

use common::Sandbox;
use serde_json::Value;

/// Starts the real program with the substitute `gh` first in the search path.
fn hyprkeepr(sandbox: &Sandbox, args: &[&str]) -> Output {
    let path = std::env::var("PATH").unwrap();
    let stub = sandbox.gh().parent().unwrap().to_owned();
    Command::new(env!("CARGO_BIN_EXE_hyprkeepr"))
        .args(args)
        .env("PATH", format!("{}:{path}", stub.display()))
        .env("HOME", sandbox.outside("home"))
        .output()
        .unwrap()
}

fn json(output: &Output) -> Value {
    assert!(
        output.status.success(),
        "{}",
        String::from_utf8_lossy(&output.stderr)
    );
    serde_json::from_slice(&output.stdout).unwrap()
}

#[test]
fn scan_prints_sorted_json_and_keeps_broken_repositories() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("owner/app");
    sandbox.squashed_worktree(&app, "feat", 12);
    sandbox.local_repo("local");
    let broken = sandbox.root().join("broken");
    fs::create_dir_all(broken.join(".git")).unwrap();

    let root = sandbox.root();
    let output = hyprkeepr(
        &sandbox,
        &["scan", "--json", "--no-storage", root.to_str().unwrap()],
    );
    let report = json(&output);
    assert_eq!(report["roots"][0], root.to_str().unwrap());
    let repos = report["repos"].as_array().unwrap();
    let paths: Vec<PathBuf> = repos
        .iter()
        .map(|repo| repo["path"].as_str().unwrap().into())
        .collect();
    assert_eq!(paths, [broken.clone(), root.join("local"), app]);
    assert!(repos[0]["error"].is_string());
    assert_eq!(repos[1]["remotes"].as_array().unwrap().len(), 0);
    assert_eq!(repos[1]["worktrees"][0]["pull_request"], Value::Null);
    let done = &repos[2]["worktrees"][1];
    assert_eq!(done["branch"], "feat");
    assert_eq!(done["changed"], 0);
    assert_eq!(done["pull_request"]["status"], "merged");
    assert_eq!(done["pull_request"]["number"], 12);
    let diagnostics = String::from_utf8(output.stderr).unwrap();
    assert!(diagnostics.contains(broken.to_str().unwrap()));
}

#[test]
fn scan_uses_repositories_in_the_home_folder_by_default() {
    let sandbox = Sandbox::new();
    let home = sandbox.outside("home");
    fs::create_dir_all(home.join("Repositories")).unwrap();
    let report = json(&hyprkeepr(&sandbox, &["scan", "--json", "--no-storage"]));
    assert_eq!(
        report["roots"][0],
        home.join("Repositories").to_str().unwrap()
    );
    assert_eq!(report["repos"].as_array().unwrap().len(), 0);
}

#[test]
fn a_missing_root_is_an_error() {
    let sandbox = Sandbox::new();
    let output = hyprkeepr(
        &sandbox,
        &["scan", "--json", "--no-storage", "/missing/root"],
    );
    assert!(!output.status.success());
    assert!(output.stdout.is_empty());
    assert!(String::from_utf8_lossy(&output.stderr).contains("/missing/root"));
}

#[test]
fn scan_reads_the_configuration_and_arguments_override_its_roots() {
    let sandbox = Sandbox::new();
    sandbox.local_repo("one");
    sandbox.local_repo("archive/old");
    let root = sandbox.root();
    let folder = sandbox.outside("home/.config/hyprkeepr");
    fs::create_dir_all(&folder).unwrap();
    let source = format!(
        "option('roots', {{ '{0}' }}) option('exclude', {{ '{0}/archive' }})",
        root.display()
    );
    fs::write(folder.join("config.lua"), source).unwrap();
    let report = json(&hyprkeepr(&sandbox, &["scan", "--json", "--no-storage"]));
    assert_eq!(report["repos"].as_array().unwrap().len(), 1);

    let other = sandbox.outside("other");
    fs::create_dir(&other).unwrap();
    let report = json(&hyprkeepr(
        &sandbox,
        &["scan", "--json", "--no-storage", other.to_str().unwrap()],
    ));
    assert_eq!(report["roots"][0], other.to_str().unwrap());
}

#[test]
fn a_broken_configuration_stops_the_scan() {
    let sandbox = Sandbox::new();
    let folder = sandbox.outside("home/.config/hyprkeepr");
    fs::create_dir_all(&folder).unwrap();
    fs::write(folder.join("config.lua"), "option(").unwrap();
    let root = sandbox.root();
    let output = hyprkeepr(
        &sandbox,
        &["scan", "--json", "--no-storage", root.to_str().unwrap()],
    );
    assert!(!output.status.success());
    assert!(output.stdout.is_empty());
    assert!(String::from_utf8_lossy(&output.stderr).contains("config.lua:1:"));
}
