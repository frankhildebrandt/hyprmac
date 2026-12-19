# HyprKeepr

[Overview](../../../README.md) · [System architecture](Architecture.md) · [HyprTerm](HyprTerm.md)

HyprKeepr shows where unfinished work is waiting in your local Git
repositories. The terminal program is written in Rust and runs independently
of HyprMac, HyprTerm and HyprBrowser.

## Build and launch

You need Rust and Git. HyprKeepr uses the [GitHub CLI](https://cli.github.com)
(`gh`) with your login to look up pull requests.

```sh
cargo install --locked --path Keepr
~/.cargo/bin/hyprkeepr scan --json
```

The scan searches `~/Repositories`. Pass other folders as arguments.

```sh
~/.cargo/bin/hyprkeepr scan --json ~/Code ~/Work
```

## What the scan reads

The search does not follow symbolic links and stops at each repository.
A repository inside another one, for example under `vendor`, is therefore
not listed separately. Git itself reports linked worktrees, even outside
the searched folders.

| Field | Meaning |
| --- | --- |
| `remotes` | Names of the remotes. An empty list means that the repository only exists locally. |
| `stashes` | Descriptions of all stashes, newest first. |
| `unpushed` | Number of commits that are on no known remote branch, with the latest 50. A repository counts all local branches, a worktree only its current commit. |
| `worktrees` | The main checkout (`main`) followed by linked worktrees with branch and lock. |
| `changed`, `untracked` | Number of changed and new files. `files` lists the first 200. |
| `pull_request` | `merged`, `not_merged` or `unknown` with a reason. |
| `error` | Git’s message if a repository or worktree cannot be read. All other results are kept. |

**The scan changes nothing** and never runs `git fetch`. Information about
remote branches is as recent as your last fetch. JSON goes to standard output
and diagnostics go to standard error.

## When a branch counts as merged

After a squash merge, `git branch --merged` does not recognize the branch.
HyprKeepr asks GitHub instead. The status `merged` requires a merged pull
request whose last commit is **exactly the local branch commit**. If you
continue working after the merge, the branch counts as open again.

The status is `unknown` if `gh` is missing, you are not logged in or the
remote is not on GitHub. If a repository has several remotes, `gh` selects
the project to query. Use `gh repo set-default` to choose it.
