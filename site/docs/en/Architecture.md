# System architecture

[Overview](../../../README.md) · [Persistence](Persistence.md) · [Control](Control.md)

The [initial release](GettingStarted.md) includes the HyprMac app and `hyprmacctl` with its MCP
adapter. The desktop core in `HyprMacKit` operates on value types without calling AppKit or AX.
The menu bar app serializes state changes on the MainActor. Window queries and animated
geometry changes run in separate tasks. The optional [window
preview](Animations.md#scstream-for-selected-apps) belongs to the macOS integration, which
encapsulates ScreenCaptureKit and Core Animation layers. The layout core still produces only
target frames.

The Swift monorepo contains five standalone apps. Each has a separate build, its own
IPC server and its own Lua file. [HyprBrowser](BrowserGettingStarted.md) opens
native windows with WebKit and stores its sessions in SQLite. Restarting HyprMac
leaves browser windows and running terminals open. The Rust program
[HyprKeepr](HyprKeepr.md) lives in its own directory. It runs in a terminal
and has no IPC server.

[HyprVoice](HyprVoice.md) captures dictation with AVFoundation. The on-device
Speech framework supplies the preview by default. The `openai-live` option
uses one WebSocket per dictation for both preview and final text. HyprVoice
checks the target before each audio chunk and commits the turn on key release.
GPT-Transcribe and both Groq models receive the completed WAV file only after
key release and another target check. OpenAI and Groq use separate keychain
entries and fixed API endpoints.
The [dictionary](HyprVoice.md#personal-dictionary) combines separately
stored personal entries and Lua rules in the target app’s profile when
dictation starts. Local replacements follow optional text correction.
Before sending hints to a cloud speech provider, HyprVoice narrows the
original set of approved spellings to those still allowed. Invalid files
suspend hints. For Groq, HyprVoice ranks remaining spellings by matches in
approved field text, app, favorites and local usage. The main actor checks
the target again before insertion. HyprVoice updates counts only after
confirmed insertion and another check of the rules.
The dedicated IPC server accepts no audio or keys and never
returns transcripts or dictionary entries. Dictionary changes require
local confirmation. For optional shared Accessibility access, both apps check
the peer's audit token and code signature on the separate socket
`~/.hyprmac/voice/control.sock`. HyprMac alone keeps the AX objects. A single-use
identifier binds insertion to the captured field.

HyprVoice checks the target app’s permission for [text before the cursor](HyprVoice.md#text-before-the-cursor)
separately. After a confirmed start it can request up to 500 UTF-16 units
once with the same identifier. HyprMac checks focus before and after the
range request. Older peers skip this step. The public socket never returns
field contents. A dictionary grant covers only the approved spelling.

We prefer a dedicated session service for sessions that should continue running
after you quit [HyprTerm](HyprTerm.md). The
[handoff to Ghostty’s Metal renderer](HyprTerm.md#requirements-for-a-metal-handoff)
worked in a headless experiment. The separate
[window prototype](HyprTerm.md#the-first-native-window) manages multiple
windows in one app process. Each window owns a temporary session with its
own PTY and shell. [Background sessions](HyprTerm.md#background-sessions)
keep their PTYs and continue processing output. The session picker and
browser address bar share a search field and result rows in
`HyprWindowing`. A shared local socket accepts requests to open or close
windows. Both `terminal.copy` and `terminal.paste` require confirmation in
the focused terminal. AppKit and `terminal.view.*` change the
[appearance](HyprTerm.md#appearance-per-window) directly. Each window keeps
its adjustments in memory. Only `terminal.view.save` writes to app preferences.
Changing the font preserves the PTY and terminal state.

[HyprAvatar](HyprAvatar.md) separates state and drawing. Swift checks every
command and owns the complete scene. The Three.js stage runs in WebKit,
receives the whole state after each change and can therefore be reloaded at any
time. It has no access to the network or to files. Swift prepares copies of slides
and photos. It also fetches the optional [voice](AvatarTalks.md#voice) from Google Cloud or the Gemini API and
keeps the key in the keychain. To [watch a project](HyprAvatar.md#watch-a-project), Swift asks through `gh` and `acli` once a minute.
The sign-ins stay there, and HyprAvatar only reads. Every picture follows from state and time alone, so
a second stage without a window can draw the same talk picture by picture for a
[film](AvatarTalks.md#film). [Add-ons](AvatarAddons.md) provide figures, rooms and props as modules for this page. The last call of each
prop is part of the state in Swift as well.

## Responsibilities

| Process | State it owns | macOS interface |
| --- | --- | --- |
| HyprMac | Workspaces, window assignments, layouts, intended focus | AppKit, Accessibility, display and input events |
| [HyprVoice](HyprVoice.md) | Dictation, app rules and delivery to the active text field | AppKit, SwiftUI, Speech, AVFoundation and Accessibility |
| [HyprBrowser](HyprBrowser.md) | Profiles, named windows, tabs, pins, and navigation | AppKit, SwiftUI, and WebKit |
| [HyprAvatar](HyprAvatar.md) | Scene, figure, camera, talk, notices, speech and your own lights | AppKit, WebKit with WebGL, AVFoundation and Speech |
| [HyprTerm](HyprTerm.md#the-first-native-window) | One temporary session per window. Tabs and splits are planned. | AppKit, SwiftUI and Ghostty with Metal |
| [HyprTerm session service](HyprTerm.md#detaching-and-reattaching) (preferred approach) | Processes, terminal state, input and output | Pseudoterminals (PTYs) |

HyprMac positions the window on the desktop. The selected [browser
profile](BrowserGettingStarted.md#windows-and-profiles) determines the website data and tab
list inside that window. The two apps switch workspaces independently.

## Tool catalogs

Each app answers `tools/catalog` from its own public `Action` definitions.
During the build, `HyprToolCatalog` writes the same data to
`Contents/Resources/HyprTools.json` before signing. Both XcodeGen projects
run this step, including the separate HyprTerm project. The catalog contains
no programs or socket addresses.

Only the external client assembles commands through
[tool discovery](Control.md#tool-discovery). The host, Lua and IPC servers
keep their own definitions and validate actions locally.
Tests with `HYPRMAC_TEST_SESSION` use private test sockets exclusively.
If the value is not a UUID, HyprMac and `hyprmacctl` exit with an error.
For discovery, they place fixture bundles in
`/private/tmp/hyprmac-<UUID>/Applications`. Without that directory, existing
tests use the client's built-in commands.

## Native desktops

AppKit reports [Space
changes](https://developer.apple.com/documentation/appkit/nsworkspace/activespacedidchangenotification)
and whether [displays have separate
Spaces](https://developer.apple.com/documentation/appkit/nsscreen/screenshaveseparatespaces).
[SkyLightSpaces](../../../Sources/HyprMacKit/SkyLightSpaces.swift) loads the private functions at
runtime. `SLSCopyManagedDisplaySpaces` returns desktops and `SLSCopySpacesForWindows` returns
Space membership for a window number. The references are the
[declarations](https://github.com/asmvik/yabai/blob/master/src/misc/extern.h) and [window
queries in yabai](https://github.com/asmvik/yabai/blob/master/src/window.c).

The integration is read-only. A test with [System Integrity Protection
(SIP)](GettingStarted.md#system-protection-and-permissions) enabled on macOS 26.6.2 returned
the current desktop and an ordered list of available desktops for each display. A minimized
AppKit window retained its Space ID. A window pinned to all desktops reported multiple IDs. The
API makes no guarantees about these observations.

[MissionControl](../../../Sources/HyprMacKit/MissionControl.swift) validates the responses. The
layout core receives display and desktop UUIDs as values. A new display configuration discards
in-flight AX queries from the old configuration and stops placement on affected displays. If
data is incomplete, HyprMac waits for another reconciliation pass.

## How a change flows through the system

1. A shortcut, Lua, the CLI, or MCP requests a workspace switch. All use the same [Command
   API](Control.md).
2. HyprMac updates the desktop state in a single serialized step. The layout core computes
   target rectangles for the available area.
3. The [reconciler](Synchronization.md) compares targets, observations, and operations in
   progress. It returns only the necessary changes.
4. The macOS integration applies them through IPC or Accessibility. Feedback reaches HyprMac as
   new events. A slow app must leave HyprMac free to process further input.
5. The [persistence layer](Persistence.md) saves the logical state. Intermediate animation
   frames leave the stored layout tree unchanged.

## Code boundaries

The layout core knows about window IDs, geometry, rules, and layout state. You can test it
without a running WindowServer. AppKit, Accessibility, IPC connections, and file access stay
outside this core.

All five apps use `HyprIPC` for transport and `HyprConfig` for Lua and keyboard
shortcuts. All except HyprTerm also watch for file changes. `HyprBrowserControl`
defines browser commands for HyprMac, HyprBrowser and the shared CLI.
`HyprAvatarControl` does the same for HyprAvatar. The
[session model and WebKit integration](HyprBrowser.md#modules) belong exclusively to the
browser.

## App languages

Each app uses the language selected for it in macOS unless its Lua file specifies a language.
HyprMac, HyprBrowser, HyprVoice and HyprAvatar share the language selection and string lookup logic in `HyprConfig`.
Each app bundles its own `Localizable.xcstrings` in its Xcode target. English is the
development and source language. Each call includes the English fallback text. Maintain all
five languages in the catalog, including strings from Swift packages.

The HyprTerm window prototype uses the same language selection and its own
catalog. The headless experiments need no catalog.
The CLI, MCP, commands, Lua keys, status data, and diagnostics remain language-independent.

## Implementation order

The first stage covers Dwindle and Master, custom virtual workspaces, persistence, floating
windows, rules, gaps, key bindings, optional focus follows mouse, and Lua with live reload. CLI
and MCP are part of the API from the start. A scrolling layout and plugin system will follow
later. Choosing an animation technique requires [measurements on real hardware](Animations.md)
first.
