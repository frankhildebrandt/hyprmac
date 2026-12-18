-- Optional app language (de, en, fr, es, it). Omit to follow macOS.
-- option("language", "fr")

-- Copy to ~/.config/hyprbrowser/config.lua to opt in. Reloads on save.
option("mode", "vertical") -- vertical, horizontal, minimal or content
option("sidebar_width", 232)
option("search_engine", "https://duckduckgo.com/?q={query}")

workspace("work")
workspace("private")

window("Development", { workspace = "work", autostart = true, restore = true })
window("Docs", { workspace = "work", mode = "horizontal", autostart = false })

-- Global while HyprBrowser is running. To launch on demand, move these two
-- shortcuts to HyprMac's config.lua (using the examples there) instead.
bind({ global = "cmd+ctrl+alt+1" }, "browser.window.activate", "Development")
bind({ global = "cmd+ctrl+alt+2" }, "browser.window.activate", "Docs")

-- These shortcuts apply only to the active browser window.
bind("cmd+n", "browser.window.new")
bind("cmd+shift+w", "browser.window.close", "current")
bind("cmd+l", "browser.location.show", "current", "current")
bind("cmd+t", "browser.location.show", "current", "new")
-- Closing a pin unloads it. The last visible ordinary tab closes the window if no pins remain visible.
bind("cmd+w", "browser.tab.close", "current", "current")
bind("ctrl+tab", "browser.tab.next", "current")
bind("ctrl+shift+tab", "browser.tab.previous", "current")
bind("cmd+alt+left", "browser.back", "current")
bind("cmd+alt+right", "browser.forward", "current")
bind("cmd+r", "browser.reload", "current")
-- Optional T3 actions. Use your own link. The web app uses the running local desktop.
-- bind("cmd+ctrl+9", "browser.t3.open_web", "current", "new", "t3-thread://v2/env/thread:123")
-- Native T3 window and refresh.
-- bind("cmd+alt+t", "browser.t3.open", "current", "window", "t3-thread://v2/env/thread:123")
-- bind("cmd+alt+r", "browser.t3.refresh", "current")
bind("cmd+1", "browser.workspace.switch", "current", "work")
bind("cmd+2", "browser.workspace.switch", "current", "private")
bind("cmd+q", "browser.quit")

-- Optional local shortcuts. Uncomment individual bindings to enable them.
-- bind("cmd+alt+p", "browser.tab.pin", "current", "current", "workspace")
-- bind("cmd+alt+shift+p", "browser.tab.pin", "current", "current", "window")
-- bind("cmd+alt+u", "browser.tab.unpin", "current", "current")
-- bind("cmd+alt+o", "browser.tab.open_start", "current", "current")

for key, operation in pairs({
  ["cmd+z"] = "undo", ["cmd+shift+z"] = "redo", ["cmd+x"] = "cut",
  ["cmd+c"] = "copy", ["cmd+v"] = "paste", ["cmd+a"] = "select_all",
}) do
  bind(key, "browser.edit", "current", operation)
end
