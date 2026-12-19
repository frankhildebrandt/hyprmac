use std::env;
use std::io::{Write, stdout};
use std::path::PathBuf;

use anyhow::{Context, Result};
use clap::{Args, Parser, Subcommand};
use hyprkeepr::config::ConfigFile;
use hyprkeepr::discovery::Search;
use hyprkeepr::github::GitHub;
use hyprkeepr::report::Report;

/// Find unfinished work in local Git repositories.
#[derive(Parser)]
#[command(version)]
struct Cli {
    #[command(subcommand)]
    command: Command,
}

#[derive(Subcommand)]
enum Command {
    /// Print all repositories and worktrees without changing anything
    Scan(Scan),
}

#[derive(Args)]
struct Scan {
    /// Write the result as JSON to standard output
    #[arg(long, required = true)]
    json: bool,
    /// Folders to search instead of the configured roots [default: ~/Repositories]
    roots: Vec<PathBuf>,
}

fn main() -> Result<()> {
    let Cli {
        command: Command::Scan(scan),
    } = Cli::parse();
    let home = env::home_dir().context("no home folder")?;
    let config = ConfigFile::in_home(&home).read()?;
    let roots = if scan.roots.is_empty() {
        config.roots
    } else {
        scan.roots
    };
    print_json(&Search::new(&roots, &config.exclude)?, &GitHub::new("gh"))
}

fn print_json(search: &Search, github: &GitHub) -> Result<()> {
    let report = Report::collect(search, github);
    let mut out = stdout().lock();
    serde_json::to_writer_pretty(&mut out, &report)?;
    writeln!(out)?;
    Ok(())
}
