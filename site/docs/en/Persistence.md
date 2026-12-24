# Persistence and recovery

[Overview](../../../README.md) · [Workspaces](Workspaces.md) · [Synchronization](Synchronization.md)

HyprMac saves the desktop arrangement. [HyprBrowser](HyprBrowser.md#storage-and-boundaries)
owns its sessions. Restarting the window manager ends neither shells nor browser windows.

## Two restart scenarios

| State | Only HyprMac restarts | macOS restarts |
| --- | --- | --- |
| Workspaces | Names, displays, and windows remain | Names and displays remain, windows are missing at first |
| Layouts | Both layouts return in full | The active layout and main window share remain, the arrangement is rebuilt |
| Windows | Open windows return to their positions | HyprMac rediscovers them and applies the rules |
| Actions in progress | Animations, mouse interactions, and pending operations are dropped | Dropped as well |

After a macOS restart, other apps' windows cannot be recognized. A title like “README.md”
cannot uniquely identify a window.

## Saved state

HyprMac writes `~/.hyprmac/state.json` as a versioned JSON file. Lua describes defaults and
rules, while the file holds the most recently chosen arrangement. A manually adjusted split
takes precedence over the default on the next launch.

- **Desktop** contains the format version, current system session identifier, active display,
  visible workspaces per display, and the list of windows minimized by HyprMac.
- **Workspace** contains the display and desktop, active layout, last focused window, Dwindle
  tree, Master order and shares, and the rectangles of floating windows.

Only HyprMac writes this file. It excludes Accessibility objects and intermediate animation
frames.

### Mission Control mapping

A workspace's optional `location` field contains the display and desktop UUIDs and `selected`.
At most one workspace can be selected per pair. Restarting macOS preserves the mapping, layout,
and master share. Numeric Space IDs serve only to reconcile the current state with the
WindowServer.

The selected workspace can store the name of its predecessor in `lastWorkspace`. This survives
app and system restarts. Without this field, navigation starts without history.
**Last Used** ignores a name that now points to another display or desktop.

At startup, [display rules](Workspaces.md#display-rules) come from Lua. The saved state
contains the last applied mapping and manually selected layouts. Temporary CLI or MCP rules
leave the configuration file unchanged. HyprMac omits the rule list from saved state.

For minimized windows, a logical move can precede the actual display change. The optional
`relocationSources` field maps these window IDs to their previous desktop. As long as macOS
reports the old desktop, the window keeps its new layout position. If the source desktop has
since become inactive, the window waits there until it can move. Confirmation at the
destination or assignment to another desktop ends this transition. After a macOS restart, these
entries expire along with the window IDs.

If Accessibility returns no windows for another desktop, HyprMac checks the stored process ID
and start time. If the WindowServer reports the known window number on an inactive desktop, the
window keeps its place in that layout. HyprMac can move it again once Accessibility returns it.

### When to write

HyprMac saves after logical changes, after a manual resize, and on normal exit. It coalesces
changes made in rapid succession and replaces the file atomically. A crash can lose the latest
unsaved changes.

## Startup sequence

1. HyprMac loads the configuration and saved state and checks the format version and
   references. An unreadable file or unknown version is kept under another name for diagnosis.
   The desktop is then built from the current environment.
2. It enumerates displays, open windows, and reachable apps. It moves no windows before this
   reconciliation.
3. It checks the system session. For a new or uncertain session, it carries over only the
   mapping, layout, and main window share.
4. It removes stale references and assigns new windows through rules. It never reopens a
   missing window on the basis of its stored ID.
5. It calculates targets from the current work areas and applies them through normal [state
   reconciliation](Synchronization.md).

## Interactive resizing

Dwindle stores changes to affected split ratios. In addition to `masterRatio`, Master can store
per-window `stackWeights`. Weights describe relative heights and must be positive and at most
one. Missing weights take the average of visible rows. Changes take effect only on release. When the boot session changes, weights expire
along with window IDs.

## Launch at login

`tiling` stores the last explicit decision to enable or pause tiling. Without this field, HyprMac
starts paused. Automatically restoring windows on exit leaves the setting
unchanged. macOS manages launch at login through the app's login item.

## Recovery after a crash

While tiling is active, a child process uses `kqueue` and `EVFILT_PROC` to monitor only its own
parent process. On a crash signal, it starts AppKit, takes over the private IPC endpoint, reads
the last atomic save, and reconciles it with the current set of windows. It discards old AX
references. Crash monitoring resumes only after one minute. The child process exits when tiling
pauses and before a normal quit. HyprMac stays off after SIGTERM and SIGKILL.

## Display changes

Window movements and screen previews pause during sleep. After waking, HyprMac waits five
seconds for the Dock. A change to displays or active desktops requires two complete, identical
readings at least 250 ms apart. The inventory accepts only unique display UUIDs with valid work
areas and matching Mission Control data. Until then, the last mapping stays in place. The CLI
reports `updatingDisplays: true` and you need to reissue layout commands. HyprMac discards
stale AX measurements and running animations. If data is missing, the app checks again
automatically even without another system notification.

If macOS moves a desktop during docking or undocking, its HyprMac workspaces follow the unique
desktop UUID. The selection, order, and layouts survive even a restart. If the UUID reappears
on the original display, the group follows it back. Shared desktops keep separate assignments
per display. For disconnected displays without a matching UUID, the group remains stored. If
macOS assigns individual windows to another desktop, their current assignment takes precedence.
HyprMac never moves native Spaces.

## Browser session

The [session core](../../../Sources/HyprBrowserKit/BrowserStore.swift) uses
`~/.hyprbrowser/session.sqlite3`. SQLite stores three kinds of JSON records in `records`. The
index contains the profiles and window order. Each window has a name, open state, active
profile, and ordered tab IDs with a selection per profile. Each tab ID points to a separate
record with an address, title, and optional pin. A title change rewrites only that record.

HyprBrowser creates new sessions with `PRAGMA user_version = 1` and also opens sessions from
earlier builds with version 2 or 3. It rejects unknown versions without changing the file.

A T3 record contains the thread ID, the environment ID,
and an optional flag for a dedicated window view. For local IDs without an environment, the
stored MCP address ties the reference to the server. Credentials, messages, drafts, project
names, and thread titles stay out of SQLite. The T3 pin retains the reference when unloaded.

A web pin contains its scope, origin profile, start address, unloaded state, and optional name
and icon. A window-wide pin appears only in its origin profile's tab list. When another profile
selects it, that profile stores the ID in `sharedSelection` and keeps its local `selection`.
Unloading resets the address to the start address, clears the page title, and removes
references to the pin from the current selection of every profile in the window. WebKit storage
stays intact.

Each change operates on a copy of the model. It becomes visible only after a successful commit.
At startup, HyprBrowser validates the schema, IDs, references, selection, and addresses. Each
pin's origin must match its tab collection. A cross-profile selection may point only to a
loaded window-wide pin in the same window. An unknown schema or inconsistent session aborts
startup. The app never writes an empty session over it.

Named windows retain their tabs and pins when closed. When closing the last visible regular tab
also closes the window, both changes occur in the same transaction. An unnamed window loses its
collections on close. If there are pins or tabs in other profiles, the browser waits for
[confirmation](Control.md#closing-with-confirmation) before writing. The [browser
architecture](HyprBrowser.md) explains how website data and tab metadata are kept separate.
Addresses may contain sensitive paths and query parameters. The database lives in the private
app directory and is itself unencrypted.
