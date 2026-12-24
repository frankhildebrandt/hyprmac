-- Optional app language (de, en, fr, es, it). Omit to follow macOS.
-- option("language", "fr")

-- HyprMac default config. Copy to ~/.config/hyprmac/config.lua to activate.
option("gap", 8)
option("focus_mouse", false)
option("drag_preview", true)
option("layout_ms", 300)
option("move_ms", 180)
option("resize_ms", 250)
bezier(0.25, 0.1, 0.25, 1)

-- Optional. Use an exact bundle ID from desktop status. Requires Screen Recording.
-- stream("com.example.chat")

-- Resize this app directly during a drag. Takes priority over stream() for the same ID.
-- live_resize("com.example.editor")

-- Optional workspace placement. Layout applies only when creating the workspace.
-- workspace("code", { monitor = "main", layout = "master" })
-- workspace("chat", { monitor = "portrait" })
-- Replace this example UUID with a display key from hyprmacctl desktop status.
-- workspace(7, { monitor = "6981B4D4-97A6-433A-BED6-B0D08FDDF971" })

-- Optional Dwindle rows. Put rule() exceptions first and replace the sample bundle IDs.
-- Omit weights for equal heights. Empty positions use no space.
-- workspace(6, {
--   monitor = "portrait",
--   apps = {"com.example.a", "com.example.b", {"com.example.c", "com.example.d"}},
--   weights = {37, 37, 26}
-- })

-- Only bindings in your active config.lua reserve global shortcuts.
-- HyprVoice owns press and release. In ~/.config/hyprvoice/config.lua (voice.lua):
-- bind("rightalt", "voice.hold")
-- Optional HyprMac shortcut for HyprVoice settings while HyprVoice is running.
-- bind("ctrl+alt+cmd+v", "voice.settings")
-- Optional HyprAvatar shortcuts. The first one launches the app if needed.
-- bind("ctrl+alt+cmd+a", "avatar.activate")
-- bind("ctrl+alt+cmd+g", "avatar.gesture", "present")
local step = 40
for _, direction in ipairs({"left", "right", "up", "down"}) do
  bind("ctrl+alt+" .. direction, "window.focus", direction)
  bind("ctrl+alt+shift+" .. direction, "window.swap", "focused", direction)
  bind("ctrl+cmd+" .. direction, "window.resize_step", "focused", direction, step)
  bind("ctrl+cmd+shift+" .. direction, "window.move_monitor", "focused", direction)
end

for i = 1, 9 do
  bind("ctrl+alt+" .. i, "workspace.focus", i)
  bind("ctrl+alt+shift+" .. i, "window.move", "focused", i)
end

bind("ctrl+alt+tab", "workspace.next")
bind("ctrl+alt+shift+tab", "workspace.previous")
bind("ctrl+alt+space", "workspace.last")

-- Search all windows, Lua actions, browser tabs and apps.
bind("ctrl+alt+cmd+p", "launcher.show")

-- Optional named actions for the search. A function may run several commands in order.
-- action("Morning", function()
--   run("workspace.focus", 1)
--   run("app.open", "com.apple.mail")
-- end)
-- action("Stats", "app.open_terminal_tool", "stats")
-- An action can have a shortcut too.
-- bind("ctrl+alt+cmd+m", "action.run", "Morning")

bind("cmd+ctrl+alt+right", "desktop.reveal", "toggle")
bind("ctrl+alt+d", "layout.set", "dwindle")
bind("ctrl+alt+m", "layout.set", "master")
bind("ctrl+alt+n", "window.focus", "next")
bind("ctrl+alt+return", "window.maximize", "focused", "toggle")
bind("ctrl+alt+f", "window.set_floating", "focused", true)
bind("ctrl+alt+t", "window.set_floating", "focused", false)

-- Match bundle ID, destination (empty means current), floating, optional title substring.
-- rule("com.apple.calculator", "", true)
-- rule("com.apple.Terminal", "code", false, "HyprMac")
-- Programs without a bundle ID need an empty one and a title.
-- rule("", "", true, "Android Emulator")

-- Optional. Install the separate prototype at /Applications/HyprTerm.app first.
-- bind("ctrl+alt+cmd+return", "app.new_terminal")
-- Define "stats" in ~/.config/hyprterm/config.lua before enabling its global shortcut.
-- bind("ctrl+alt+cmd+b", "app.open_terminal_tool", "stats")
-- For a local close shortcut, use terminal.lua in ~/.config/hyprterm instead.

-- Optional. Choose one owner per global shortcut (HyprMac or HyprBrowser).
-- bind("cmd+ctrl+alt+1", "browser.window.activate", "Development")
-- bind("cmd+ctrl+alt+2", "browser.window.activate", "Docs")
