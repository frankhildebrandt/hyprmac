use hyprkeepr::config::Config;
use hyprkeepr::scan::ScanEvent;
use hyprkeepr::storage::{Category, Finding, Kind, Protection, StorageEvent, Volume};
use hyprkeepr::tui::app::{Effect, Message};
use ratatui::Terminal;
use ratatui::backend::TestBackend;
use ratatui::crossterm::event::{KeyCode, MouseButton, MouseEventKind};

use super::{HOME, Screen, sample};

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

impl Screen {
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
