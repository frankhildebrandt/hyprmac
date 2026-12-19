-- HyprTerm only. Copy to ~/.config/hyprterm/config.lua and open a new window.
-- option("language", "de")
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
bind("cmd+c", "terminal.copy")
bind("cmd+v", "terminal.paste")
