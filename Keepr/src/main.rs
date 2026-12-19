use std::env;
use std::io::{Write, stdin, stdout};
use std::path::PathBuf;

use anyhow::{Context, Result};
use clap::{Args, Parser, Subcommand};
use hyprkeepr::config::ConfigFile;
use hyprkeepr::control::Control;
use hyprkeepr::github::GitHub;
use hyprkeepr::{mcp, tui};
use serde::Serialize;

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
    /// Check or remove one merged worktree
    #[command(subcommand)]
    Worktree(Worktree),
    /// Serve the same commands to an MCP client over standard input and output
    Mcp,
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

#[derive(Subcommand)]
enum Worktree {
    /// Check a merged worktree and print the removal plan with its confirmation
    Check { path: PathBuf },
    /// Permanently remove a checked worktree and its local branch
    Remove {
        path: PathBuf,
        /// The confirmation from the plan you have reviewed
        confirmation: String,
    },
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    let home = env::home_dir().context("no home folder")?;
    let Some(command) = cli.command else {
        let file = ConfigFile::in_home(&home);
        return tui::run(&home, &cli.roots, file, GitHub::new("gh"));
    };
    let control = Control::new(home, GitHub::new("gh"));
    match command {
        Command::Scan(scan) => print(&control.scan(&scan.roots, !scan.no_storage)?),
        Command::Worktree(Worktree::Check { path }) => print(&control.check(&path)?),
        Command::Worktree(Worktree::Remove { path, confirmation }) => {
            print(&control.remove(&path, &confirmation)?)
        }
        Command::Mcp => mcp::serve(stdin().lock(), stdout().lock(), &control),
    }
}

fn print(result: &impl Serialize) -> Result<()> {
    let mut out = stdout().lock();
    serde_json::to_writer_pretty(&mut out, result)?;
    writeln!(out)?;
    Ok(())
}
