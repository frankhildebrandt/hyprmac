use hyprkeepr::removal::{Outcome, Plan, Refusal};
use hyprkeepr::tui::app::{Effect, Message};
use ratatui::crossterm::event::{KeyCode, KeyEvent, KeyModifiers};

use super::Screen;

impl Screen {
    /// Opens the confirmation for the first worktree, which is the finished one.
    fn confirm(&mut self, ignored: Vec<String>) -> Plan {
        self.press(KeyCode::Tab);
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
    screen.press(KeyCode::Tab);
    screen.press(KeyCode::Char('d'));
    screen.app.message(Message::Planned(Err(Refusal::Dirty)));
    let text = screen.text();
    assert!(text.contains("uncommitted or untracked"), "{text}");
}

#[test]
fn a_canceled_check_does_not_open_the_dialog_later() {
    let mut screen = Screen::new(120, 36);
    screen.press(KeyCode::Tab);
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
fn every_language_fits_into_the_window() {
    for code in ["de", "en", "fr", "es", "it"] {
        let source = format!("option('language', '{code}') bind('d', 'worktree.remove')");
        let mut screen = Screen::with_config(90, 30, &source);
        screen.confirm(vec!["secret.env".into()]);
        let text = screen.text();
        assert!(text.contains("secret.env") && text.contains("▸ "), "{text}");
    }
}
