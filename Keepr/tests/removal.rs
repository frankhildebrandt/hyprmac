mod common;

use std::fs;
use std::path::Path;

use common::{Sandbox, commit, git, head};
use hyprkeepr::github::GitHub;
use hyprkeepr::removal::{Outcome, Plan, Refusal, execute, prepare};

fn plan(sandbox: &Sandbox, repo: &Path, path: &Path) -> Result<Plan, Refusal> {
    prepare(repo, path, &GitHub::new(sandbox.gh()))
}

fn run(sandbox: &Sandbox, plan: &Plan) -> Result<Outcome, Refusal> {
    execute(plan, &GitHub::new(sandbox.gh()))
}

fn has_branch(repo: &Path, branch: &str) -> bool {
    !git(repo, &["branch", "--list", branch]).is_empty()
}

#[test]
fn removes_a_squash_merged_worktree_with_its_local_branch() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat/login", 12);
    fs::write(app.join(".git/info/exclude"), "*.env\ncache\n").unwrap();
    fs::write(done.join("secret.env"), "").unwrap();
    fs::create_dir(done.join("cache")).unwrap();
    fs::write(done.join("cache/data"), "").unwrap();

    let plan = plan(&sandbox, &app, &done).unwrap();
    assert_eq!(plan.path, done);
    assert_eq!(plan.branch, "feat/login");
    assert_eq!(plan.number, 12);
    assert_eq!(plan.ignored, ["cache/", "secret.env"]);
    assert!(done.exists(), "preparing must not change anything");

    let outcome = run(&sandbox, &plan).unwrap();
    assert!(matches!(outcome, Outcome::Removed { branch } if branch == "feat/login"));
    assert!(!done.exists());
    assert!(!has_branch(&app, "feat/login"));
    assert!(git(&app, &["ls-remote", "origin"]).contains("refs/heads/feat/login"));
}

#[test]
fn keeps_the_branch_when_git_refuses_to_delete_it() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    git(&app, &["push", "-q", "origin", ":feat"]);
    git(&app, &["fetch", "-q", "--prune"]);
    let plan = plan(&sandbox, &app, &done).unwrap();
    let Ok(Outcome::BranchKept { message }) = run(&sandbox, &plan) else {
        panic!("expected a kept branch");
    };
    assert!(message.contains("not fully merged"), "{message}");
    assert!(!done.exists());
    assert!(has_branch(&app, "feat"));
}

#[test]
fn uncommitted_changes_prevent_the_removal() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(done.join("feature.txt"), "changed").unwrap();
    assert_eq!(plan(&sandbox, &app, &done), Err(Refusal::Dirty));
}

#[test]
fn untracked_files_prevent_the_removal_even_if_git_hides_them() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    git(&app, &["config", "status.showUntrackedFiles", "no"]);
    fs::write(done.join("draft.txt"), "").unwrap();
    assert_eq!(plan(&sandbox, &app, &done), Err(Refusal::Dirty));
}

#[test]
fn refuses_everything_that_is_not_done() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.merged_pr("main", 3, &head(&app));
    assert_eq!(plan(&sandbox, &app, &app), Err(Refusal::MainCheckout));
    assert_eq!(
        plan(&sandbox, &app, &sandbox.outside("nowhere")),
        Err(Refusal::Missing)
    );

    let open = sandbox.worktree(&app, "open");
    assert_eq!(plan(&sandbox, &app, &open), Err(Refusal::NotMerged));

    let later = sandbox.squashed_worktree(&app, "later", 12);
    commit(&later, "later.txt");
    assert_eq!(plan(&sandbox, &app, &later), Err(Refusal::NotMerged));

    let detached = sandbox.outside("detached");
    git(
        &app,
        &[
            "worktree",
            "add",
            "-q",
            "--detach",
            detached.to_str().unwrap(),
        ],
    );
    assert_eq!(plan(&sandbox, &app, &detached), Err(Refusal::NoBranch));
}

#[test]
fn refuses_a_locked_worktree() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    git(
        &app,
        &[
            "worktree",
            "lock",
            "--reason",
            "agent",
            done.to_str().unwrap(),
        ],
    );
    assert_eq!(
        plan(&sandbox, &app, &done),
        Err(Refusal::Locked("agent".into()))
    );
}

#[test]
fn refuses_an_unknown_merge_status() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    let result = prepare(&app, &done, &GitHub::new("/missing/gh"));
    assert!(
        matches!(result, Err(Refusal::UnknownMerge(_))),
        "{result:?}"
    );
}

#[test]
fn a_change_after_the_confirmation_stops_the_removal() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    let confirmed = plan(&sandbox, &app, &done).unwrap();

    fs::write(done.join("draft.txt"), "").unwrap();
    assert_eq!(run(&sandbox, &confirmed), Err(Refusal::Dirty));

    git(&done, &["add", "draft.txt"]);
    git(&done, &["commit", "-qm", "later"]);
    assert_eq!(run(&sandbox, &confirmed), Err(Refusal::NotMerged));

    sandbox.merged_pr("feat", 13, &head(&done));
    assert_eq!(run(&sandbox, &confirmed), Err(Refusal::Changed));
    assert!(done.exists() && has_branch(&app, "feat"));
}

#[test]
fn a_new_ignored_file_needs_a_new_confirmation() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let done = sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(app.join(".git/info/exclude"), "*.env\n").unwrap();
    let confirmed = plan(&sandbox, &app, &done).unwrap();
    fs::write(done.join("secret.env"), "").unwrap();
    assert_eq!(run(&sandbox, &confirmed), Err(Refusal::Changed));
    assert!(done.join("secret.env").exists());
}
