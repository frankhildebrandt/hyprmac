# Command API, IPC, and Lua

[Overview](../../../README.md) · [System architecture](Architecture.md) ·
[Animations](Animations.md)

The [initial release](GettingStarted.md#cli-and-mcp) supports one local JSON-RPC request per
socket connection and keeps a bounded event history in memory. Subscriptions, templates, and more
Lua functions are planned.

Every user action should be available through CLI and MCP. The responsible process implements an
action once with typed parameters, results, and errors. In the [Lua configuration](Lua.md),
`bind` maps these actions to global keyboard shortcuts.

## Independent IPC servers

| Target | Domains | Example |
| --- | --- | --- |
| HyprMac | `app`, `config`, `desktop`, `events`, `window`, `workspace`, `layout`, `animation`, `launcher`, `action` | `workspace.focus` |
| [HyprBrowser](BrowserInteraction.md) | `browser` | `browser.window.activate` |
| [HyprTerm](HyprTerm.md#control-and-security) | `terminal` | `terminal.copy` |
| [HyprVoice](HyprVoice.md) | `voice` | `voice.status` |
| [HyprAvatar](HyprAvatar.md) | `avatar` | `avatar.gesture` |

CLI and MCP select the server by domain. `browser.status` reaches the running
[browser](BrowserGettingStarted.md) even when HyprMac is closed. `workspace.focus` switches the
tiling workspace. `browser.workspace.switch` selects a profile within a browser window. Each app
provides its own window IDs in its status response.

Run `hyprmacctl app new_terminal` or call the MCP tool `app_new_terminal`
without arguments to open a new [HyprTerm window](HyprTerm.md#the-first-native-window)
through HyprMac. The `app.new_terminal` command requires the prototype installed
separately at `/Applications/HyprTerm.app`. HyprMac reuses the running app
or starts it, then requests one window over its private socket.
`accepted` means HyprMac accepted the request. Later launch errors appear in the `error` field of
`desktop.status`. The command cannot send shell input or read output.

Use `hyprmacctl app open_terminal_tool stats` or the MCP tool
`app_open_terminal_tool` with `name` to ask HyprMac to open a
[personally configured tool](HyprTerm.md#launching-tools) in HyprTerm. Only the name
crosses the socket. Define only programs you want callers to be able to
launch. HyprTerm reads the program, arguments, directory and `reuse` from
`~/.config/hyprterm/config.lua`. HyprMac acknowledges the request with
`accepted`. An unknown name or missing program produces a warning in
HyprTerm without starting a fallback shell.

`hyprmacctl app close_terminal` and the MCP tool `app_close_terminal` take no
arguments and ask HyprMac to close the active HyprTerm window.
`app.close_terminal` checks the foreground app, installation path and bundle
ID. `accepted` means HyprMac accepted the request. HyprTerm checks focus
again on receipt and asks for confirmation in the affected window if jobs
are running. The command cannot answer the prompt or force a session to
end. Other sessions keep running.

`hyprmacctl terminal copy`, `hyprmacctl terminal paste` and the MCP tools
`terminal_copy` and `terminal_paste` go directly to the active installed
HyprTerm app. Its shared socket routes the request to the focused window.
The commands
`terminal.copy` and `terminal.paste` take no arguments.
`accepted` means HyprTerm has opened a confirmation prompt.
It copies the selection or pastes the clipboard text only after you confirm.
HyprTerm rejects the request if the terminal lacks focus or a prompt is
already open. The socket carries no terminal text, clipboard data or keystrokes.
[Local shortcuts](Lua.md#hyprterm) work independently.

[HyprKeepr](HyprKeepr.md#cli-and-mcp) runs without an IPC server. The program
has its own CLI commands and its own MCP server, started with `hyprkeepr mcp`.

## Tool discovery

[`--toolsets`](GettingStarted.md#choose-mcp-toolsets) limits the MCP server’s
instructions, tool list and change notifications to the selected apps.
A `tools/call` for an excluded app returns `-32601` even before the first
`tools/list`. The server neither checks whether that app is installed nor
contacts its socket. Without this option, it includes all available apps.

Before a CLI command or `tools/call`, `hyprmacctl` requests `tools/catalog`
with empty parameters only on the target app’s private socket. Discovery
starts no apps and reads neither focus nor status data. The client waits up
to five seconds for the catalog. On timeout it reports the connection error
and sends no action. It never retries an action it has sent.

For `--help`, `tools/list` and background checks, the client queries apps in
parallel with a shared 250 ms deadline. Only full checks can trigger a tool
list change notification.

When multiple HyprTerm processes share the bundle ID, exactly one must have
finished launching as a regular app at `/Applications/HyprTerm.app`.
Otherwise its tools stay hidden. A single development build can advertise
its catalog. Terminal actions still require the regular installation and,
depending on the command, focus.

The running server supplies the catalog even if its build was removed or
replaced. For closed apps the client checks known bundles in `/Applications`
first, then `~/Applications`. If an older app lacks a catalog or returns
`-32601` (method not found), the client uses the built-in set of commands
that predates catalogs. For HyprVoice these are the commands of the released
version 0.2.0. HyprAvatar has no older set of commands.
Later additions require a catalog. The same applies
to a known running app without a reachable socket. Invalid catalogs,
interrupted replies and timeouts hide the affected app from the list.

[Catalog version 1](Architecture.md#tool-catalogs) contains the bundle ID
and each command's method name, description, field order and input schemas.
A valid catalog replaces all previous commands for that app. The client
accepts up to 512 KiB and 256 commands per app, restricted to its own
domains and supported schema types. Command and field descriptions allow
up to 1024 UTF-8 bytes each, with no control characters or line breaks.
New domains or incompatible formats require a client update.

MCP checks required fields and JSON types before converting arguments to
IPC text. Extra fields are invalid. Boolean fields take `true` or `false`.
Numeric fields take JSON numbers. Objects must be passed as objects.
For a string field such as `value` in `terminal_view_set`, even a font size
must be a string. CLI and MCP check the published field constraints. The
app decides what the values mean, including the allowed font size range,
even when field names and types stay the same. Local confirmations still apply.

The stdio server advertises `tools.listChanged: true` during `initialize`.
After `notifications/initialized`, it checks catalogs about once per second
even when input is idle. When tools change, it sends
`notifications/tools/list_changed`. The client can then refresh with
`tools/list`. Reconnect clients that keep a cached list.

## App updates

[Apps from the DMG](GettingStarted.md#updates-with-sparkle) support three
commands. Replace HyprMac’s `app` with `browser`, `terminal` or `voice` to
address another running app. HyprTerm needs no focused window.

| CLI | MCP | Effect |
| --- | --- | --- |
| `hyprmacctl app update status` | `app_update_status` | Returns `available` and, when supported, `automatic` and `canCheck`. |
| `hyprmacctl app update check` | `app_update_check` | Opens a manual check. `accepted` confirms the request. |
| `hyprmacctl app update automatic true` | `app_update_automatic` | Enables daily checks using `enabled`. Set it to `false` to disable them. |

Official apps still check at launch with daily checks off. Installation
requires your local approval. Commands accept no download URLs or version
overrides.

## HyprVoice

The [dictation app](HyprVoice.md) must already be running.
Use `hyprmacctl voice status` or the MCP tool
`voice_status` for `voice.status`.

| Action | Effect |
| --- | --- |
| `voice.status` | Returns `phase` (`idle`, `listening` or `transcribing`), `pendingCopy` and `confirmationRequired`. |
| `voice.start` | Request a recording in the current field. |
| `voice.stop` | Finish dictation and insert the text. |
| `voice.mode` | Switch to the next [mode](HyprVoice.md#modes-for-the-finished-text) of this dictation. |
| `voice.copy` | Copy pending text to the local clipboard. |
| `voice.cancel` | Discard the dictation, notice or pending text. |
| `voice.settings` | Open settings. |
| `voice.dictionary` | Open the dictionary on this Mac. |
| `voice.word.set <target> <spelling> <variants> <sharing>` | Request a new or replacement personal entry. |
| `voice.word.favorite <target> <spelling> <favorite>` | Request favorite status for a personal entry with `on` or `off`. |
| `voice.reset_usage` | Request a reset of word counts for all apps. |
| `voice.word.remove <target> <spelling>` | Request removal of a personal entry. |
| `voice.chatgpt` | Open local account settings. Sign in and out on the Mac. |
| `voice.preference <setting> <value>` | Request a temporary change. |
| `voice.context <bundle> <mode>` | Request a persistent rule for text before the cursor in one app. |
| `voice.reset` | Request a return to the current Lua settings. |
| `voice.download <model>` | Download a local model. Both Apple models use the currently selected default language. |
| `voice.cancel_download` | Cancel a Whisper or Parakeet download in progress. |
| `voice.reload` | Reload Lua, the personal dictionary and field context rules when idle. |
| `voice.quit` | Quit when idle with no text waiting to be copied. |

Options for `model` are `apple`, `apple-dictation`, `whisper-tiny`, `whisper-base`, `whisper-small`,
`parakeet`, `openai`, `openai-live`, `groq-whisper-large-v3` and
`groq-whisper-large-v3-turbo`. Cloud models are unavailable for `voice.download`.
Both Groq models and `openai` send audio on release. `openai-live` streams
audio as you speak. Enter the keys for OpenAI and Groq only in the app settings.
Other settings are `locale` (such as `de-DE`), `punctuation` (`keep`,
`sentence`, `trim`), `rewrite` (`off`, `chatgpt`),
`mode` (`off`, `proofread`, `english` or your own mode),
`activation` (`on`, `off`) and `language` (`de`, `en`, `fr`, `es`, `it`).
For [playback during dictation](HyprVoice.md#music-and-videos-during-recording),
use `playback` (`off`, `lower`, `pause`) and `playback_volume` (`0` to `1`,
default `0.4`). This level also applies if player status is unclear in `pause` mode.
Confirm changes, resets and download actions in Settings.
Starting, finishing, switching the mode and copying via the socket require local confirmation in
the overlay. `confirmationRequired` does not report successful completion.
If the Lua file is faulty, `voice.reload` answers with the line and the reason,
never with source text or values from the file. If a dictation, a notice or
another change is still open, the refusal says so.
The server never returns audio, transcripts, dictionary entries, target details or keys.
`voice.hold` pairs key presses with releases and is only available as a
[local Lua binding](HyprVoice.md#keyboard-and-preview).

### Change the dictionary

```sh
hyprmacctl voice dictionary
hyprmacctl voice word set '*' HyprVoice '["Hyper Voice","Hyper-Voice","HyperVoice"]' local
hyprmacctl voice word set com.example.editor CodeKit '[]' cloud
hyprmacctl voice word favorite com.example.editor CodeKit on
hyprmacctl voice reset_usage
hyprmacctl voice word remove com.example.editor CodeKit
```

Use `voice_word_favorite` (`target`, `spelling`, `favorite` as `on` or `off`)
to change only the Groq priority of an existing personal entry.
`voice_reset_usage` clears the local word counts for all apps after
confirmation on your Mac. No command returns counts. `voice.reset`
preserves counts and `set` preserves favorite status.

The other MCP tools are `voice_dictionary`, `voice_word_set` and `voice_word_remove`.
All four `set` arguments are strings. `target` is `*` or an exact bundle ID.
`spelling` is the preferred spelling. As in the dictionary, each spelling
and variant can have up to 128 characters and 512 UTF-8 bytes. The entire
IPC request must fit within 1 MiB.
`variants` holds a JSON array **encoded as a string**, such as
`"[\"Code Kit\"]"` or `"[]"`. Set `sharing` explicitly to `local` or
`cloud`. `remove` uses only `target` and `spelling`.

Confirm each change on your Mac. For the same target and case-insensitive
spelling, `set` replaces all variants and the previous sharing permission.
Choosing `cloud` also requires a separate local opt-in. The selected speech
provider may receive the spelling even if you never say it. Choosing `local`
revokes sharing for this entry. Removing an entry may restore a previous
global or Lua permission. The Lua file stays untouched. `voice.reset` keeps
all personal entries.

Change requests return only `confirmationRequired`. No command lists entries
or checks whether a spelling exists. For sensitive terms, use the
[dictionary](HyprVoice.md#personal-dictionary) directly, as your shell or
MCP client may keep a record of the arguments.

### Setting field context

Use `hyprmacctl voice context com.example.editor local` or the MCP tool
`voice_context` (`bundle`, `mode`) to propose a rule for an exact bundle ID.
Confirm it on the Mac. Use `off` to skip field access, `local` for local
hints and `cloud` to also share a [text excerpt](HyprVoice.md#text-before-the-cursor)
with the selected speech model throughout this app. Use `lua` to remove
the saved rule. If this or `cloud` enables sharing the excerpt, you must also
select the sharing checkbox in the confirmation dialog. `voice.reset` leaves
saved rules in place. No command returns text from the field.

## HyprAvatar

The [stage](HyprAvatar.md) accepts all commands directly and doesn't need
HyprMac. The [command list](HyprAvatar.md#control-through-cli-and-mcp) gives
values and limits.

Some commands take an object, such as `scene` in `avatar.scene.set`. Over MCP,
pass it as an object. `tools/list` describes the fixed fields and their limits.
The CLI and Lua pass the same object as JSON text of up to 16 KiB. An invalid
value rejects the whole change. The same applies to `photo` in `avatar.photo.set`,
`display` in `avatar.display.set`, `notice` in `avatar.notice.set`, `voice` in
`avatar.voice.set`, `prop` in `avatar.prop.set`, and `values` in `avatar.prop.call`
and `avatar.addon.call`. `avatar.prop.list` and `avatar.addon.list` show which `values` a
function takes. `deck` in `avatar.deck.open` and `film` in `avatar.film.export` can be up to
256 KiB. In a Lua file, all declarations together must stay [below 64 KiB](Lua.md).

When a client connects, the MCP server describes itself with a short main prompt
(`instructions`). It points the model to props and the display for slides. Which ones exist and what they
can do is only in `avatar.prop.list` and `avatar.addon.list`, so `tools/list` stays short.

## HyprTerm sessions

Use `hyprmacctl terminal scroll -20` to move 20 rows back in the focused terminal.
Positive values move towards live output. The `terminal_scroll` MCP tool takes
`rows` as a string. Use integers from −10,000 to 10,000 except 0, or `top` and
`bottom`. The command only moves the viewport. It sends no keys or mouse events
to the program.

Use `hyprmacctl terminal session` followed by a subcommand to control the
running app at `/Applications/HyprTerm.app`. Only `background` requires a
focused terminal. You can open the picker even with all windows hidden.

| CLI | MCP | Effect |
| --- | --- | --- |
| `show` | `terminal_session_show` | Opens the searchable picker. |
| `background` | `terminal_session_background` | Hides the focused window and keeps its session running. |
| `list` | `terminal_session_list` | Returns `sessions` with `id`, `number` and `state` (`current`, `open`, `background`). |
| `activate <id>` | `terminal_session_activate` with `id` | Brings a live session to the front. |

Use the UUID from `list`. It expires when the session ends. The program,
directory and terminal output stay local. These commands cannot approve
ending a session.

## HyprTerm appearance

These commands target the active instance installed at
`/Applications/HyprTerm.app`. Its terminal or settings panel must have
focus. Requests take effect directly and return `accepted` on success.
Append the CLI arguments below to `hyprmacctl terminal view`.
All MCP arguments are strings, including numbers.

| CLI | MCP | Effect |
| --- | --- | --- |
| `open colors` | `terminal_view_open` with `section` | Opens `background`, `colors` or `font`. |
| `set font_size 18` | `terminal_view_set` with `key`, `value` | Changes one setting in this window. |
| `shader hot-pink-clouds glow 0.9` | `terminal_view_shader` with `shader`, `parameter`, `value` | Changes one control for this effect. |
| `save` | `terminal_view_save` | Saves this window’s adjustments as the default for new windows. |
| `restore` | `terminal_view_restore` | Loads the saved default into this window. |
| `reset` | `terminal_view_reset` | Uses the personal Lua settings read when this window opened. |

For `set`, use the [personal options](HyprTerm.md#appearance-per-window)
`font_size`, `font_family`, `foreground_color`, `background_color`,
`cursor_color`, `background_opacity`, `background_shader` and
`background_shader_opacity`. Quote colors in the shell, for example
`set cursor_color '#F74796'`. For `shader`, use the names and ranges in
the [shader reference](HyprTermShaders.md). Other windows keep their
settings. Use `reset` followed by `save` to remove saved adjustments.
Your Lua file stays intact.

## Browser commands

The CLI maps `hyprmacctl browser window activate Development` to `browser.window.activate`. The
MCP tool `browser_window_activate` accepts `{"window":"Development"}`. The call goes directly to
the browser. The [command list](../../../Sources/HyprBrowserControl/BrowserCommand.swift)
generates CLI help and MCP tools. When there's no connection, HyprMac starts the
browser only for an explicit `browser.window.activate`. HyprTerm can also start
it when you [Command-click a web link](HyprTerm.md#opening-web-links).
Neither app repeats a request after sending it.

`browser.link.open` and the MCP tool `browser_link_open` accept arguments such as
`{"target":"new_window","url":"https://swift.org"}`. Use a complete HTTP or
HTTPS address without credentials. The response includes the `window` and
`tab` IDs. It confirms the tab has opened. The page may still be loading.

| After `hyprmacctl browser` | Target and effect |
| --- | --- |
| `status` | Window IDs, names, profile IDs, tab counts, and current selection |
| `window new` | Create an unnamed window |
| `link open new_window https://swift.org` | Open one window per link. `new_tab` uses the most recently active window and `window:Terminal` uses the named window. |
| `window activate Development` | Open or focus the window |
| `window toggle Development` | Toggle visibility or reopen a closed window |
| `window rename current Docs`, `window close Docs` | Rename or close a window. A named window keeps its tabs. |
| `window resolve_close <UUID> cancel` | Cancel a pending confirmation. After confirmation, `discard` discards all tabs and pins in the unnamed window. |
| `window mode Docs minimal` | Set `vertical`, `horizontal`, `minimal`, or `content` for the window. `configured` clears the manual choice. |
| `workspace create work`, `workspace switch Docs work` | Create a profile and select it for a window |
| `tab new Docs`, `tab open Docs https://swift.org` | Open a blank tab or an address |
| `location show Docs current`, `location show Docs new` | Open the [floating address bar](BrowserGettingStarted.md#floating-address-bar) for the current tab or a new one. The tab list initially stays unchanged. |
| `location cancel Docs` | Discard this window's draft |
| `location open Docs new "swift concurrency"` | Open a web search or address directly. `current` uses the current tab. |
| `tab list Docs 0` | Return up to 20 tabs starting at the specified index, including addresses and titles. `next` indicates more matches. |
| `tab search Docs swift 0` | Filter visible tabs and pins by title, address, pin name, or start address. Pagination works as in `list`. |
| `tab select Docs <UUID>` | Select a tab or load an unloaded pin using its original data store |
| `tab pin Docs current workspace` | Pin a tab in its origin profile or restrict a window-wide pin to that profile |
| `tab pin Docs current window` | Pin a tab in all profiles of `Docs` |
| `tab configure_pin Docs current https://swift.org Swift 📚` | Set a pin's start address, name, and icon |
| `tab open_start Docs current` | Open the saved start address as a regular tab in the origin profile and switch to it |
| `tab unpin Docs current` | Keep the pin as a regular tab in its origin profile |
| `tab close Docs current` | Unload a pin or close a regular tab. If no other tabs or pins are visible, the window closes too. |
| `tab next Docs`, `tab previous Docs` | Cycle through tabs |
| `navigate Docs https://swift.org` | Navigate in the selected tab, opening the first tab if needed |
| `back Docs`, `forward Docs`, `reload Docs`, `stop Docs`, `address Docs` | Control history, page loading, and the input field |
| `edit current copy` | Only in the focused window while the browser is active. Supports `undo`, `redo`, `cut`, `copy`, `paste`, and `select_all`. |
| `config reload`, `quit` | Reload the browser configuration and quit the browser, respectively |

`status` also lists closed named sessions in `windows`. `open` indicates whether the window
exists. `visible` lists IDs of visible, non-minimized windows. `tiled` contains browser IDs for
windows with hidden title bars. `count` counts all tabs visible in the selected profile,
including pins. `view` describes the effective view. `loadedPages` counts all currently
instantiated WebViews, including those in the background. `configError` appears on configuration
errors. Only `tab list` and `tab search` return titles and addresses. These may contain
sensitive URL parameters. Editing commands return only confirmation or an error. They can change
the clipboard.

A window ID remains valid after renaming. `current` requires a current browser window. An
unknown UUID never creates a new window. Names are unique and case-sensitive and cannot be
`current` or UUIDs themselves. HTTP(S) addresses and `about:blank` are allowed. Hostnames with a
dot and no scheme use HTTPS. Local development on `localhost`, `127.0.0.1`, or `[::1]` defaults
to HTTP.

For example, `browser_location_show` accepts `{"window":"Docs","destination":"new"}`. With
`browser_location_open` and an additional `input` such as `"swift concurrency"`, the client
starts navigation or a web search directly. For tab queries without web access, use
`browser_tab_search`. `browser_navigate` and `browser_tab_open` still accept only addresses.

### T3 Code

Search and web commands use only the
[running local T3 desktop](T3Client.md#discover-the-local-desktop).
A remote native connection stays untouched. Use `browser.t3.search` with
`window` and `query` to search private thread titles and project names
through the active profile’s matching MCP connection. The MCP tool
`browser_t3_search` accepts `{"window":"Docs","query":"@t3 swift"}`.
Use `@t3` alone for recent threads. The response includes `state` and up to
six entries in `threads`, each with `key`, `title`, and `project`.
When `ready`, `partial` indicates whether the index is incomplete. Missing
links, other environments, the page limit, or an invalid page sequence can cause this. You
can still open the available results.
While `loading`, the result list is empty. Repeat the query until loading
finishes. For `failed`, check the connection and try again after a minute.
Send these private results only to trusted clients.

When `offline`, `threads` is empty. Check `reason` before proceeding.

| `reason` | Meaning |
| --- | --- |
| `desktopUnavailable` | No local desktop could be verified. The reply omits `endpoint`. |
| `signInRequired` | `endpoint` contains the verified local MCP URL. Use `browser.t3.connect` only on explicit request. |
| `differentEndpoint` | The profile connection belongs to another address or instance. `endpoint` identifies the current desktop. Disconnect and reconnect only with permission. |

`browser.t3.status` describes the existing native profile connection.
Even with `connected: true`, local search may be `offline`.
Neither search nor `open_web` starts sign-in.

Use `browser.t3.open_web` or `browser_t3_open_web` with
`{"window":"Docs","destination":"new","input":"https://app.t3.codes/threads/env/thread%3A123"}`.
For `input`, pass a plain v2 link, an official HTTPS thread link, a
thread URL from the current local instance, or the temporary
`key` from the current search index. Only the key requires the same active
connection. A thread keeps its key across refreshes as long as it remains
in the index for the same session.
The input provides IDs for the local route. HyprBrowser never visits
the HTTPS address. Both `current` and `new` reuse the matching local web
tab in the same window and profile. Otherwise `current` replaces only a
regular web page. The response identifies the selected `tab`. An unavailable
desktop, a different environment or an expired key returns an error
and leaves the tab unchanged.

```sh
hyprmacctl browser t3 search Docs "@t3 swift"
hyprmacctl browser t3 open_web Docs new 'https://app.t3.codes/threads/env/thread%3A123'
```

```lua
bind("cmd+ctrl+9", "browser.t3.open_web", "current", "new", "t3-thread://v2/env/thread:123")
```

The target is an open browser window. `browser.t3.open` uses its active profile and returns
`window` and `tab`. In tab mode, HyprBrowser searches only the target window. In window mode, it
searches the dedicated T3 window views for this profile. Identity consists of the environment
and thread ID. Percent sequences such as `%3A` remain part of the ID. `browser.location.open`
still opens v2 links in native tabs. Confirmed HTTPS thread links open
the local web app. Both address fields use `browser.t3.open_web` for
v2 links in the local web app. The
[native view](BrowserGettingStarted.md#open-t3-code) requires no macOS protocol handler.

```sh
hyprmacctl browser t3 open Docs window 't3-thread://v2/env/thread:123'
```

The corresponding MCP tool `browser_t3_open` accepts
`{"window":"Docs","placement":"window","link":"t3-thread://v2/env/thread:123"}`. For thread
commands, use the returned window and select the T3 tab in its origin profile. Here, `Docs`
stands for the window with the selected thread. `connect`, `disconnect`, and `status` work even without a
selected thread in the active profile. In this case, `status` returns only `connected`, `busy`,
and `canResume`.

| After `hyprmacctl browser t3` | Effect |
| --- | --- |
| `open Docs tab <Link>` | Activate a thread. Use `window` to open or reuse a dedicated window. |
| `origin Docs` | Switch to the T3 pin in its origin profile. |
| `connect Docs https://server.example/mcp` | Restore the session at the verified [endpoint](T3Client.md) or request OAuth authorization for this profile. |
| `disconnect Docs` | Disconnect T3 for this window's active profile, even without an open thread. |
| `status Docs` | Query connection, operation in progress, tab UUID, permissions, history length, thread status, errors, and delivery status. |
| `refresh Docs`, `earlier Docs` | Load the latest or earlier messages in the view, respectively. `hasEarlier` indicates additional pages. |
| `projects Docs first` | Load projects from the server. Use `next` for subsequent pages. |
| `threads Docs <Project-Key> first` | Load a page of the project's threads. Here too, `next` advances to the next page. |
| `catalog Docs` | Retrieve the most recently loaded projects and threads, including sensitive titles and temporary keys. |
| `choose Docs tab <Thread-Key>` | Open a result as a tab or use `window` for a dedicated window. |
| `receipt Docs <requestID>` | Query the last write request of this sign-in by UUID. |
| `lookup Docs <requestID>` | Check whether a thread exists after an unconfirmed launch. |
| `reviewed Docs <requestID>` | Clear the write block after manual verification. The browser sends nothing. |
| `send Docs <Tab-UUID> "Bitte prüfen"` | After loading, send exactly one message to the selected writable thread. |
| `launch Docs <Project-Key> "Bitte prüfen"` | Start a thread in the project. Then use the `launched` key from `catalog` with `choose` to open it. |

If the session has expired, `status` reports `canResume: true` to indicate that `connect` at the
same endpoint can reuse the existing grant. After a connection error, check `canResume` again.
As long as the grant remains valid, the `requestID` and write block for an unconfirmed request
stay in place. Reload history and the project list after reconnecting. Once authorization is
revoked, `connect` requires a new sign-in. This discards old receipts. Before switching servers,
call `disconnect`.

For asynchronous actions, `accepted` confirms only acceptance. Check `browser_t3_status` for
`busy` and `error`. For `send` and `launch`, the browser returns a `requestID`. Use that UUID
with `browser_t3_receipt` to query progress. `pending` means work is in progress. `sent` and
`launched` confirm the respective requests. For `failed`, check the error. With `unconfirmed`,
writes remain blocked for this connection. `lookup` can confirm a launch. For `pendingOrUnknown`
or `unsupported`, check the thread list manually. For message delivery, check history. Only
after this check may `reviewed` clear the block. The browser keeps only the last receipt for the
sign-in in memory. Never automatically repeat writes, even after cancellation or a restart.
Launching and sending require explicit consent. Messages in shell commands may appear in shell
history.

`catalog` returns `projects[].key`, `threads[].key`, `moreProjects`, and `moreThreads`. Keys are
valid only for this connection and the current page. The general status response excludes thread
text. The Command API allows neither reading message text nor forwarding arbitrary MCP calls.

### Pins via CLI and MCP

For `window`, specify a name, UUID, or `current`. For `tab`, use the UUID from
`browser_tab_list` or `browser_tab_search`. You can also use `current` for the selected tab. A
tab must be visible in the selected window and profile. A window-wide pin meets this requirement
in all profiles of that window. Selecting it leaves the active profile unchanged.

| MCP tool | Arguments in CLI order |
| --- | --- |
| `browser_tab_list` | `window`, `offset` |
| `browser_tab_search` | `window`, `query`, `offset` |
| `browser_tab_select`, `browser_tab_close`, `browser_tab_unpin`, `browser_tab_open_start` | `window`, `tab` |
| `browser_tab_pin` | `window`, `tab`, `scope` set to `workspace` or `window` |
| `browser_tab_configure_pin` | `window`, `tab`, `start`, `name`, `icon` |

All fields except the integer `offset` are strings. `browser_tab_pin` uses the current HTTP(S)
address when first pinning a tab. While the loaded main page and the tab address still differ,
the command reports an error and leaves the tab unchanged. Wait for navigation to finish and
check the address via `browser_tab_list` before trying again. For restored tabs without a
WebView, the saved address suffices. For an existing pin, the command changes only the scope,
even while the page loads.

All fields are required for `browser_tab_configure_pin`. Empty strings clear the name or icon.
The name may contain at most 256 UTF-8 bytes and must contain no control characters or leading
or trailing whitespace. The icon is one character or emoji of up to 64 UTF-8 bytes. Before
switching websites, unload the pin and then use its UUID.

In `tabs[]`, pinned tabs have an additional `pin` object with `scope`, `workspace`, `start`,
`unloaded`, and optionally `name` and `icon`. `pin.workspace` matches the UUID of the origin
profile in `browser_status.workspaces[]`. The current profile appears in `windows[].workspace`.
When navigating in a pin via `browser_navigate` or `browser_location_open` with
`destination: "current"`, an external destination opens a regular tab in the origin profile.
`destination: "new"` opens a tab in the active profile. The
[navigation rules](BrowserInteraction.md#links-and-sign-in) also apply to sign-in pages.

### Closing with confirmation

If closing an unnamed window would lose pins or tabs in other profiles, `browser.tab.close` and
`browser.window.close` respond with `confirmationRequired: true`. `window` identifies the window
and `request` the one-time ID of the confirmation prompt. `otherTabs` counts tabs with a
different origin profile and `pins` counts all pins in the window. The two counts may include
the same tabs. All tabs are still open. Closing the same window again returns the same pending
prompt.

The user can decide in the window. Via CLI or MCP, a client uses the ID from `request` for
`browser.window.resolve_close` or `browser_window_resolve_close` respectively. `decision` is
`cancel` or, after explicit consent, `discard`. Changing the set of tabs, modifying pins,
switching profiles, or naming the window invalidates the prompt. An ID already answered is
invalid.

### Tiling status in the browser

When the set of tiles changes, HyprMac sends a local macOS notification without window metadata.
HyprBrowser then reads `desktop.status` over the private socket. `windows[].tiled` marks an
actively tiled window. The browser matches only its own process ID (`pid`) and the current
WindowServer number (`number`). Both values are transient. For commands, the respective `id`
remains authoritative. When disconnected or tiling is inactive, the browser shows the native
title bar.

[HyprTerm](HyprTerm.md#the-first-native-window) uses the same `HyprWindowing`
module. All windows share the process ID. Each window also checks its own
window number.

## One command through four interfaces

| Interface | Example of the same request |
| --- | --- |
| Lua, on pressing ⌃⌥W | `bind("ctrl+alt+w", "workspace.focus", "development")` |
| CLI | `hyprmacctl workspace focus development` |
| MCP | Tool `workspace_focus` with argument `workspace` |
| IPC | Method `workspace.focus` with parameter `workspace` |

The CLI provides structured JSON output. Explicit IDs and target values matter for agents.
`window.set_floating` with a window ID and desired value remains unambiguous when repeated.
Toggling the currently focused window makes sense only as an interactive shortcut.

`window.drop` expects `window` (ID or `focused`), `x`, and `y`. The numbers represent global
points from the top left corner of the main display, as in `windows[].frame`. Negative values
are allowed. CLI and MCP use `hyprmacctl window drop focused -200 400` and `window_drop`
respectively. The target follows the same [rules](Workspaces.md#direct-manipulation) as
releasing the mouse. A command centers a floating window on the target point.

With tiling active, `desktop.status` (MCP `desktop_status`) returns a list of regular Mission
Control desktops per display under `nativeSpaces`. Each entry contains `id`, `uuid`, `active`,
`workspace`, and `layout`. `displays` maps currently usable displays to their visible
workspaces. `windows[].nativeSpace` identifies the assigned desktop and `onActiveSpace`
indicates whether it's active. A minimized window on the active desktop can therefore report
`onActiveSpace: true`. If a known window's assignment is ambiguous, `nativeSpace` is absent and
`onActiveSpace` is `false`. The `desktop.refresh` command reads the mappings again.

For [SCStream selection](GettingStarted.md#scstream-per-app), `animation.stream` with `bundle`
and `enabled` sets the desired state for an app. Repeated calls are idempotent. CLI, MCP, and
key bindings change the current session. On a successful reload, the list of `stream("…")`
declarations replaces this selection. Without declarations, it's empty. `desktop.status` returns
the selection and counters without image data. `app.screen_permissions` opens the macOS Screen
Recording settings. Only the user can grant permission there.

### Workspace rules

| CLI | IPC | MCP |
| --- | --- | --- |
| `hyprmacctl workspace set_rule chat portrait master` | `workspace.set_rule` | `workspace_set_rule` |
| `hyprmacctl workspace clear_rule chat` | `workspace.clear_rule` | `workspace_clear_rule` |
| `hyprmacctl workspace set_apps chat '2:com.example.a,com.example.b+com.example.c'` | `workspace.set_apps` | `workspace_set_apps` |
| `hyprmacctl workspace clear_apps chat` | `workspace.clear_apps` | `workspace_clear_apps` |

All parameters are strings. `workspace.set_rule` expects `workspace`, `monitor` (`main`,
`portrait` or a display UUID) and `layout` (`dwindle` or `master`). Existing workspaces keep
their current layout and [fixed app positions](Workspaces.md#fixed-app-positions).

`workspace.set_apps` replaces the app list on an existing rule. Supply `workspace` and
`apps`. Commas separate rows and plus signs separate bundle IDs within a row. A number
followed by a colon sets the row's weight, which defaults to `1`. The value for the
[Lua example](Lua.md#fixed-app-positions) is
`37:com.example.a,37:com.example.b,26:com.example.c+com.example.d`. An invalid or duplicate
identifier leaves the rule unchanged.

The position of `workspace` in Lua determines its priority relative to window rules,
even if you add, clear or replace the app list later. A new rule created with
`workspace.set_rule` comes after all Lua window rules.

Both clear commands expect only `workspace`. `workspace.clear_apps` removes the app positions
and keeps the display binding. `workspace.clear_rule` removes the entire rule. The workspace
stays in its current location.

All four actions apply until the next successful Lua reload or app restart. When tiling is paused,
during a gesture, or while displays are changing, [placement](Workspaces.md#display-rules) waits
for the next stable reconciliation.

`desktop.status` reports the last confirmed main display UUID in `primaryDisplay` and rules by
workspace name in `workspaceRules`. Each entry contains `monitor`, `initialLayout`, and
`pending`. For fixed app positions, `apps` contains a list of bundle IDs per row, including
single-app rows. `weights` contains the weights in the same order. Both fields describe the
rule regardless of current occupancy. `display` gives the actual assignment, if any.
When tiling is stable and active,
`targetDisplay` shows the resolved destination and `fallback` indicates whether the main display
is standing in. `pending` is true when the assignment is pending or there's currently no
confirmed target. `windows[].atTarget` separately reports whether individual windows have
reached their frames.

### Workspace navigation

These three commands use the active display and its current macOS desktop. They take no
arguments. They neither create workspaces nor request a switch in Mission Control.

| CLI | IPC and Lua | MCP |
| --- | --- | --- |
| `hyprmacctl workspace next` | `workspace.next` | `workspace_next` |
| `hyprmacctl workspace previous` | `workspace.previous` | `workspace_previous` |
| `hyprmacctl workspace last` | `workspace.last` | `workspace_last` |

`desktop.status` returns the currently reachable destination names under `workspaceNavigation`,
for example `{"next":"10","previous":"1","last":"leer"}`. A missing destination omits the
corresponding key. The object is empty during a pause or display reconciliation.

`next` and `previous` cycle through
[occupied workspaces](Workspaces.md#navigation-on-the-current-desktop). `last` also considers
the last workspace you left even if it's empty. If there's no destination, active tiling accepts
the command without changing focus. All three names remain available for `workspace.focus`. Use
`hyprmacctl workspace focus last` to open the workspace named `last`.

### Global search

The [search](GettingStarted.md#global-search) only runs commands that the CLI and MCP offer too.

| CLI | MCP | Effect |
| --- | --- | --- |
| `launcher show` | `launcher_show` | Opens the search or closes it again. |
| `launcher list` | `launcher_list` | Returns `entries` with `kind`, `title`, and the commands in `steps`. |
| `window activate <ID>` | `window_activate` with `window` | Brings any open window forward. |
| `action run Calendar` | `action_run` with `name` | Runs a [Lua action](Lua.md#actions-for-the-search). |
| `app open com.apple.mail` | `app_open` with `bundle` | Opens an installed app. |

`launcher.list` contains private window titles, which `desktop.status` leaves out. Browser tabs
aren't part of the list. Use `browser.tab.search` for them. Unlike `window.focus`,
`window.activate` works while tiling is paused. Use IDs from `launcher.list` or
`desktop.status`.

### Directional navigation

`desktop.status` reports the focused window ID under `focused`. `window.focus` accepts an ID,
`next`, or the directions `left`, `right`, `up`, and `down`. The nearest overlapping edge in the
selected direction counts. For equal distances, the window whose center lies closer to the
source window's axis wins. Focus stops at the edge without wrapping around.

| CLI | MCP | Arguments |
| --- | --- | --- |
| `hyprmacctl window focus left` | `window_focus` | `window` |
| `hyprmacctl window swap focused up` | `window_swap` | `window`, `direction` |
| `hyprmacctl window move_monitor focused right` | `window_move_monitor` | `window`, `direction` |
| `hyprmacctl window resize_step focused down 40` | `window_resize_step` | `window`, `direction`, `points` |

`points` is an integer of at least two points. Direction determines the sign. Swapping changes
only the active layout. Moving between displays uses the visible workspace on the destination
display.

### Temporary maximization

`hyprmacctl window maximize focused toggle` and the MCP tool `window_maximize` use the same
arguments. `window` is a visible window ID or `focused`. `mode` accepts `on`, `off`, and
`toggle`. An explicit `off` for another window leaves the current maximization unchanged.
`desktop.status` reports `maximized` for each window. Maximization stays out of the saved
layout. Changing focus within the same workspace or toggling again restores the tiles.

### Resizing and the desktop edge

`animation.live_resize` uses the same arguments as `animation.stream`. The allowlist for direct
AX access excludes the app in question from screen recording. `desktop.reveal` with `mode` set
to `on`, `off`, or `toggle` controls the temporary reduction of the work area on the main
display. The status fields are `liveResizeApps` and `desktopEdge`.

### Tiling preview

`desktop.preview` takes `enabled` as a Boolean. The setting applies until the next successful
reload. Status reports it under `dragPreview`. During a gesture, `drag` contains the ID of the
window being dragged, the action (`kind` equal to `drop` or `resize`), the calculated target
rectangles (`frames`), the directly adjusted neighbors (`live`), and the number of visible
preview windows (`panels`). Coordinates use the form `[x, y, width, height]` in global points.

## Transport and results

The Swift module [HyprIPC](../../../Sources/HyprIPC) handles local transport. Each server
accepts only methods registered for it. A connection carries one line of
[JSON-RPC 2.0](https://www.jsonrpc.org/specification) and at most one response. Notifications
receive no response. Event subscriptions on the same connection are planned for later.

The desktop, browser, dictation and stage use `control.sock` under
`~/.hyprmac`, `~/.hyprbrowser`, `~/.hyprvoice` and `~/.hypravatar`.
HyprTerm uses `/private/tmp/hyprterm-<UID>-<PID>/control.sock`.
Each process locks its own directory. The current user owns it and group and other access are disabled. The
socket mode is `0600`. The server checks the client's user ID. This cannot distinguish different
programs running as the same user.

`LocalServer.stop()` releases the socket and directory lock before returning. A new server can
take over the same path immediately. Repeated stops leave the new owner untouched. Requests
already accepted may finish their responses on the existing connection. During shutdown, the
server waits only for endpoint release so the main thread remains available for these responses.

The MCP adapter communicates with the agent over
[stdio](https://modelcontextprotocol.io/specification/latest/basic/transports) and translates
[MCP tools](https://modelcontextprotocol.io/specification/latest/server/tools) into the
corresponding Command API. No open network port is required.

For longer actions, the response confirms only acceptance. The status command of each app
shows what happens next, `desktop.status` for windows and `avatar.status` for a film. HyprMac
also reports changes through `events.since`. A `--wait` option that waits for completion is
planned.

## Permissions

Only programs running under your user account can reach the [sockets](#transport-and-results). The
servers can't tell these programs apart, so connect only MCP clients you trust. Separate
permissions for each MCP client are planned. Filtering in the MCP adapter alone would not
protect the IPC servers.

## Lua and live reload

When loading the file, HyprMac evaluates it in a fresh Lua environment and collects
declarations. Among other things, the loader validates the names and arguments of
[commands for `bind`](Lua.md#commands-for-bind). With tiling active, all shortcuts must also
register successfully before HyprMac replaces the previous configuration. `desktop.status`
reports errors under `configError`.

The current version supports the [Lua functions](Lua.md#available-lua) for settings, shortcuts,
actions, and rules. Workspace templates, event handlers, and custom layouts are ideas for later
releases. There are no plans for a general IPC command to execute arbitrary Lua
code.
