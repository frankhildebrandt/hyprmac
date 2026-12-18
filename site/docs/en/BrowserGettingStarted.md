# Get started with HyprBrowser

HyprBrowser is a standalone WebKit browser for Apple Silicon running macOS 26 or later. Each
window has its own tabs. Profiles let you separate work and personal sign-ins, for example. The
browser runs without HyprMac and requires neither Accessibility nor Screen Recording access.

## Installed app or local build

If `HyprBrowser.app` is already in **Applications**, open it there. If `hyprmacctl` is on your search path, you can omit
the `./` before the command in the examples below.

To build it yourself, you need Xcode with the macOS 26 SDK, Swift 6.2 or later, and XcodeGen.
Run this command in the [project](https://github.com/frankhildebrandt/hyprmac).

```sh
bash scripts/build.sh HyprBrowser
```

Extract `.build/HyprBrowser-arm64.zip`. The `HyprBrowser` folder contains the app, `hyprmacctl`, `browser.lua`, and this guide. Run the remaining commands in
Terminal from this folder. The HyprMac build includes the same CLI. In the extracted folder,
this guide links directly to `browser.lua`. If you build from the Git repository, links to other chapters
point to the corresponding commit on GitHub.

## First steps

Launch `HyprBrowser.app`. Click the address field and enter `swift.org`, for example. Without a Lua file, you can use the
interface and menu bar. There are no default keyboard shortcuts.

The CLI in the same folder can control the running browser. The first two commands open named
windows or focus them again.

```sh
./hyprmacctl browser window activate Development
./hyprmacctl browser window activate Docs
./hyprmacctl browser window mode Docs horizontal
./hyprmacctl browser tab open Docs https://swift.org/documentation/
./hyprmacctl browser tab search Docs swift 0
./hyprmacctl browser status
```

The browser accepts HTTP, HTTPS, and `about:blank`. It adds HTTPS for hostnames containing a dot and HTTP
for `localhost` and loopback addresses. The fixed address field accepts URLs. For a combination of
addresses, tab search, and web search, open **File → Address or Search**.

## Floating address bar

With the [Lua template](#optional-lua-configuration), **⌘L** opens the bar with the current
tab's address selected. **⌘T** or the **+** opens the same bar with an empty field. With ⌘T, a
new tab appears only once you confirm an address or web search. **Escape** or a click outside
the bar discards the draft.

Try typing `swift`. Below the first row, you'll see up to six matching tabs and pins for the current
window and profile. Select a match with **↑** or **↓** and press **Return** to switch to that
tab. Even with ⌘T, this opens no duplicate. Stay on the first row and press Return to open an
address or search DuckDuckGo for the text. HyprBrowser queries no external service while you
type.

### Configure shortcuts and the search engine

Add these lines to `~/.config/hyprbrowser/config.lua`. If you already use the older template, replace the existing bindings for
⌘L and ⌘T. Each combination may appear only once.

```lua
option("search_engine", "https://duckduckgo.com/?q={query}")
bind("cmd+l", "browser.location.show", "current", "current")
bind("cmd+t", "browser.location.show", "current", "new")
```

You can specify another HTTPS search URL with exactly one `{query}` parameter value, such as `https://www.google.com/search?q={query}`. The
browser encodes the search text for this parameter. Like any visited URL, the search URL may be
saved in the session.

## Windows and profiles

A browser workspace is a profile. Switching profiles leaves the window on the same HyprMac
workspace and macOS desktop. Each window keeps its own tab list per profile. If you open the
same profile in two windows, they share WebKit storage, including website sign-ins. Other
profiles use separate website data.

```sh
./hyprmacctl browser workspace create research
./hyprmacctl browser workspace switch Docs research
./hyprmacctl browser tab list Docs 0
./hyprmacctl browser workspace switch Docs default
```

Choose **Name Window…** in the view menu next to the navigation controls. In the profile menu,
**New Workspace…** creates a profile. Select it afterward to switch to it in this window.

Named windows retain their collections when closed. Closing an unnamed window removes its
collection. Give it a name first with `browser window rename <Fenster-ID> <Name>`, using its window ID and the new name. Find the IDs in `browser status`. When you quit the app, sessions
still open remain saved.

### Pin a tab

Click the globe in a web page's address field. Choose **Pin in This Profile** or
**Pin Across All Profiles in This Window**. A window-wide pin shows its origin profile and
keeps its sign-in when you switch profiles. An external link opens a regular tab in the origin profile and switches to
it. If you have trouble signing in, use **Open Start Page in a Regular Tab** in the pin menu. See
[Links and sign-in](BrowserInteraction.md#links-and-sign-in).

Use the pin icon to change the scope, edit the start address, name, and icon, or unpin the tab.
Unpinning keeps it as a regular tab in the origin profile.

**Before your first pin**, review the [schema change](Persistence.md#browser-session). Older
builds that support only schema 1 will no longer be able to open the session.

```sh
./hyprmacctl browser tab pin Docs current workspace
./hyprmacctl browser tab pin Docs current window
./hyprmacctl browser tab list Docs 0
```

### Close a tab or window

With the browser Lua template, **⌘W** unloads a selected pin. Save any pending input first. The
next time you select the pin, its start address opens. Even the last pin stays in place. On a
regular tab, **⌘W** closes the tab. If no other tabs or pins are visible, the window closes
too. An already empty window also closes. **⌘⇧W** closes the whole window.

In a named window, the remaining tabs stay saved. With `restore = false`, the browser discards them only the
next time you open the window. If an unnamed window has pins or tabs in other profiles,
HyprBrowser shows their count first. **Cancel** keeps all tabs and pins. To keep the session,
cancel and name the window. **Discard All Tabs** removes this window's collections. The
profiles retain their website data.

### Choose a view

Use the **Window** menu to bring back a named window with its tabs. The **View** menu controls
the appearance of each window. A manual selection applies until you choose **Use Lua Settings**.

| View | Where are my tabs? |
| --- | --- |
| **Vertical Tabs** (`vertical`) | In the sidebar on the left with a search field. |
| **Horizontal Tabs** (`horizontal`) | In the tab row above the page. |
| **Compact Bar** (`minimal`) | In the tab count menu next to the address. |
| **Content Only** (`content`) | Move the pointer to the left edge of the window to reveal the sidebar. |

When HyprMac tiles the window, the title bar and window controls disappear. Use the [handle in
the browser toolbar](BrowserInteraction.md#title-bar-when-tiled) to move it. You'll see the
native title bar when the window is floating, tiling is paused, or HyprMac isn't running.

### Search many tabs

In **Search Tabs**, enter part of a title, address, pin name, or start address. Return selects
the first match. Search finds all visible pins, including those from other profiles in this
window. The CLI returns up to 20 matches at a time. If the response includes `next`, use its value
in place of `0` for the next page. The query loads no web pages.

## Open T3 Code

### Open a thread on the website

Paste a shared link such as `https://app.t3.codes/threads/env/thread%3A123`
or `t3-thread://v2/env/thread:123` into either address field.
**Return** opens `https://app.t3.codes/env/thread%3A123`. This works without
an MCP connection. If needed, sign in on the website and connect the
environment there. MCP authorization applies only to the client.
If a valid v2 link would conflict with a reserved web route, you can
still open it in a native T3 tab.

Open the floating bar with **⌘L** or **⌘T** and type `@t3`. To enable search,
connect the active profile using **Open Sign-In Page** and the verified MCP
endpoint from step 2 below. This works even without a native tab.
Once connected, `@t3` shows recent threads. **Disconnect** in the bar ends
the MCP connection for all windows in this profile. You stay signed in
on the website. Use `@t3 swift` to filter by
thread title or project name. **Return** opens the first match. You can
also select one with the arrow keys or click it. **Escape** discards your input.

Without the prefix, matching threads appear alongside open tabs. The first
row still opens an address or web search. **⌘L** replaces a regular page,
while **⌘T** opens a new web tab. Pins and native tabs stay intact.
If the thread is already open as a web page in the same window and profile,
the browser switches to it.

### Use the native view

1. In the floating address bar, paste a link in the format `t3-thread://v2/env/thread:123`.
   **Open T3 Tab** opens the thread in a tab in the current profile. **Open Separate T3 Window**
   displays the thread in its own HyprBrowser window. Opening the link again finds the window
   even if you renamed it. If the named window is closed and `restore = false` applies to it,
   the link opens the thread in a new window. The other tabs stay closed. The existing web
   page stays intact.
2. Copy the **MCP URL** from **Settings → Sharing & access** in the desired T3 environment.
   Verify the server, enter the URL in the T3 tab, and choose **Open Sign-In Page**. In the system
   browser, allow only the access you need. See [connection details](T3Client.md) for permitted
   endpoints.
3. **Refresh** loads the latest history and status. For longer conversations, use
   **Load Earlier Messages**. Refresh again for tasks in progress. **Projects** shows projects
   on the connected server. Select a project and open one of its threads as a tab or window.
4. With write access, **Send** sends a message to the displayed thread. Read-only subagents
   support viewing only. For a new thread, first select the project under **Projects**, enter
   the first message, and choose **Start New Thread**. Open the result via **Thread Started**.
   If the response is unclear, check the history or project list before trying again.

An unconfirmed request blocks further writes on this connection. You can still read. Use
**Check Thread Start with T3** to find a thread after losing a response. If the server doesn't support
this query, check the thread list yourself. If delivery is uncertain, check the conversation
history. **Manually Verified – Allow Writing Again** only clears the block. An agent may have
written the message. HyprBrowser shows its origin and, when available, the sending thread's ID.
**Via MCP** identifies inputs received through MCP without a known sender thread. This
includes messages you wrote in HyprBrowser yourself.

If only the session has expired, choose **Reconnect**. As long as this button appears,
authorization and any pending request survive a connection error. Try again later and use
**Refresh** to reload history after reconnecting. If authorization has expired, choose
**Open Sign-In Page**. The new sign-in carries over no old receipts. Check history or the
thread list before another request. HyprBrowser never repeats a write.

Use **Disconnect** to switch servers. This affects all windows in this profile. Even after
closing the last T3 tab, you can choose **Disconnect T3 in This Profile** in the workspace
menu. Closing and unloading remove only the browser view. The task keeps running in T3. A
window-wide pin shows only its origin in other profiles. Use **Switch to Profile** to return to
the thread. After a restart, you must explicitly reconnect. Drafts aren't saved when switching
tabs or profiles.

## Optional Lua configuration

For Lua, the browser needs LuaJIT at `/opt/homebrew/opt/luajit/bin/luajit`. After installing it with `brew install luajit`, you can copy the bundled
template. `cp -n` preserves any existing configuration.

```sh
mkdir -p ~/.config/hyprbrowser
cp -n browser.lua ~/.config/hyprbrowser/config.lua
./hyprmacctl browser config reload
```

In the repository, the [template](../../../Examples/browser.lua) is at `Examples/browser.lua`. In that case, use this path
as the source for `cp -n` and `.build/release/hyprmacctl` for the CLI.

The template creates `work` and `private`. Both store website data persistently. The name `private` doesn't indicate
incognito mode here. HyprBrowser reloads changes automatically when you save. Errors appear in
`browser status` under `configError`. The last valid configuration stays active. Autostart and restoration apply only when
opening the corresponding windows.

In the template, ⌘⌃⌥1 and ⌘⌃⌥2 activate the `Development` and `Docs` windows while the browser is running.
Assign each global shortcut in only one app. To launch through HyprMac, place the corresponding
binding in its Lua file. Inside the browser, examples include ⌘L for the address, ⌘T for a new
tab, and ⌘W to [close](#close-a-tab-or-window). Without the corresponding `bind` lines, the
shortcuts remain free. The additional pin examples are commented out. Remove the leading `--` for
the shortcuts you want.

Copy (⌘C) and paste (⌘V) also require active bindings. The template sets both in a loop.
In your own configuration, add only the lines for shortcuts you haven't already assigned.

```lua
bind("cmd+w", "browser.tab.close", "current", "current")
bind("cmd+shift+w", "browser.window.close", "current")
bind("cmd+c", "browser.edit", "current", "copy")
bind("cmd+v", "browser.edit", "current", "paste")
```

### Interface language

By default, the app uses the language selected for it in macOS. To use French, open the
app's `config.lua` and add `option("language", "fr")`. Supported values are `de` (German),
`en` (English), `fr` (French), `es` (Spanish), and `it` (Italian). Without a Lua override,
macOS picks the first supported language in your list. The app falls back to English
if none of your preferred languages are supported or if an individual translation is missing.

Menus and views switch languages when you save the file. If a value is invalid, the last
valid configuration stays active. Remove the line to return to the macOS language setting.
Other apps are unaffected.

## CLI, MCP, and stored data

`./hyprmacctl --help` lists the commands. For an MCP client, use the absolute path to this copy of `hyprmacctl` as the program
and `mcp` as its only argument. The connection uses standard input and output. For example, the `browser_window_activate`
tool accepts `{"window":"Docs"}`. The CLI and MCP [browser commands](Control.md#browser-commands) require the
browser app to be running. Use `browser_status` to query window names and IDs first. Closed named sessions
also appear in `windows`. Check `open`.

Sessions, including titles and URLs, reside in `~/.hyprbrowser/session.sqlite3`. WebKit manages cookies and other website data
separately. Tab lists and search can expose sensitive URLs. Connect only trusted MCP clients.
Quitting the browser closes the local socket `~/.hyprbrowser/control.sock`.

## Restoration limits

When restoring a session, HyprBrowser loads only the selected web pages. Once loaded, pages may
occupy memory until you close the tab or window. A restart doesn't restore form contents or the
full browsing history. Smart Folders, UserScripts, UserStyles, and automatic unloading are
planned for later stages. This package is a local development build for evaluation. See [Using
HyprBrowser](BrowserInteraction.md) and [Architecture and milestones](HyprBrowser.md) for
details.
