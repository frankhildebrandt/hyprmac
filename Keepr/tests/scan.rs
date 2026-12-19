mod common;

use std::fs;
use std::path::Path;

use common::{Sandbox, commit, git, head};
use hyprkeepr::github::GitHub;
use hyprkeepr::model::{PullRequest, Repo, RepoState, Work, Worktree, WorktreeState};
use hyprkeepr::scan::scan_repo;

fn scan(sandbox: &Sandbox, path: &Path) -> Repo {
    match scan_repo(path, &GitHub::new(sandbox.gh())).state {
        RepoState::Scanned(repo) => repo,
        RepoState::Failed { error } => panic!("{error}"),
    }
}

fn work(worktree: &Worktree) -> &Work {
    match &worktree.state {
        WorktreeState::Scanned(work) => work,
        WorktreeState::Failed { error } => panic!("{error}"),
    }
}

#[test]
fn a_pushed_repository_has_nothing_left_to_do() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let repo = scan(&sandbox, &app);
    assert_eq!(repo.remotes, ["origin"]);
    assert!(repo.stashes.is_empty());
    assert_eq!(repo.unpushed.count, 0);
    assert_eq!(repo.worktrees.len(), 1);
    let main = &repo.worktrees[0];
    assert!(main.main);
    assert_eq!(main.path, app);
    assert_eq!(main.branch.as_deref(), Some("main"));
    assert_eq!(main.head, head(&app));
    assert!(main.pull_request.is_none());
    assert_eq!((work(main).changed, work(main).untracked), (0, 0));
}

#[test]
fn counts_changed_and_untracked_files_separately() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    commit(&app, "second.txt");
    git(&app, &["mv", "second.txt", "renamed.txt"]);
    fs::write(app.join("start.txt"), "changed").unwrap();
    fs::write(app.join("two words.txt"), "").unwrap();
    git(&app, &["config", "status.showUntrackedFiles", "no"]);
    let repo = scan(&sandbox, &app);
    let work = work(&repo.worktrees[0]);
    assert_eq!((work.changed, work.untracked), (3, 1));
    let files: Vec<_> = work
        .files
        .iter()
        .map(|file| format!("{} {}", file.code, file.path))
        .collect();
    assert_eq!(
        files,
        [
            "A  renamed.txt",
            "D  second.txt",
            " M start.txt",
            "?? two words.txt"
        ]
    );
}

#[test]
fn counts_all_files_but_lists_only_the_first_ones() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    for number in 0..250 {
        fs::write(app.join(format!("new-{number}.txt")), "").unwrap();
    }
    let repo = scan(&sandbox, &app);
    let work = work(&repo.worktrees[0]);
    assert_eq!((work.untracked, work.files.len()), (250, 200));
}

#[test]
fn finds_unpushed_commits_on_branches_that_are_not_checked_out() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    git(&app, &["switch", "-qc", "idea"]);
    commit(&app, "idea.txt");
    git(&app, &["switch", "-q", "main"]);
    let repo = scan(&sandbox, &app);
    assert_eq!(repo.unpushed.count, 1);
    assert_eq!(repo.unpushed.latest[0].subject, "add idea.txt");
    assert_eq!(work(&repo.worktrees[0]).unpushed.count, 0);
}

#[test]
fn lists_stashes() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    fs::write(app.join("start.txt"), "changed").unwrap();
    git(&app, &["stash", "push", "-qm", "half an idea"]);
    assert_eq!(scan(&sandbox, &app).stashes, ["On main: half an idea"]);
}

#[test]
fn a_repository_without_remote_keeps_all_commits_local() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    let repo = scan(&sandbox, &app);
    assert!(repo.remotes.is_empty());
    assert_eq!(repo.unpushed.count, 1);
}

#[test]
fn handles_a_repository_without_commits() {
    let sandbox = Sandbox::new();
    let app = sandbox.root().join("app");
    fs::create_dir(&app).unwrap();
    git(&app, &["init", "-q", "-b", "main"]);
    fs::write(app.join("new.txt"), "").unwrap();
    let repo = scan(&sandbox, &app);
    assert_eq!(repo.unpushed.count, 0);
    assert_eq!(work(&repo.worktrees[0]).untracked, 1);
}

#[test]
fn includes_linked_worktrees_outside_the_root() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let linked = sandbox.worktree(&app, "feat/login");
    commit(&linked, "local.txt");
    fs::write(linked.join("draft.txt"), "").unwrap();
    git(
        &app,
        &[
            "worktree",
            "lock",
            "--reason",
            "in use",
            linked.to_str().unwrap(),
        ],
    );
    let repo = scan(&sandbox, &app);
    let found = &repo.worktrees[1];
    assert_eq!(found.path, linked);
    assert!(!found.main);
    assert_eq!(found.branch.as_deref(), Some("feat/login"));
    assert_eq!(found.locked.as_deref(), Some("in use"));
    assert_eq!((work(found).untracked, work(found).unpushed.count), (1, 1));
}

#[test]
fn a_worktree_with_a_missing_folder_does_not_hide_the_repository() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let linked = sandbox.worktree(&app, "gone");
    fs::remove_dir_all(&linked).unwrap();
    let repo = scan(&sandbox, &app);
    assert_eq!(work(&repo.worktrees[0]).changed, 0);
    let WorktreeState::Failed { error } = &repo.worktrees[1].state else {
        panic!("expected an error");
    };
    assert!(error.contains("non-existent"), "{error}");
}

#[test]
fn a_broken_repository_reports_its_own_error() {
    let sandbox = Sandbox::new();
    let outer = sandbox.repo("outer");
    let broken = outer.join("broken");
    fs::create_dir_all(broken.join(".git")).unwrap();
    let RepoState::Failed { error } = scan_repo(&broken, &GitHub::new(sandbox.gh())).state else {
        panic!("expected an error");
    };
    assert!(error.contains("not a git repository"), "{error}");
}

#[test]
fn supports_linked_worktrees_of_a_bare_repository() {
    let sandbox = Sandbox::new();
    let source = sandbox.local_repo("source");
    let bare = sandbox.root().join("project");
    fs::create_dir(&bare).unwrap();
    git(
        &bare,
        &["clone", "-q", "--bare", source.to_str().unwrap(), ".bare"],
    );
    fs::write(bare.join(".git"), "gitdir: ./.bare\n").unwrap();
    git(&bare, &["worktree", "add", "-q", "-b", "feat", "feat"]);
    let repo = scan(&sandbox, &bare);
    assert_eq!(repo.worktrees.len(), 2);
    assert_eq!(work(&repo.worktrees[0]).changed, 0);
    assert_eq!(repo.worktrees[1].branch.as_deref(), Some("feat"));
}

#[test]
fn scanning_leaves_the_index_untouched() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let file = app.join("start.txt");
    let content = fs::read(&file).unwrap();
    fs::write(&file, content).unwrap();
    let index = fs::read(app.join(".git/index")).unwrap();
    scan(&sandbox, &app);
    assert_eq!(fs::read(app.join(".git/index")).unwrap(), index);
}

#[test]
fn recognizes_a_squash_merged_worktree() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.squashed_worktree(&app, "feat/login", 12);
    assert!(!git(&app, &["branch", "--merged"]).contains("feat/login"));
    assert_eq!(
        scan(&sandbox, &app).worktrees[1].pull_request,
        Some(PullRequest::Merged {
            number: 12,
            url: "https://github.com/o/r/pull/12".into()
        })
    );
}

#[test]
fn a_branch_with_commits_after_the_merge_is_not_done() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let linked = sandbox.squashed_worktree(&app, "feat", 12);
    commit(&linked, "later.txt");
    assert_eq!(
        scan(&sandbox, &app).worktrees[1].pull_request,
        Some(PullRequest::NotMerged)
    );
}

#[test]
fn a_branch_without_merged_pull_request_is_not_done() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.worktree(&app, "feat");
    assert_eq!(
        scan(&sandbox, &app).worktrees[1].pull_request,
        Some(PullRequest::NotMerged)
    );
}

fn unknown_reason(app: &Path, github: &GitHub) -> String {
    let RepoState::Scanned(repo) = scan_repo(app, github).state else {
        panic!("expected a repository");
    };
    match repo.worktrees[1].pull_request.clone() {
        Some(PullRequest::Unknown { reason }) => reason,
        other => panic!("expected unknown, got {other:?}"),
    }
}

#[test]
fn the_merge_status_is_unknown_without_gh() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.squashed_worktree(&app, "feat", 12);
    let reason = unknown_reason(&app, &GitHub::new("/missing/gh"));
    assert!(reason.contains("cannot run"), "{reason}");
}

#[test]
fn the_merge_status_is_unknown_when_gh_fails() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(
        sandbox.gh(),
        "#!/bin/sh\necho 'please run gh auth login' >&2\nexit 4\n",
    )
    .unwrap();
    let reason = unknown_reason(&app, &GitHub::new(sandbox.gh()));
    assert_eq!(reason, "please run gh auth login");
}

#[test]
fn the_merge_status_is_unknown_for_unexpected_gh_output() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    sandbox.squashed_worktree(&app, "feat", 12);
    fs::write(sandbox.gh(), "#!/bin/sh\necho surprise\n").unwrap();
    let reason = unknown_reason(&app, &GitHub::new(sandbox.gh()));
    assert!(reason.contains("unexpected"), "{reason}");
}

#[test]
fn the_merge_status_is_unknown_without_remote() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    let linked = sandbox.outside("feat");
    git(
        &app,
        &[
            "worktree",
            "add",
            "-q",
            "-b",
            "feat",
            linked.to_str().unwrap(),
        ],
    );
    sandbox.merged_pr("feat", 12, &head(&linked));
    let reason = unknown_reason(&app, &GitHub::new(sandbox.gh()));
    assert_eq!(reason, "no remote");
}

#[test]
fn a_detached_worktree_has_no_pull_request() {
    let sandbox = Sandbox::new();
    let app = sandbox.repo("app");
    let linked = sandbox.outside("detached");
    git(
        &app,
        &[
            "worktree",
            "add",
            "-q",
            "--detach",
            linked.to_str().unwrap(),
        ],
    );
    commit(&linked, "lost.txt");
    let repo = scan(&sandbox, &app);
    assert_eq!(repo.worktrees[1].branch, None);
    assert_eq!(repo.worktrees[1].pull_request, None);
    assert_eq!(repo.unpushed.count, 1);
}
