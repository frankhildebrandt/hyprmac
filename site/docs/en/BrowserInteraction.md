# Using HyprBrowser

[Quick start](BrowserGettingStarted.md) · [Architecture and milestones](HyprBrowser.md) · [Lua
and live reload](Control.md#lua-and-live-reload)

The [sample configuration](../../../Examples/browser.lua) and the [Command
API](Control.md#browser-commands) use the same actions as the interface. Smart Folders and
automatic unloading are planned.

[Open T3 Code](BrowserGettingStarted.md#open-t3-code) covers the local web app and the native view. Web addresses
from a T3 tab open in a separate web tab. T3 pins are visible across profiles only with `window`
scope. Their content stays protected there until you explicitly switch profiles.

## Named windows

```lua
workspace("work")
window("Development", {
    workspace = "work", mode = "vertical", restore = true, autostart = true
})
bind({global = "cmd+ctrl+alt+1"}, "browser.window.activate", "Development")
bind("cmd+l", "browser.location.show", "current", "current")
bind("cmd+t", "browser.location.show", "current", "new")
bind("cmd+w", "browser.tab.close", "current", "current")
```

| Action | Meaning |
| --- | --- |
| `browser.window.activate` | Reuse the window, opening or restoring it from minimization if needed, and focus it |
| `browser.window.toggle` | Toggle window visibility and keep the session |
| `browser.window.mode` | Select a window view or use `configured` to return to the Lua default |
| `browser.window.summon` | Planned action to bring a window to the current HyprMac workspace |
| `browser.window.close` | Close the window and preserve the named session |

The CLI, MCP, and Lua use the same command, for example `hyprmacctl browser window activate Development`, `browser_window_activate`, and `browser.window.activate`. Scripts can also specify a
stable ID. A corresponding global HyprMac binding can start the installed browser on
activation. A status query never starts an app. If a target is unreachable, the action must
never pass to another session.

`browser.tab.close` also closes the window with the last regular tab if no pins remain visible there. In a named
window, the action removes only that tab from the session. `browser.window.close` retains all tabs and pins in named
windows. Both actions require [confirmation](Control.md#closing-with-confirmation) before
discarding pins or tabs from other profiles in an unnamed window.

## Configuration and startup

`~/.config/hyprbrowser/config.lua` belongs exclusively to the browser. To use this file, the browser needs LuaJIT at `/opt/homebrew/opt/luajit/bin/luajit`. Without
the file, no keys are registered. Browser Lua uses regular `bind("cmd+t", …)` calls for local shortcuts and `bind({global = "…"}, …)`
for system-wide shortcuts while the browser is running. In the separate HyprMac Lua file, `bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")`
remains global. Only one app should register this combination.

HyprBrowser validates all declarations first. A reload can add profiles and change appearance.
It leaves windows open and skips applying changed startup settings to open tabs. An invalid
file or a shortcut already in use leaves the last working configuration active.

- Without options, a window uses `default`, `restore = true`, and `autostart = false`. On a normal launch, the browser opens configured
  autostart windows and restores other previously open, unconfigured windows. If none are open,
  an empty window appears.
- A targeted launch from HyprMac skips the extra empty window and the remaining configured
  autostart windows.
- `restore = false` removes all tabs and pins from this window on reopening and uses the configured workspace.
  Website data and other windows' collections remain intact.
- `option("mode", "vertical")` sets the global default. A window can override it with `mode`. `option("sidebar_width", 232)` allows 160 to 480 points.

## Interface

The vertical sidebar (`vertical`) contains the address, tabs, search, and workspace selector. `horizontal` places
the address and tab rows above the web page. **Compact Bar** (`minimal`) groups tabs in a menu.
**Content Only** (`content`) shows the web page with a sidebar you can hide along the left edge. A
manual selection applies per window and takes precedence over Lua defaults until you select `configured`.

### Title bar when tiled

When HyprMac tiles a browser window, HyprBrowser also uses the title bar area. The window
controls disappear. You can still drag the window using the dotted handle in the navigation bar
or sidebar. In **Content Only**, move the pointer to the left edge first.

A floating window keeps its normal title bar. Pausing or quitting HyprMac restores it in the
other windows too. This leaves the selected view, profile, and tabs unchanged. Older HyprMac
versions without tiling status retain the normal appearance.

In the view menu, **Name Window…** lets you edit the existing name. **New Workspace…** in the
profile menu creates an additional profile. Switching to it remains a separate action.

Search filters titles, addresses, pin names, and start addresses of visible tabs in this
window. It also finds unloaded pins without loading the pages. Regular tabs and local pins from
other profiles stay hidden. A new tab, a different view, or a profile switch resets the filter.
The same applies if the filter would hide the newly selected tab. `browser.tab.search` uses the same search and
leaves the selection and search text in the window unchanged.

The [floating address bar](BrowserGettingStarted.md#floating-address-bar) uses the same local
filter for up to six tabs and adds up to six T3 matches from the running local
desktop in the active profile. With `@t3`, only threads appear. If the matching
MCP grant is missing, the bar shows the verified local endpoint or prompts
you to start T3 Code. Only a click starts sign-in. Even when showing tabs
alongside threads, the browser never queries a remote T3 connection.
The browser never forwards these queries
or malformed thread links to a search engine. Switching tabs or profiles
discards the draft. The browser reads the search engine from its current
configuration when you confirm. Selecting a thread never navigates a pin
or opens a page using a foreign pin’s profile.

Both address fields open confirmed thread links in the local web app.
Pressing **Return** on the unchanged address of the visible local thread
keeps the current view and any open panels intact. To navigate to a
thread, use its plain link without parameters or a fragment.
For a v2 link, the floating bar also lets you explicitly choose a native
tab or a separate T3 window. Regular websites, local development servers
and navigation within WebKit keep their usual behavior.

- A hidden sidebar takes up no space. It appears as an overlay at the window edge. The edge
  zone is five points wide. Showing begins after 150 ms and hiding after 300 ms. The animation
  lasts 180 ms using the Bézier curve `(0.25, 0.1, 0.25, 1)`.
- **Pin Sidebar** switches to `vertical` and **Hide Sidebar** to `content`. For custom shortcuts in browser Lua,
  use `browser.window.mode` with the target `current` and the corresponding view.

Later, Lua should control position, spacing, colors, transparency, radii, and animations for
individual elements. Defaults per workspace, window, and website are planned. An adaptive view
should evaluate window width only after an animated resize. Manual intervention may interrupt
the transition.

## Pinned tabs

Open a web page and click the globe on the left of the address field. With vertical and
horizontal tabs, you can also open a tab's context menu. In **Content Only**, move the pointer
to the left edge of the window first. In **Compact Bar**, use the tab count to select tabs and
**Manage Pinned Tabs** to edit even inactive pins.

| Action | Visibility |
| --- | --- |
| **Pin in This Profile** (`workspace`) | Only in this window and its selected browser profile |
| **Pin Across All Profiles in This Window** (`window`) | In all profiles of this window. The pin shows its origin profile. |
| **Unpin Tab** | As a regular tab in the origin profile of the same window |

A browser profile is independent of the window manager's workspace. Even two windows using the
same profile have separate pins. Select the other scope in the pin menu to change visibility.
The tab ID and WebKit storage stay intact. If you're in “Personal” and restrict a pin from
“Work” to “Work” or unpin it there, it disappears from “Personal”. That profile returns to its
previous local selection if it still exists.

The tab list starts with window-wide pins, followed by pins from the active profile and then
regular tabs. Each tab appears exactly once. `browser.tab.next` and `browser.tab.previous` use this order. Each profile remembers its
selection per window, even for a pin from another profile.

### Start address and unloading

When you first pin a tab, the pin uses the current HTTP or HTTPS address. During navigation,
wait until the browser has confirmed the new main page. This also applies to redirects. If a
restored tab has no WebView yet, you can pin its saved address directly without loading the
page.

Choose **Edit Pinned Tab…** to enter a start address, a name, and an icon (one character or emoji).
Without a name, the pin uses the page title or hostname. To switch to a different website,
unload the pin first. When pinning, choose a stable address without sensitive sign-in
parameters whenever possible.

**Unload Pin**, the close icon, and `browser.tab.close` (**⌘W** with the [Lua template](../../../Examples/browser.lua))
release the WebView. You may lose unsaved forms and page history. The outlined pin icon stays
in the list, even for the last pin. The start address loads in the original profile only when
you next select the pin. The [pin commands](Control.md#pins-via-cli-and-mcp) also work with the
UUID of an unloaded pin.

### Links and sign-in

**Example with two profiles.** You're in “Personal” and select a window-wide pin from “Work”.
The window stays in “Personal”. The page continues using the “Work” sign-in. If you click an
external link in the pin, the same window visibly switches to “Work” and opens a regular tab
there. This also applies to an external destination entered in the current tab via **⌘L**. If
you explicitly open a new tab via **⌘T**, it appears in the active profile.

Within a pin, you can navigate on the same host with the same protocol and port. Switching from
HTTP on port 80 to HTTPS on port 443 is allowed. Subdomains, switching back to HTTP, and other
port changes fall outside the pin. If you activate a GET link by clicking or pressing Return,
HyprBrowser opens such a destination in a regular tab in the origin profile. This also applies
to links with `target="_blank"`. Activation applies once to the exact link destination. If a script changes the
destination or cancels the click, or HyprBrowser cannot confirm activation, no new tab opens.

Automatic redirects across this boundary, external form submissions, and scripted clicks or
pop-ups neither open an external tab nor switch profiles. HyprBrowser never replays POST data
or passes a rejected address to another profile. The boundary applies to the main page.
Embedded frames can still load resources from other hosts.

There's no blanket exception for single sign-on (SSO). A notice appears when main page
navigation is blocked. Choose **Open Start Page in a Regular Tab** there or in the pin menu.
HyprBrowser opens the saved start address in the origin profile. Sign in there if needed,
select the pin again, and reload it. If the website requires an external redirect on every
visit, use the regular tab.

After rejection, the existing page can still update its title and address within its website.
**Reload** uses the start address in the blocked pin. After unpinning, the regular tab reloads
the current page again. Unsupported destinations such as `mailto:`, `tel:`, or `blob:` show no sign-in notice.

## Planned Smart Folders

Smart Folders are intended as saved filters by host, path, playback, or last use, for example.
They can search a workspace or window. Matches reference the original IDs. A tab can appear in
several results. Search leaves sleeping web pages unloaded.

## Memory and resuming sessions

At startup, only the pages selected in open windows load initially. Loaded pages stay in the
background until the tab or window closes. For automatic unloading, we plan 30 minutes of
inactivity for regular tabs and two hours for pins. Under memory pressure, tabs unused the
longest take priority for unloading. `keep_alive` applies from the first load. Audio, conferences, active
downloads, and detected unsaved changes need protection. Detection and its limits need testing
before automatic unloading.

Unloading preserves the tab ID. On reopening, the tab uses the original data store. A plugin
system, full browser extensions, and transferring live sessions between engines are outside the
requirements for the first WebKit release.
