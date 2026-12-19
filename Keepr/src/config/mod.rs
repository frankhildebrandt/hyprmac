mod file;
mod lua;

use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::str::FromStr;

use anyhow::{Context, Result, bail};

use crate::command::Command;
use crate::language::Language;
use crate::shortcut::Shortcut;

pub use file::ConfigFile;
use lua::{Declaration, Value};

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Config {
    pub roots: Vec<PathBuf>,
    pub exclude: Vec<PathBuf>,
    pub language: Option<Language>,
    pub color_mode: ColorMode,
    pub colors: Colors,
    pub bindings: HashMap<Shortcut, Command>,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum ColorMode {
    #[default]
    Auto,
    TrueColor,
    Indexed,
    Ansi,
    Plain,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rgb(pub u8, pub u8, pub u8);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Colors {
    pub accent: Rgb,
    pub good: Rgb,
    pub warning: Rgb,
    pub alert: Rgb,
}

impl Default for Colors {
    fn default() -> Self {
        Self {
            accent: Rgb(0x7D, 0xA6, 0xFF),
            good: Rgb(0x7B, 0xD8, 0x8F),
            warning: Rgb(0xF2, 0xC4, 0x6D),
            alert: Rgb(0xF2, 0x72, 0x7F),
        }
    }
}

impl Config {
    pub fn defaults(home: &Path) -> Self {
        Self {
            roots: vec![home.join("Repositories")],
            exclude: vec![],
            language: None,
            color_mode: ColorMode::default(),
            colors: Colors::default(),
            bindings: HashMap::new(),
        }
    }

    /// Either applies the complete Lua source or returns one error.
    pub fn parse(source: &[u8], home: &Path) -> Result<Self> {
        let mut config = Self::defaults(home);
        for declaration in lua::declarations(source)? {
            match declaration {
                Declaration::Option(name, value) => config.set(&name, &value, home)?,
                Declaration::Bind(key, command) => config.bind(&key, &command)?,
            }
        }
        Ok(config)
    }

    fn set(&mut self, name: &str, value: &Value, home: &Path) -> Result<()> {
        let invalid = || format!("Invalid option {name}");
        match name {
            "roots" => {
                self.roots = paths(value, home).with_context(invalid)?;
                if self.roots.is_empty() {
                    bail!("Invalid option roots: expected at least one path");
                }
            }
            "exclude" => self.exclude = paths(value, home).with_context(invalid)?,
            "language" => self.language = Some(text(value)?.parse()?),
            "color_mode" => self.color_mode = parse(value).with_context(invalid)?,
            "accent_color" => self.colors.accent = parse(value).with_context(invalid)?,
            "good_color" => self.colors.good = parse(value).with_context(invalid)?,
            "warning_color" => self.colors.warning = parse(value).with_context(invalid)?,
            "alert_color" => self.colors.alert = parse(value).with_context(invalid)?,
            _ => bail!("Invalid option {name}"),
        }
        Ok(())
    }

    fn bind(&mut self, key: &str, command: &[String]) -> Result<()> {
        let shortcut = Shortcut::parse(key)?;
        if self.bindings.contains_key(&shortcut) {
            bail!("Duplicate key binding {key}");
        }
        self.bindings.insert(shortcut, Command::parse(command)?);
        Ok(())
    }
}

impl FromStr for ColorMode {
    type Err = anyhow::Error;

    fn from_str(name: &str) -> Result<Self> {
        Ok(match name {
            "auto" => Self::Auto,
            "truecolor" => Self::TrueColor,
            "256" => Self::Indexed,
            "16" => Self::Ansi,
            "none" => Self::Plain,
            _ => bail!("expected auto, truecolor, 256, 16 or none"),
        })
    }
}

impl FromStr for Rgb {
    type Err = anyhow::Error;

    fn from_str(text: &str) -> Result<Self> {
        let digits = text
            .strip_prefix('#')
            .filter(|digits| digits.len() == 6 && digits.bytes().all(|b| b.is_ascii_hexdigit()))
            .context("expected #RRGGBB")?;
        let [_, red, green, blue] = u32::from_str_radix(digits, 16)?.to_be_bytes();
        Ok(Self(red, green, blue))
    }
}

fn text(value: &Value) -> Result<&str> {
    match value {
        Value::Text(text) => Ok(text),
        Value::List(_) => bail!("expected a single value"),
    }
}

fn parse<T: FromStr<Err = anyhow::Error>>(value: &Value) -> Result<T> {
    text(value)?.parse()
}

fn paths(value: &Value, home: &Path) -> Result<Vec<PathBuf>> {
    let Value::List(items) = value else {
        bail!("expected a list of paths in braces");
    };
    items.iter().map(|item| path(item, home)).collect()
}

fn path(text: &str, home: &Path) -> Result<PathBuf> {
    if text == "~" {
        return Ok(home.to_owned());
    }
    let path = match text.strip_prefix("~/") {
        Some(rest) => home.join(rest),
        None => PathBuf::from(text),
    };
    if !path.is_absolute() {
        bail!("expected an absolute path or ~/");
    }
    Ok(path)
}
