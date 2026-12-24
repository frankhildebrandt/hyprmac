mod common;

use std::fs;
use std::path::{Path, PathBuf};

use common::Sandbox;
use hyprkeepr::command::{Command, Sort};
use hyprkeepr::config::{ColorMode, Config, ConfigFile, Rgb};
use hyprkeepr::language::Language;
use hyprkeepr::shortcut::Shortcut;
use ratatui::crossterm::event::{KeyCode, KeyModifiers};

const HOME: &str = "/Users/test";

fn load(source: &str) -> anyhow::Result<Config> {
    Config::parse(source.as_bytes(), Path::new(HOME))
}

fn error(source: &str) -> String {
    format!("{:#}", load(source).unwrap_err())
}

fn bound(config: &Config, key: &str) -> Option<Command> {
    config.bindings.get(&Shortcut::parse(key).unwrap()).copied()
}

#[test]
fn reads_options_and_bindings() {
    let config = load(
        r##"
        option("roots", { "~/Code", "/Volumes/Work" })
        option("exclude", { "~/Code/archive" })
        option("language", "fr")
        option("color_mode", 256)
        option("accent_color", "#FF8800")
        bind("d", "worktree.remove")
        bind("s", "list.sort", "name")
        "##,
    )
    .unwrap();
    assert_eq!(
        config.roots,
        [PathBuf::from("/Users/test/Code"), "/Volumes/Work".into()]
    );
    assert_eq!(config.exclude, [PathBuf::from("/Users/test/Code/archive")]);
    assert_eq!(config.language, Some(Language::Fr));
    assert_eq!(config.color_mode, ColorMode::Indexed);
    assert_eq!(config.colors.accent, Rgb(255, 136, 0));
    assert_eq!(bound(&config, "d"), Some(Command::RemoveWorktree));
    assert_eq!(bound(&config, "s"), Some(Command::Sort(Some(Sort::Name))));
}

#[test]
fn reads_the_limits_for_storage() {
    let config = load(
        r#"
        option("tmp_min_age_days", 14)
        option("build_min_age_days", 5)
        option("app_min_age_days", 90)
        option("storage_exclude", { "~/Code/big" })
        "#,
    )
    .unwrap();
    let storage = config.storage;
    assert_eq!(
        (storage.tmp_days, storage.build_days, storage.app_days),
        (14, 5, 90)
    );
    assert_eq!(storage.exclude, [PathBuf::from("/Users/test/Code/big")]);
}

#[test]
fn the_age_limits_cannot_be_switched_off() {
    for value in ["0", "-1", "1.5", "'never'", "4000"] {
        let message = error(&format!("option('tmp_min_age_days', {value})"));
        assert!(message.contains("1 to 3650"), "{value}: {message}");
    }
}

#[test]
fn an_empty_file_uses_the_defaults() {
    let config = load("").unwrap();
    assert_eq!(config, Config::defaults(Path::new(HOME)));
    assert_eq!(config.roots, [PathBuf::from("/Users/test/Repositories")]);
    assert!(config.bindings.is_empty());
}

#[test]
fn the_last_value_of_an_option_wins() {
    let config = load("option('language', 'de') option('language', 'it')").unwrap();
    assert_eq!(config.language, Some(Language::It));
}

#[test]
fn supports_the_lua_subset_of_the_suite() {
    let config = load(
        r#"
        for key, action in pairs({ n = "next", p = "previous" }) do
          bind(key, "list." .. action)
        end
        bind(string.lower("G"), "list.first")
        "#,
    )
    .unwrap();
    assert_eq!(config.bindings.len(), 3);
}

#[test]
fn a_syntax_error_names_file_and_line() {
    let message = error("option('language', 'de')\nbind('d'");
    assert!(message.starts_with("config.lua:2:"), "{message}");
}

#[test]
fn rejects_invalid_declarations() {
    for (source, expected) in [
        ("option('colour', 'red')", "Invalid option colour"),
        ("option('force', true)", "Invalid option force"),
        ("option('language', { 'de' })", "Invalid option language"),
        ("option('language', 'nl')", "Invalid option language"),
        ("option('color_mode', 'many')", "Invalid option color_mode"),
        (
            "option('accent_color', 'red')",
            "Invalid option accent_color",
        ),
        ("option('roots', {})", "Invalid option roots"),
        ("option('roots', { 'Code' })", "absolute path or ~/"),
        ("option('roots', '~/Code')", "list of paths"),
        ("option('language')", "Expected option and value"),
        ("bind('d')", "Expected a key and a command"),
        ("bind('d', 'worktree.force')", "Unknown command"),
        ("bind('d', 'worktree.remove', 'force')", "Unknown command"),
        ("bind('s', 'list.sort', 'size')", "Unknown command"),
        ("bind('d\\n', 'app.quit')", "control character"),
        ("remove('x')", "config.lua:1:"),
    ] {
        let message = error(source);
        assert!(message.contains(expected), "{source}: {message}");
    }
}

#[test]
fn rejects_duplicate_keys_in_any_notation() {
    let message = error("bind('alt+d', 'app.quit') bind('Option+D', 'app.help')");
    assert!(message.contains("Duplicate key binding"), "{message}");
}

#[test]
fn rejects_keys_that_a_terminal_cannot_deliver() {
    for (key, expected) in [
        ("", "Invalid shortcut"),
        ("ctrl", "Invalid shortcut"),
        ("ctrl+ctrl+a", "Invalid shortcut"),
        ("hyper+a", "Invalid shortcut"),
        ("f99", "Invalid shortcut"),
        ("cmd+d", "cmd does not reach terminal programs"),
        ("ctrl+c", "reserved"),
        ("ctrl+i", "same signal as tab"),
        ("ctrl+m", "same signal as return"),
        ("ctrl+h", "same signal as backspace"),
        ("ctrl+shift+d", "cannot tell"),
        ("ctrl+1", "cannot tell"),
        ("shift+1", "cannot tell"),
        ("ctrl+return", "cannot tell"),
    ] {
        let message = error(&format!("bind('{key}', 'app.help')"));
        assert!(message.contains(expected), "{key}: {message}");
        assert!(message.contains("shortcut"), "{key}: {message}");
    }
}

#[test]
fn reads_letters_symbols_and_named_keys() {
    let (none, shift) = (KeyModifiers::NONE, KeyModifiers::SHIFT);
    let (control, alt) = (KeyModifiers::CONTROL, KeyModifiers::ALT);
    for (key, code, modifiers) in [
        ("d", KeyCode::Char('d'), none),
        ("shift+g", KeyCode::Char('g'), shift),
        ("7", KeyCode::Char('7'), none),
        ("/", KeyCode::Char('/'), none),
        ("?", KeyCode::Char('?'), none),
        ("ctrl+d", KeyCode::Char('d'), control),
        ("alt+x", KeyCode::Char('x'), alt),
        ("option+left", KeyCode::Left, alt),
        ("right", KeyCode::Right, none),
        ("ctrl+up", KeyCode::Up, control),
        ("down", KeyCode::Down, none),
        ("shift+tab", KeyCode::Tab, shift),
        ("escape", KeyCode::Esc, none),
        ("return", KeyCode::Enter, none),
        ("space", KeyCode::Char(' '), none),
        ("pageup", KeyCode::PageUp, none),
        ("pagedown", KeyCode::PageDown, none),
        ("home", KeyCode::Home, none),
        ("end", KeyCode::End, none),
    ] {
        let config = load(&format!("bind('{key}', 'app.help')")).unwrap();
        let expected = Shortcut { code, modifiers };
        assert!(config.bindings.contains_key(&expected), "{key}");
    }
}

#[test]
fn the_environment_has_no_access_to_the_system() {
    for source in [
        "os.exit(1)",
        "io.open('/etc/passwd')",
        "require('ffi')",
        "jit.on()",
    ] {
        let message = error(source);
        assert!(message.contains("nil value"), "{source}: {message}");
    }
}

#[test]
fn stops_endless_loops_and_rejects_bytecode_or_large_files() {
    assert!(error("while true do end").contains("Instruction budget exceeded"));
    assert!(error("\u{1b}LJ").contains("Expected Lua source"));
    assert!(error(&"-".repeat(262_145)).contains("256 KiB"));
}

#[test]
fn the_template_is_valid_and_binds_every_command() {
    let template = include_bytes!("../../Examples/keepr.lua");
    let config = Config::parse(template, Path::new(HOME)).unwrap();
    for command in Command::ALL {
        assert!(
            config.bindings.values().any(|bound| *bound == command),
            "{command:?} has no key"
        );
    }
}

#[test]
fn a_missing_file_uses_the_defaults() {
    let sandbox = Sandbox::new();
    let file = ConfigFile::new(sandbox.outside("config.lua"), HOME.into());
    assert_eq!(file.read().unwrap(), Config::defaults(Path::new(HOME)));
}

#[test]
fn a_saved_file_is_read_again_only_after_a_change() {
    let sandbox = Sandbox::new();
    let path = sandbox.outside("config.lua");
    let mut file = ConfigFile::new(path.clone(), HOME.into());
    assert!(file.poll().is_some_and(|config| config.is_ok()));
    assert!(file.poll().is_none());
    fs::write(&path, "option('language', 'es')").unwrap();
    let config = file.poll().unwrap().unwrap();
    assert_eq!(config.language, Some(Language::Es));
    assert!(file.poll().is_none());
    fs::write(&path, "option(").unwrap();
    assert!(file.poll().unwrap().is_err());
    assert!(file.poll().is_none());
    fs::remove_file(&path).unwrap();
    assert!(file.poll().unwrap().is_ok());
}

#[test]
fn the_system_language_falls_back_to_english() {
    let pick = |codes: &[&str]| Language::preferred(codes.iter().map(|code| code.to_string()));
    assert_eq!(pick(&["nl-NL", "de-DE", "en-US"]), Language::De);
    assert_eq!(pick(&["nl"]), Language::En);
}

#[test]
fn an_unreadable_file_is_reported_once() {
    let sandbox = Sandbox::new();
    let mut file = ConfigFile::new(sandbox.root(), HOME.into());
    let message = format!("{:#}", file.poll().unwrap().unwrap_err());
    assert!(message.contains("cannot read"), "{message}");
    assert!(file.poll().is_none());
}
