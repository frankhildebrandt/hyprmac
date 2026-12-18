# HyprBrowser

[Get started with HyprBrowser](BrowserGettingStarted.md) · [System
architecture](Architecture.md) · [Using HyprBrowser](BrowserInteraction.md) · [Command
API](Control.md)

HyprBrowser is a standalone app for Apple Silicon running macOS 26 or later. It starts with
AppKit and WebKit even when HyprMac is closed. SIP stays enabled. This document describes the
agreed design and implementation order.

## Modules

| Module | Responsibility |
| --- | --- |
| `HyprIPC` | Local sockets, access control, and JSON-RPC for independent processes |
| `HyprConfig` | Read Lua, validate keys, and watch files for changes |
| `HyprBrowserControl` | Browser command names, parameters, and validation for the app, CLI, MCP, and Lua |
| [`HyprT3`](T3Client.md) | MCP and OAuth for one connection per profile |
| `HyprBrowserKit` | Sessions, SQLite, startup rules, and command handling |
| `HyprBrowserApp` | Windows, SwiftUI views, WebKit, and reconciliation with the saved session |

The app requires neither the HyprMac process nor its layout core. Link collections and custom
scripts and styles will follow later.

## Who owns what?

| Object | Identity and state |
| --- | --- |
| Browser workspace | Stable UUID, name, and website data |
| Browser window | Stable UUID, optional unique name, open workspace, and its own view |
| Window and workspace | Their own ordered tabs, local selection, and optionally the ID of a selected window-wide pin from another profile |
| Tab | UUID, typed content, and an optional pin with origin profile, scope, and unloaded state |
| HyprMac | Display, native desktop, tiling workspace, frame, and intended focus |

A browser workspace is a profile. The key for a tab collection combines **window ID and
workspace ID**. Two windows in `work` use the same website data. Both can open GitHub with the same
sign-in and navigate independently. If only the first window switches to `private`, the second view
stays in place. On return, the first window restores its own selection.

A [pin](BrowserInteraction.md#pinned-tabs) stays in its tab's record. For display, the window
lists window-wide pins from its collections ahead of local pins and regular tabs from the
active profile. Each ID therefore remains unique. Selecting a window-wide pin from another
profile overrides the local selection until the user chooses another tab or the pin becomes
unavailable there.

A window name is an alias. Renaming preserves its ID and collections. Restoration never uses a
web page title, URL, or transient macOS window number as a key. Reactivation opens at most one
window with that name. Closing preserves the named session. `autostart` determines which defined windows
should appear at startup. `restore` controls whether their previous session returns.

## Native tabs

[`BrowserTab.Content`](../../../Sources/HyprBrowserKit/BrowserTab.swift) distinguishes a web page with an address and
title from a T3 reference. A T3 tab uses SwiftUI in all four views. The browser evaluates the
link only on confirmed input or a [command](Control.md#t3-code). WebKit receives neither a
WebView nor a data store for this tab. Web navigation and redirects cannot request T3 actions.

The connection belongs to the profile. Native T3 actions run asynchronously, at most one at a time
per profile. The response belongs to the original tab ID and connection. After unloading, it
cannot overwrite another view. The [quick start](BrowserGettingStarted.md#open-t3-code)
explains sign-in and usage.

### Thread search and web tabs

HyprBrowser checks the [running T3 desktop](T3Client.md#discover-the-local-desktop)
off the main actor for web and search commands. An IPC request waits on its
client queue for up to two seconds for discovery. The reply returns a tab ID
only after the model commits the change. The window ID, profile, selection
and pin must still match the original request. If the page changes its own
address during discovery, HyprBrowser can still open a new tab but leaves
the current page intact. Closing the window, editing a new draft or
submitting a newer navigation request cancels pending navigation.

Opening the location bar or requesting a search can refresh the in-memory
index once per minute. The active profile’s MCP grant must match the local
address, process ID and environment ID. A remote native connection stays
open and receives no search requests. This separate read uses the matching
MCP session and fetches up to ten pages each of
projects and threads, including pages after empty ones. If the client skips
links, pagination stops advancing, or more pages remain after the limit,
`@t3` warns that some threads may be missing. Search text stays
local. The index contains only thread and project metadata. Losing the
session or disconnecting invalidates the index and its keys. Indexing
does not occupy the native command slot.

Confirming a match opens the original local route in a regular WebKit tab.
HyprBrowser reuses only tabs at the same local origin in the target window
and active profile. The usual page title and address become part of the
browser session. Existing pages and saved addresses stay unchanged.
MCP authorization and website pairing remain separate.

## From keystroke to page

1. The menu, Lua binding, CLI, or MCP sends the same action. The CLI routes `browser.*` directly to the
   private browser socket. Both apps have their own servers, lock files, configurations, and
   lifecycles.
2. The browser validates the target and parameters. Its model processes changes serially using
   stable IDs. An invalid action leaves the session unchanged.
3. SQLite stores the logical change in a transaction. The interface then reconciles open
   windows, visible tabs, and the selected view. WebKit events carry the tab ID to prevent late
   feedback from overwriting the currently selected page.
4. AppKit provides the windows. The selected web tab gets a WebView on demand. A browser
   workspace gets a persistent [WebKit data
   store](https://developer.apple.com/documentation/webkit/wkwebsitedatastore) with its UUID.
   Before creating the WebView, the `PagePool` always selects the origin profile's store. This also
   applies the first time a pin loads after unloading or restarting. The tab ID remains the key
   for the same WebView as long as it stays loaded.
5. HyprMac can initially manage the windows through its standard macOS integration. The future
   direct [animation handoff](Animations.md#two-paths-to-the-same-layout-target) uses the
   window ID, revision, target, shared start time, duration, and curve. Exactly one component
   executes a movement. After a disconnection, the browser's own windows and sessions remain
   accessible.

## Pinned tab navigation

For an existing WebView, the shared command handler checks before the first pin that the saved
and displayed addresses belong to the confirmed main page. WebKit reports a document change
through
[`didCommit`](https://developer.apple.com/documentation/webkit/wknavigationdelegate/webview%28_%3Adidcommit%3A%29).
The corresponding [`WKNavigation`](https://developer.apple.com/documentation/webkit/wknavigation) associates
late feedback with the correct load. For jumps within the document and directly resuming a
history entry, the WebView may show the expected address without a new load. Jumping to the
same anchor again, even an empty `#`, keeps the displayed document. Once WebKit reports a new
load, pinning waits for confirmation again.

The type of [`WKNavigationAction`](https://developer.apple.com/documentation/webkit/wknavigationaction) alone is
insufficient to open external tabs. A script in a separate
[`WKContentWorld`](https://developer.apple.com/documentation/webkit/wkcontentworld) records the exact
destination of a [trusted
click](https://developer.mozilla.org/en-US/docs/Web/API/Event/isTrusted) in the source frame.
The query in the policy callback consumes this evidence exactly once. The comparison uses
Foundation URL encoding for both addresses. This keeps a link destination such as `filter[state]=open` valid
without decoding encoded delimiters or changing parameters. The query also checks whether the
page canceled the click or changed the destination. Without usable evidence, the pin opens no
external tab. The [navigation rules](BrowserInteraction.md#links-and-sign-in) protect the
selection, profile, and saved address. They provide no network filtering. WebKit may already
have requested a redirect before HyprBrowser rejects the response.

## Storage and boundaries

Lua describes defaults. The database contains versioned session data and the mapping between
IDs, tabs, and selections. The first pin upgrades the [browser
session](Persistence.md#browser-session) to schema 2. Changes write only affected index,
window, and tab records. An unknown schema or damaged session produces a clear error message.
The original data remains available for diagnosis.

The engine manages cookies, Local Storage, IndexedDB, and caches per workspace. HyprBrowser
copies them into neither the session nor status responses. When switching engines, the same
workspace gets a separate store for that engine. You may need to sign in again. Session
restoration guarantees neither unsaved forms nor a running web app.

The model core is independent of AppKit and WebKit types. The first integration encapsulates
WebKit. The interface grows as operations become necessary.
[CEF](https://github.com/chromiumembedded/cef) is the candidate for Chromium. Gecko requires a
separate feasibility test on macOS.
[GeckoView](https://source.firefox.dev/docs/mobile/android/geckoview/index.html) targets
Android. Plans include a default engine, workspace defaults, and specific overrides per domain
or tab.

## Milestones and acceptance criteria

| Milestone | Acceptance criteria |
| --- | --- |
| Shared IPC | Two local servers run independently. Existing HyprMac commands remain compatible. |
| Session core | Two named windows retain their own tabs per workspace after switching, closing, and restarting. |
| HyprBrowser 0.1 | Standalone app bundle, WebKit, address bar, tabs, workspaces, SQLite, Lua with live reload, CLI, and MCP. The browser works without the window manager. |
| Pins | Profile-specific and window-wide pins use their origin profile even after unloading and restarting. |
| HyprMac integration | Lua shortcuts reach named windows. Direct assignment and animations are tested across multiple displays. |
| Further development | [Smart Folders and memory policies](BrowserInteraction.md), scripts, restoring closed items, named session snapshots, local backups, JSON export, and import from Zen and Firefox. |

Tests without windows check the model, persistence, permission boundaries at the local socket,
and the same commands through CLI and MCP. Future load measurements will use 500 and 1,000
saved tabs and track startup time, memory usage, and the number of active WebViews. Every
visible system test requires Frank's explicit prior approval for that specific run.

### Separate WebKit test for pins

`swift test` skips `webKitPinNavigation()`. Only after Frank explicitly approves the individual run may `python3 scripts/test-browser-pins.py` enable the test. The
script builds the tests, starts two local HTTP servers on `127.0.0.1`, and shows one nonactivating helper
window measuring 360 × 160 points. Mouse and Return key events go directly to the test WebView.
The test uses temporary SQLite files and nonpersistent WebKit stores.

The 14 cases cover clicks and Return with and without `target="_blank"`, middle clicks, special characters in
link destinations, redirects after GET and POST, synthetic clicks, pop-ups, and canceled and
rewritten links. After a redirect and after repeated jumps to `#usage` or `#`, the test also checks
title and history changes. One case covers unpinning. Only this separate run tests interaction
with real WebKit callbacks.
