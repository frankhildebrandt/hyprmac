-- HyprKeepr only. Copy to ~/.config/hyprkeepr/config.lua. Reloads on save.
-- Folders passed on the command line replace "roots".
-- option("roots", { "~/Repositories", "~/Code" })
-- option("exclude", { "~/Repositories/archive" })
-- Newer entries are never suggested for removal. At least 1 day.
-- option("tmp_min_age_days", 7)
-- option("build_min_age_days", 2)
-- option("app_min_age_days", 30)
-- option("storage_exclude", { "~/Library/Application Support/Example" })
-- Optional app language (de, en, fr, es, it). Omit to follow macOS.
-- option("language", "de")
-- auto, truecolor, 256, 16 or none
-- option("color_mode", "auto")
-- option("accent_color", "#7DA6FF")
-- option("good_color", "#7BD88F")
-- option("warning_color", "#F2C46D")
-- option("alert_color", "#F2727F")

-- All shortcuts are local to the terminal window. Cmd does not reach terminal programs.
-- Navigation, filter, help, cancel and quit also work without this file.
bind("j", "list.next")
bind("k", "list.previous")
bind("down", "list.next")
bind("up", "list.previous")
bind("g", "list.first")
bind("shift+g", "list.last")
bind("home", "list.first")
bind("end", "list.last")
bind("ctrl+d", "list.page_down")
bind("ctrl+u", "list.page_up")
bind("pagedown", "list.page_down")
bind("pageup", "list.page_up")
bind("l", "panel.next")
bind("h", "panel.previous")
bind("tab", "panel.next")
bind("shift+tab", "panel.previous")
bind("1", "view.repositories")
bind("2", "view.storage")
bind("/", "list.filter")
bind("?", "app.help")
bind("escape", "app.cancel")
bind("q", "app.quit")

-- These actions have no key until you bind one.
-- list.sort also accepts "work", "name", "changes", "commits" or "stashes".
bind("s", "list.sort")
bind("r", "scan.refresh")
bind("ctrl+r", "config.reload")
-- Opens the confirmation dialog. It never removes anything by itself.
bind("d", "worktree.remove")
