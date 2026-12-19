use std::str::FromStr;

use anyhow::{Result, bail};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Language {
    De,
    En,
    Fr,
    Es,
    It,
}

impl FromStr for Language {
    type Err = anyhow::Error;

    fn from_str(code: &str) -> Result<Self> {
        Ok(match code {
            "de" => Self::De,
            "en" => Self::En,
            "fr" => Self::Fr,
            "es" => Self::Es,
            "it" => Self::It,
            _ => bail!("Invalid language (expected de, en, fr, es or it)"),
        })
    }
}

impl Language {
    /// Follows the language order in macOS.
    pub fn system() -> Self {
        Self::preferred(sys_locale::get_locales())
    }

    /// Picks the first supported language, or English.
    pub fn preferred(mut locales: impl Iterator<Item = String>) -> Self {
        locales
            .find_map(|locale| locale.split(['-', '_']).next()?.parse().ok())
            .unwrap_or(Self::En)
    }
}
