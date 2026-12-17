-- A file replaces the built-in key bindings.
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

for i = 1, 9 do
  bind("ctrl+alt+" .. i, "workspace.focus", i)
  bind("ctrl+alt+shift+" .. i, "window.move", "focused", i)
end

bind("cmd+ctrl+alt+right", "desktop.reveal", "toggle")
bind("ctrl+alt+d", "layout.set", "dwindle")
bind("ctrl+alt+m", "layout.set", "master")
bind("ctrl+alt+n", "window.focus", "next")
bind("ctrl+alt+f", "window.set_floating", "focused", true)
bind("ctrl+alt+t", "window.set_floating", "focused", false)

-- Match bundle ID, destination (empty means current), floating, optional title substring.
rule("com.apple.calculator", "", true)
-- rule("com.apple.Terminal", "code", false, "HyprMac")
