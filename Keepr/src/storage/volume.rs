use std::ffi::OsStr;
use std::path::Path;

use anyhow::{Context, Result};
use serde::Serialize;

use crate::process::run;

/// The space on a volume in bytes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
pub struct Volume {
    pub total: u64,
    pub available: u64,
}

impl Volume {
    pub fn of(path: &Path) -> Result<Self> {
        let text = run(OsStr::new("/bin/df"), path, &["-Pk", "."])?;
        parse(&text).context("unexpected answer from df")
    }

    /// Volumes in one APFS container share their space, so this includes all of them.
    pub fn used(&self) -> u64 {
        self.total.saturating_sub(self.available)
    }
}

/// The device name may contain spaces, so the columns are counted from the percentage.
fn parse(text: &str) -> Option<Volume> {
    let columns: Vec<_> = text.lines().nth(1)?.split_whitespace().collect();
    let percentage = columns.iter().position(|column| column.ends_with('%'))?;
    let kilobytes = |column: usize| columns.get(column)?.parse::<u64>().ok();
    Some(Volume {
        total: kilobytes(percentage.checked_sub(3)?)? * 1024,
        available: kilobytes(percentage - 1)? * 1024,
    })
}
