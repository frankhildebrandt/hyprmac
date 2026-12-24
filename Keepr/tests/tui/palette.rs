use hyprkeepr::config::{ColorMode, Colors};
use hyprkeepr::tui::palette::{Depth, Environment, Palette};
use ratatui::crossterm::event::KeyCode;
use ratatui::style::{Color, Modifier};

use super::Screen;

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
    screen.press(KeyCode::Tab);
    let (column, row) = screen.position("✓ done");
    let buffer = screen.terminal.backend().buffer();
    assert!(buffer.content().iter().all(|cell| cell.fg == Color::Reset));
    assert!(buffer[(column, row)].modifier.contains(Modifier::REVERSED));
}
