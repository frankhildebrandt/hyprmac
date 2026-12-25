-- HyprAvatar. Copy to ~/.config/hypravatar/config.lua to opt in. Reloads on save.
-- Optional app language (de, en, fr, es, it). Omit to follow macOS.
-- option("language", "en")

-- Light and camera at the first launch and after avatar.scene.reset. Later launches
-- continue with the last scene.
option("light", "holodeck") -- holodeck, day, studio, evening, stage, night or an own light
-- The voice. avatar.voice.list names all models, voices and languages.
-- Gemini and Eleven v4 follow directions.
-- An own voice from ChatGPT needs no key: voice({ voice = "voice_...", language = "de-DE" })
-- voice({ model = "gemini-3.8-flash-tts", voice = "Puck", language = "de-DE", style = "calm" })
-- A voice from your ElevenLabs account: voice({ voice = "21m00Tcm4TlvDq8ikWAM", language = "de-DE" })
-- A figure with a voice of its own: voice({ figure = "tin-robot", voice = "Fenrir" })
-- option("voice", "off") -- or the full name of a Google Cloud voice, such as de-DE-Neural2-B
-- The API keys as plain text instead of in the keychain, run chmod 600 on this file.
-- option("voice_key", "...") -- Google Cloud Text-to-Speech
-- option("gemini_key", "...") -- Gemini API
-- option("elevenlabs_key", "...") -- ElevenLabs
option("camera", "auto") -- auto (figure and props), full, half, close, wide or side

-- Installed add-ons that belong to this first scene.
-- option("avatar", "tin-robot")
-- option("room", "gallery")
-- option("design", "nordlicht") -- the colours, the logo and the font of a company on all cards
-- prop("lucky-wheel", { x = 1.2, z = -0.3, yaw = -14 })

-- The stage watches the pull requests and tickets of this project after avatar.watch. It only reads.
-- GitHub needs gh, signed in with gh auth login, and Jira needs acli after acli jira auth login.
-- watch("teashop", { github = { "octo/teashop", "octo/teashop-docs" }, jira = { "TEA" } })

-- An own light has the same fields as avatar.scene.set. Positions are in metres:
-- +x right, +y up, +z towards the audience. A room has at most three spots.
light("showroom", {
  ambient = 0.45,
  backdrop = "#142f4d",
  spots = {
    { id = "key", x = -1.9, y = 3.6, z = 2.3, targetY = 0.9, color = "#91d7ff", intensity = 0.7 },
    { id = "accent", x = 2.6, y = 3.2, z = 0.9, targetY = 0.6, color = "#ffc893", intensity = 0.5 },
  },
})

-- These shortcuts apply only while the stage or the director's console is active.
bind("cmd+1", "avatar.light", "day")
bind("cmd+2", "avatar.light", "stage")
bind("cmd+3", "avatar.light", "showroom")
bind("cmd+g", "avatar.gesture", "wave")
bind("cmd+e", "avatar.effect", "confetti")
bind("cmd+shift+f", "avatar.camera", "full")
bind("cmd+shift+h", "avatar.camera", "half")
bind("right", "avatar.deck.go", "next")
bind("left", "avatar.deck.go", "previous")
-- Presenter remotes send these keys.
bind("pagedown", "avatar.deck.go", "next")
bind("pageup", "avatar.deck.go", "previous")
-- bind("cmd+r", "avatar.prop.call", "lucky-wheel", "spin", '{"field":3}')
-- bind("cmd+shift+e", "avatar.film.export", '{"file":"/Users/me/Movies/talk.mp4"}') -- the open talk
-- bind("cmd+shift+p", "avatar.film.export", '{"file":"/Users/me/Documents/talk.pdf"}') -- its slides
-- bind("cmd+d", "avatar.console", "toggle") -- the director's console
-- bind("cmd+shift+m", "avatar.microphone", "toggle") -- lips follow your voice
-- bind("cmd+shift+f", "avatar.mirror", "toggle") -- the figure moves its head like you
bind("cmd+0", "avatar.scene.reset")
bind("cmd+q", "avatar.quit")

-- Global while HyprAvatar is running. Without HyprMac this is the way to control the
-- stage during a presentation. With HyprMac, bind the same commands in its config.lua.
-- bind({ global = "ctrl+alt+cmd+a" }, "avatar.activate")
-- bind({ global = "ctrl+alt+cmd+g" }, "avatar.gesture", "present")
