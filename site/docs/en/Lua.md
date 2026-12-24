# Lua configuration

Lua is the language you use to configure HyprMac. Two lines let you switch between **Master**
and **Dwindle** from the keyboard. The Lua examples work individually or in sequence in a new
file.

Already have a configuration? Jump to [options](#options-and-animations),
[window rules](#window-rules), or the [command reference](#commands-for-bind).

HyprBrowser keeps
[window defaults and local shortcuts](BrowserInteraction.md#configuration-and-startup) in
`~/.config/hyprbrowser/config.lua`. To start the browser from HyprMac with a keystroke, use a
[global HyprMac shortcut](#hyprbrowser).

[HyprVoice](HyprVoice.md#rules-by-app) loads the language, model and
replacements from `~/.config/hyprvoice/config.lua`. Put `bind("rightalt", "voice.hold")`
in that file too. Only HyprVoice handles releasing the key.
Add to the [personal dictionary](HyprVoice.md#personal-dictionary) there
with `word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})`.
Replace `"*"` with an exact bundle ID to limit the scope. Without variants,
use `word("com.apple.mail", "GitHub")`. Only an explicit fourth argument
`{cloud=true}` lets the selected cloud speech provider receive the spelling
even if you never say it. Variants and `replace` rules stay local.

Use `option("context", "off")` to skip [text before the cursor](HyprVoice.md#text-before-the-cursor).
The default is `"local"` for vocabulary hints in Apple Dictation. Only
per-app rules such as `app("com.example.editor", {context="cloud"})` can
authorize sharing the excerpt with the selected cloud speech provider.
A rule saved in Settings for this app takes precedence.

With `model = "openai-live"`, audio streams to the paid OpenAI API as you
speak. `groq-whisper-large-v3` and `groq-whisper-large-v3-turbo` send
the finished recording to Groq when you release the key.
See [models and privacy](HyprVoice.md#models-and-privacy) for per-app examples.

The terminal program [HyprKeepr](HyprKeepr.md#configuration) reads
`~/.config/hyprkeepr/config.lua`.

## Initial setup

HyprMac reads `~/.config/hyprmac/config.lua` at startup and when you save it. The tilde stands
for your home folder. You can edit the file in any text editor. Without your own bindings, all
global keyboard shortcuts remain free.

### 1. Open the file

The apps in the DMG include LuaJIT. For a standalone build, install it with `brew install luajit`.
Then open the file in Terminal.

```sh
mkdir -p ~/.config/hyprmac
nano ~/.config/hyprmac/config.lua
```

### 2. Set up two shortcuts

Insert these lines. Skip this step if you already use the
[default bindings](GettingStarted.md#keyboard-controls). The template already contains both
shortcuts. Each combination may appear only once.

```lua
bind("ctrl+alt+m", "layout.set", "master")
bind("ctrl+alt+d", "layout.set", "dwindle")
```

In Nano, save with **Ctrl + O**, confirm with **Return**, and exit the editor with **Ctrl + X**.
HyprMac reloads the changes automatically.

### 3. Try switching layouts

Choose **Start Tiling** in the menu bar if HyprMac is still paused. The app needs
[Accessibility access](GettingStarted.md#build-and-launch) for this. HyprMac will arrange
windows on all displays.

Open three regular windows on the same workspace. Press **Control + Option + M** (**⌃⌥M**) to
give one window the main column and stack the others beside it. With **⌃⌥D**, Dwindle divides
the area into tiles again. A checkmark in the menu shows the selected layout even with just one
window.

## Keyboard shortcuts with bind

`bind` takes the key combination first, followed by the command name and the values for that
command. HyprMac records the binding when loading the file. It executes the action only when you
press the keys.

```lua
bind("ctrl+alt+return", "window.maximize", "focused", "toggle")
```

- `"ctrl+alt+return"` means **Control + Option + Return**.
- `"window.maximize"` temporarily maximizes a window.
- `"focused"` refers to the window with focus when you press the keys.
- `"toggle"` switches between a maximized window and the previous layout. Use `"on"` or `"off"`
  to set the state explicitly.

### Which keys can I use?

Join the names with `+` without spaces. The main key goes last. Use at least one of the
modifiers `ctrl`, `alt`, or `cmd` and use each modifier at most once.

| Mac key | Lua name |
| --- | --- |
| ⌃ Control | `ctrl` |
| ⌥ Option | `alt` or `option` |
| ⌘ Command | `cmd` |
| ⇧ Shift | `shift`, only with another modifier |
| Letters and digits | `a` through `z`, `0` through `9` |
| Arrows | `left`, `right`, `up`, `down` |
| Paging | `pageup`, `pagedown` |
| Return, Tab, Space | `return`, `tab`, `space` |

Letters use **US keyboard positions**. On a German QWERTZ keyboard, `y` matches the key labeled
**Z**. Capitalization doesn't add Shift. `ctrl+alt+m` and `Option+Ctrl+M` refer to the same
combination.

### Float a window

Use **⌃⌥F** to float the current window so you can position it freely. Use **⌃⌥T** to put it
back in the layout.

```lua
bind("ctrl+alt+f", "window.set_floating", "focused", true)
bind("ctrl+alt+t", "window.set_floating", "focused", false)
```

### Bind nine workspaces with a loop

```lua
local mod = "ctrl+alt+"

for i = 1, 9 do
  bind(mod .. i, "workspace.focus", i)
  bind(mod .. "shift+" .. i, "window.move", "focused", i)
end
```

`local mod` stores the common shortcut prefix in a variable. `..` appends text or numbers. The
loop creates 18 bindings. **⌃⌥⇧3** sends the focused window to workspace 3. **⌃⌥3** switches
there. If you already use the template, replace its number loop.

## Options and animations

`option` sets one option at a time. Put text in quotes. Write numbers and the switches `true`
(on) and `false` (off) directly. `--` starts a comment that runs to the end of the line.

```lua
option("gap", 12) -- 12 points between tiles
option("focus_mouse", true)
option("drag_preview", true)
```

These defaults apply to any options you omit.

| Option and default | Effect |
| --- | --- |
| `language` · macOS | Interface language, for example `option("language", "fr")` for French. |
| `gap` · `8` | Gap between tiles and along the edge, from 0 to 128 points. |
| `focus_mouse` · `false` | Activate the window under the pointer as soon as you move the mouse over it. |
| `drag_preview` · `true` | Show outlines of future tiles when moving or enlarging a window. |
| `move_ms` · `180` | Only the position changes. |
| `resize_ms` · `250` | Only the size changes. |
| `layout_ms` · `300` | Position and size change together. |

The three durations are whole milliseconds from `0` to `2000`. A value of `0` disables the
corresponding animation. For immediate changes, set all three to `0`. If you set the same option
multiple times, the last value wins. Every individual value must be valid.

### Interface language

By default, the app uses the language selected for it in macOS. To use French, open the
app's `config.lua` and add `option("language", "fr")`. Supported values are `de` (German),
`en` (English), `fr` (French), `es` (Spanish), and `it` (Italian). Without a Lua override,
macOS picks the first supported language in your list. The app falls back to English
if none of your preferred languages are supported or if an individual translation is missing.

Menus and views switch languages when you save the file. If a value is invalid, the last
valid configuration stays active. Remove the line to return to the macOS language setting.
Other apps are unaffected.

### Shorter movements at a steady speed

```lua
option("move_ms", 100)
option("resize_ms", 120)
option("layout_ms", 160)
bezier(0, 0, 1, 1)
```

`bezier(x1, y1, x2, y2)` determines how fast movement progresses within this time. The two x
values represent time and the y values represent progress. All four range from `0` to `1`. The
curve above moves windows at a steady speed. Use `bezier(0.25, 0.1, 0.25, 1)` to restore the
default curve.

## Workspaces and displays

A workspace is a group of windows. Use `workspace` to select the display for the whole group.
The following example places `code` on the main display and `chat` on a portrait display. Use
**⌃⌥C** and **⌃⌥H** to bring each one to the front.

```lua
workspace("code", { monitor = "main", layout = "master" })
workspace("chat", { monitor = "portrait" })

bind("ctrl+alt+c", "workspace.focus", "code")
bind("ctrl+alt+h", "workspace.focus", "chat")
```

The first value is the **name**. It can be a number or text of up to 256 bytes. `7` and `"7"`
refer to the same workspace. Each name allows one declaration. Use the braces to choose
a display and optionally a layout and fixed app positions.

- **`monitor`** is required. `"main"` selects the main display and `"portrait"` selects the only
  portrait display. For a specific device, copy a key from `displays` in
  [`desktop status`](#troubleshooting) and put it in quotes. The identifiers under
  `nativeSpaces` refer to macOS desktops and cannot be used here.
- **`layout`** is optional. New workspaces start in the background. The default is `"dwindle"`.
  For a main column, choose `"master"`. An existing workspace retains its current layout. Change
  it with `layout.set` or in the menu.
- **`apps`** defines rows for Dwindle. Without this list, Dwindle splits the focused tile
  as usual.
- **`weights`** assigns a relative weight to each row in `apps`. Occupied rows have equal
  heights by default.

If the selected display is missing or `"portrait"` matches multiple displays, the main display
takes over. The workspace moves back when the target is unambiguous again. Saving a changed rule
can also **move a visible workspace along with all its windows**. Removing the rule leaves the
group where it is.

### Fixed app positions

To keep one app at the top of workspace 6, another in the middle and two side by side
at the bottom, replace these four sample identifiers with the bundle IDs from
`windows[].app` in [status](#troubleshooting).

```lua
rule("com.example.a", "", true, "Popup")
workspace(6, {
  monitor = "portrait",
  apps = {
    "com.example.a",
    "com.example.b",
    {"com.example.c", "com.example.d"}
  },
  weights = {37, 37, 26}
})
```

Each entry in `apps` starts a row. A nested list splits the row from left to right.
Close the app on the bottom left and its neighbor uses the full width. Reopen it and
it returns to the left. Empty rows disappear. HyprMac never launches these apps.

The list replaces individual `rule` assignments. Put exceptions first. Here a window
with `Popup` in its title floats on its current workspace. The first matching window
of each app gets its vacant position on workspace 6. Other windows follow the remaining
[window rules](#window-rules). Reloading leaves known windows on other workspaces in place.

Use each bundle ID only once across all workspace app lists. Lists and rows must be nonempty
and have consecutive entries. If you specify `weights`, supply one positive, finite number
per row. The total need not be 100. Invalid input leaves the last valid configuration active.
See [Workspaces](Workspaces.md#fixed-app-positions) for extra windows, resizing and switching
layouts.

## Window rules

Use `rule` to decide where a **newly detected window** belongs and whether HyprMac tiles it. The
bundle ID uniquely identifies an app. With tiling active, find it in [status](#troubleshooting)
under `windows[].app`. Copy it exactly, including capitalization.

```lua
rule("com.apple.Terminal", "", true, "SSH")
rule("com.apple.Terminal", "code", false)
```

HyprMac reads the rules from top to bottom. **The first match wins.** That's why the exception
comes before the general rule.

1. If the window title contains `SSH` when detected, the Terminal window stays on the current
   workspace (`""`) and floats freely (`true`). The title match is case-sensitive and looks for
   a literal substring.
2. All other new Terminal windows are tiled (`false`) on `code`. The fourth argument is absent
   here, so the title doesn't matter. With the shortcut from the previous section, press **⌃⌥C**
   to go there.

If the title changes only after opening, it's too late for the exception. Reloading also leaves
known windows in place. Test a changed rule with a **new window**. If the target is on an
inactive macOS desktop, the window stays on the current workspace. The choice between floating
and tiled still applies.

Some programs have no bundle ID, such as the Android Emulator. Status then shows `app: ""`.
Leave the identifier empty and specify part of the title:

```lua
rule("", "", true, "Android Emulator")
```

An empty identifier only matches windows **without a bundle ID**. The title is required here.
Without it, HyprMac rejects the configuration.

## Per-app preview

If an app responds quickly when you drag a divider, HyprMac can resize its window directly
during the drag. For slower apps, there's a still image preview. Replace the sample identifiers
with the corresponding bundle IDs from `windows[].app`.

```lua
live_resize("com.example.editor")
stream("com.example.chat")
```

- `live_resize` adjusts neighboring windows while you drag. Accessibility access is sufficient.
- `stream` also needs [Screen Recording permission](GettingStarted.md#scstream-per-app). With
  tiling active, HyprMac keeps an image in memory for matching visible tiles. If permission is
  denied or all three animation durations are zero, HyprMac operates without this preview.

Both lists start empty. They accept exact IDs without wildcards. If an app appears in both
lists, `live_resize` takes precedence. Remove the corresponding line to undo the setting when
you save.

## Actions for the search

Use `action` to give one or more commands a name. The action then appears in the
[global search](GettingStarted.md#global-search), even without a shortcut of its own.

```lua
bind("ctrl+alt+cmd+p", "launcher.show")

action("Morning", function()
  run("workspace.focus", 1)
  for _, app in ipairs({"com.apple.mail", "com.apple.iCal"}) do
    run("app.open", app)
  end
end)

action("Calendar", "app.open", "com.apple.iCal")
bind("ctrl+alt+cmd+k", "action.run", "Calendar")
```

- Inside the function, each `run` starts one [command](#commands-for-bind) with its values.
  HyprMac runs them in order and stops at the first error. Some commands, such as `app.open`,
  only confirm that they were accepted. The next command doesn't wait for the app to open.
- For a single command, the short form shown for `Calendar` is enough.
- `action.run` starts an action from a shortcut, the CLI, or MCP.
- Each name must be unique. An action can't start another action.

HyprMac calls the function while loading the file and remembers its commands, so you see typos
right away. The function can't query the state at the time you start it, such as which window is
open.

## Commands for bind

Each example shows the command name and all arguments. Place them after the key in `bind`. For
example, this binds **⌃⌥←** to the first command in the table.

```lua
bind("ctrl+alt+left", "window.focus", "left")
```

### Windows

You can replace `"focused"` with a window ID from `windows[].id`. For a permanent binding,
`"focused"` usually makes more sense because the ID changes when you reopen the window.
Directions are `"left"`, `"right"`, `"up"`, and `"down"`.

| Command with sample values | Effect |
| --- | --- |
| `"window.focus", "left"` | Focus the neighbor on the left. You can also use `"next"` or a window ID. |
| `"window.activate", "4711-1766500000-42"` | Bring any open window forward by its ID, even if it's minimized or tiling is paused. |
| `"window.swap", "focused", "up"` | Swap with the tile above. |
| `"window.move_monitor", "focused", "right"` | Move to the display on the right and follow the window. |
| `"window.move", "focused", "code"` | Move to workspace `code`. |
| `"window.maximize", "focused", "toggle"` | Temporarily maximize. You can also use `"on"` and `"off"`. |
| `"window.set_floating", "focused", true` | Float the window. Use `false` to tile it again. |
| `"window.resize_step", "focused", "down", 40` | Increase height by 40 points. Use whole increments of at least 2. Right and down increase size, left and up decrease it. |
| `"window.drop", "focused", 600, 400` | Drop at point `x, y` as if dragging with the mouse. |
| `"window.resize", "focused", 80, 60, 900, 600` | Specify the target frame as `x, y, Breite, Höhe`. Width and height must be positive. |

Coordinates are points measured from the top left corner of the main display. The x value
increases to the right and y increases downward. On other displays, values can be negative.

### Workspaces and layouts

| Command with sample values | Effect |
| --- | --- |
| `"workspace.focus", "code"` | Switch to `code` and create it if needed. |
| `"workspace.next"` | Switch to the next occupied workspace. |
| `"workspace.previous"` | Switch to the previous occupied workspace. |
| `"workspace.last"` | Return to the last workspace you left, even if it's empty. |
| `"workspace.set_rule", "code", "main", "master"` | Temporarily set the display and initial layout. All three values are required. |
| `"workspace.clear_rule", "code"` | Temporarily remove the display binding and fixed app positions. |
| `"workspace.set_apps", "code", "2:com.example.a,com.example.b+com.example.c"` | Replace the app rows of an existing workspace rule until reload. Commas separate rows and plus signs separate apps. The first row here is twice as tall. |
| `"workspace.clear_apps", "code"` | Temporarily remove just the fixed app positions. |
| `"layout.set", "master"` | Select `"master"` or `"dwindle"` on the active workspace. |
| `"layout.ratio", 0.65` | Set the share of the main column or first Dwindle split to 65%. Allowed values range from `0.1` to `0.9`. |

`next`, `previous`, and `last` stay on the active display and its current macOS desktop. Calling
`workspace.focus` with the argument `"last"` opens a workspace named `last`.

### Desktop and preview

| Command with sample values | Effect |
| --- | --- |
| `"desktop.reveal", "toggle"` | Reveal or close the right edge for desktop icons. You can also use `"on"` and `"off"`. |
| `"desktop.preview", false` | Hide outlines while dragging. `true` shows them. |
| `"desktop.refresh"` | Rescan windows. |
| `"desktop.enable", false` | Pause tiling. This releases all shortcuts. To resume, choose **Start Tiling** in the menu or run `hyprmacctl desktop enable true` via the CLI. |
| `"animation.live_resize", "com.example.editor", true` | Enable direct resizing for this app. Use `false` to disable it. |
| `"animation.stream", "com.example.chat", true` | Enable the still image preview for this app. Use `false` to disable it. |

`desktop.preview`, both `animation` commands, and temporary display rules apply until the next
successful file reload or restart. For permanent changes, use the declarations above.

### App and diagnostics

| Command with sample values | Effect |
| --- | --- |
| `"launcher.show"` | Open or close the [global search](GettingStarted.md#global-search). |
| `"launcher.list"` | List the search entries and their commands. |
| `"action.run", "Calendar"` | Run a [named action](#actions-for-the-search). |
| `"app.open", "com.apple.mail"` | Open an installed app by its bundle ID or bring it forward. |
| `"config.reload"` | Reload the configuration immediately. |
| `"app.login", true` | Open at login. Use `false` to disable it again. |
| `"voice.status"` | Read dictation status without audio or text. |
| `"voice.start"` | Request dictation in HyprVoice and confirm in the overlay. |
| `"voice.stop"` | Request completion and insertion and confirm in the overlay. |
| `"voice.cancel"` | Discard dictation or dismiss a request. |
| `"voice.copy"` | Confirm copying locally in the overlay. |
| `"voice.settings"` | Open the running dictation app’s settings. |
| `"voice.dictionary"` | Open the dictionary locally. |
| `"voice.context", "com.example.editor", "local"` | Request a field context rule for one app with local confirmation. Other values are `"off"`, `"cloud"`, and `"lua"`. |
| `"voice.word.set", "*", "HyprVoice", '["Hyper Voice"]', "local"` | Propose a personal entry for local confirmation. |
| `"voice.word.favorite", "*", "HyprVoice", "on"` | Request favorite status. Use `"off"` to remove it. |
| `"voice.reset_usage"` | Request a reset of all word counts with local confirmation. |
| `"voice.word.remove", "*", "HyprVoice"` | Request removal of the personal entry. |
| `"voice.chatgpt"` | Open ChatGPT settings. Start sign-in there yourself. |
| `"voice.preference", "model", "whisper-base"` | Request Whisper Base until you quit or return to Lua. |
| `"voice.reset"` | Request a return to the current Lua configuration. |
| `"voice.download", "parakeet"` | Request a Parakeet download. |
| `"voice.cancel_download"` | Request cancellation of a model download in progress. |
| `"voice.reload"` | Reload the HyprVoice configuration. |
| `"voice.update.status"` | Read HyprVoice update settings. |
| `"voice.update.check"` | Check for HyprVoice updates manually. |
| `"voice.update.automatic", true` | Check HyprVoice daily. Use `false` to disable daily checks. |
| `"voice.quit"` | Quit HyprVoice when idle. |
| `"app.new_terminal"` | Open a new HyprTerm window with its own shell. |
| `"app.open_terminal_tool", "stats"` | Launch or restore the tool defined in HyprTerm. |
| `"app.close_terminal"` | Close the active HyprTerm window. HyprTerm asks for confirmation if jobs are running. |
| `"terminal.scroll", "-20"` | Scroll the focused terminal back 20 rows. You can also use `"top"` or `"bottom"`. |
| `"terminal.session.show"` | Open the session picker. |
| `"terminal.session.background"` | Move the focused terminal to the background. |
| `"terminal.update.status"` | Read HyprTerm update settings. |
| `"terminal.update.check"` | Check for HyprTerm updates manually. |
| `"terminal.update.automatic", true` | Check HyprTerm daily. Use `false` to disable daily checks. |
| `"terminal.session.list"` | List session IDs, numbers and states. |
| `"terminal.session.activate", "67f69cba-f38b-443e-9573-134b4bfe8362"` | Focus a session by its current ID. |
| `"terminal.copy"` | Ask to copy the selection in the active HyprTerm window. |
| `"terminal.paste"` | Ask to paste text in the active HyprTerm window. |
| `"terminal.view.open", "background"` | Open appearance settings for the active window. Sections are `"background"`, `"colors"` and `"font"`. |
| `"terminal.view.set", "font_size", "18"` | Change the font size in this window only. |
| `"terminal.view.shader", "hot-pink-clouds", "speed", "0.4"` | Adjust a control for a specific effect. |
| `"terminal.view.save"` | Save this window’s changes as the default for new windows. |
| `"terminal.view.restore"` | Load the saved default into this window. |
| `"terminal.view.reset"` | Use the Lua settings read at launch in this window. |
| `"app.permissions"` | Open Accessibility in System Settings. |
| `"app.screen_permissions"` | Open Screen Recording settings. |
| `"app.update.status"` | Read HyprMac update settings. |
| `"app.update.check"` | Check for HyprMac updates manually. |
| `"app.update.automatic", true` | Check HyprMac daily. Use `false` to disable daily checks. |
| `"app.quit"` | Quit HyprMac. |
| `"desktop.status"` | Query the state of the running app. |
| `"events.since", 0` | Retrieve available events since the specified counter. |

Keyboard shortcuts display no return values. For queries such as `launcher.list`,
`desktop.status` and `events.since`, use
[CLI or MCP](GettingStarted.md#cli-and-mcp).

### HyprTerm

Install the [window prototype](HyprTerm.md#the-first-native-window) at
`/Applications/HyprTerm.app`. Then uncomment this line from the template
in `~/.config/hyprmac/config.lua`.

```lua
bind("ctrl+alt+cmd+return", "app.new_terminal")
```

While tiling is active, **⌃⌥⌘↩** opens a new window with its own session
each time. All windows share one Dock icon.
**⌃⌥↩** still toggles maximization.

HyprTerm reads local menu shortcuts from `~/.config/hyprterm/config.lua`.
The [template](../../../Examples/terminal.lua) contains these four bindings.

| Shortcut | HyprTerm binding |
| --- | --- |
| **⌘C** | `bind("cmd+c", "terminal.copy")` |
| **⌘V** | `bind("cmd+v", "terminal.paste")` |
| **⌘W** | `bind("cmd+w", "app.close_terminal")` |
| **⌘P** | `bind("cmd+p", "terminal.session.show")` |

Optionally, `bind("cmd+b", "terminal.session.background")` moves even an idle
shell to the background. Bind each action once to `cmd` and a distinct letter from `a` to `z`.
HyprTerm reads the file for each new window. Keys without a binding stay free.
Local shortcuts act directly in the active terminal. A HyprMac binding
would reserve the shortcut system-wide and
[ask for confirmation](Control.md#independent-ipc-servers) before copying or pasting.

For [direct program launches](HyprTerm.md#launching-tools), define a tool in the personal
HyprTerm file, for example `tool("stats", { program = "btop" })`. Add
`bind("cmd+alt+b", "app.open_terminal_tool", "stats")` there for the local
shortcut. Optionally add a global shortcut to `~/.config/hyprmac/config.lua`,
for example `bind("ctrl+alt+cmd+b", "app.open_terminal_tool", "stats")`.

In `~/.config/hyprterm/config.lua`, use `option("link_target", "new_window")`
to choose where [Command-clicked web links](HyprTerm.md#opening-web-links)
open. By default, each click opens a new HyprBrowser window. Use `"new_tab"`
for the most recently active window or `"window:Terminal"` for a named one.

In the same HyprTerm file, `background_opacity` and `background_shader` control
the [terminal background](HyprTerm.md#background-and-opacity).
Use `option("background_opacity", 0.8)` for 80% opacity. For pink
clouds, add `option("background_shader", "hot-pink-clouds")`.
Your personal file also accepts `font_family`, `font_size`, `foreground_color`,
`background_color` and `cursor_color`. Use the
[View menu](HyprTerm.md#appearance-per-window) to change them in one
window and optionally save them as defaults. The `terminal.view.*`
commands in the table are for global bindings in HyprMac.

### HyprAvatar

These shortcuts belong in `~/.config/hyprmac/config.lua` and work in every app.
Only `avatar.activate` launches [HyprAvatar](HyprAvatar.md) if needed. The app
must be running for all other commands. Define your own lights and the
shortcuts for the stage window in its
[own Lua file](HyprAvatar.md#lua-configuration).

```lua
bind("ctrl+alt+cmd+a", "avatar.activate")
```

| Command with sample values | Effect |
| --- | --- |
| `"avatar.status"` | Read the scene, figure, camera and available lights. |
| `"avatar.activate"` | Open the stage and bring it to the front. Launches HyprAvatar if needed. |
| `"avatar.light", "stage"` | Choose a light. Built-in ones are `"holodeck"`, `"day"`, `"studio"`, `"evening"`, `"stage"` and `"night"`. |
| `"avatar.effect", "confetti"` | Play an [effect](HyprAvatar.md#effects). Other values are `"fireworks"`, `"sparkle"`, `"pulse"`, `"spotlight"`, `"beam"` and `"snow"`. |
| `"avatar.say", "Hallo zusammen!"` | Let the figure [speak](AvatarTalks.md#speech). |
| `"avatar.silence"` | Stop speaking. |
| `"avatar.console", "toggle"` | Open or close the [director’s console](HyprAvatar.md#directors-console). Other values are `"on"` and `"off"`. |
| `"avatar.microphone", "toggle"` | Let the lips follow [the voice in the microphone](AvatarTalks.md#speak-through-the-figure) or stop that. Other values are `"on"` and `"off"`. |
| `"avatar.voice.list"` | Read the models, voices and languages. |
| `"avatar.voice.set", '{"voice":"Puck"}'` | Choose the [voice](AvatarTalks.md#voice), model, language or manner of speaking. |
| `"avatar.voice.key"` | Ask for the key of the [voice](AvatarTalks.md#voice). |
| `"avatar.gesture", "wave"` | Play a gesture. Other values are `"nod"`, `"shake"`, `"present"`, `"think"`, `"cheer"`, `"bow"`, `"welcome"`, `"clap"`, `"shrug"` and `"surprise"`. |
| `"avatar.mood", "happy"` | Choose a lasting [mood](HyprAvatar.md#mood). Other values are `"curious"`, `"serious"`, `"sad"`, `"sleepy"` and `"neutral"`. |
| `"avatar.camera", "half"` | Choose a framing. Other values are `"auto"`, `"full"`, `"close"`, `"wide"` and `"side"`. |
| `"avatar.move", -1.5, 0` | Walk to a mark in metres. |
| `"avatar.turn", 30` | Turn the figure in degrees. `0` faces the audience. |
| `"avatar.scene.set", '{"ambient":0.5}'` | Change single values of the [scene](HyprAvatar.md#change-the-scene) as JSON. |
| `"avatar.scene.reset"` | Return to the scene from HyprAvatar’s Lua file. |
| `"avatar.photo.set", '{"file":"/Users/me/bay.jpg"}'` | Put a [photo or movie](HyprAvatar.md#photo-as-backdrop) behind the scene. |
| `"avatar.photo.remove"` | Return to the backdrop without a photo. |
| `"avatar.display.set", '{"file":"/Users/me/sales.png"}'` | Show a slide on the [presentation display](AvatarTalks.md#presentation-display). |
| `"avatar.display.remove"` | Close the display. |
| `"avatar.deck.open", '{"file":"/Users/me/talk.pdf"}'` | Start a [talk](AvatarTalks.md#talks). |
| `"avatar.deck.go", "next"` | Turn the page, also `previous`, `first`, `last`, `play`, `pause` or a number. |
| `"avatar.deck.close"` | End the talk. |
| `"avatar.film.export", '{"file":"/Users/me/talk.mp4"}'` | Save the open talk as a [film](AvatarTalks.md#film). |
| `"avatar.film.export", '{"file":"/Users/me/talk.pdf"}'` | Save the slides of the open talk as a [PDF](AvatarTalks.md#slides-as-a-pdf). |
| `"avatar.film.cancel"` | Cancel the running export. |
| `"avatar.notice.set", '{"title":"Pause"}'` | Show a [notice](HyprAvatar.md#notices). |
| `"avatar.notice.remove", "n1"` | Take a notice away. |
| `"avatar.recap"` | [Look back](HyprAvatar.md#looking-back) at the watched project. |
| `"avatar.watch", "teashop"` | [Watch a project](HyprAvatar.md#watch-a-project), `"off"` ends it. |
| `"avatar.use", "axo"` | Show an installed figure, room or company design. `"axo"`, `"construct"` and `"hologram"` are built in. |
| `"avatar.prop.list"` | Read the props with their prompts and functions. |
| `"avatar.prop.set", '{"id":"lucky-wheel","x":1.2}'` | Place or move a [prop](HyprAvatar.md#add-ons). |
| `"avatar.prop.call", "lucky-wheel", "spin", '{"field":3}'` | Call a function of a prop. |
| `"avatar.prop.remove", "lucky-wheel"` | Take a prop off the stage. |
| `"avatar.addon.list"` | Read the installed add-ons. |
| `"avatar.addon.install", "/Users/me/lucky-wheel"` | Install or update an add-on. |
| `"avatar.addon.remove", "lucky-wheel"` | Remove an add-on. |
| `"avatar.addon.call", "tin-robot", "glow", '{"level":0.2}'` | Call a function of the figure or room. |
| `"avatar.picture"` | Save the current picture as PNG. |
| `"avatar.reload"` | Reload the HyprAvatar Lua configuration. |
| `"avatar.quit"` | Quit HyprAvatar. |

### HyprBrowser

The following binding belongs in `~/.config/hyprmac/config.lua`. For the separate
[browser template](../../../Examples/browser.lua), see the
[browser quick start](BrowserGettingStarted.md#optional-lua-configuration).

HyprMac can open a named browser window with a global shortcut. If the installed browser is
closed, `browser.window.activate` starts it when called with a window name. Other commands
require the browser to be running already. Assign each global shortcut in only one of the two
apps.

```lua
bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")
```

In the examples, `Docs` is a named window. You can also target its UUID or use `"current"` for
the active browser window. A browser workspace is a profile. Each window keeps its own tab list
per profile. Replace the example UUID in `browser.tab.select` with the ID from
`hyprmacctl browser tab list Docs 0`. The [pin shortcuts](../../../Examples/browser.lua) are
commented out. Remove `--` from the start of the desired lines in your browser configuration. A
[window-wide pin](BrowserInteraction.md#pinned-tabs) keeps its original website data when you
switch profiles.

| Command with sample values | Effect |
| --- | --- |
| `"browser.window.activate", "Docs"` | Open or focus the window. |
| `"browser.window.toggle", "Docs"` | Hide or show the window, reopening it if needed. |
| `"browser.window.mode", "Docs", "minimal"` | Choose the view for this window. Other values are `"vertical"`, `"horizontal"`, `"content"`, and `"configured"` for the Lua default. |
| `"browser.window.new"` | Open an unnamed window. |
| `"browser.window.rename", "current", "Docs"` | Give the active window a unique name. |
| `"browser.window.close", "Docs"` | Close the window. Named windows retain their sessions. |
| `"browser.window.resolve_close", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "cancel"` | Cancel a [pending confirmation](Control.md#closing-with-confirmation) using its one-time request ID. After explicit confirmation, `"discard"` discards all tabs in the unnamed window. |
| `"browser.workspace.create", "work"` | Create a profile. |
| `"browser.workspace.switch", "Docs", "work"` | Switch only the `Docs` window to the `work` profile. |
| `"browser.tab.new", "Docs"` | Open a blank tab and focus the address bar. |
| `"browser.link.open", "new_window", "https://swift.org"` | Open an HTTP or HTTPS link in its own window. You can also use `"new_tab"` or `"window:Terminal"`. |
| `"browser.tab.open", "Docs", "https://swift.org"` | Open an address in a new tab. |
| `"browser.tab.select", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Select a tab by UUID. |
| `"browser.tab.pin", "Docs", "current", "workspace"` | Pin the tab in its profile. With `"window"`, it's visible in all profiles of `Docs`. Call again to change scope. |
| `"browser.tab.configure_pin", "Docs", "current", "https://swift.org", "Swift", "📚"` | Set the start address, name, and icon. An empty string clears the name or icon. |
| `"browser.tab.open_start", "Docs", "current"` | Open the start page in a regular tab in the origin profile and switch to that profile. |
| `"browser.tab.unpin", "Docs", "current"` | Unpin the tab and keep it in the origin profile. |
| `"browser.tab.close", "Docs", "current"` | Unload a pin or close a regular tab. The window also closes if no other tabs or pins are visible. |
| `"browser.tab.next", "Docs"` | Switch to the next tab, wrapping around to the first at the end. |
| `"browser.tab.previous", "Docs"` | Switch to the previous tab, wrapping around to the last at the beginning. |
| `"browser.address", "Docs"` | Focus the address bar. |
| `"browser.location.show", "Docs", "current"` | Open the floating address bar for the current tab. With `"new"`, create a tab only on confirmation. |
| `"browser.location.open", "Docs", "new", "swift concurrency"` | Open an address or web search. Use `"current"` to navigate in the selected tab. |
| `"browser.location.cancel", "Docs"` | Discard the input and leave tabs unchanged. |
| `"browser.navigate", "Docs", "https://swift.org"` | Open an address in the selected tab. |
| `"browser.back", "Docs"` | Go back in page history. |
| `"browser.forward", "Docs"` | Go forward in page history. |
| `"browser.reload", "Docs"` | Reload the page. |
| `"browser.stop", "Docs"` | Stop loading. |
| `"browser.edit", "current", "copy"` | Copy the selection in the active browser window. Other actions are `"cut"`, `"paste"`, `"select_all"`, `"undo"`, and `"redo"`. |
| `"browser.config.reload"` | Reload the browser's Lua configuration. |
| `"browser.update.status"` | Read HyprBrowser update settings. |
| `"browser.update.check"` | Check for HyprBrowser updates manually. |
| `"browser.update.automatic", true` | Check HyprBrowser daily. Use `false` to disable daily checks. |
| `"browser.quit"` | Quit HyprBrowser and keep open sessions. |
| `"browser.status"` | Query windows and profiles. |
| `"browser.tab.list", "Docs", 0` | Query up to 20 tabs starting at index 0. |
| `"browser.tab.search", "Docs", "swift", 0` | Search titles, addresses, pin names, and start addresses of visible tabs and retrieve the first 20 matches. |

### T3 Code in the browser

The [T3 commands](Control.md#t3-code) require an open window. The UUIDs are examples. For
`send`, use the selected tab ID. For projects and threads, use the short-lived key from
`browser.t3.catalog`. Never store sensitive messages or credentials in Lua.
Web and search commands discover the running T3 desktop automatically.
Keep the port out of bindings. **⌘L** and **⌘T** remain configurable.

| Command with sample values | Effect |
| --- | --- |
| `"browser.t3.search", "Docs", "@t3 swift"` | Search titles and projects with the active profile’s local MCP grant. |
| `"browser.t3.open_web", "Docs", "new", "t3-thread://v2/env/thread:123"` | Open the thread in the local web app. Use `"current"` to replace a regular page. |
| `"browser.t3.open", "Docs", "tab", "t3-thread://v2/env/thread:123"` | Open in Docs. Use `"window"` to activate a dedicated window. |
| `"browser.t3.origin", "Docs"` | Switch to a T3 pin's origin profile. |
| `"browser.t3.connect", "Docs", "https://server.example/mcp"` | Request sign-in for the selected profile. |
| `"browser.t3.disconnect", "Docs"` | Disconnect the profile. |
| `"browser.t3.status", "Docs"` | Query progress and permissions. |
| `"browser.t3.refresh", "Docs"` | Load the latest messages. |
| `"browser.t3.earlier", "Docs"` | Load earlier messages. |
| `"browser.t3.projects", "Docs", "first"` | Load the first page of projects. Use `"next"` to advance. |
| `"browser.t3.threads", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "first"` | Load the project's threads. Use `"next"` to advance. |
| `"browser.t3.catalog", "Docs"` | Retrieve loaded lists with keys. |
| `"browser.t3.choose", "Docs", "tab", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Open a listed thread as a tab or use `"window"` for a dedicated window. |
| `"browser.t3.receipt", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Check the last write request by `requestID`. |
| `"browser.t3.lookup", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Look up an unconfirmed launch in T3. |
| `"browser.t3.reviewed", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C"` | Clear the write block for this request after manual verification. |
| `"browser.t3.send", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "Bitte zusammenfassen"` | Send a message in this tab. |
| `"browser.t3.launch", "Docs", "4915C343-C86C-4610-B350-A6D5E4E24A8C", "Bitte prüfen"` | Start a thread in the specified project. |

For queries with return values, use the
[browser commands via CLI and MCP](Control.md#browser-commands).

## Available Lua

HyprMac starts with a fresh LuaJIT environment on every load. You can use variables, tables,
loops, conditions, and your own functions to build your configuration.

```lua
local function arrows(prefix, step)
  for _, dir in ipairs({"left", "right", "up", "down"}) do
    bind(prefix .. dir, "window.resize_step", "focused", dir, step)
  end
end

arrows("ctrl+cmd+", 40)
arrows("ctrl+cmd+shift+", 10)
```

Use **⌃⌘ + Arrow** to resize by 40 points and add **Shift** to resize by 10 points. The default
bindings use these combinations for resizing and moving between displays. Replace the
corresponding lines if you prefer two step sizes.

| Available | Names |
| --- | --- |
| HyprMac | `option`, `bezier`, `bind`, `action`, `run`, `workspace`, `rule`, `live_resize`, `stream` |
| Helper functions | `pairs`, `ipairs`, `tostring`, `tonumber` |
| Libraries | `math`, `string`, `table` |

`require`, `dofile`, `os`, `io`, and `print` are unavailable. HyprMac collects only declarations
when reading the file. A `bind` call expects a command name and fixed arguments. The function of an
[action](#actions-for-the-search) also runs only while loading. HyprMac currently has no support
for Lua functions triggered by a window event.

The file can contain at most 256 KiB of Lua source. The declarations together must stay below 64
KiB. HyprMac limits evaluation to one million Lua instructions and ends the process after two
seconds if it's still running.

## Troubleshooting

The HyprMac menu shows the latest error message. Hover over it to read the full text. Messages from
Lua name the line and the reason but never repeat your file, since it can hold keys. Choose
**Reload Configuration** to read the file again immediately.

In Terminal, this command shows the current state while the app is running.

```sh
hyprmacctl desktop status
```

In the extracted release folder, use `./hyprmacctl`. After a local build, the program is at
`.build/release/hyprmacctl` in the project.

Check `configError` first. An empty value means the last load reported no error. `enabled`
indicates whether tiling is active and `trusted` shows Accessibility permission. Use
`hyprmacctl config reload` to trigger a reload from Terminal as well.

| Message or symptom | What to do |
| --- | --- |
| `config.lua:12: …` | Check line 12 and the end of the preceding line. Are the quotes, commas, and parentheses correct? |
| `Invalid shortcut` | Check the key names and remove spaces around `+`. `shift` alone is insufficient. |
| `Duplicate key binding` | Look for the same combination in loops too. `alt` and `option` count as the same key. |
| `Shortcut unavailable` | Another app or macOS may already use the shortcut. Choose an available combination. |
| `Unknown command or invalid arguments` | Compare spelling and the number of values against the [command list](#commands-for-bind). In Lua, use `layout.set` with a dot. |
| `Duplicate workspace name` | Combine both display rules. Check quoted numbers too. |
| `Lua configuration timed out` | Evaluation took longer than two seconds. Simplify expensive search patterns and large loops. |
| `Lua interpreter failed` | LuaJIT ended without a message. Check its installation and reload the configuration. |
| The file won't load. | Check the file name including its extension and the LuaJIT path `/opt/homebrew/opt/luajit/bin/luajit`. |
| A shortcut doesn't respond. | Start tiling in the menu. Pausing releases all shortcuts. Execution errors appear under `error`. |

**Undo a change.** If an error occurs while the app is running, the previous valid configuration
stays active. On the next launch, HyprMac reads the file on disk again. Fix it before
restarting. You can comment out individual lines with `--`.

**Restore defaults.** Emptying or removing the file resets options and releases all global
keyboard shortcuts. For the suggested shortcuts, copy the
[template](GettingStarted.md#keyboard-controls).
