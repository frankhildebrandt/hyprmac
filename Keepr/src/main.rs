use std::env;
use std::io::{Write, stdout};
use std::path::{Path, PathBuf};

use anyhow::{Context, Result};
use clap::{Args, Parser, Subcommand};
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
    /// Folders to search [default: ~/Repositories]
    roots: Vec<PathBuf>,
}

fn main() -> Result<()> {
    let Cli {
        command: Command::Scan(scan),
    } = Cli::parse();
    let home = env::home_dir().context("no home folder")?;
    let roots = roots(scan.roots, &home);
    print_json(&Search::new(&roots, &[])?, &GitHub::new("gh"))
}

fn roots(arguments: Vec<PathBuf>, home: &Path) -> Vec<PathBuf> {
    if arguments.is_empty() {
        vec![home.join("Repositories")]
    } else {
        arguments
    }
}

fn print_json(search: &Search, github: &GitHub) -> Result<()> {
    let report = Report::collect(search, github);
    let mut out = stdout().lock();
    serde_json::to_writer_pretty(&mut out, &report)?;
    writeln!(out)?;
    Ok(())
}
