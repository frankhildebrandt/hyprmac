# HyprTerm

[System architecture](Architecture.md) · [Persistence](Persistence.md) · [Command API](Control.md)

HyprTerm is a planned minimalist terminal for Apple Silicon running macOS 26 or later
with SIP enabled. It will run on its own. Optionally, HyprMac can arrange its windows
on the desktop. So far, there are two isolated experiments. The app and its commands
are still in the design stage.

## What the experiments show

In each experiment, the child process kept running when the client was killed. A new
client saw output written to the alternate screen while disconnected. Both experiments
tested resizing and returning to the normal screen.

- The [custom PTY server with libghostty-vt](../../../Experiments/HyprTerm/GhosttyVT/README.md)
  handed a binary snapshot to a second instance of the same library version. The client
  could finish decoding both a UTF-8 character and a control sequence split across the handoff.
  All 100 numbered lines arrived in order. The child received exactly one reply to a cursor
  position query.
- With the [private tmux server](../../../Experiments/HyprTerm/Tmux/README.md), a new
  tmux client read the updated screen through an additional PTY. The experiment left open
  whether every intermediate update reached the client.

Both experiments used synthetic output without windows. The VT reattachment measurement
included decoding and checking the text. The tmux measurement ended when the marker
reached the client PTY. System load and cache state were uncontrolled. These measurements cannot
rank the two approaches or predict when the first frame will appear.

## Requirements for a Metal handoff

The preferred design uses a dedicated session service with a pseudoterminal (PTY) and
libghostty-vt. tmux remains the fallback until a fresh client can take over a live session
using Ghostty’s own Metal renderer. The first frame must show the correct active screen
and cursor. Terminal modes and resizing must still work. The handoff must preserve every
byte of ongoing output in order, without duplication. The test must show that each input and terminal
reply reaches the child exactly once. Time to first frame and input-to-display latency
still need to be measured.

## Detaching and reattaching

In the proposed design, each **session** has a stable ID. The service owns the shell and
its running programs, the PTY, the normal and alternate screens, scrollback, and parser state.

1. On detach, the client loses permission to send input. The service keeps reading the PTY.
   Only the service answers terminal queries, even while a client is attached.
2. On attach, the service serializes output, size changes, and snapshot creation. The
   snapshot captures the state up to that point. The service buffers subsequent changes.
3. The new client loads the snapshot, then applies buffered and live changes in order.
   Only the active client may send input. It never automatically retries unacknowledged
   input after a disconnect.

Sessions are **persistent** by default. Closing a tab, a window, or the app just detaches
the view. You can explicitly end a session. An **ephemeral** session also ends when its
last view closes. If processes are still running, HyprTerm lists the affected processes
and asks for confirmation before ending the session. Cancelling leaves the session open.

HyprTerm saves session metadata and window layouts separately from live terminal state.
At startup, the app checks saved IDs against the service. Snapshots serve the handoff.
There is no guarantee that processes will survive a service crash or a macOS restart.

## Windows and SessionView

A **pane** displays one session. A tab arranges panes in splits, and a window holds tabs.
You can move a session out of a split into its own window and back without changing its
ID or restarting its processes.

You can open **SessionView** as an overlay or in a separate window. Switching between
them preserves the session list, search text, and selection. Here you can name, pin,
attach, detach, and end sessions. Search covers metadata such as name, project, working
directory, and Git worktree. A preview shows current output. Activity and unread output
indicators remain visible even with previews hidden.

## Lua environments and worktrees

An environment is a reusable Lua template for the working directory, startup commands,
environment variables, and initial layout. Each worktree gets its own instance.

For example, the `dev` template opens a shell alongside a test run in each of two
worktrees, `login` and `sync`. Widening the shell in `login` leaves `sync` untouched.
Reopening `login` activates the existing instance with its adjusted split. Startup
commands do not run again. Only an explicit reset reapplies the template.

HyprTerm detects Git worktrees, including those created by T3 Code. You can create new
ones and switch between them. Before removing a worktree, HyprTerm checks its path,
local changes, untracked files, and active sessions. It stops if the state is unclear
and asks for confirmation if data could be lost. It never automatically removes
worktrees created by other tools or users.

Optional hooks and events from coding agents can report status, pending approvals, and
completion. Without those signals, the status stays unknown. T3 Code requires no changes.
Native task management and project controls across apps are options for later.

## Control and security

All user actions should be available to the CLI and MCP through HyprTerm’s own IPC server
and the [shared Command API](Control.md#independent-ipc-servers). The internal data stream
between service and view stays separate. The exact protocol and permission model are open.

Terminal input can execute commands. Previews and output can expose secrets. Sending
input and reading content require separate permissions enforced by the server. A user ID
alone [cannot distinguish programs](Control.md#transport-and-results). Status reports,
search results, and logs exclude terminal content and environment variable values.
HyprTerm does not save previews. The CLI and MCP require the same confirmation when
data is at risk.

HyprTerm’s own Lua file will support live reload. Only explicit `bind(...)` calls register
global shortcuts. Without bindings, all keys remain free. The first UI target will support
German, English, French, Spanish, and Italian. The app uses its per-app macOS language
with English as the fallback. Lua can override the selection. Machine-readable formats
remain language-independent.
