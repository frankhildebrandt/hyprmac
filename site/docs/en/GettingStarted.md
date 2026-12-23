# Try HyprMac

HyprMac 0.2 is an initial release you can run locally on Apple Silicon with macOS 26 or later.
It automatically arranges your app windows and keeps the familiar macOS window frames.

The [shared DMG on GitHub](https://github.com/frankhildebrandt/hyprmac/releases/latest)
includes HyprMac, [HyprBrowser](BrowserGettingStarted.md), [HyprTerm](HyprTerm.md) and the
dictation app [HyprVoice](HyprVoice.md). The stage [HyprAvatar](HyprAvatar.md) is only available
as a local build so far. Each app has its own build instructions. All five run independently,
read their own Lua file and work with `hyprmacctl`.

## System protection and permissions

You can leave [System Integrity Protection](https://support.apple.com/en-us/102149)
(SIP) enabled. It protects critical system files on your Mac from unauthorized changes.

The app needs **Accessibility** access. The optional [SCStream preview](#scstream-per-app)
also requires Screen Recording permission.

## Build and launch

Open the DMG, drag the apps you want to **Applications**, and launch them from there.
Each app includes LuaJIT. The `Extras` folder contains four Lua examples and
`hyprmacctl`. To use the CLI, copy it to a directory on your `PATH`. To check the
download, save the `.sha256` file in the same folder and run
`shasum -a 256 -c HyprMac-0.2.0-arm64.dmg.sha256`.

Without a configuration file, HyprMac starts with no global keyboard shortcuts.
The menu, CLI, and MCP remain available. Tiling starts paused on first launch.

### First launch

Click the pause icon in the menu bar to open the menu.
If you haven't granted access yet, choose **Open Accessibility Settings…**, add HyprMac,
and enable it. macOS may ask for permission again after a new local build.
When you choose **Start Tiling**, HyprMac arranges the windows it detects on all displays.
This can change their sizes and positions. When you pause or quit normally, HyprMac restores
any windows it minimized. Windows retain their most recent sizes and positions.

### Updates with Sparkle

Each official app checks its own GitHub update feed at launch. The check
sends no system profile. Choose **Check for Updates…** in the application
menu of HyprBrowser or HyprTerm, or under the menu bar icon of HyprMac or
HyprVoice. In HyprVoice, finish dictating first.

Enable **Check Daily for Updates** to run additional checks while the app
is open. This option starts off and persists separately for each app.
Each installation requires your approval. Finish running terminal sessions
before restarting HyprTerm.

[Sparkle](https://sparkle-project.org/documentation/) downloads the shared DMG
and replaces only the requesting app. Other apps, a separately copied CLI
and Lua files stay untouched. Local builds and test images skip update checks.
The [Command API](Control.md#app-updates) reports each running app’s status.

### Build HyprMac separately

This option requires Xcode with the macOS 26 SDK or later, Swift 6.2 or later, and XcodeGen.
For Lua, this standalone build uses the Homebrew package `luajit` at `/opt/homebrew/opt/luajit`.

If you don't have the source code locally yet, open Terminal and download the project.

```sh
git clone https://github.com/frankhildebrandt/hyprmac.git
cd hyprmac
```

Build and open the app from the project directory. The last command shows the current status.

```sh
bash scripts/build.sh
open .build/xcode/Build/Products/Release/HyprMac.app
.build/release/hyprmacctl desktop status
```

The build also produces `.build/HyprMac-arm64.zip` with the locally signed app, the CLI,
a sample configuration, this guide, and the [Lua manual](Lua.md). The bundled files open
locally in the extracted folder. If you build from the Git repository, links to other
chapters point to the corresponding commit on GitHub.

The build uses [Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)
to create the app icon from the vector layers in `App/AppIcon.icon`. It checks the asset
catalog and the ICNS file in the bundle. The menu bar icon still shows the current tiling state.

### Stable local signing

By default, `bash scripts/build.sh` signs the app and CLI ad hoc.
Choose your own Developer ID for a consistent signing identity.

```sh
security find-identity -v -p codesigning
mkdir -p ~/.config/hyprmac
printf '%s\n' 'Developer ID Application: NAME (TEAM)' > ~/.config/hyprmac/signing-identity
bash scripts/build.sh
bash scripts/check-signing.sh /Applications/HyprMac.app
```

The file contains only the certificate name. The key stays in Keychain.
`HYPRMAC_SIGN_IDENTITY` overrides your choice for a single build.
Use `HYPRMAC_SIGN_IDENTITY=- bash scripts/build.sh` for an ad hoc signed test build.
An invalid selection stops the build. The script signs for local use without a timestamp
or notarization.

The optional path in the verification command identifies a version already signed with
a Developer ID. HyprMac then also checks whether the new app meets the
[previous app's signing requirement](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements).
Omit the path the first time you switch from ad hoc signing to a Developer ID.
macOS may ask you to grant access again once.

### Accessibility after a local update

If `hyprmacctl desktop status` still shows `"trusted": false` even though access is enabled,
macOS may still expect the old local signature. Remove the existing entry in
**Privacy & Security → Accessibility** and add the app you're actually running.
If the old entry persists, you can [reset the permission decision for HyprMac](https://developer.apple.com/documentation/xcode/resetting-access-to-protected-resources-in-macos).

```sh
tccutil reset Accessibility de.frankhildebrandt.HyprMac
```

You'll need to grant access again. Add the installed app under Accessibility, enable it,
and check `trusted` again. Use `hyprmacctl desktop enable true` to enable tiling.

## Keyboard controls

You can start with two shortcuts of your own in the [Lua configuration](Lua.md).
For all the bindings in the table, use the [default configuration](../../../Examples/config.lua).
The DMG includes it as `Extras/config.lua`. In the ZIP it sits alongside the app. When starting from the repository
for the first time, this command copies the template only if the file doesn't already exist.

```sh
mkdir -p ~/.config/hyprmac
cp -n Examples/config.lua ~/.config/hyprmac/config.lua
```

In `Extras` or the extracted ZIP, replace `Examples/config.lua` with `config.lua`.
If you already have your own file, copy just the missing bindings from the template.

| Shortcut in the Lua template | Action |
| --- | --- |
| Ctrl + Option + Arrow | Focus a neighbor, including one on an adjacent display |
| Ctrl + Option + Shift + Arrow | Swap with a tile in the same workspace |
| Ctrl + Cmd + Arrow | Change width or height in 40-point increments |
| Ctrl + Cmd + Shift + Arrow | Move the window to the adjacent display and focus it |
| Ctrl + Option + 1 through 9 | Focus a workspace |
| Ctrl + Option + Shift + 1 through 9 | Move the window to a workspace |
| Ctrl + Option + Tab | Go to the next occupied workspace |
| Ctrl + Option + Shift + Tab | Go to the previous occupied workspace |
| Ctrl + Option + Space | Switch to the last workspace you used, even if it's empty |
| Ctrl + Option + F or T | Float the window or tile it again |
| Ctrl + Option + D or M | Select Dwindle or Master |
| Ctrl + Option + Return | Temporarily maximize or restore the window |
| Ctrl + Option + N | Focus the next window |
| Cmd + Ctrl + Option + → | Reveal or close the right edge of the desktop |

Right Arrow increases width and Left Arrow decreases it. Down Arrow increases height and
Up Arrow decreases it. HyprMac moves the shared edge on the right or at the bottom.
At the edge of the display, it uses the opposite edge. The Lua value `step` sets the
increment. When you move a window to another display, HyprMac drops it in the center
of the target area.

A temporarily maximized window fills the available area up to the outer gap.
Any exposed desktop edge stays visible. Other windows keep their positions behind it.
Press **Ctrl + Option + Return** again or focus another window in the same workspace
to restore the normal layout. The arrow keys use the original tile positions for this.
Each visible workspace can have its own maximized window. Editing the layout, hiding
or minimizing the window, leaving the workspace, or pausing also ends maximization.

HyprMac numbers the first automatic workspaces from left to right, skipping numbers
reserved in Lua. Without a display rule, a new name opens a workspace on the active
display. The menu offers the first four numbers and the existing workspaces on the
active desktops.

## Arrange windows

### Layouts

Dwindle and Master adjust their splits to accommodate confirmed minimum window sizes.
If the Master columns still don't fit side by side, the main window sits above the stack
until there's enough space again. Run `hyprmacctl desktop refresh` to restart measurement.
Check `atTarget` for each window in `hyprmacctl desktop status` for discrepancies.

### Resize a window

Drag a window edge or corner. HyprMac adjusts adjacent tiles and keeps the outer edges
fixed on the display. Dwindle moves the shared dividers in the tree. Master changes the
main window's width or height depending on the available space. In the stack, you can
adjust the heights of two adjacent rows. A corner can move two dividers at once.

While you drag, HyprMac directly resizes only neighbors on the
[allowlist](#direct-resizing-without-screen-recording) via AX. You retain control of the
window you're dragging. On release, HyprMac calculates the final layout using known
minimum sizes. Floating windows simply take on their new geometry.

`hyprmacctl window resize focused 8 38 900 700` uses the new global position and size
in points. For a specific tile, replace `focused` with its ID. Dragging the left or top
edge also requires changing `x` or `y` respectively. The MCP tool `window_resize` expects
`window`, `x`, `y`, `width`, and `height`. The CLI reports `window.resize` in the event history.

### Move a window with the mouse

Drag a window by its title bar. Drop it in the center of another tile to swap places.
Drop it at the edge to [insert it](Workspaces.md#direct-manipulation).
On another display, it joins the visible workspace there. A floating window stays floating.

### Tiling preview

When you move or enlarge a window, HyprMac highlights the future tile in the macOS accent
color. Light outlines show the new positions of affected neighbors. When you switch
displays, you can also see how the gap closes on the original display. The preview
disappears on release and requires no screen recording. The result may differ if an app
rejects a size for the first time.

The preview is on by default. Use `option("drag_preview", false)` to turn it off in Lua.
Until the next reload, control it with `hyprmacctl desktop preview true` or `false`.
The MCP tool is `desktop_preview` and its argument is `enabled`. This setting affects
only what you see. The [allowlist](#direct-resizing-without-screen-recording) for direct
resizing applies independently.

## Workspaces and desktops

### Switch between workspaces

**Next**, **Previous**, and **Last Used** stay on the active display and the current macOS
desktop. The menu shows the destination name for each action. **Next** and **Previous**
wrap around and skip empty workspaces. One floating window is enough to count.
HyprMac also skips workspaces where you've minimized all the windows yourself or
hidden the apps.

Use **Last Used** to toggle between the two most recent workspaces. If there's no destination,
the current workspace stays active. If you already have a configuration, you can add
these lines individually to `~/.config/hyprmac/config.lua`.

```lua
bind("ctrl+alt+tab", "workspace.next")
bind("ctrl+alt+shift+tab", "workspace.previous")
bind("ctrl+alt+space", "workspace.last")
```

The CLI commands are `hyprmacctl workspace next`, `hyprmacctl workspace previous`,
and `hyprmacctl workspace last`. Run `hyprmacctl desktop status` to see the
[destinations](Control.md#workspace-navigation) under `workspaceNavigation`.

### Assign workspaces to displays

Use `workspace(...)` in `~/.config/hyprmac/config.lua` to specify where a workspace
belongs. Use `rule(...)` to send newly detected windows there.

```lua
workspace("code", { monitor = "main", layout = "master" })
workspace("chat", { monitor = "portrait" })
rule("com.apple.Terminal", "code", false)
```

`main` is the main display. `portrait` selects the only display in portrait orientation.
For a specific display, copy its UUID from the keys of `displays` in
`hyprmacctl desktop status`. The UUID of a Mission Control desktop refers to a different target.

If the specified UUID is missing or there's no unique portrait display, the main display
takes over temporarily. HyprMac moves the workspace back as soon as it can identify the
target unambiguously again. The move waits during full screen or while the macOS desktop
is inactive.

New workspaces start in the background. The optional `layout` applies at creation and defaults
to `dwindle`. Existing layouts stay intact. `workspace(7, ...)` and `workspace("7", ...)`
refer to the same workspace. Each name can have only one rule.

Saving a changed rule can move the entire visible workspace. On the destination display,
use **Last Used** to return to the previous workspace. You can try the following
[commands](Control.md#workspace-rules) until the next successful reload or app restart.

```sh
hyprmacctl workspace set_rule chat portrait dwindle
hyprmacctl workspace focus chat
hyprmacctl desktop status
hyprmacctl workspace clear_rule chat
```

Removing the rule leaves the workspace and its windows where they are.

### Mission Control

Switch macOS desktops as usual with Mission Control. HyprMac keeps a separate layout state
for each desktop on each display. Switching HyprMac workspaces affects only the current
macOS desktop on that display. Run `hyprmacctl desktop status` to see the
[mapping](Workspaces.md#desktops-in-mission-control) under `nativeSpaces`.
For a visible desktop, `active` is true. For each window, `onActiveSpace` indicates
whether it belongs to one of the active desktops. An app hidden with ⌘H or Hide Others
also reports `hidden: true`. Its windows keep their place in the layout and free up
their space until you show the app again. Focus navigation skips them.

### Reveal desktop icons

In the Lua template, **⌘⌃⌥→** toggles a clear strip along the right edge of the main
display. HyprMac fits regular maximized, tiled, and floating windows it manages into
the reduced area. Other displays and native macOS full-screen Spaces stay unchanged.
App minimum sizes can also limit how much space is available.

When you enable this view, HyprMac reads Finder icon positions and sizes through
Accessibility. It reads no file names or contents. It adds half an icon width for labels
and limits the strip to one third of the work area. Without a usable measurement,
HyprMac reserves up to 144 points. Pausing or switching desktops or displays ends this view.

```lua
bind("cmd+ctrl+alt+right", "desktop.reveal", "toggle")
```

You can also use `option` for `alt`. The arrow keys are `left`, `right`, `up`, and `down`.
`hyprmacctl desktop reveal on` measures again, `off` closes the view, and `toggle`
switches between the two. MCP uses `desktop_reveal` with `mode`. In `desktop status`,
`desktopEdge` shows the current width.

## Animation per app

### Direct resizing without screen recording

The allowlist for direct resizing starts empty. It contains exact bundle IDs from
`desktop status`. Add only apps that respond quickly enough when you interactively
resize neighboring windows.

```lua
live_resize("com.example.editor")
```

This setting takes precedence over `stream()` for the same app and requires no screen
recording. `hyprmacctl animation live_resize com.example.editor true` and the MCP tool
`animation_live_resize` with `bundle` and `enabled` change the selection until the next
successful reload or restart. Use `false` to remove the entry. Any previously configured
stream rule then applies again. `desktop status` shows the allowlist under `liveResizeApps`
and the remaining stream selection under `stream.apps`.

### SCStream per app

By default, HyprMac moves all windows directly through Accessibility (AX).
If an app stutters during resizing, you can enable an animated preview for its tiled
windows. Use the exact bundle ID from `windows[].app` in `desktop status`.
Wildcards aren't supported.

```sh
ctl=.build/release/hyprmacctl
"$ctl" animation stream com.example.chat true
"$ctl" desktop status
"$ctl" animation stream com.example.chat false
```

In MCP, the command is `animation_stream` and accepts, for example,
`{"bundle":"com.example.chat","enabled":true}`. CLI and MCP selections last until the
next successful configuration reload or restart. To make a selection permanent, add
one line such as `stream("com.example.chat")` per app in `~/.config/hyprmac/config.lua`.
Remove the line to clear that selection on the next reload.

If `stream.permission = "denied"`, tiling continues directly through AX.
Choose **Open Screen Recording Settings…** in the menu or run `hyprmacctl app screen_permissions`
to open System Settings. Under **Privacy & Security → Screen & System Audio Recording**,
[add HyprMac and grant access](https://support.apple.com/en-us/guide/mac-help/mchld6aa7d23/mac).
Restart the app if macOS asks you to. Use **Rescan Windows** or
`hyprmacctl desktop refresh` to recreate the streams.

While tiling is active, HyprMac keeps the latest available frame in memory for each
matching window on visible workspaces. The app captures neither audio nor the pointer.
It saves no images to disk and sends no image data through the CLI or MCP.
During movement, Core Animation scales a still image. Video and text may briefly
freeze or appear distorted until the handoff. Gaps between the image and the real
window may briefly appear black.

Under `stream`, `desktop status` shows the selected apps (`apps`) and the last
permission check (`idle`, `granted`, `denied`). `active` counts running and starting
sources, `ready` counts those with a frame, and `failed` counts failed sources.
`panels` counts prepared display surfaces and `presenting` counts previews currently
on screen. `revealed` and `timeouts` count confirmed handoffs and timeouts since launch.
During the transition, `windows[].previewFrame` describes the visible preview and
`windows[].frame` the last observed frame of the real window.

## Startup and recovery

### Login and tiling

Choose **Open at Login** or run `hyprmacctl app login true` to register the installed
app as a login item through [SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice).
Run `hyprmacctl app login false` to remove the entry. The MCP tool `app_login` takes
a Boolean `enabled` argument. Check `login` with `hyprmacctl desktop status`.
If it reports `requiresApproval`, allow HyprMac under **General → Login Items & Extensions**.

On the next launch, HyprMac uses your last explicit tiling choice (`resumeTiling`).
Quitting preserves that choice. Pause before quitting to start paused next time.
Without Accessibility access, tiling stays off until you enable it again.

### Automatic recovery

While tiling is active, a second HyprMac process waits for the main process to exit.
It has no windows and reads no screen content. If a fault signal crashes the main process,
the second process takes over the last saved state and reactivates tiling. Pausing,
quitting normally, and using Force Quit don't trigger a restart.

Under `recovery`, `hyprmacctl desktop status` reports `armed` (ready), `cooldown`
(one minute of protection against restart loops), or `off` (disabled). If the app crashes
again within that minute, it stays closed. Start it manually in that case.
You may lose the most recent unsaved change.

## Configuration and control

### Lua

The [Lua manual](Lua.md) takes you from your first `config.lua` to
[custom keyboard shortcuts](Lua.md#keyboard-shortcuts-with-bind),
[options and animations](Lua.md#options-and-animations), and
[rules for new windows](Lua.md#window-rules).

Only `bind(...)` in `~/.config/hyprmac/config.lua` assigns global keyboard shortcuts.
HyprMac reloads the file when you save it. If a change is invalid, the previous
configuration stays active. See the menu and `configError` in `hyprmacctl desktop status`
for [troubleshooting](Lua.md#troubleshooting) hints.

### CLI and MCP

Menu actions, key bindings, and both external interfaces use the same
[commands](../../../Sources/HyprMacKit/Command.swift). The CLI returns results as JSON.

```sh
ctl=.build/release/hyprmacctl
"$ctl" --help
"$ctl" desktop enable true
"$ctl" desktop status
"$ctl" layout set master
"$ctl" layout ratio 0.6
"$ctl" window drop focused 300 200
"$ctl" window set_floating focused true
"$ctl" window move focused code
"$ctl" workspace focus code
"$ctl" events since 0
"$ctl" desktop enable false
```

For repeatable actions, use the window ID from `desktop status`. `layout ratio` sets
the root split in Dwindle or the master share to a value from 0.1 to 0.9.
The app may acknowledge a command before the animation starts. `windows[].atTarget`
shows the last geometry check with a tolerance of one point.
`desktop refresh` requests another check.

An MCP client launches `hyprmacctl` by its absolute path with the argument `mcp` over
stdio. This example assumes a client with an `mcpServers` configuration and an
installation in the Applications folder.

```json
{
  "mcpServers": {
    "hyprmac": {
      "command": "/Applications/HyprMac/hyprmacctl",
      "args": ["mcp"]
    }
  }
}
```

For example, `workspace_focus` expects `{"workspace":"code"}`.
`window_set_floating` accepts `{"window":"focused","floating":true}`.
The app must be running to execute commands. The local server handles one JSON-RPC
request per connection over `~/.hyprmac/control.sock`. Access to the directory and
socket is restricted to the user. Processes with the same user ID can control HyprMac.
Connect only trusted MCP clients. There's no network port or command to run arbitrary Lua code.

`events since 0` returns the last 256 events from the current process. Use the returned
cursor for subsequent queries. The log includes accepted actions, configuration changes,
and windows added or removed. Start again at 0 after a restart.
Persistent subscriptions remain on the roadmap.

## Limitations of this version

- Virtual workspaces use macOS minimization. Dock animations have their own timing.
  A window that refuses to minimize may stay visible. After a crash, you can reach
  minimized windows through the Dock.
- Mapping uses the display UUID, boot session, process, start time when available,
  and the private function `_AXUIElementGetWindow`. HyprMac skips windows without a
  reliable number. The app also uses private, read-only SkyLight functions.
  These may change with macOS updates. If the mapping is unclear, HyprMac waits
  before placing windows. Use `hyprmacctl desktop refresh` to read it again.
- HyprMac excludes full-screen Spaces, dialogs, and windows on multiple desktops
  from tiling. Apps with incomplete AX support may resist placement.
- `~/.hyprmac/state.json` contains the versioned desktop state. Layout preferences
  survive a system restart. HyprMac remaps windows and preserves unreadable state
  under a separate name.
- HyprMac uses AX directly when a frame is missing, windows are obscured or floating,
  or a window moves between displays. Speed depends on the target app. If the system
  runs its own animations, resizing and movement may happen in sequence.
- The [adaptive mask](../../../Experiments/WindowAnimation/AdaptiveParking.md) for parked
  windows remains experimental. Special workspaces, custom Lua plugins, and
  programmable event handlers are planned for later stages.

## Development

### Verification

#### Without windows

Building, running Swift tests, and checking formatting leave the desktop unchanged.

```sh
swift build
swift test
xcrun swift-format lint --strict --recursive Sources Tests App Package.swift
bash scripts/build.sh
```

#### With visible test windows

**Before each run on a shared Mac, get permission from the person at the computer.**
Even isolated helper windows can cover work in progress and take focus.

`python3 scripts/test-app.py` uses a temporary directory, a dedicated app process, and
a separate helper process. The test limits window management to the helper's PID and
registers no global key bindings. The app process needs Accessibility access.
The test checks tiling, workspace switching, live reload, restarting with open windows,
events, MCP, and preservation of externally minimized windows. For Master, it uses
windows with minimum widths of 35 and 75 percent of the work area and checks the
switch between a stack and columns.

With `python3 scripts/test-app.py --workspaces`, the helper opens two windows on the
main display. The test distributes them across two workspaces, switches via CLI and MCP,
and checks destination names, focus, minimization, and the return trip through an empty
workspace. It sends no keystrokes.

`python3 scripts/test-app.py --workspace-rules` requires at least two active displays.
The test opens two helper windows per display, moves a visible workspace via Lua reload,
and checks history, manual layout, minimization, and the return trip via CLI and MCP.
The test configuration lives in the temporary directory.

With `python3 scripts/test-app.py --keyboard`, the helper opens two windows per display.
The test uses CLI and MCP to check focus changes, maximization and restoration, swapping,
resizing, and, with multiple displays arranged side by side, moving between displays.
It sends no global keystrokes.

Use `python3 scripts/test-app.py --recovery` to trigger a real crash of the isolated
app process via SIGTRAP. The test checks recovery, the one-minute safeguard, pausing,
and quitting. macOS may create a diagnostic report for the test app.

With `python3 scripts/test-app.py --gestures`, the private session holds a test gesture
between two signals. Only the helper process changes the test window being dragged.
The test compares the preview with the final sizes and checks toggling via CLI and MCP
and direct adjustment with and without an allowlist.
`python3 scripts/test-app.py --gesture-displays` checks moves between displays with
two windows per display. Neither test sends global mouse events.

Use `python3 scripts/test-app.py --drops` to test moving windows with two dedicated
test windows per display. The test also compares native desktops with MCP output.
If the main display has multiple desktops, it checks pinning and unpinning a test window.

Two separate runs test previews using only the helper's windows.
`python3 scripts/test-app.py --stream` checks handoff, direction reversal, and disabling
the preview. If permission is missing, it checks direct AX placement.
`python3 scripts/test-app.py --stream-displays` requires permission and opens two test
windows per display.

### Build the shared DMG

Build from the repository root on Apple Silicon with macOS 26 or later.
You need Xcode, XcodeGen, Python 3.9 or later and the Homebrew package `luajit`.
The first build downloads Sparkle 2.11.0 and the dependencies for HyprTerm and
HyprVoice. The scripts verify the Sparkle archive using SHA-256.
The local test creates an ad hoc signed image with the suffix `-local`.
The optional package test mounts it read-only and runs only the four Lua
interpreters. Only use this test with your own build.

```sh
python3 scripts/dmg --local
HYPRMAC_TEST_DMG="$PWD/.build/HyprMac-0.2.0-arm64-local.dmg" swift test --filter theSuiteInstallsFourIndependentAppsWithTheirOwnLuaInterpreters
```

For distribution, select a **Developer ID Application** identity as described
in [Stable local signing](#stable-local-signing). The script reads
`HYPRMAC_SIGN_IDENTITY` or `~/.config/hyprmac/signing-identity`. Create the
Keychain profile once. Replace `ACCOUNT` and `TEAMID` with your Apple Account
and team ID. Enter the app-specific password only at the hidden prompt. Skip
the first line if the profile already exists.

```sh
xcrun notarytool store-credentials HyprMac --apple-id ACCOUNT --team-id TEAMID
python3 scripts/dmg --release HyprMac
python3 scripts/dmg --verify .build/HyprMac-0.2.0-arm64.dmg
```

The private Sparkle key for account `de.frankhildebrandt.HyprMac.updates`
must also be in the local Keychain. Before signing, the script checks that
the public key matches `scripts/dmg/updates.py`. Keep the key available for
future releases. For your own distribution, use your own
[Sparkle keys](https://sparkle-project.org/documentation/) and feed URLs.

A release requires a clean Git checkout. The script exports `HEAD`, rebuilds
the four apps and signs all executables with the hardened runtime and secure
timestamps. It then signs the DMG and sends only that image to
[Apple for notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
After acceptance, it staples the ticket, checks the image and apps with Gatekeeper
and writes the `.sha256` file for the final DMG in `.build`. If interrupted after
submission, the pending image remains at the printed path and the submission ID
appears in the output. Use `--verify` to repeat verification without another
upload.

After stapling, the script uses Sparkle to sign the final DMG bytes and
each of the four XML feeds. Each feed contains the matching app’s bundle ID
and build number. For future releases, increment `CURRENT_PROJECT_VERSION`
for each updated app and choose a new DMG version. Publish the DMG, checksum,
`HyprMac.xml`, `HyprBrowser.xml`, `HyprTerm.xml` and `HyprVoice.xml` together
as the latest stable GitHub release under the matching tag, such as `v0.2.0`.
Keep the file names and signed contents unchanged.
