# HyprKeepr

[Overview](../../../README.md) · [System architecture](Architecture.md) · [HyprTerm](HyprTerm.md)

HyprKeepr shows where unfinished work is waiting in your local Git
repositories and removes merged worktrees after you confirm. The terminal program is written in Rust and runs independently
of HyprMac, HyprTerm and HyprBrowser.

## Build and launch

You need Rust and Git. HyprKeepr uses the [GitHub CLI](https://cli.github.com)
(`gh`) with your login to look up pull requests.

```sh
cargo install --locked --path Keepr
~/.cargo/bin/hyprkeepr
```

The scan searches `~/Repositories`. Choose other folders with arguments or
in the [configuration](#configuration).

```sh
~/.cargo/bin/hyprkeepr scan --json ~/Code ~/Work
```

## Interface and keys

Run `hyprkeepr` without a command to open the interface. You can pass folders
as arguments here too. Results appear while the scan is still running.

- **At the top**, bars show how many repositories have changes, unpushed
  commits or stashes, and how many worktrees are done.
- **On the left** are the repositories. `Δ` counts changed and new files in
  the main checkout, `↑` unpushed commits, `≡` stashes and `✓` finished
  worktrees. `local` means that a remote is missing, `!` marks an error.
- **On the right** are files, commits and stashes for the selection.
- **At the bottom** are the linked worktrees, finished ones first.

In small windows, HyprKeepr shows only the active panel. Below 36×10
characters, it displays a notice.

| Key | Effect |
| --- | --- |
| `j`, `k`, arrows | Move the selection. `g` and `⇧G` jump to the start and end. |
| `Tab`, `h`, `l` | Switch between repositories and worktrees. |
| `/` | Filter by name or branch. `Return` keeps the filter, `Esc` clears it. |
| `?` | Help with your current shortcuts. |
| `q`, `Ctrl+C` | Quit. |
| `s` | Change the order. Only with `bind`. |
| `r` | Scan again. Only with `bind`. |
| `Ctrl+R` | Reload the configuration. Only with `bind`. |
| `d` | Remove the selected worktree. Only with `bind`. |

**The last four keys need the [template](../../../Examples/keepr.lua) or your own
`bind` lines.** Mouse clicks and the scroll wheel work as well.

You can add HyprKeepr to [HyprTerm](HyprTerm.md#launching-tools) as a tool.

```lua
tool("keepr", { program = "~/.cargo/bin/hyprkeepr" })
```

## Remove a finished worktree

Press `Tab` to switch to the lower list, select an entry with `✓` and press
`d`. The dialog shows the path, branch, pull request and all ignored files.
**Cancel is preselected.** Press `Tab` to switch to Remove and confirm with
`Return`. These keys are fixed.

The removal requires all of these conditions. HyprKeepr checks them again
after you confirm.

- The branch commit is the last commit of a merged pull request.
- There are no changed or new files.
- The worktree is not locked and is not the main checkout.
- Nothing has changed since the dialog appeared, including ignored files.

HyprKeepr uses `git worktree remove` and `git branch -d`, never with force.
**The folder does not go to the Trash.** This includes ignored files such as
`.env`. Remote branches stay untouched.

After a squash merge, Git may keep the local branch if the remote branch was
already deleted and pruned with `git fetch --prune`. HyprKeepr then shows
Git’s message and does not try anything else.

## Configuration

Your personal file is `~/.config/hyprkeepr/config.lua`. Without it, the
defaults from the table apply. To get started, copy the
[template](../../../Examples/keepr.lua) from the project root.

```sh
mkdir -p ~/.config/hyprkeepr
cp -n Examples/keepr.lua ~/.config/hyprkeepr/config.lua
```

Notation and [Lua subset](Lua.md) match the other apps. LuaJIT is built into
the program. You do not need the Homebrew package here.

```lua
option("roots", { "~/Repositories", "~/Code" })
option("exclude", { "~/Repositories/archive" })
```

| Option and default | Effect |
| --- | --- |
| `roots` · `{ "~/Repositories" }` | Folders to search. Command-line arguments replace them. |
| `exclude` · `{}` | Folders to skip. They also apply to folders passed as arguments. |
| `language` · macOS | Interface language, `de`, `en`, `fr`, `es` or `it`. |
| `color_mode` · `auto` | Color range, `truecolor`, `256`, `16` or `none`. `auto` follows the terminal and `NO_COLOR`. |
| `accent_color`, `good_color`, `warning_color`, `alert_color` | Colors as `#RRGGBB`. |

Paths start with `/` or `~/`. If you set an option more than once, the last
value wins. **If there is an error, no line of the file takes effect.** The
message names the cause. At startup, no scan begins. While running, the last
valid configuration stays active. The interface reads the file again after
each save.

### Keys

`bind("key", "command")` assigns a key inside the terminal window. The template
contains the complete set. Unlike HyprMac’s global shortcuts, a key needs no
modifier, and the **typed character** counts instead of its position on the
US keyboard.

You can use letters, digits, punctuation such as `/`, arrows, `return`, `tab`,
`space`, `escape`, `home`, `end`, `pageup` and `pagedown`. A terminal cannot
transmit every combination. HyprKeepr therefore rejects `cmd`, `ctrl+i` (the
same as `tab`) and `ctrl+shift` with letters, among others. `ctrl+c` always
closes the program and cannot be assigned. For `alt`, your terminal must send
the Option key as Meta.

## What the scan reads

For scripts, `scan --json` writes the same data without the interface.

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
