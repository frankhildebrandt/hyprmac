mod common;

use std::collections::BTreeMap;
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::Mutex;
use std::time::{Duration, SystemTime};

use common::{Sandbox, commit, git};
use hyprkeepr::discovery::Search;
use hyprkeepr::github::GitHub;
use hyprkeepr::report::Report;
use hyprkeepr::storage::{
    Assessment, Category, Finding, Kind, Limits, Places, Protection, StorageEvent, scan,
};

const DAY: Duration = Duration::from_secs(86_400);
const SESSION: &str = "0f1ff65f-ff5d-4255-aa5d-f559d2c36b6a";

/// Places in a temporary folder. Nothing refers to the real home or system.
struct Disk {
    sandbox: Sandbox,
    places: Places,
    projects: Vec<PathBuf>,
    limits: Limits,
    now: SystemTime,
}

impl Disk {
    /// Looks at the files from sixty days in the future, so that they count as old.
    fn new() -> Self {
        let sandbox = Sandbox::new();
        let base = |name: &str| {
            let path = sandbox.outside(name);
            fs::create_dir_all(&path).unwrap();
            path
        };
        let places = Places {
            temporary: vec![base("tmp")],
            claude_sessions: base("sessions"),
            build_roots: vec![sandbox.root()],
            derived_data: base("DerivedData"),
            app_support: base("Support"),
            app_folders: vec![base("Applications")],
            tool_folders: vec![base("bin")],
            launch_agents: vec![base("LaunchAgents")],
            spotlight: None,
            open_files: "lsof".into(),
            volume: base("volume"),
        };
        let disk = Self {
            places,
            projects: vec![],
            limits: Limits::default(),
            now: SystemTime::now() + 60 * DAY,
            sandbox,
        };
        disk.app("Editor", "org.example.editor");
        disk
    }

    fn tmp(&self) -> &Path {
        &self.places.temporary[0]
    }

    fn app(&self, name: &str, id: &str) {
        let contents = self.places.app_folders[0].join(format!("{name}.app/Contents"));
        fs::create_dir_all(&contents).unwrap();
        let info = format!(
            r#"<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>{id}</string><key>CFBundleName</key><string>{name}</string></dict></plist>"#
        );
        fs::write(contents.join("Info.plist"), info).unwrap();
    }

    fn scan(&self, report: &(impl Fn(StorageEvent) + Sync)) {
        scan(&self.places, &self.limits, &self.projects, self.now, report);
    }

    fn find(&self) -> BTreeMap<PathBuf, Finding> {
        let findings = Mutex::new(BTreeMap::new());
        self.scan(&|event| {
            if let StorageEvent::Found(finding) = event {
                let mut findings = findings.lock().unwrap();
                let old = findings.insert(finding.path.clone(), finding);
                assert!(old.is_none(), "reported twice: {old:?}");
            }
        });
        findings.into_inner().unwrap()
    }

    fn warnings(&self) -> Vec<String> {
        let warnings = Mutex::new(vec![]);
        self.scan(&|event| {
            if let StorageEvent::Warning(warning) = event {
                warnings.lock().unwrap().push(warning);
            }
        });
        warnings.into_inner().unwrap()
    }

    fn one(&self, path: &Path) -> Finding {
        let mut all = self.find();
        all.remove(path)
            .unwrap_or_else(|| panic!("{} not in {:?}", path.display(), all.keys()))
    }
}

/// Creates a file that is large enough to be listed.
fn fill(folder: &Path) -> PathBuf {
    fs::create_dir_all(folder).unwrap();
    let file = folder.join("data");
    fs::write(&file, vec![7; 2_000_000]).unwrap();
    file
}

fn cargo_project(folder: &Path, target: &str) -> PathBuf {
    let debug = folder.join(target);
    fill(&debug.join(".fingerprint"));
    fs::write(folder.join("Cargo.toml"), "").unwrap();
    debug
}

struct Running(Child);

impl Drop for Running {
    fn drop(&mut self) {
        self.0.kill().unwrap();
        self.0.wait().unwrap();
    }
}

fn run_in(folder: &Path, arguments: &[&str]) -> Running {
    let child = Command::new(arguments[0])
        .args(&arguments[1..])
        .current_dir(folder)
        .stdout(Stdio::null())
        .spawn()
        .unwrap();
    Running(child)
}

#[test]
fn an_old_temporary_folder_is_offered_with_its_size() {
    let disk = Disk::new();
    let old = disk.tmp().join("old");
    fill(&old);
    let finding = disk.one(&old);
    assert_eq!(finding.category, Category::Temporary);
    assert_eq!(finding.kind, Kind::Temporary);
    assert_eq!(finding.assessment, Assessment::Review);
    assert!(
        (2_000_000..2_200_000).contains(&finding.allocated),
        "{finding:?}"
    );
    assert!(finding.is_offered(), "{finding:?}");
}

#[test]
fn recent_entries_are_not_offered() {
    let mut disk = Disk::new();
    let fresh = disk.tmp().join("fresh");
    fill(&fresh);
    let debug = cargo_project(&disk.sandbox.root().join("app"), "target/debug");
    disk.now = SystemTime::now() + 3 * DAY;
    assert_eq!(
        disk.one(&fresh).protections,
        [Protection::Recent { days: 7 }]
    );
    assert!(disk.one(&debug).is_offered());
    disk.now = SystemTime::now() + DAY;
    assert_eq!(
        disk.one(&debug).protections,
        [Protection::Recent { days: 2 }]
    );
}

#[test]
fn a_new_file_deep_inside_makes_a_folder_recent() {
    let mut disk = Disk::new();
    let folder = disk.tmp().join("folder");
    fill(&folder.join("a/b"));
    // Copying tools often restore an old modification time.
    let old = SystemTime::now() - 400 * DAY;
    for path in ["a/b/data", "a/b", "a", ""] {
        let file = fs::File::open(folder.join(path)).unwrap();
        file.set_modified(old).unwrap();
    }
    disk.now = SystemTime::now();
    assert!(!disk.one(&folder).is_offered());
}

#[test]
fn an_open_file_protects_the_entry() {
    let disk = Disk::new();
    let folder = disk.tmp().join("open");
    let file = fill(&folder);
    let sibling = disk.tmp().join("open-sibling");
    fill(&sibling);
    let _reader = run_in(Path::new("/"), &["tail", "-f", file.to_str().unwrap()]);
    let wait = SystemTime::now() + Duration::from_secs(10);
    while disk.one(&folder).is_offered() && SystemTime::now() < wait {}
    let protections = disk.one(&folder).protections;
    assert_eq!(
        protections,
        [Protection::InUse {
            process: "tail".into()
        }]
    );
    assert!(disk.one(&sibling).is_offered());
}

#[test]
fn a_process_in_the_project_protects_its_debug_build() {
    let disk = Disk::new();
    let project = disk.sandbox.root().join("app");
    let debug = cargo_project(&project, "target/debug");
    fs::create_dir(project.join("src")).unwrap();
    let _process = run_in(&project.join("src"), &["sleep", "60"]);
    let protections = disk.one(&debug).protections;
    assert!(matches!(&protections[..], [Protection::InUse { process }] if process == "sleep"));
}

#[test]
fn everything_counts_as_used_if_open_files_cannot_be_checked() {
    let mut disk = Disk::new();
    let old = disk.tmp().join("old");
    fill(&old);
    disk.places.open_files = "/missing/lsof".into();
    assert_eq!(disk.one(&old).protections, [Protection::Unchecked]);
}

#[test]
fn symbolic_links_are_neither_listed_nor_followed() {
    let disk = Disk::new();
    let target = disk.sandbox.outside("precious");
    fill(&target);
    std::os::unix::fs::symlink(&target, disk.tmp().join("link")).unwrap();
    let folder = disk.tmp().join("folder");
    fill(&folder);
    std::os::unix::fs::symlink(&target, folder.join("link")).unwrap();
    let findings = disk.find();
    assert_eq!(findings.keys().collect::<Vec<_>>(), [&folder]);
    assert!(findings[&folder].allocated < 2_200_000);
}

#[test]
fn hard_links_count_once() {
    let disk = Disk::new();
    let folder = disk.tmp().join("folder");
    let file = fill(&folder);
    fs::hard_link(file, folder.join("again")).unwrap();
    assert!(disk.one(&folder).allocated < 2_200_000);
}

#[test]
fn unreadable_content_is_not_offered() {
    let disk = Disk::new();
    let folder = disk.tmp().join("folder");
    fill(&folder);
    let secret = folder.join("secret");
    fs::create_dir(&secret).unwrap();
    fs::set_permissions(&secret, fs::Permissions::from_mode(0o000)).unwrap();
    let protections = disk.one(&folder).protections;
    fs::set_permissions(&secret, fs::Permissions::from_mode(0o755)).unwrap();
    assert_eq!(protections, [Protection::Incomplete]);
}

#[test]
fn small_entries_are_only_counted() {
    let disk = Disk::new();
    fs::write(disk.tmp().join("tiny"), "x").unwrap();
    let small = Mutex::new(0);
    disk.scan(&|event| match event {
        StorageEvent::Small { .. } => *small.lock().unwrap() += 1,
        StorageEvent::Found(finding) => panic!("{finding:?}"),
        _ => {}
    });
    assert_eq!(*small.lock().unwrap(), 1);
}

#[test]
fn unfinished_git_work_protects_a_temporary_folder() {
    let disk = Disk::new();
    let pushed = disk.sandbox.repo("pushed");
    let origin = git(&pushed, &["remote", "get-url", "origin"]);

    let clone = disk.tmp().join("clean/inner");
    git(
        disk.tmp(),
        &["clone", "-q", &origin, clone.to_str().unwrap()],
    );
    fill(&disk.tmp().join("clean"));
    assert!(disk.one(&disk.tmp().join("clean")).is_offered());

    commit(&clone, "local.txt");
    let finding = disk.one(&disk.tmp().join("clean"));
    assert_eq!(finding.protections, [Protection::GitWork]);

    let bare = disk.tmp().join("bare");
    git(
        disk.tmp(),
        &["clone", "-q", "--bare", &origin, bare.to_str().unwrap()],
    );
    fill(&bare);
    assert_eq!(disk.one(&bare).protections, [Protection::GitWork]);

    let linked = disk.tmp().join("linked");
    git(
        &pushed,
        &["worktree", "add", "-q", linked.to_str().unwrap()],
    );
    fill(&linked);
    assert_eq!(disk.one(&linked).protections, [Protection::Worktree]);
}

#[test]
fn never_runs_programs_from_the_configuration_of_a_found_repository() {
    let disk = Disk::new();
    let repo = disk.tmp().join("download");
    fs::create_dir(&repo).unwrap();
    git(&repo, &["init", "-q"]);
    fs::write(repo.join(".gitattributes"), "* filter=evil").unwrap();
    commit(&repo, "file");
    fs::write(repo.join("file"), "changed").unwrap();
    fill(&repo);
    let trace = disk.sandbox.outside("trace");
    let script = format!("touch '{}'; cat", trace.display());
    git(&repo, &["config", "filter.evil.clean", &script]);
    git(&repo, &["config", "core.fsmonitor", &script]);
    assert_eq!(disk.one(&repo).protections, [Protection::GitWork]);
    assert!(!trace.exists());
}

#[test]
fn claude_sessions_are_listed_one_by_one() {
    let disk = Disk::new();
    let project = disk.tmp().join("claude-501/-Users-sam-app");
    let ended = project.join(SESSION);
    let running = project.join("11111111-2222-4333-8444-555555555555");
    let crashed = project.join("22222222-2222-4333-8444-555555555555");
    let other = disk.tmp().join("claude-501/bash-edit-diff");
    for folder in [&ended, &running, &crashed, &other.join("0-0-1")] {
        fill(folder);
    }
    let register = |name: &str, pid: u32, session: &Path| {
        let id = session.file_name().unwrap().to_str().unwrap();
        let entry = format!(r#"{{"pid":{pid},"sessionId":"{id}"}}"#);
        fs::write(disk.places.claude_sessions.join(name), entry).unwrap();
    };
    let mut finished = Command::new("true").spawn().unwrap();
    finished.wait().unwrap();
    register("1.json", std::process::id(), &running);
    register("2.json", finished.id(), &crashed);

    let findings = disk.find();
    assert_eq!(findings.len(), 4, "{:?}", findings.keys());
    assert_eq!(findings[&ended].kind, Kind::ClaudeSession);
    assert!(findings[&ended].is_offered());
    assert!(findings[&crashed].is_offered());
    assert_eq!(findings[&running].protections, [Protection::RunningSession]);
    assert_eq!(findings[&other].protections, [Protection::Unproven]);
}

#[test]
fn claude_sessions_need_a_readable_register() {
    let mut disk = Disk::new();
    let session = disk.tmp().join("claude-501/project").join(SESSION);
    fill(&session);
    fs::write(disk.places.claude_sessions.join("1.json"), "{").unwrap();
    assert_eq!(disk.one(&session).protections, [Protection::RunningSession]);
    let warnings = disk.warnings();
    assert!(
        matches!(&warnings[..], [warning] if warning.contains("1.json")),
        "{warnings:?}"
    );
    disk.places.claude_sessions = "/missing/sessions".into();
    assert_eq!(disk.one(&session).protections, [Protection::RunningSession]);
    assert!(disk.warnings().is_empty(), "Claude Code is not installed");
}

#[test]
fn recognizes_debug_builds_by_their_project() {
    let disk = Disk::new();
    let root = disk.sandbox.root();
    let cargo = cargo_project(&root.join("cargo"), "target/debug");
    let cross = cargo_project(&root.join("cross"), "target/aarch64-apple-darwin/debug");
    fill(&root.join("cargo/target/release"));
    let swift = root.join("swift/.build/arm64-apple-macosx/debug");
    fill(&swift);
    fs::write(root.join("swift/Package.swift"), "").unwrap();
    std::os::unix::fs::symlink(&swift, root.join("swift/.build/debug")).unwrap();
    let xcode = disk
        .places
        .derived_data
        .join("App-abc/Build/Products/Debug");
    fill(&xcode);
    fs::create_dir(
        disk.places
            .derived_data
            .join("App-abc/Build/Intermediates.noindex"),
    )
    .unwrap();

    let findings = disk.find();
    assert_eq!(findings.len(), 4, "{:?}", findings.keys());
    for (path, kind) in [
        (cargo, Kind::CargoDebug),
        (cross, Kind::CargoDebug),
        (swift, Kind::SwiftDebug),
        (xcode, Kind::XcodeDebug),
    ] {
        assert_eq!(findings[&path].kind, kind);
        assert_eq!(findings[&path].assessment, Assessment::Safe);
        assert!(findings[&path].is_offered(), "{:?}", findings[&path]);
    }
}

#[test]
fn recognizes_the_folder_layout_of_newer_cargo_versions() {
    let disk = Disk::new();
    let project = disk.sandbox.root().join("app");
    let debug = project.join("target/debug");
    fill(&debug.join("build"));
    fs::write(debug.join(".cargo-lock"), "").unwrap();
    fs::write(project.join("Cargo.toml"), "").unwrap();
    assert_eq!(disk.one(&debug).kind, Kind::CargoDebug);
}

#[test]
fn a_folder_name_alone_does_not_make_a_debug_build() {
    let disk = Disk::new();
    let root = disk.sandbox.root();
    fill(&root.join("photos/target/debug/.fingerprint"));
    fs::write(root.join("Cargo.toml"), "").unwrap();
    fill(&root.join("target/debug"));
    fill(&root.join("notes/.build/debug"));
    assert!(disk.find().is_empty(), "{:?}", disk.find());
}

#[test]
fn finds_xcode_builds_inside_of_other_build_folders() {
    let disk = Disk::new();
    let root = disk.sandbox.root();
    fs::create_dir_all(root.join("tool")).unwrap();
    fs::write(root.join("tool/Package.swift"), "").unwrap();
    let mut expected = vec![];
    for folder in ["camera/build/ci", "camera/build", "tool/.build/xcode"] {
        let build = root.join(folder).join("Build");
        fs::create_dir_all(build.join("Intermediates.noindex")).unwrap();
        fill(&build.join("Products/Release"));
        fill(&build.join("Products/Debug"));
        expected.push(build.join("Products/Debug"));
    }
    expected.sort();
    let mut findings = disk.find();
    let generic = findings.remove(&root.join("camera/build")).unwrap();
    assert_eq!(generic.kind, Kind::GenericBuild);
    let releases = 4_000_000..4_300_000;
    assert!(
        releases.contains(&generic.allocated),
        "no size counts twice"
    );
    assert_eq!(findings.keys().cloned().collect::<Vec<_>>(), expected);
    assert!(
        findings
            .values()
            .all(|found| found.kind == Kind::XcodeDebug)
    );
}

#[test]
fn generic_output_folders_are_only_shown() {
    let disk = Disk::new();
    let dist = disk.sandbox.root().join("web/dist");
    fill(&dist);
    let finding = disk.one(&dist);
    assert_eq!(finding.kind, Kind::GenericBuild);
    assert_eq!(finding.protections, [Protection::Unproven]);
}

#[test]
fn searches_linked_worktrees_outside_of_the_roots_once() {
    let mut disk = Disk::new();
    let inside = disk.sandbox.root().join("app");
    let outside = disk.sandbox.outside("linked");
    cargo_project(&inside, "target/debug");
    cargo_project(&outside, "target/debug");
    disk.projects = vec![inside, outside];
    assert_eq!(disk.find().len(), 2);
}

#[test]
fn only_data_without_any_owner_counts_as_a_residue() {
    let mut disk = Disk::new();
    disk.projects = vec![
        disk.sandbox.outside("PoliticsBot"),
        disk.sandbox.outside("t3code"),
    ];
    fs::write(disk.places.tool_folders[0].join("vzctl"), "").unwrap();
    fs::write(
        disk.places.launch_agents[0].join("com.example.syncer.plist"),
        "",
    )
    .unwrap();
    let support = disk.places.app_support.clone();
    for name in [
        "Editor",
        "org.example.editor",
        "vzctl",
        "vzctl-ca-migration-20261204",
        "PoliticsBot",
        "t3code-v2",
        "syncer",
        "org.sample.politicsbot",
        "Removed Tool",
        "com.apple.Safari",
        "AddressBook",
    ] {
        fill(&support.join(name));
    }
    let findings = disk.find();
    let protections = |name: &str| &findings[&support.join(name)].protections[..];
    for name in ["Editor", "org.example.editor"] {
        assert_eq!(protections(name), [Protection::Installed]);
        assert_eq!(findings[&support.join(name)].kind, Kind::AppData);
    }
    for (name, owner) in [
        ("vzctl", "vzctl"),
        ("vzctl-ca-migration-20261204", "vzctl"),
        ("PoliticsBot", "politicsbot"),
        ("t3code-v2", "t3code"),
        ("syncer", "syncer"),
        ("org.sample.politicsbot", "politicsbot"),
    ] {
        let expected = Protection::Owned {
            owner: owner.into(),
        };
        assert_eq!(protections(name), [expected], "{name}");
    }
    let residue = &findings[&support.join("Removed Tool")];
    assert_eq!(residue.kind, Kind::Residue);
    assert_eq!(residue.assessment, Assessment::Caution);
    assert!(residue.is_offered());
    assert_eq!(findings.len(), 9, "system data is not listed");
}

#[test]
fn recently_used_data_is_not_a_residue() {
    let mut disk = Disk::new();
    let folder = disk.places.app_support.join("Unknown Tool");
    fill(&folder);
    disk.now = SystemTime::now() + 10 * DAY;
    assert_eq!(
        disk.one(&folder).protections,
        [Protection::Recent { days: 30 }]
    );
}

#[test]
fn residues_need_a_list_of_installed_apps() {
    let mut disk = Disk::new();
    let folder = disk.places.app_support.join("Removed Tool");
    fill(&folder);
    disk.places.spotlight = Some("/missing/mdfind".into());
    assert_eq!(disk.one(&folder).protections, [Protection::Unchecked]);
    disk.places.spotlight = None;
    disk.places.app_folders = vec![];
    assert_eq!(disk.one(&folder).protections, [Protection::Unchecked]);
}

#[test]
fn residues_need_a_complete_list_of_owners() {
    let mut disk = Disk::new();
    disk.projects = vec![disk.sandbox.outside("shop")];
    let removed = disk.places.app_support.join("Removed Tool");
    let owned = disk.places.app_support.join("shop");
    fill(&removed);
    fill(&owned);
    disk.places.tool_folders.push("/missing/bin".into());
    assert!(disk.one(&removed).is_offered(), "a missing folder is fine");
    assert!(disk.warnings().is_empty());

    for folder in [&disk.places.tool_folders[0], &disk.places.launch_agents[0]] {
        fs::set_permissions(folder, fs::Permissions::from_mode(0o000)).unwrap();
        let (findings, warnings) = (disk.find(), disk.warnings());
        fs::set_permissions(folder, fs::Permissions::from_mode(0o755)).unwrap();
        assert_eq!(findings[&removed].protections, [Protection::Unchecked]);
        let owner = "shop".into();
        assert_eq!(findings[&owned].protections, [Protection::Owned { owner }]);
        let [warning] = &warnings[..] else {
            panic!("expected one warning: {warnings:?}");
        };
        assert!(warning.contains(folder.to_str().unwrap()), "{warning}");
    }
}

#[test]
fn excluded_paths_are_not_searched() {
    let mut disk = Disk::new();
    let tmp = disk.tmp().join("keep");
    fill(&tmp);
    let project = disk.sandbox.root().join("app");
    cargo_project(&project, "target/debug");
    let support = disk.places.app_support.join("Removed Tool");
    fill(&support);
    let link = disk.sandbox.outside("link");
    std::os::unix::fs::symlink(&tmp, &link).unwrap();
    disk.limits.exclude = vec![link, project, support];
    assert!(disk.find().is_empty());
}

#[test]
fn reports_the_space_on_the_volume() {
    let disk = Disk::new();
    let volume = Mutex::new(None);
    disk.scan(&|event| {
        if let StorageEvent::Volume(space) = event {
            *volume.lock().unwrap() = Some(space);
        }
    });
    let space = volume.into_inner().unwrap().unwrap();
    assert!(space.available > 0 && space.available < space.total);
}

#[test]
fn the_report_contains_the_findings_with_their_protections() {
    let disk = Disk::new();
    let repo = disk.sandbox.repo("shop");
    let data = disk.places.app_support.join("shop");
    fill(&data);
    fill(&disk.tmp().join("large"));
    fs::write(disk.tmp().join("tiny"), "x").unwrap();
    let search = Search::new(&[disk.sandbox.root()], &[]).unwrap();
    let mut report = Report::collect(&search, &GitHub::new(disk.sandbox.gh()));
    report.add_storage(&disk.places, &disk.limits);
    let json = serde_json::to_value(&report).unwrap();
    assert_eq!(json["repos"][0]["path"], repo.to_str().unwrap());
    let storage = &json["storage"];
    assert!(storage["volume"]["available"].as_u64() > Some(0));
    assert_eq!(storage["small"]["temporary"]["count"], 1);
    let findings = storage["findings"].as_array().unwrap();
    assert_eq!(findings.len(), 2);
    let find = |category: &str| {
        let mut all = findings.iter();
        all.find(|finding| finding["category"] == category).unwrap()
    };
    let temporary = find("temporary");
    assert_eq!(temporary["kind"], "temporary");
    assert_eq!(temporary["assessment"], "review");
    assert_eq!(temporary["protections"][0]["reason"], "recent");
    assert_eq!(temporary["protections"][0]["days"], 7);
    let owned = find("app_support");
    assert_eq!(owned["path"], data.to_str().unwrap());
    assert_eq!(owned["protections"][0]["owner"], "shop");
}
