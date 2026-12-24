mod config;
mod dialog;
mod palette;
mod storage;

use std::path::PathBuf;

use hyprkeepr::config::Config;
use hyprkeepr::language::Language;
use hyprkeepr::model::{
    Commit, Commits, FileChange, PullRequest, Repo, RepoReport, RepoState, Work, Worktree,
    WorktreeState,
};
use hyprkeepr::scan::ScanEvent;
use hyprkeepr::tui::app::{App, Effect, Message, System};
use hyprkeepr::tui::palette::Depth;
use hyprkeepr::tui::view;
use ratatui::Terminal;
use ratatui::backend::TestBackend;
use ratatui::crossterm::event::{
    KeyCode, KeyEvent, KeyModifiers, MouseButton, MouseEvent, MouseEventKind,
};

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
        Self::with_config(width, height, include_str!("../../../Examples/keepr.lua"))
    }

    fn load(&mut self, repos: Vec<RepoReport>) {
        for repo in repos {
            self.app
                .message(Message::Scan(ScanEvent::Found(repo.path.clone())));
            self.app.message(Message::Scan(ScanEvent::Scanned(repo)));
        }
        self.app.message(Message::ScanFinished(Ok(())));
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
    screen.press(KeyCode::Char('s'));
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
        screen.press(KeyCode::Tab);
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
    screen.press(KeyCode::Tab);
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
