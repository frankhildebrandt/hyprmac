# HyprKeepr

[Overview](../../../README.md) · [System architecture](Architecture.md) · [HyprTerm](HyprTerm.md)

HyprKeepr shows where unfinished work is waiting in your local Git
repositories and removes merged worktrees after you confirm. A second page
shows which files use a lot of space. The terminal program is written in
Rust and runs independently of HyprMac, HyprTerm and HyprBrowser.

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
characters, it displays a notice. When you resize the window, HyprKeepr
clears and redraws the lists in one update. Terminals that support
synchronized output can keep the previous frame on screen until the
new one is ready.

| Key | Effect |
| --- | --- |
| `j`, `k`, arrows | Move the selection. `g` and `⇧G` jump to the start and end. |
| `Tab`, `h`, `l` | Switch between repositories and worktrees. |
| `1`, `2` | Show repositories or [storage](#what-uses-a-lot-of-space). |
| `/` | Filter by name or branch. `Return` keeps the filter, `Esc` clears it. |
| `?` | Help with your current shortcuts. |
| `q`, `Ctrl+C` | Quit. |
| `s` | Change the order. Only with `bind`. |
| `r` | Scan again. Only with `bind`. |
| `Ctrl+R` | Reload the configuration. Only with `bind`. |
| `d` | Remove the selected worktree. Only with `bind`. |

**The last four keys need the [template](../../../Examples/keepr.lua) or your own
`bind` lines.**

Left-click a row in the repository, worktree or storage list to select it.
The scroll wheel moves the selection in the list under the pointer. Use the
keyboard for dialogs. In [HyprTerm](HyprTerm.md#mouse-clicks), you can still
hold **Shift** and drag to select text.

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

## CLI and MCP

You can also remove a worktree without the interface, always in two steps.
The same conditions apply.

```sh
hyprkeepr worktree check ~/Code/app-login
hyprkeepr worktree remove ~/Code/app-login <confirmation>
```

`check` changes nothing. It prints what would be deleted as JSON, with
`ignored` for the ignored files and `confirmation` for the second step.
`remove` checks everything again and **deletes without asking again**. If
the plan has changed since `check`, the value is no longer valid. When a
removal is refused, the reason goes to standard error.

Run HyprKeepr with `mcp` to start it as an MCP server over stdio. Add the
absolute path of the program to your client.

```json
{
  "mcpServers": {
    "hyprkeepr": {
      "command": "/Users/you/.cargo/bin/hyprkeepr",
      "args": ["mcp"]
    }
  }
}
```

| Tool | Arguments |
| --- | --- |
| `scan` | Optional `roots` with absolute paths. Unlike the CLI, it only measures large files with `storage: true`. |
| `worktree_check` | `path`, the absolute path of the worktree |
| `worktree_remove` | `path` and `confirmation` |

The description of `worktree_remove` tells the agent to show you the plan and
wait for your consent. **HyprKeepr itself cannot verify your consent.** Do
not let your client approve this tool automatically.

## What uses a lot of space

Press `2` to open the storage page and `1` to return to the repositories.
Your first visit starts the search as soon as all repositories have been
read. **This page only displays. HyprKeepr removes nothing here.**

| Area | What appears |
| --- | --- |
| Temporary | Your entries in `/private/tmp` and in the temporary folder of your user. For Claude Code, each session counts on its own. |
| Builds | Debug builds by Cargo, Swift Package Manager and Xcode in the search folders, in all known worktrees and in `DerivedData`. Folders named `build`, `dist` or `out` appear for information only. |
| App data | Folders in `~/Library/Application Support`, including those of installed apps. |

The list starts with the largest entry. Entries below 1 MB are only counted.
A `✓` marks candidates for cleaning up, `!` data without a known app and `·`
protected entries. The reason and the assessment are on the right.

**A `!` does not prove that the data is useless.** HyprKeepr compares names
with installed apps, tools, background services and your projects. It cannot
recognize a program whose folder has a completely different name.

### Protection rules

An entry is protected as soon as one of these rules applies. No option
switches them off.

- A process has a file open in it or works there. For debug builds, the
  project folder counts too.
- The latest change of any file in it is too recent.
- It contains a worktree, a repository with unfinished work or a repository
  with unusual Git settings.
- The Claude Code session is running or there is no proof that it has ended.
- The app is installed, or the name matches a tool or project.
- Some of it is unreadable or on another volume.

If a check fails, the entry counts as protected. HyprKeepr cannot see
processes of other users. It does not follow symbolic links.

### Age limits and exclusions

```lua
option("tmp_min_age_days", 7)
option("build_min_age_days", 2)
option("app_min_age_days", 30)
option("storage_exclude", { "~/Library/Application Support/Example" })
```

The values are whole days from 1 to 3650, and the numbers shown are the
defaults. `storage_exclude` hides folders on the storage page. The folders
from `exclude` are missing there too.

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
Add `--no-storage` to skip the search for large files.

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
| `storage` | Space on the volume (`volume`), the findings (`findings`) and the sum of small entries (`small`). |
| `allocated`, `modified` | Used space of a finding in bytes and its latest change in Unix seconds. |
| `protections` | All reasons against removing it. An empty list marks a candidate. |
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
