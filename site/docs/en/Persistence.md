# Persistence and recovery

[Overview](../../../README.md) · [Workspaces](Workspaces.md) · [Synchronization](Synchronization.md)

Persistence is part of the first release. HyprMac saves the desktop arrangement.
[HyprBrowser](HyprBrowser.md#storage-and-boundaries) owns its sessions.
[HyprTerm](HyprTerm.md#detaching-and-reattaching) is designed to do the same.
Restarting the window manager must leave running shells and browser windows open.

## Two restart scenarios

| State | Only HyprMac restarts | macOS restarts |
| --- | --- | --- |
| Workspaces | Reconcile existing workspaces with open windows | Restore workspace definitions and persistent workspaces |
| Displays | Retain preferred assignments and visible workspaces where possible | Reconcile assignments with connected displays |
| Layouts | Load the active layout and all previously used layout states per workspace | Keep the active layout and preferences, rebuild window references |
| Windows | Match open windows and check that floating geometry keeps them visible | Rediscover windows and apply rules |
| Focus | Use the last focused window as a hint | Take current system focus into account |
| Actions in progress | Discard animations, mouse interactions, and pending operations | Discard these as well |

The first release makes no guarantee of exact restoration of other apps' windows across a
system restart. A title like “README.md” cannot uniquely identify a window. You can explicitly
open a workspace with a template. Restoration skips the template's startup commands.

## Proposed saved state

HyprMac writes a versioned JSON file using Swift `Codable`. The saved state has its own data
structure. The Lua configuration describes defaults and rules, while the saved state holds the
most recently chosen arrangement. A manually adjusted split takes precedence over the default
on the next launch.

- **Desktop** contains the format version, current system session identifier, and mapping of
  visible workspaces to displays.
- **Workspace** contains the ID, name, type, persistence when empty, preferred display, active
  layout, last focused window ID, and set of windows.
- **Layout** contains state only for layouts already used, such as the Dwindle tree or the
  Master order and ratios.
- **Window** contains a reference to the running window instance, its floating state, and,
  where applicable, the last manually set rectangle.

Only HyprMac writes this file. It excludes Accessibility objects, socket connections, terminal
output, web pages, and animation frames.

### Mission Control mapping

A workspace's optional `location` field contains the display and desktop UUIDs and `selected`.
At most one workspace can be selected per pair. Restarting macOS preserves the mapping, layout,
and master share. Numeric Space IDs serve only to reconcile the current state with the
WindowServer.

The selected workspace can store the name of its predecessor in `lastWorkspace`. This survives
app and system restarts. If an older file lacks this field, navigation starts without history.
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

HyprMac can still read version 1 state without `location`. It assigns previously visible
workspaces to the active desktops and places known windows according to their actual Space
membership. A previously hidden workspace is assigned based on its windows and initially stays
in the background.

If Accessibility returns no windows for another desktop, HyprMac checks the stored process ID
and start time. If the WindowServer reports the known window number on an inactive desktop, the
window keeps its place in that layout. HyprMac can move it again once Accessibility returns it.

### When to write

After logical changes, submit a consistent snapshot for writing. Coalesce changes made in rapid
succession and replace the file serially and atomically outside state management. Save the
latest state after a manual resize and on normal exit. A crash can lose the latest unsaved
changes.

## Startup sequence

1. Load configuration and saved state. Check the format version and references. Preserve
   unreadable or unknown newer versions for diagnosis and build the desktop from the current
   environment.
2. Enumerate displays, open windows, and reachable apps. Wait for this reconciliation before
   moving windows or discarding empty workspaces.
3. Check the system session. If identity is uncertain, carry over only safe preferences.
   HyprTerm and HyprBrowser should provide stable IDs for their open windows over IPC. Match
   other apps' windows only when unambiguous and within the same session. Treat ambiguous
   candidates as new windows.
4. Remove stale references, assign new windows through rules, and reconcile the active layout
   for each workspace. Clean up inactive layouts the next time they become active. Never reopen
   a missing window solely on the basis of its stored ID.
5. Calculate targets from the current work areas and apply them through normal [state
   reconciliation](Synchronization.md). Only then save the reconciled state.

## Interactive resizing

Dwindle stores changes to affected split ratios. In addition to `masterRatio`, Master can store
per-window `stackWeights`. Weights describe relative heights and must be positive and at most
one. Missing weights take the average of visible rows. Older files continue to use equal row
heights. Changes take effect only on release. When the boot session changes, weights expire
along with window IDs.

## Launch at login

`tiling` stores the last explicit decision to enable or pause tiling. Older files without this
optional field start paused. Automatically restoring windows on exit leaves the setting
unchanged. macOS manages launch at login through the app's login item.

## Recovery after a crash

While tiling is active, a child process uses `kqueue` and `EVFILT_PROC` to monitor only its own
parent process. On a crash signal, it starts AppKit, takes over the private IPC endpoint, reads
the last atomic save, and reconciles it with the current set of windows. It discards old AX
references. Crash monitoring resumes only after one minute. The child process exits when tiling
pauses and before a normal quit. HyprMac stays off after SIGTERM and SIGKILL.

## Display changes and disconnections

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

If HyprTerm or HyprBrowser loses its connection to the window manager, it must be able to make
windows hidden by HyprMac accessible again. Windows minimized by the user stay minimized. After
reconnecting, the apps report their current inventory. Parked windows belonging to other apps
need a dedicated recovery test.

## Browser session

The [session core](../../../Sources/HyprBrowserKit/BrowserStore.swift) uses
`~/.hyprbrowser/session.sqlite3`. SQLite stores three kinds of JSON records in `records`. The
index contains the profiles and window order. Each window has a name, open state, active
profile, and ordered tab IDs with a selection per profile. Each tab ID points to a separate
record with an address, title, and optional pin. A title change rewrites only that record.

HyprBrowser reads existing sessions in schema 1. Only when you **pin a tab for the first time**
does it set `PRAGMA user_version` to 2 in the same transaction as the pin. If saving fails, the
schema version also stays unchanged. After the change, older builds that support only schema 1
reject the session. This prevents an older build from silently losing a pin when saving. Even
unpinning all tabs leaves the version unchanged.

The first successfully saved native tab upgrades schema 1 or 2 to **schema 3** in the same
transaction. Earlier readers reject it. A T3 record contains the thread ID, the environment ID,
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

## Open questions

- How can we reliably identify the same system session and the same window instance in another
  app, even when a numeric ID has been reused?
- How can we distinguish two similar displays after switching docks?
- What happens on cold start, late IPC registration, file corruption, or a crash during a save?
  Tests should cover these cases.
