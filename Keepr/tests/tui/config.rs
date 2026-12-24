use hyprkeepr::config::Config;
use hyprkeepr::tui::app::{Effect, Message};
use ratatui::crossterm::event::KeyCode;

use super::{HOME, Screen};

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
