mod common;

use std::fs;
use std::path::PathBuf;

use common::{Sandbox, git};
use hyprkeepr::discovery::{Search, find_repos};

fn found(search: &Search) -> Vec<PathBuf> {
    let mut repos = Vec::new();
    find_repos(search, &mut |repo| repos.push(repo), &mut |warning| {
        panic!("{warning}")
    });
    repos.sort();
    repos
}

fn under(root: PathBuf) -> Search {
    Search {
        roots: vec![root],
        exclude: vec![],
    }
}

#[test]
fn finds_repositories_at_different_depths() {
    let sandbox = Sandbox::new();
    let nested = sandbox.local_repo("github.com/owner/app");
    let local = sandbox.local_repo("local/tool");
    let shallow = sandbox.local_repo("github.com/mobile");
    assert_eq!(found(&under(sandbox.root())), [shallow, nested, local]);
}

#[test]
fn does_not_search_inside_a_repository() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    sandbox.local_repo("app/vendor/library");
    assert_eq!(found(&under(sandbox.root())), [app]);
}

#[test]
fn accepts_a_repository_as_root() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    assert_eq!(found(&under(app.clone())), [app]);
}

#[test]
fn lists_a_repository_once_when_its_worktree_is_also_below_the_root() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    let linked = sandbox.root().join("aaa");
    git(&app, &["worktree", "add", "-q", linked.to_str().unwrap()]);
    assert_eq!(found(&under(sandbox.root())).len(), 1);
}

#[test]
fn skips_excluded_paths_and_overlapping_roots() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("keep/app");
    sandbox.local_repo("archive/old");
    let search = Search {
        roots: vec![sandbox.root(), sandbox.root().join("keep")],
        exclude: vec![sandbox.root().join("archive")],
    };
    assert_eq!(found(&search), [app]);
}

#[test]
fn does_not_follow_symbolic_links() {
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    std::os::unix::fs::symlink(sandbox.root(), sandbox.root().join("loop")).unwrap();
    assert_eq!(found(&under(sandbox.root())), [app]);
}

#[test]
fn reports_unreadable_folders_and_continues() {
    use std::os::unix::fs::PermissionsExt;
    let sandbox = Sandbox::new();
    let app = sandbox.local_repo("app");
    let locked = sandbox.root().join("aaa");
    fs::create_dir(&locked).unwrap();
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o000)).unwrap();
    let (mut repos, mut warnings) = (vec![], vec![]);
    find_repos(
        &under(sandbox.root()),
        &mut |repo| repos.push(repo),
        &mut |warning| warnings.push(warning),
    );
    fs::set_permissions(&locked, fs::Permissions::from_mode(0o755)).unwrap();
    assert_eq!(repos, [app]);
    assert_eq!(warnings.len(), 1);
    assert!(warnings[0].contains("aaa"), "{warnings:?}");
}
