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
-- The last tab closes the window. Unnamed windows ask before discarding other profiles' tabs.
bind("cmd+w", "browser.tab.close", "current", "current")
bind("ctrl+tab", "browser.tab.next", "current")
bind("ctrl+shift+tab", "browser.tab.previous", "current")
bind("cmd+alt+left", "browser.back", "current")
bind("cmd+alt+right", "browser.forward", "current")
bind("cmd+r", "browser.reload", "current")
bind("cmd+1", "browser.workspace.switch", "current", "work")
bind("cmd+2", "browser.workspace.switch", "current", "private")
bind("cmd+q", "browser.quit")

for key, operation in pairs({
  ["cmd+z"] = "undo", ["cmd+shift+z"] = "redo", ["cmd+x"] = "cut",
  ["cmd+c"] = "copy", ["cmd+v"] = "paste", ["cmd+a"] = "select_all",
}) do
  bind(key, "browser.edit", "current", operation)
end
