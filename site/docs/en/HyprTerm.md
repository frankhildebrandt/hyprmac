# HyprTerm

[System architecture](Architecture.md) · [Persistence](Persistence.md) · [Command API](Control.md)

HyprTerm is a terminal prototype for Apple Silicon running macOS 26 or later
with SIP enabled. You can build it separately. [HyprMac](GettingStarted.md),
[HyprBrowser](BrowserGettingStarted.md), [HyprVoice](HyprVoice.md) and
[HyprAvatar](HyprAvatar.md) run independently.

## Build and launch

Drag `HyprTerm.app` from the
[shared DMG](https://github.com/frankhildebrandt/hyprmac/releases/latest) to **Applications**.
LuaJIT is included. Find `terminal.lua` and `hyprmacctl` in `Extras`.
Use the app menu to [check for updates and enable daily checks](GettingStarted.md#updates-with-sparkle).
Finish your terminal sessions yourself before updating.

To build it separately, you need Xcode with the macOS 26 SDK, Swift 6.2 or later, XcodeGen and Metal.
Start at the root of the full [repository](https://github.com/frankhildebrandt/hyprmac).
The preparation script downloads the pinned versions of Zig and Ghostty,
verifies the archives and builds the terminal libraries.

```sh
cd Experiments/HyprTerm/NativeWindow
bash ../GhosttyMetal/prepare.sh
bash build.sh
```

From this directory, copy `.build/xcode/Build/Products/Release/HyprTerm.app`
to `/Applications/HyprTerm.app` and open it in **Applications**. The build
leaves installation and launch to you. For Lua, this build needs the Homebrew package
`luajit` at `/opt/homebrew/opt/luajit`. To build the optional shared CLI,
run `swift build -c release --product hyprmacctl` at the repository root.

## Windows and sessions

### The first native window

The [window prototype (German)](../../../Experiments/HyprTerm/NativeWindow/README.md)
connects an AppKit window to a shell through a pseudoterminal (PTY).
Ghostty draws the terminal using Metal. HyprTerm adjusts the cell grid
and the PTY when the window size or display scale changes.

When you drag the window edge, HyprTerm briefly keeps the previous view
on screen so full-screen programs like HyprKeepr can respond to the new
size. If the program uses synchronized output, HyprTerm waits for the
update to finish before showing the next frame. If the program omits the
end marker, HyprTerm releases the display after 250 milliseconds. Input
and terminal replies continue throughout.

Open more terminals with **File → New Window** or the
[optional HyprMac shortcut](Lua.md#hyprterm) **⌃⌥⌘↩**. All windows
belong to one app with a single Dock icon. Each new window gets keyboard
focus, its own shell and its own PTY. Other sessions keep running with
their existing appearance.

When HyprMac tiles the window, the terminal also uses the title bar area.
The three window controls disappear. The title bar returns when the window
floats or you pause or quit HyprMac. The outer window frame stays in place
and your shell keeps running.

Each new window starts your macOS account’s interactive login shell in
your home directory. The shell reads its usual startup files, such as
`~/.zprofile` and `~/.zshrc` for zsh. The local shortcuts come from the
[HyprTerm template](../../../Examples/terminal.lua) for `~/.config/hyprterm/config.lua`.
Each new window reads the file again.

### Background sessions

**⌘W** and the red close button close an idle shell immediately. You lose
any unsent text at the prompt. If jobs are running or suspended, a program
has replaced the shell with `exec`, or HyprTerm cannot determine the process
state, you have three options.

- **Keep Running in Background** removes the window from your desktop.
  The shell and its programs keep running. HyprTerm processes their output
  and pauses rendering and the background shader.
- **Cancel** leaves everything open.
- **End Session** may stop programs and discard unsaved work.

**File → Move to Background** also keeps an idle shell running.
Press **⌘P** or choose **File → Sessions…** to find open and hidden terminals.
The most recently used alternative comes first. Search by program, shell
working directory or number, such as `#3`. Use ↑ and ↓ and press Return,
or click a result. Escape closes the picker. The selected window receives
keyboard focus and displays the current output.

When all sessions are in the background, clicking the Dock icon opens the
picker without starting a shell. **⌃⌥⌘↩** still opens a new terminal.

**Sessions live in the running app.** When the shell exits and the PTY
closes, the entry disappears. **Quit HyprTerm** checks each session,
including hidden ones. **Keep Open** stops this process. Sessions that have
already ended stay closed. HyprTerm quits when the last session ends.
Restarting the app or the Mac cannot restore running processes.

HyprTerm uses its per-app language setting in macOS. To use German, put
`option("language", "de")` in `~/.config/hyprterm/config.lua` before launch.
The language option and the local shortcuts can share the same file.
The [CLI and MCP](Control.md#independent-ipc-servers) can ask HyprMac to open
a window or close the active HyprTerm window. An expanded SessionView and a separate
session service are planned.

### Launching tools

Add the programs you want to open directly to `~/.config/hyprterm/config.lua`.
With these examples, the **Tools** menu appears in the next window you open.
The programs and the selected directory must already exist.

```lua
tool("stats", { program = "btop" })
tool("notes", {
  program = "nvim",
  args = { "notes.md" },
  directory = "~/Documents",
  reuse = false,
})
bind("cmd+alt+b", "app.open_terminal_tool", "stats")
bind("cmd+alt+n", "app.open_terminal_tool", "notes")
```

- **⌘⌥B** opens `btop` in a dedicated terminal. Press it again to focus
  the same session, even in the background. HyprTerm matches the name
  `stats`. An instance of `btop` you started manually in a shell stays
  independent.
- **⌘⌥N** opens `notes.md` in `nvim` in a new window every time because
  `reuse = false`. **⌘P** can also find this window by the name `notes`.
  Use **⌘W** to move a running tool to the background. The session closes
  when the program exits.

For a system-wide shortcut, add the following line to **HyprMac** in
`~/.config/hyprmac/config.lua`. With tiling enabled, **⌃⌥⌘B** starts the
installed HyprTerm app if needed.

```lua
bind("ctrl+alt+cmd+b", "app.open_terminal_tool", "stats")
```

Use unique names of up to 64 characters. Use ASCII letters and digits.
After the first character you can also use `-`, `_` and `.`. HyprTerm looks
up program names in `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`,
`/bin`, `/usr/sbin` and `/sbin`. Use an absolute path or `~/` for custom
paths and for `directory`. The default directory is your home folder.
Each entry in `args` is one literal argument. No shell expansion occurs
and no text is sent to an existing terminal.

HyprTerm reads the definition again on each launch. Shortcuts come from
the configuration at the time the window opened. Assign each combination
only once and use different shortcuts for local and global bindings.
The [CLI and MCP](Control.md#independent-ipc-servers) can also open tools
without a key binding. Enable only entries you want to make available
this way. Project files such as `.hyprterm.lua` cannot affect these tools.

## Keyboard, mouse and clipboard

### Keyboard shortcuts in the terminal

HyprTerm passes **Ctrl** combinations and special keys to the foreground
program. **Shift+Tab** is distinct from **Tab** and **Ctrl+Y**. Programs
such as Claude Code can use the Kitty keyboard protocol or xterm's
`modifyOtherKeys` to distinguish **Return**, **Shift+Return**, and
**Ctrl+Return**. The program decides what each key does. When it turns
off the extended mode, the shell receives the usual control codes again.

Both **⌥** keys remain available for macOS text input, such as **@** and
**~** on a German keyboard. Pressing **⌥** with a letter therefore
doesn't send a Meta shortcut. HyprTerm passes Option through as a
modifier on arrow keys and Backspace.

The **⌘** shortcuts you bind in Lua belong to HyprTerm's menu bar.
**⌘C** copies a selection. **Ctrl+C** goes to the foreground program.

### Scrolling

Scroll with the mouse wheel or two fingers on the trackpad to read earlier
output. New lines leave your reading position in place until that part of
the history expires. Type or paste to follow live output again. Ghostty keeps
about 10,000 rows or 16 MiB per terminal state, whichever comes first, and
reclaims whole pages.

If a program enables mouse reporting, it receives wheel events at the pointer
position. On the alternate screen, it can request arrow keys for the wheel
instead. Hold **Shift** to scroll only the current screen's history without
sending input to the program.

### Mouse clicks

When a program enables mouse reporting, it receives left, middle and right
clicks. Depending on the mode it requests, it can also receive drags and
button releases. In [HyprKeepr](HyprKeepr.md#interface-and-keys), for example,
left-click a row to select it.

To select text, hold **Shift** before you press the left mouse button.
When mouse reporting is off or you are reading scrollback, select text as
usual without **Shift**. **⌘-click** still opens web links.

### Opening web links

Hold **⌘** and click an HTTP or HTTPS address. HyprTerm also recognizes links
across soft wraps and in scrollback. If the label of an OSC 8 link differs
from its destination, HyprTerm shows the address for confirmation before
opening it.

Each link opens in a new HyprBrowser window by default. HyprTerm starts
HyprBrowser from `/Applications` if needed. Set the destination for new
terminal windows in `~/.config/hyprterm/config.lua`. Project files cannot
override this setting.

```lua
option("link_target", "new_window")
```

| Value | Destination |
| --- | --- |
| `new_window` | A new window for each click. This also applies without a Lua setting. |
| `new_tab` | A new tab in the active profile of the most recently used window. If none is available, a window opens. |
| `window:Terminal` | A new tab in the **Terminal** window. HyprBrowser opens it if needed. You can substitute a different window name. |

A link never replaces an open tab or pin. HyprBrowser's `restore` setting
applies to closed named windows. T3 thread links still follow the
[local search rules](Control.md#browser-commands). Without a matching local
instance, HyprBrowser won't open the thread in the cloud.

### Copy and paste

With the [local template](Lua.md#hyprterm), shortcuts take effect in the
next window you open. Drag to select text, holding **Shift** if
[mouse reporting](#mouse-clicks) is on. Double-click to select a word
or triple-click to select the entire logical line.
**⌘C** copies the selection as plain text. HyprTerm joins lines wrapped
by the terminal and preserves explicit line breaks. With nothing selected,
the clipboard stays unchanged. **Ctrl+C** still interrupts the running
program if it handles the signal.

**⌘V** pastes text at the current input position. Both actions are also
available in the **Edit** menu. If the program enables bracketed paste,
it receives the text as a single paste. Otherwise, HyprTerm asks before
pasting line breaks because they can execute commands immediately.
This includes a single line ending in a line break. If the text and
its control sequences do not fit in the 1 MiB write buffer, HyprTerm
rejects the entire paste. Try a smaller selection or wait a moment.

## Appearance

### Appearance per window

Activate HyprTerm and choose **View** in the macOS menu bar.
**HyprTerm → Settings…** opens the last section you used.

- **Background** lets you choose an effect and set background and shader
  opacity independently. For a specific effect, adjust speed, scale and
  two other controls. Each shader keeps its own settings.
- **Colors** changes the text, base and cursor colors. **Automatic** makes
  the cursor follow the text color again. Colors explicitly set by the
  running program stay intact.
- **Font** offers the built-in JetBrains Mono and installed monospaced
  families at whole sizes from 8 to 48 points. The session keeps running.
  The shell receives the updated row and column counts.

Changes immediately affect **this window**. The preview uses fixed sample
text. **Save as Default** applies your adjustments to future windows.
Other open windows keep their settings. HyprTerm stores the default in
macOS app preferences and leaves your Lua file untouched. If you return
a control to its original Lua value before saving, new windows also pick
up later changes to that value in Lua. Project settings take precedence.

Choose **Restore → Load Saved Default** to discard local changes.
**Use Lua Settings** returns to the values read when this window opened.
Then choose **Save as Default** to go back to using only your personal Lua
file as the starting point for new windows.

You can set the font and colors in `~/.config/hyprterm/config.lua`.

```lua
option("font_family", "Menlo")
option("font_size", 18)
option("foreground_color", "#E2E6EF")
option("background_color", "#16181D")
option("cursor_color", "auto")
```

`"default"` selects the built-in font. The initial size is 16 points.
Colors use Display P3 `#RRGGBB`. The `cursor_color` setting also accepts
`"auto"`. These options are available only in the personal file.

### Background and opacity

For 80% background opacity and a 60% cloud blend, add these lines to
`~/.config/hyprterm/config.lua`. Open a new window to load your personal
settings.

```lua
option("background_opacity", 0.8)
option("background_shader", "hot-pink-clouds")
option("background_shader_opacity", 0.6)
```

Both values range from `0` to `1` (the default). `background_opacity`
controls the opacity of the background. `background_shader_opacity` blends
the effect with your selected base color. Text, the cursor and cells with explicit
colors stay unchanged. The default `"none"` gives you a solid background.
The [shader reference](HyprTermShaders.md) lists all effects, their Lua
controls and how to pick a random effect per window and project.

Animation pauses when the window is fully obscured. Turn on Reduce Motion
in macOS for a still image. If you set an option more than once, the last value
wins. Every value must be valid. Otherwise HyprTerm ignores the entire
configuration, including local shortcuts, and names the line and the reason in
the new window. You see this message once for each error.

### Project directories

A `.hyprterm.lua` file in a project directory applies to its subdirectories
as well. When you use `cd`, HyprTerm checks the shell's working directory.
The nearest file wins, even outside Git. This file gives you turquoise clouds
at 90% background opacity and keeps your personal cloud blend.

```lua
option("background_shader", "turquoise-clouds")
option("background_opacity", 0.9)
```

The project file accepts only literal background values in `option(...)` and
tables of numbers in `shader(...)`. Start each call on a new line.
HyprTerm never executes code from it. Invalid files, symbolic links and files
larger than 16 KiB leave your personal settings in effect. Change directories
to reload the file.

You can set directory rules for your Mac in your personal Lua file.

```lua
project("~/Code/Demo", { background_shader = "violet-clouds" })
project("~/Code/Demo/docs", { background_shader_opacity = 0.3 })
```

Use absolute paths or `~/`. More specific rules extend outer rules. A project
file overrides only the values it sets. When you leave a directory, the
settings for the new destination take effect.

## Control and security

All windows share the app’s IPC server. The CLI and MCP can use
the [shared Command API](Control.md#independent-ipc-servers) to request a
copy or paste. You confirm each external clipboard request in the active
window. The response contains no terminal or clipboard text.
[Appearance commands](Control.md#hyprterm-appearance) take effect directly.
Only `terminal.view.save` saves the default. The protocol, server
ownership and commands available while the UI is closed remain open
questions for the planned session service.

Terminal input can execute commands. Previews and output can expose secrets. Sending
input and reading content require separate permissions enforced by the server. A user ID
alone [cannot distinguish programs](Control.md#transport-and-results). Status reports,
search results, and logs exclude terminal content and environment variable values.
HyprTerm does not save previews. The CLI and MCP require the same confirmation when
data is at risk.

HyprTerm’s own Lua file will support live reload. Only explicit `bind(...)` calls register
global shortcuts. Without bindings, all keys remain free. The first window supports
German, English, French, Spanish, and Italian. The app uses its per-app macOS language
with English as the fallback. Lua can override the selection. Machine-readable formats
remain language-independent.

## Experiments

### What the experiments show

The three preliminary experiments ran without windows and used synthetic output.
In the first two experiments, the child process kept running when the client
was killed. A new client saw output written to the alternate screen while disconnected.
Both experiments tested resizing and returning to the normal screen.

- The [custom PTY server with libghostty-vt (German)](../../../Experiments/HyprTerm/GhosttyVT/README.md)
  handed a binary snapshot to a second instance of the same library version. The client
  could finish decoding both a UTF-8 character and a control sequence split across the handoff.
  All 100 numbered lines arrived in order. The child received exactly one reply to a cursor
  position query.
- With the [private tmux server (German)](../../../Experiments/HyprTerm/Tmux/README.md), a new
  tmux client read the updated screen through an additional PTY. The experiment left open
  whether every intermediate update reached the client.

The VT reattachment test measured time to verified text in the running process
and time to a marker received over a pipe for a new CLI client. The tmux
measurement ended at the client PTY. The different measurement paths and varying
system load prevent a reliable ranking.

In the third experiment with [Ghostty’s Metal renderer (German)](https://github.com/frankhildebrandt/hyprmac/blob/ea780c14eba6b2b24256740639076110faac3cd2/Experiments/HyprTerm/GhosttyMetal/README.md),
the driver killed the first client. A new client loaded the PTY server’s snapshot.
The child kept the same PID. The first GPU readback, including the cursor, matched
the reference pixel for pixel. A second Ghostty terminal produced the reference
by processing the same uninterrupted stream independently of the snapshot.

The child paused partway through a UTF-8 character or a control sequence. A separate
test verified that reattaching during continuous output preserved every byte in order.
The combination remains untested. Resizing from 120×40 to 80×24 cells succeeded.
The child received each test input and the reply to its cursor position query
exactly once.

The first client had already drawn a frame with the same renderer when the new
process started. Timing ended at GPU readback.

On the third run with a test window, Metal reported a presentation
timestamp for the initial frame after one redraw. The initial frame,
colored UTF-8 echo, and frame after resizing all matched the reference
pixel for pixel. The new VT view ran in the same process. The synthetic
PTY child kept its PID. The time from a physical keystroke to a visible
response on the display remains unmeasured.

### Requirements for a Metal handoff

The client requires a local patch to Ghostty’s
[internal renderer](Animations.md#limitations-and-alternatives). The patch is tied
to the tested revision of Ghostty vt-1.1.0. We need to verify the handoff again
when changing versions.

The preferred design still uses a dedicated session service with a pseudoterminal
(PTY) and libghostty-vt. tmux remains an alternative.

## Planned

### Detaching and reattaching

In the proposed design, each **session** has a stable ID. The service owns the shell and
its running programs, the PTY, the normal and alternate screens, scrollback, and parser
state. Here, a client is the UI that retrieves and displays this state.

1. On detach, the client loses permission to send input. The service keeps reading the PTY.
   Only the service answers terminal queries, even while a client is attached.
2. On attach, the service processes output, size changes, and snapshot creation in a
   single sequence. The snapshot captures the state up to that point. The service
   buffers subsequent changes.
3. The new client loads the snapshot, then applies buffered and live changes in order.
   Only the active client may send input. It never automatically retries unacknowledged
   input after a disconnect.

In the planned service, sessions are **persistent** by default. Closing a tab,
a window, or the app only detaches the view. The service and session keep running
until you end the session or the shell exits. An **ephemeral** session also ends
when you close its last view. Previews do not count as views.

If programs besides the shell are still running, HyprTerm should list them and ask for
confirmation before ending the session. The same applies if resetting an environment
would terminate processes. Without confirmation, the session keeps running. How the
service handles ephemeral sessions after an unexpected client disconnect remains open.

HyprTerm saves session metadata and window layouts separately from live terminal state.
At startup, the app checks saved IDs against the service. A snapshot transfers terminal
state to a new view. It cannot bring back a process that has exited. A session may be
lost if the service crashes. Restarting macOS ends local processes.

The VT experiment has only one active client. Concurrent readers, responsibility for
resizing, and buffer limits for slow clients remain open. We still need to decide how
the service starts and shuts down after the last session. Another open question is how
to handle different snapshot versions when an older service survives an app update.

### Windows and SessionView

In the planned UI, a **pane** displays one session. A tab arranges panes in splits,
and a window holds tabs. You can move a session out of a split into its own window
and back without changing its ID or restarting its processes.

You can open **SessionView** as an overlay or in a separate window. Both views share
the session list, search text, and selection. The list groups sessions by project and
worktree, showing each worktree’s branch, local changes, and running agents.

You can create, name, pin, attach, detach, and end sessions here. Search covers metadata
such as name, project, working directory, and worktree. A preview shows current output.
Activity and unread output indicators remain visible even with previews hidden.

### Lua environments and worktrees

The design calls for reusable Lua templates for named sessions, working directories,
startup commands, environment variables, windows, tabs, and splits. Each worktree
gets its own environment based on its template.

For example, the `dev` template opens a shell alongside a test run in each of two
worktrees, `login` and `sync`. Widening the shell in `login` leaves `sync` untouched.
Reopening `login` restores the adjusted split. HyprTerm starts only missing sessions
and skips startup commands in running sessions. You can explicitly restore the
template’s original layout.

HyprTerm should detect repositories and worktrees automatically, including
those created by T3 Code. You can create a worktree for a new or existing branch.
With a matching template, HyprTerm creates the environment automatically. Switching
worktrees leaves the other sessions running.

Before removal, HyprTerm checks the path, active sessions, local changes, untracked
and ignored files, and commits reachable only through that worktree. It stops if the
state is unclear and asks for confirmation if data could be lost. Automatic cleanup
is limited to worktrees HyprTerm can verify it created. The conditions for running
cleanup remain open.

### Coding agents

The plan calls for separate adapters for tools such as Codex and Claude Code.
HyprTerm uses hooks and events to associate a detected agent’s status with its
session, worktree, and repository. Without those signals, the status stays unknown.
SessionView shows pending approvals. You respond in the terminal. HyprTerm can
notify you when a task finishes.

T3 Code stays unchanged. Native task management and project controls across apps
are options for later.
