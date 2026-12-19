mod common;

use std::fs;
use std::path::Path;
use std::process::Output;

use common::{Sandbox, git, hyprkeepr};
use serde_json::{Value, json};

fn worktree(sandbox: &Sandbox, action: &str, path: &Path, rest: &[&str]) -> Output {
    let mut args = vec!["worktree", action, path.to_str().unwrap()];
    args.extend(rest);
    hyprkeepr(sandbox, &args)
}

fn check(sandbox: &Sandbox, path: &Path) -> Value {
    let output = worktree(sandbox, "check", path, &[]);
    assert!(output.status.success(), "{}", errors(&output));
    serde_json::from_slice(&output.stdout).unwrap()
}

fn errors(output: &Output) -> String {
    String::from_utf8_lossy(&output.stderr).into_owned()
}

#[test]
fn check_shows_the_plan_without_changing_anything() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(app.join(".git/info/exclude"), "*.env\n").unwrap();
    fs::write(done.join("secret.env"), "").unwrap();

    let plan = check(&sandbox, &done);
    assert_eq!(plan["repo"], app.to_str().unwrap());
    assert_eq!(plan["path"], done.to_str().unwrap());
    assert_eq!(plan["branch"], "feat");
    assert_eq!(plan["head"], common::head(&done));
    assert_eq!(plan["pull_request"], 12);
    assert_eq!(plan["ignored"], json!(["secret.env"]));
    assert_eq!(plan, check(&sandbox, &done), "the confirmation is stable");
    assert!(done.exists());
}

#[test]
fn remove_needs_the_confirmation_from_check() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);

    assert!(!worktree(&sandbox, "remove", &done, &[]).status.success());
    let guessed = worktree(&sandbox, "remove", &done, &["yes"]);
    assert!(!guessed.status.success());
    assert!(errors(&guessed).contains("changed since the confirmation"));
    assert!(done.exists());

    let plan = check(&sandbox, &done);
    let confirmation = plan["confirmation"].as_str().unwrap();
    let output = worktree(&sandbox, "remove", &done, &[confirmation]);
    assert!(output.status.success(), "{}", errors(&output));
    let outcome: Value = serde_json::from_slice(&output.stdout).unwrap();
    assert_eq!(outcome, json!({"outcome": "removed", "branch": "feat"}));
    assert!(!done.exists());
    assert!(git(&app, &["branch", "--list", "feat"]).is_empty());
}

#[test]
fn a_new_ignored_file_invalidates_the_confirmation() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(app.join(".git/info/exclude"), "*.env\n").unwrap();
    let plan = check(&sandbox, &done);
    fs::write(done.join("secret.env"), "").unwrap();
    let confirmation = plan["confirmation"].as_str().unwrap();
    let output = worktree(&sandbox, "remove", &done, &[confirmation]);
    assert!(!output.status.success());
    assert!(done.join("secret.env").exists());
}

#[test]
fn a_confirmation_belongs_to_one_worktree() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let two = sandbox.worktree(&app, "two");
    let one = sandbox.squashed_worktree(&app, "one", 1);
    sandbox.merged_pr("two", 2, &common::head(&two));
    let plan = check(&sandbox, &one);
    let confirmation = plan["confirmation"].as_str().unwrap();
    let output = worktree(&sandbox, "remove", &two, &[confirmation]);
    assert!(!output.status.success());
    assert!(one.exists() && two.exists());
}

#[test]
fn refusals_name_the_reason() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let open = sandbox.worktree(&app, "open");
    for (path, reason) in [
        (app.clone(), "main checkout"),
        (open, "No merged pull request"),
        (sandbox.outside("nowhere"), "no longer exists"),
        (sandbox.root(), "not a git repository"),
    ] {
        let output = worktree(&sandbox, "check", &path, &[]);
        assert!(!output.status.success());
        assert!(output.stdout.is_empty());
        assert!(errors(&output).contains(reason), "{}", errors(&output));
    }
}
