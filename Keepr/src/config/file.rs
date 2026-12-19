use std::fs;
use std::io::ErrorKind;
use std::path::{Path, PathBuf};

use anyhow::{Result, bail};

use super::Config;

/// The personal configuration. A missing file means default values.
#[derive(Debug)]
pub struct ConfigFile {
    path: PathBuf,
    home: PathBuf,
    seen: Option<Content>,
}

/// The source, nothing for a missing file, or the reason why reading failed.
type Content = Result<Option<Vec<u8>>, String>;

impl ConfigFile {
    pub fn new(path: PathBuf, home: PathBuf) -> Self {
        Self {
            path,
            home,
            seen: None,
        }
    }

    pub fn in_home(home: &Path) -> Self {
        Self::new(home.join(".config/hyprkeepr/config.lua"), home.to_owned())
    }

    pub fn read(&self) -> Result<Config> {
        self.apply(&self.content())
    }

    /// Returns a result for the first call and whenever the content has changed.
    pub fn poll(&mut self) -> Option<Result<Config>> {
        let content = self.content();
        if self.seen.as_ref() == Some(&content) {
            return None;
        }
        let config = self.apply(&content);
        self.seen = Some(content);
        Some(config)
    }

    fn content(&self) -> Content {
        match fs::read(&self.path) {
            Ok(source) => Ok(Some(source)),
            Err(error) if error.kind() == ErrorKind::NotFound => Ok(None),
            Err(error) => Err(format!("cannot read {}: {error}", self.path.display())),
        }
    }

    fn apply(&self, content: &Content) -> Result<Config> {
        match content {
            Ok(Some(source)) => Config::parse(source, &self.home),
            Ok(None) => Ok(Config::defaults(&self.home)),
            Err(message) => bail!("{message}"),
        }
    }
}
