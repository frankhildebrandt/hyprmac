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
The [dictionary](HyprVoice.md#personal-dictionary) combines personal entries and
Lua rules in the target app’s profile when dictation starts. Before sending hints
to a cloud speech provider, HyprVoice narrows the original set of approved
spellings to those still allowed. Invalid files suspend hints. The main actor
checks the target again before insertion. `FieldLock` asks the original field
itself when another window has the focus. If inserting needs the focus,
`FocusLoan` borrows it for a moment.
The dedicated IPC server accepts no audio or keys and never
returns transcripts or dictionary entries. Dictionary changes require
local confirmation. For optional shared Accessibility access, both apps check
the peer's audit token and code signature on the separate socket
`~/.hyprmac/voice/control.sock`. HyprMac alone keeps the AX objects. A single-use
identifier binds insertion to the captured field.

For [local diagnostics](HyprVoice.md#diagnosing-missing-text), `FieldDiagnostics`
collects the results of existing checks. With shared Accessibility access,
HyprMac includes these details in its replies on request. Unknown diagnostic
values leave the action's result intact. Only HyprVoice writes the last
100 attempts to a private JSON file.

For the [activation word](HyprVoice.md#activation-word), `ActivationListener` passes
the sound to the local speech process, which ends when it hears the word. Only
then does the dictation open its own microphone. `PhraseSounds` turns the spelling
into the sounds of the model. `SpeechPause` replaces the
release of the key.

A [mode](HyprVoice.md#modes-for-the-finished-text) edits the finished transcript
with Foundation Models, Translation or ChatGPT. HyprVoice fixes the available
models when dictation starts. After any failure, the spoken text remains.

HyprVoice checks the target app’s permission for [text before the cursor](HyprVoice.md#text-before-the-cursor)
separately. After a confirmed start it can request up to 500 UTF-16 units
once with the same identifier. HyprMac checks focus before and after the
range request. Older peers skip this step. The public socket never returns
field contents. A dictionary grant covers only the approved spelling.

[HyprTerm](HyprTerm.md) manages multiple windows in one process. Each window owns
a session with its own PTY and shell, even [in the background](HyprTerm.md#background-sessions).
Sessions end with the app. A [dedicated session service](HyprTerm.md#detaching-and-reattaching)
should keep them running in the future. The session picker and the browser’s
address bar share a search field and result rows in `HyprWindowing`. Each window
keeps its [appearance](HyprTerm.md#appearance-per-window) adjustments in memory.
Only `terminal.view.save` writes them to the app preferences.

[HyprAvatar](HyprAvatar.md) separates state and drawing. Swift checks every command
and owns the complete scene, including the last call of each prop. `HyprAvatarControl`
contains the commands, the scene with its limits and the MCP schema generated from
them. `HyprAvatarApp` manages the configuration, socket and window.

The stage in `AvatarStage/` uses [Three.js](https://threejs.org) in WebKit. It receives
the whole state after each change and can therefore be reloaded at any time. It loads
from the app bundle through its own URL scheme and has no access to the network or to
files. Swift prepares copies of slides and photos. [Add-ons](AvatarAddons.md) provide
figures, rooms, props and company designs. `AddonDesk` checks and copies them, and
their modules run in the same page under the same rules. The add-ons in
`AvatarStage/addons/` belong to the app: they lie in its bundle beside the page and go
through the same loader. Their IDs in `AddonManifest.bundled` are reserved.

Every picture follows from state and time alone. On a hard cut, the stage runs through
the time until everything is at rest without showing a picture of it. For a
[film](AvatarTalks.md#film), `Director` plays the talk through in advance with a film
clock. A second stage without a window draws and compresses the pictures, and
`FilmFile` puts them into the MP4 together with the sound. For a PDF, the same stage
only paints the cards, and `SlideDocument` lays their words invisibly over each page.

`TakeDesk` turns a [recording](HyprAvatar.md#recording-as-a-figure) into an ordinary figure.
`TakeCutter` writes a movie with the colours in its upper half and the mask from Vision in the lower
one. The generated add-on only holds this movie and the outline of the person. `src/presenter/`
in the stage draws it, so improvements also reach older recordings.

The [live camera](HyprAvatar.md#live-camera) is drawn in the same way. BetterCam sends colours and mask as H.264
through a Unix socket in the shared app group folder. `LiveCamera` passes the bytes on unchanged at
`avatar://stage/live`, and `src/movie/feed.mjs` decodes them with WebCodecs. The connection is also the
demand: BetterCam keeps the camera on for as long as it lasts. BetterCam checks the bundle ID, team and hardened
runtime of the receiver, so `scripts/build.sh` signs HyprAvatar with `Avatar/HyprAvatar.entitlements`.

For [Mirror Me](HyprAvatar.md#mirror-me), BetterCam finds the face by itself and sends one line of JSON with five
numbers for each picture through a second socket. It goes through `LiveCamera` as well, at `avatar://stage/face`.
`src/motion/mirror.mjs` turns it into the pose of the figure. Like the mouth shapes of the microphone, the movements
are not part of the state of the stage, which only says whether the mode is on.

Swift also fetches the optional [voice](AvatarTalks.md#voice) from Google Cloud, the
Gemini API or ElevenLabs. The keys stay in the keychain. [Own voices](AvatarTalks.md#own-voices) come through
the app server of Codex, which has its own sign-in. To [watch a project](HyprAvatar.md#watch-a-project),
Swift asks through `gh` and `acli`. The sign-ins stay there, and HyprAvatar only reads.

## Responsibilities

| Process | State it owns | macOS interface |
| --- | --- | --- |
| HyprMac | Workspaces, window assignments, layouts, intended focus | AppKit, Accessibility, display and input events |
| [HyprVoice](HyprVoice.md) | Dictation, app rules and delivery to the active text field | AppKit, SwiftUI, Speech, AVFoundation and Accessibility |
| [HyprBrowser](HyprBrowser.md) | Profiles, named windows, tabs, pins, and navigation | AppKit, SwiftUI, and WebKit |
| [HyprAvatar](HyprAvatar.md) | Scene, figure, camera, talk, notices, speech and your own lights | AppKit, WebKit with WebGL, AVFoundation and Speech |
| [HyprTerm](HyprTerm.md#the-first-native-window) | One temporary session per window. Tabs and splits are planned. | AppKit, SwiftUI and Ghostty with Metal |
| [HyprTerm session service](HyprTerm.md#detaching-and-reattaching) (planned) | Processes, terminal state, input and output | Pseudoterminals (PTYs) |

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
All five share the language selection and string lookup logic in `HyprConfig`.
Each app bundles its own `Localizable.xcstrings` in its Xcode target. English is the
development and source language. Each call includes the English fallback text. Maintain all
five languages in the catalog, including strings from Swift packages.

The CLI, MCP, commands, Lua keys, status data, and diagnostics remain language-independent.
