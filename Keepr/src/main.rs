use std::env;
use std::io::{Write, stdout};
use std::path::{Path, PathBuf};

use anyhow::{Context, Result};
use clap::{Args, Parser, Subcommand};
use hyprkeepr::config::ConfigFile;
use hyprkeepr::discovery::Search;
use hyprkeepr::github::GitHub;
use hyprkeepr::report::Report;
use hyprkeepr::storage::Places;
use hyprkeepr::tui;

/// Find unfinished work in local Git repositories and remove merged worktrees.
#[derive(Parser)]
#[command(version, args_conflicts_with_subcommands = true)]
struct Cli {
    #[command(subcommand)]
    command: Option<Command>,
    /// Folders to search instead of the configured roots [default: ~/Repositories]
    roots: Vec<PathBuf>,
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
    /// Skip temporary files, debug builds and Application Support
    #[arg(long)]
    no_storage: bool,
    /// Folders to search instead of the configured roots [default: ~/Repositories]
    roots: Vec<PathBuf>,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    let home = env::home_dir().context("no home folder")?;
    let file = ConfigFile::in_home(&home);
    let github = GitHub::new("gh");
    match cli.command {
        Some(Command::Scan(scan)) => print_json(scan, &home, &file, &github),
        None => tui::run(&home, &cli.roots, file, github),
    }
}

fn print_json(arguments: Scan, home: &Path, file: &ConfigFile, github: &GitHub) -> Result<()> {
    let config = file.read()?;
    let limits = config.storage_limits();
    let roots = if arguments.roots.is_empty() {
        config.roots
    } else {
        arguments.roots
    };
    let search = Search::new(&roots, &config.exclude)?;
    let mut report = Report::collect(&search, github);
    if !arguments.no_storage {
        report.add_storage(&Places::of_user(home, search.roots), &limits);
    }
    let mut out = stdout().lock();
    serde_json::to_writer_pretty(&mut out, &report)?;
    writeln!(out)?;
    Ok(())
}
