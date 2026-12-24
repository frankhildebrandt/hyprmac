use std::path::PathBuf;

use hyprkeepr::command::Sort;
use hyprkeepr::config::{ColorMode, Colors, Config};
use hyprkeepr::language::Language;
use hyprkeepr::model::{
    Commit, Commits, FileChange, PullRequest, Repo, RepoReport, RepoState, Work, Worktree,
    WorktreeState,
};
use hyprkeepr::removal::{Outcome, Plan, Refusal};
use hyprkeepr::scan::ScanEvent;
use hyprkeepr::storage::{Category, Finding, Kind, Protection, StorageEvent, Volume};
use hyprkeepr::tui::app::{App, Effect, Message, Panel, System};
use hyprkeepr::tui::palette::{Depth, Environment, Palette};
use hyprkeepr::tui::view;
use ratatui::Terminal;
use ratatui::backend::TestBackend;
use ratatui::crossterm::event::{
    KeyCode, KeyEvent, KeyModifiers, MouseButton, MouseEvent, MouseEventKind,
};
use ratatui::style::{Color, Modifier};

const HOME: &str = "/home/sam";

fn commits(count: usize) -> Commits {
    let commit = Commit {
        id: "a1b2c3d".into(),
        subject: "Try a new idea".into(),
    };
    Commits {
        count,
        latest: vec![commit; count],
    }
}

fn worktree(path: &str, branch: &str) -> Worktree {
    Worktree {
        path: path.into(),
        main: false,
        branch: Some(branch.into()),
        head: "0123456789".into(),
        locked: None,
        pull_request: Some(PullRequest::NotMerged),
        state: WorktreeState::Scanned(Work::default()),
    }
}

fn merged(number: u64) -> Option<PullRequest> {
    Some(PullRequest::Merged {
        number,
        url: format!("https://github.com/sam/shop/pull/{number}"),
    })
}

fn repo(name: &str, changed: usize, unpushed: usize, linked: Vec<Worktree>) -> RepoReport {
    let path = PathBuf::from(HOME).join("Repositories").join(name);
    let mut main = worktree(path.to_str().unwrap(), "main");
    main.main = true;
    main.pull_request = None;
    main.state = WorktreeState::Scanned(Work {
        changed,
        untracked: 0,
        files: (0..changed)
            .map(|number| FileChange {
                code: " M".into(),
                path: format!("src/file-{number}.txt"),
            })
            .collect(),
        unpushed: commits(unpushed),
    });
    let mut worktrees = vec![main];
    worktrees.extend(linked);
    RepoReport {
        path,
        state: RepoState::Scanned(Repo {
            remotes: vec!["origin".into()],
            stashes: vec![],
            unpushed: commits(unpushed),
            worktrees,
        }),
    }
}

fn sample() -> Vec<RepoReport> {
    let mut done = worktree("/home/sam/worktrees/shop-login", "feat/login");
    done.pull_request = merged(12);
    let mut dirty = worktree("/home/sam/worktrees/shop-cart", "feat/cart");
    dirty.pull_request = merged(14);
    dirty.state = WorktreeState::Scanned(Work {
        changed: 2,
        ..Work::default()
    });
    let open = worktree("/home/sam/worktrees/shop-search", "feat/search");
    let mut unknown = worktree("/home/sam/worktrees/garden-map", "map");
    unknown.pull_request = Some(PullRequest::Unknown {
        reason: "please run gh auth login".into(),
    });
    let mut notes = repo("local/notes", 0, 4, vec![]);
    if let RepoState::Scanned(repo) = &mut notes.state {
        repo.remotes.clear();
        repo.stashes = vec!["On main: half an idea".into()];
    }
    vec![
        repo("example/clean", 0, 0, vec![]),
        repo("example/shop", 3, 1, vec![open, dirty, done]),
        notes,
        repo("example/garden", 1, 0, vec![unknown]),
        RepoReport {
            path: "/home/sam/Repositories/example/broken".into(),
            state: RepoState::Failed {
                error: "fatal: not a git repository".into(),
            },
        },
    ]
}

fn finding(kind: Kind, path: &str, gigabytes: u64, protections: &[Protection]) -> Finding {
    Finding {
        category: kind.category(),
        kind,
        path: path.into(),
        allocated: gigabytes * 1_000_000_000,
        modified: 1_700_000_000,
        assessment: kind.assessment(),
        protections: protections.to_vec(),
    }
}

fn findings() -> Vec<Finding> {
    let in_use = Protection::InUse {
        process: "node".into(),
    };
    vec![
        finding(Kind::Temporary, "/private/tmp/shop-cache", 3, &[in_use]),
        finding(Kind::CargoDebug, "/work/shop/target/debug", 12, &[]),
        finding(Kind::Residue, "/home/sam/Support/Old Tool", 1, &[]),
        finding(
            Kind::AppData,
            "/home/sam/Support/Editor",
            40,
            &[Protection::Installed],
        ),
    ]
}

struct Screen {
    app: App,
    terminal: Terminal<TestBackend>,
}

impl Screen {
    fn empty(width: u16, height: u16) -> Self {
        let system = System {
            language: Language::En,
            depth: Depth::TrueColor,
        };
        Self {
            app: App::new(Config::defaults(HOME.as_ref()), system),
            terminal: Terminal::new(TestBackend::new(width, height)).unwrap(),
        }
    }

    fn with_config(width: u16, height: u16, source: &str) -> Self {
        let mut screen = Self::empty(width, height);
        let config = Config::parse(source.as_bytes(), HOME.as_ref()).unwrap();
        let effect = screen.app.message(Message::Config(Ok(config)));
        assert!(matches!(effect, Some(Effect::Scan(_))));
        screen.load(sample());
        screen
    }

    /// Uses all shortcuts from the template.
    fn new(width: u16, height: u16) -> Self {
        Self::with_config(width, height, include_str!("../../Examples/keepr.lua"))
    }

    fn load(&mut self, repos: Vec<RepoReport>) {
        for repo in repos {
            self.app
                .message(Message::Scan(ScanEvent::Found(repo.path.clone())));
            self.app.message(Message::Scan(ScanEvent::Scanned(repo)));
        }
        self.app.message(Message::ScanFinished(Ok(())));
    }

    /// Opens the storage page with results.
    fn storage(width: u16, height: u16, source: &str) -> Self {
        let mut screen = Self::with_config(width, height, source);
        let effect = screen.press(KeyCode::Char('2'));
        assert!(matches!(effect, Some(Effect::ScanStorage { .. })));
        screen.load_storage();
        screen
    }

    fn load_storage(&mut self) {
        let volume = Volume {
            total: 1_000_000_000_000,
            available: 250_000_000_000,
        };
        let small = StorageEvent::Small {
            category: Category::Temporary,
            allocated: 500_000_000,
        };
        let found = findings().into_iter().map(StorageEvent::Found);
        for event in found.chain([StorageEvent::Volume(volume), small]) {
            self.app.message(Message::Storage(event));
        }
        assert_eq!(self.app.message(Message::StorageFinished), None);
    }

    fn press(&mut self, code: KeyCode) -> Option<Effect> {
        self.text();
        self.app.key(KeyEvent::new(code, KeyModifiers::NONE))
    }

    fn type_keys(&mut self, keys: &str) -> Option<Effect> {
        keys.chars()
            .map(|key| self.press(KeyCode::Char(key)))
            .last()
            .flatten()
    }

    fn mouse(&mut self, kind: MouseEventKind, column: u16, row: u16) {
        self.text();
        self.app.mouse(MouseEvent {
            kind,
            column,
            row,
            modifiers: KeyModifiers::NONE,
        });
    }

    fn lines(&mut self) -> Vec<String> {
        self.terminal
            .draw(|frame| view::draw(frame, &mut self.app))
            .unwrap();
        let buffer = self.terminal.backend().buffer();
        buffer
            .content()
            .chunks(buffer.area.width.into())
            .map(|row| row.iter().map(|cell| cell.symbol()).collect())
            .collect()
    }

    fn text(&mut self) -> String {
        self.lines().join("\n")
    }

    fn position(&mut self, needle: &str) -> (u16, u16) {
        let lines = self.lines();
        let row = lines.iter().position(|line| line.contains(needle));
        let row = row.unwrap_or_else(|| panic!("{needle} not in\n{}", lines.join("\n")));
        let byte = lines[row].find(needle).unwrap();
        let column = lines[row][..byte].chars().count();
        (column.try_into().unwrap(), row.try_into().unwrap())
    }

    /// Opens the confirmation for the first worktree, which is the finished one.
    fn confirm(&mut self, ignored: Vec<String>) -> Plan {
        self.app.focus(Panel::Worktrees);
        let Some(Effect::Prepare { repo, path }) = self.press(KeyCode::Char('d')) else {
            panic!("expected a check");
        };
        let plan = Plan {
            repo,
            path,
            branch: "feat/login".into(),
            head: "0123456789".into(),
            number: 12,
            ignored,
        };
        self.app.message(Message::Planned(Ok(plan.clone())));
        plan
    }
}

#[test]
fn a_wide_window_shows_all_panels_at_once() {
    let mut screen = Screen::new(120, 36);
    screen.type_keys("jj");
    let text = screen.text();
    for expected in [
        "hyprkeepr",
        "Repositories",
        "Details",
        "Worktrees",
        "example/shop",
        "src/file-0.txt",
        "a1b2c3d Try a new idea",
        "✓ done",
        "#12",
        "feat/login",
        "╭",
        "■",
    ] {
        assert!(text.contains(expected), "{expected} not in\n{text}");
    }
}

#[test]
fn the_summary_counts_real_results() {
    let mut screen = Screen::new(120, 36);
    let lines = screen.lines();
    let summary = lines[..5].join("\n");
    for expected in [
        "Changes",
        "2/5",
        "Unpushed commits",
        "Stashes",
        "1/5",
        "1/4",
    ] {
        assert!(summary.contains(expected), "{expected} not in\n{summary}");
    }
}

#[test]
fn finished_worktrees_come_first_and_each_status_is_readable_without_color() {
    let mut screen = Screen::new(120, 36);
    let (_, done) = screen.position("✓ done");
    let (_, dirty) = screen.position("! merged");
    let (_, open) = screen.position("· open");
    let (_, unknown) = screen.position("? unknown");
    assert!(done < dirty && dirty < open.min(unknown));
}

#[test]
fn repositories_with_open_work_come_first() {
    let mut screen = Screen::new(120, 36);
    let (_, shop) = screen.position("example/shop");
    let (_, clean) = screen.position("example/clean");
    assert!(shop < clean);
    screen.app.sort(Sort::Name);
    let (_, shop) = screen.position("example/shop");
    let (_, clean) = screen.position("example/clean");
    assert!(clean < shop);
}

#[test]
fn a_broken_repository_shows_its_error() {
    let mut screen = Screen::new(120, 36);
    screen.type_keys("/broken");
    assert!(screen.text().contains("fatal: not a git repository"));
}

#[test]
fn a_repository_without_remote_is_labeled() {
    let mut screen = Screen::new(120, 36);
    screen.type_keys("/notes");
    let text = screen.text();
    assert!(text.contains("No remote"), "{text}");
    assert!(text.contains("On main: half an idea"), "{text}");
}

#[test]
fn details_use_the_free_space_of_short_sections() {
    let mut screen = Screen::new(100, 32);
    screen.type_keys("jj");
    let text = screen.text();
    assert!(text.contains("src/file-2.txt"), "{text}");
    screen.load(vec![repo("example/shop", 40, 1, vec![])]);
    let text = screen.text();
    assert!(text.contains("src/file-3.txt"), "{text}");
    assert!(
        text.contains("… +") && text.contains("Try a new idea"),
        "{text}"
    );
}

#[test]
fn a_long_name_with_wide_characters_keeps_its_end() {
    let mut screen = Screen::new(40, 12);
    let name = format!("{}-end", "漢字".repeat(20));
    screen.load(vec![repo(&name, 0, 1, vec![])]);
    let text = screen.text();
    assert!(text.contains("-end"), "{text}");
}

#[test]
fn small_windows_collapse_panels() {
    for (width, height, visible, hidden) in [
        (80, 24, "Repositories", "Details"),
        (60, 40, "Details", "too small"),
        (120, 16, "Details", "✓ done"),
        (40, 12, "Repositories", "Details"),
    ] {
        let mut screen = Screen::new(width, height);
        let text = screen.text();
        assert!(text.contains(visible), "{width}x{height}\n{text}");
        assert!(!text.contains(hidden), "{width}x{height}\n{text}");
        assert!(text.contains("example/shop"), "{width}x{height}\n{text}");
        screen.app.focus(Panel::Worktrees);
        let text = screen.text();
        assert!(text.contains("✓ done"), "{width}x{height}\n{text}");
    }
}

#[test]
fn a_tiny_window_explains_itself_and_never_panics() {
    let mut screen = Screen::new(30, 8);
    assert!(screen.text().contains("too small"));
    for width in 1..130 {
        for height in [1, 2, 3, 5, 9, 10, 12, 22, 30, 50] {
            screen.terminal = Terminal::new(TestBackend::new(width, height)).unwrap();
            screen.text();
        }
    }
}

#[test]
fn navigation_filter_help_and_quit_work_without_a_configuration() {
    let mut screen = Screen::with_config(120, 36, "");
    let (_, before) = screen.position("▌");
    screen.press(KeyCode::Char('j'));
    screen.press(KeyCode::Down);
    let (_, after) = screen.position("▌");
    assert_eq!(after, before + 2);

    screen.type_keys("/shop");
    screen.press(KeyCode::Enter);
    assert!(!screen.text().contains("example/garden"));
    screen.press(KeyCode::Esc);
    assert!(screen.text().contains("example/garden"));

    screen.press(KeyCode::Char('?'));
    let help = screen.text();
    assert!(help.contains("no key"), "{help}");
    screen.press(KeyCode::Esc);
    assert!(!screen.text().contains("no key"));
    assert_eq!(screen.press(KeyCode::Char('q')), Some(Effect::Quit));
}

#[test]
fn actions_have_no_key_without_a_configuration() {
    let mut screen = Screen::with_config(120, 36, "");
    screen.app.focus(Panel::Worktrees);
    for key in ['d', 'r', 's'] {
        assert_eq!(screen.press(KeyCode::Char(key)), None);
    }
}

#[test]
fn a_configured_key_replaces_the_built_in_one() {
    let mut screen = Screen::with_config(120, 36, "bind('q', 'app.help')");
    assert_eq!(screen.press(KeyCode::Char('q')), None);
    assert!(screen.text().contains("Next entry"));
    let interrupt = KeyEvent::new(KeyCode::Char('c'), KeyModifiers::CONTROL);
    assert_eq!(screen.app.key(interrupt), Some(Effect::Quit));
}

#[test]
fn recognizes_shifted_letters_and_symbols() {
    let mut screen = Screen::new(120, 36);
    let key = KeyEvent::new(KeyCode::Char('G'), KeyModifiers::SHIFT);
    let (_, first) = screen.position("▌");
    screen.app.key(key);
    let (_, last) = screen.position("▌");
    assert_eq!(last, first + 4);
    screen
        .app
        .key(KeyEvent::new(KeyCode::Char('?'), KeyModifiers::SHIFT));
    assert!(screen.text().contains("Next entry"));
}

#[test]
fn the_filter_accepts_text_that_is_also_a_shortcut() {
    let mut screen = Screen::new(120, 36);
    screen.type_keys("/qd");
    assert!(screen.text().contains("Filter: qd"));
    screen.press(KeyCode::Backspace);
    assert!(screen.text().contains("Filter: q"));
}

#[test]
fn the_dialog_preselects_cancel() {
    let mut screen = Screen::new(120, 36);
    screen.confirm(vec!["secret.env".into()]);
    let text = screen.text();
    for expected in [
        "Remove worktree",
        "/home/sam/worktrees/shop-login",
        "feat/login",
        "#12",
        "secret.env",
        "▸ Cancel ◂",
    ] {
        assert!(text.contains(expected), "{expected} not in\n{text}");
    }
    assert_eq!(screen.press(KeyCode::Enter), None);
    assert!(!screen.text().contains("Remove worktree"));
}

#[test]
fn removing_needs_an_explicit_choice() {
    let mut screen = Screen::new(120, 36);
    let plan = screen.confirm(vec![]);
    for key in ['d', 'y', 'r'] {
        assert_eq!(screen.press(KeyCode::Char(key)), None);
    }
    screen.press(KeyCode::Tab);
    assert!(screen.text().contains("▸ Remove ◂"));
    assert_eq!(screen.press(KeyCode::Enter), Some(Effect::Remove(plan)));
    let interrupt = KeyEvent::new(KeyCode::Char('c'), KeyModifiers::CONTROL);
    assert_eq!(screen.app.key(interrupt), None, "a removal must finish");
    let removed = Outcome::Removed {
        branch: "feat/login".into(),
    };
    let effect = screen.app.message(Message::Removed(Ok(removed)));
    assert_eq!(effect, None);
    assert!(screen.text().contains("Worktree and branch removed"));
}

#[test]
fn escape_closes_the_dialog() {
    let mut screen = Screen::new(120, 36);
    screen.confirm(vec![]);
    screen.press(KeyCode::Tab);
    assert_eq!(screen.press(KeyCode::Esc), None);
    assert!(!screen.text().contains("Remove worktree"));
}

#[test]
fn the_dialog_scrolls_through_all_ignored_files_in_a_small_window() {
    let mut screen = Screen::new(40, 12);
    screen.confirm((0..40).map(|n| format!("cache-{n}/")).collect());
    assert!(screen.text().contains("▸ Cancel ◂"));
    for _ in 0..100 {
        screen.press(KeyCode::Down);
    }
    let text = screen.text();
    assert!(
        text.contains("cache-39/") && text.contains("▸ Cancel ◂"),
        "{text}"
    );
}

#[test]
fn a_refusal_explains_why_nothing_was_removed() {
    let mut screen = Screen::new(120, 36);
    screen.app.focus(Panel::Worktrees);
    screen.press(KeyCode::Char('d'));
    screen.app.message(Message::Planned(Err(Refusal::Dirty)));
    let text = screen.text();
    assert!(text.contains("uncommitted or untracked"), "{text}");
}

#[test]
fn a_canceled_check_does_not_open_the_dialog_later() {
    let mut screen = Screen::new(120, 36);
    screen.app.focus(Panel::Worktrees);
    let Some(Effect::Prepare { repo, path }) = screen.press(KeyCode::Char('d')) else {
        panic!("expected a check");
    };
    screen.press(KeyCode::Esc);
    screen.app.message(Message::Planned(Ok(Plan {
        repo,
        path,
        branch: "feat/login".into(),
        head: String::new(),
        number: 12,
        ignored: vec![],
    })));
    assert!(!screen.text().contains("Remove worktree"));
}

#[test]
fn a_repository_cannot_be_removed() {
    let mut screen = Screen::new(120, 36);
    assert_eq!(screen.press(KeyCode::Char('d')), None);
    assert!(screen.text().contains("Select a worktree"));
}

#[test]
fn an_invalid_configuration_at_startup_prevents_the_scan() {
    let mut screen = Screen::empty(120, 36);
    let effect = screen
        .app
        .message(Message::Config(Err("config.lua:2: oops".into())));
    assert_eq!(effect, None);
    assert!(screen.text().contains("config.lua:2: oops"));
    let fixed = Config::defaults(HOME.as_ref());
    let effect = screen.app.message(Message::Config(Ok(fixed)));
    assert!(matches!(effect, Some(Effect::Scan(_))));
    assert!(!screen.text().contains("oops"));
}

#[test]
fn a_broken_reload_keeps_the_last_valid_configuration() {
    let mut screen = Screen::new(120, 36);
    screen
        .app
        .message(Message::Config(Err("config.lua:2: oops".into())));
    let text = screen.text();
    assert!(text.contains("oops") && text.contains("example/shop"));
    assert!(matches!(
        screen.press(KeyCode::Char('r')),
        Some(Effect::Scan(_))
    ));
}

#[test]
fn a_new_configuration_error_replaces_an_older_notice() {
    let mut screen = Screen::new(120, 36);
    screen.press(KeyCode::Char('d'));
    assert!(screen.text().contains("Select a worktree"));
    screen
        .app
        .message(Message::Config(Err("config.lua:2: oops".into())));
    assert!(screen.text().contains("oops"));
}

#[test]
fn saving_new_folders_scans_again_but_colors_do_not() {
    let mut screen = Screen::new(120, 36);
    let parse = |source: &str| Config::parse(source.as_bytes(), HOME.as_ref()).unwrap();
    let colors = parse("option('language', 'de')");
    assert_eq!(screen.app.message(Message::Config(Ok(colors))), None);
    assert!(screen.text().contains("Änderungen"));
    let folders = parse("option('roots', { '/work' })");
    assert!(matches!(
        screen.app.message(Message::Config(Ok(folders))),
        Some(Effect::Scan(_))
    ));
}

#[test]
fn a_new_scan_keeps_the_selection_and_drops_missing_repositories() {
    let mut screen = Screen::new(120, 36);
    screen.type_keys("jj");
    let (_, before) = screen.position("▌");
    assert!(matches!(
        screen.press(KeyCode::Char('r')),
        Some(Effect::Scan(_))
    ));
    assert_eq!(screen.press(KeyCode::Char('r')), None, "already scanning");
    let mut repos = sample();
    repos.retain(|repo| !repo.path.ends_with("clean"));
    for repo in repos.into_iter().rev() {
        screen.app.message(Message::Scan(ScanEvent::Scanned(repo)));
    }
    let effect = screen.app.message(Message::ScanFinished(Ok(())));
    assert!(matches!(effect, Some(Effect::Scan(_))), "the queued scan");
    assert_eq!(screen.position("▌").1, before);
    assert!(!screen.text().contains("example/clean"));
}

#[test]
fn results_appear_while_the_scan_is_running() {
    let mut screen = Screen::empty(120, 36);
    let config = Config::defaults(HOME.as_ref());
    screen.app.message(Message::Config(Ok(config)));
    let mut repos = sample();
    for repo in &repos {
        let found = ScanEvent::Found(repo.path.clone());
        screen.app.message(Message::Scan(found));
    }
    let first = ScanEvent::Scanned(repos.remove(1));
    screen.app.message(Message::Scan(first));
    let text = screen.text();
    assert!(
        text.contains("example/shop") && text.contains("1/5"),
        "{text}"
    );
}

#[test]
fn a_failed_scan_and_unreadable_folders_are_reported() {
    let mut screen = Screen::new(120, 36);
    let warning = ScanEvent::Warning("/secret: Permission denied".into());
    screen.app.message(Message::Scan(warning));
    assert!(screen.text().contains("Permission denied"));
    screen
        .app
        .message(Message::ScanFinished(Err("cannot open /gone".into())));
    assert!(screen.text().contains("cannot open /gone"));
}

#[test]
fn the_mouse_selects_rows_and_scrolls() {
    let mut screen = Screen::new(120, 36);
    let (column, row) = screen.position("example/garden");
    screen.mouse(MouseEventKind::Down(MouseButton::Left), column, row);
    assert_eq!(screen.position("▌").1, row);
    screen.mouse(MouseEventKind::ScrollDown, column, row);
    assert_eq!(screen.position("▌").1, row + 1);
    let (column, row) = screen.position("! merged");
    screen.mouse(MouseEventKind::Down(MouseButton::Left), column, row);
    assert!(screen.text().contains("pull/14"));
}

#[test]
fn every_language_fits_into_the_window() {
    for code in ["de", "en", "fr", "es", "it"] {
        let source = format!("option('language', '{code}') bind('d', 'worktree.remove')");
        let mut screen = Screen::with_config(90, 30, &source);
        screen.confirm(vec!["secret.env".into()]);
        let text = screen.text();
        assert!(text.contains("secret.env") && text.contains("▸ "), "{text}");
    }
}

#[test]
fn the_color_range_follows_the_terminal() {
    let environment = |no_color: &str, color_term: &str, term: &str| Environment {
        no_color: no_color.into(),
        color_term: color_term.into(),
        term: term.into(),
    };
    let detect = |mode, environment: Environment| Depth::detect(mode, &environment);
    let auto = ColorMode::Auto;
    assert_eq!(
        detect(auto, environment("", "truecolor", "x")),
        Depth::TrueColor
    );
    assert_eq!(
        detect(auto, environment("", "", "xterm-256color")),
        Depth::Indexed
    );
    assert_eq!(detect(auto, environment("", "", "xterm")), Depth::Ansi);
    assert_eq!(
        detect(auto, environment("1", "truecolor", "x")),
        Depth::Plain
    );
    assert_eq!(
        detect(ColorMode::TrueColor, environment("1", "", "x")),
        Depth::TrueColor
    );
}

#[test]
fn colors_fall_back_to_the_supported_range() {
    let good = |depth| Palette::new(depth, Colors::default()).good().fg;
    assert_eq!(good(Depth::TrueColor), Some(Color::Rgb(0x7B, 0xD8, 0x8F)));
    assert!(matches!(good(Depth::Indexed), Some(Color::Indexed(16..))));
    assert_eq!(good(Depth::Ansi), Some(Color::Green));
    assert_eq!(good(Depth::Plain), None);
}

#[test]
fn without_colors_the_screen_only_uses_text_attributes() {
    let mut screen = Screen::with_config(120, 36, "option('color_mode', 'none')");
    screen.app.focus(Panel::Worktrees);
    let (column, row) = screen.position("✓ done");
    let buffer = screen.terminal.backend().buffer();
    assert!(buffer.content().iter().all(|cell| cell.fg == Color::Reset));
    assert!(buffer[(column, row)].modifier.contains(Modifier::REVERSED));
}

#[test]
fn the_storage_page_lists_the_largest_findings_first() {
    let mut screen = Screen::storage(120, 36, "");
    let (_, editor) = screen.position("Support/Editor");
    let (_, debug) = screen.position("shop/target/debug");
    let (_, cache) = screen.position("tmp/shop-cache");
    assert!(editor < debug && debug < cache);
    let text = screen.text();
    for expected in ["750.0 GB", "12.0 GB", "3.5 GB", "41.0 GB", "13.0 GB"] {
        assert!(text.contains(expected), "{expected} not in\n{text}");
    }
    assert!(!text.contains("example/shop"));
    screen.press(KeyCode::Char('1'));
    assert!(screen.text().contains("example/shop"));
}

#[test]
fn the_storage_status_is_readable_without_color() {
    let mut screen = Screen::storage(120, 36, "");
    let mut row = |needle: &str| {
        let (_, row) = screen.position(needle);
        screen.lines()[usize::from(row)].clone()
    };
    assert!(row("shop/target/debug").contains("✓ candidate"));
    assert!(row("Support/Old Tool").contains("! caution"));
    assert!(row("tmp/shop-cache").contains("· protected"));
}

#[test]
fn storage_details_explain_the_finding_and_its_protection() {
    let mut screen = Screen::storage(120, 36, "");
    let text = screen.text();
    assert!(text.contains("The app is installed."), "{text}");
    screen.type_keys("jj");
    let text = screen.text();
    assert!(text.contains("/private/tmp/shop-cache"), "{text}");
    assert!(text.contains("In use by node"), "{text}");
    assert!(text.contains("Display only"), "{text}");
}

#[test]
fn storage_is_scanned_once_the_repositories_are_known() {
    let mut screen = Screen::empty(120, 36);
    let config = Config::defaults(HOME.as_ref());
    screen.app.message(Message::Config(Ok(config)));
    assert_eq!(screen.press(KeyCode::Char('2')), None);
    for repo in sample() {
        screen.app.message(Message::Scan(ScanEvent::Scanned(repo)));
    }
    let effect = screen.app.message(Message::ScanFinished(Ok(())));
    let Some(Effect::ScanStorage { projects, .. }) = effect else {
        panic!("expected a scan");
    };
    assert!(projects.contains(&"/home/sam/worktrees/shop-login".into()));
    screen.load_storage();
    screen.press(KeyCode::Char('1'));
    assert_eq!(screen.press(KeyCode::Char('2')), None, "already scanned");
}

#[test]
fn storage_is_not_scanned_without_a_complete_list_of_repositories() {
    let mut screen = Screen::with_config(120, 36, "bind('r', 'scan.refresh')");
    screen.press(KeyCode::Char('r'));
    screen.press(KeyCode::Char('2'));
    let failed = Message::ScanFinished(Err("cannot open /gone".into()));
    assert_eq!(screen.app.message(failed), None);
    assert!(screen.text().contains("cannot open /gone"));
    assert_storage_is_idle(&mut screen);
    let effect = screen.press(KeyCode::Char('r'));
    assert!(matches!(effect, Some(Effect::Scan(_))));
    assert!(screen.text().contains("Scan …"));
    let effect = screen.app.message(Message::ScanFinished(Ok(())));
    assert!(matches!(effect, Some(Effect::ScanStorage { .. })));
}

#[test]
fn an_invalid_configuration_at_startup_leaves_the_storage_page_idle() {
    let mut screen = Screen::empty(120, 36);
    let error = Message::Config(Err("config.lua:2: oops".into()));
    screen.app.message(error);
    assert_eq!(screen.press(KeyCode::Char('2')), None);
    assert_storage_is_idle(&mut screen);
    let fixed = Config::defaults(HOME.as_ref());
    let effect = screen.app.message(Message::Config(Ok(fixed)));
    assert!(matches!(effect, Some(Effect::Scan(_))));
    let effect = screen.app.message(Message::ScanFinished(Ok(())));
    assert!(matches!(effect, Some(Effect::ScanStorage { .. })));
}

fn assert_storage_is_idle(screen: &mut Screen) {
    let text = screen.text();
    assert!(!text.contains("Scan …"), "{text}");
    assert!(text.contains("Nothing found"), "{text}");
}

#[test]
fn refreshing_the_storage_page_only_scans_storage() {
    let mut screen = Screen::storage(120, 36, "bind('r', 'scan.refresh')");
    let effect = screen.press(KeyCode::Char('r'));
    assert!(matches!(effect, Some(Effect::ScanStorage { .. })));
    assert_eq!(screen.press(KeyCode::Char('r')), None, "already scanning");
    let effect = screen.app.message(Message::StorageFinished);
    assert!(matches!(effect, Some(Effect::ScanStorage { .. })), "queued");
}

#[test]
fn new_storage_limits_scan_an_opened_storage_page_again() {
    let parse = |source: &str| Config::parse(source.as_bytes(), HOME.as_ref()).unwrap();
    let source = "option('tmp_min_age_days', 20)";
    let mut screen = Screen::with_config(120, 36, "");
    let effect = screen.app.message(Message::Config(Ok(parse(source))));
    assert_eq!(effect, None, "never opened");
    let mut screen = Screen::storage(120, 36, "");
    let effect = screen.app.message(Message::Config(Ok(parse(source))));
    let Some(Effect::ScanStorage { limits, .. }) = effect else {
        panic!("expected a scan");
    };
    assert_eq!(limits.tmp_days, 20);
}

#[test]
fn the_filter_and_the_mouse_work_on_the_storage_page() {
    let mut screen = Screen::storage(120, 36, "");
    let (column, row) = screen.position("shop/target/debug");
    screen.mouse(MouseEventKind::Down(MouseButton::Left), column, row);
    assert!(screen.text().contains("Cargo"));
    screen.type_keys("/old tool");
    let text = screen.text();
    assert!(text.contains("Old Tool") && !text.contains("shop-cache"));
}

#[test]
fn the_storage_page_fits_into_every_window_and_language() {
    for code in ["de", "en", "fr", "es", "it"] {
        let mut screen = Screen::storage(90, 30, &format!("option('language', '{code}')"));
        let text = screen.text();
        assert!(text.contains("Support/Editor"), "{text}");
        for width in 1..130 {
            for height in [1, 5, 10, 12, 22, 30, 50] {
                screen.terminal = Terminal::new(TestBackend::new(width, height)).unwrap();
                screen.text();
            }
        }
    }
}

#[test]
fn storage_warnings_are_visible() {
    let mut screen = Screen::storage(120, 36, "");
    let warning = StorageEvent::Warning("cannot check open files".into());
    screen.app.message(Message::Storage(warning));
    assert!(screen.text().contains("cannot check open files"));
}

#[test]
fn a_narrow_storage_summary_shows_all_categories() {
    let mut screen = Screen::storage(62, 20, "");
    let summary = screen.lines()[1].clone();
    for expected in ["75 %", "3.5 GB", "12.0 GB", "41.0 GB"] {
        assert!(summary.contains(expected), "{expected} not in {summary}");
    }
}
