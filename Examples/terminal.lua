-- HyprTerm only. Copy to ~/.config/hyprterm/config.lua and open a new window.
-- option("language", "de")
-- Command-click opens each web link in a new HyprBrowser window by default.
-- Use "new_tab" for the last active window or "window:Terminal" for a named one.
-- option("link_target", "new_window")
-- The View menu changes one window. Save as Default stores overrides separately.
-- option("font_family", "Menlo")
-- option("font_size", 18)
-- option("foreground_color", "#E2E6EF")
-- option("background_color", "#16181D")
-- option("cursor_color", "auto")
-- option("background_opacity", 0.8)
-- option("background_shader", "hot-pink-clouds")
-- option("background_shader_opacity", 0.6)
-- Replace "hot-pink-clouds" above with "random" to pick once per window and project.
-- shader("hot-pink-clouds", { speed = 0.4, scale = 1.2, coverage = 0.55, glow = 0.9 })
-- shader("aurora", { curtain_height = 0.5, rays = 0.75 })
-- shader("glyph-rain", { speed = 0.65, scale = 1.15, trail_length = 18, depth_falloff = 0.45 })
-- project("~/Code/Demo", { background_shader = "turquoise-clouds" })
-- project("~/Code/Demo/docs", { background_shader_opacity = 0.3 })
bind("cmd+w", "app.close_terminal")
bind("cmd+p", "terminal.session.show")
-- bind("cmd+b", "terminal.session.background")
bind("cmd+c", "terminal.copy")
bind("cmd+v", "terminal.paste")

-- Only enable tools you want to make available by name from the menu, CLI and MCP.
-- Each tool reuses its running window by default, even in the background.
-- tool("stats", { program = "btop" })
-- tool("keepr", { program = "~/.cargo/bin/hyprkeepr" })
-- tool("notes", {
--   program = "nvim",
--   args = { "notes.md" },
--   directory = "~/Documents",
--   reuse = false,
-- })
-- bind("cmd+alt+b", "app.open_terminal_tool", "stats")
-- bind("cmd+alt+n", "app.open_terminal_tool", "notes")
