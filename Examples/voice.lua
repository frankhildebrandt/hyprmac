-- HyprVoice. Activate from Settings or copy to ~/.config/hyprvoice/config.lua.
-- Hold right Option to dictate. Release to insert. Keep only one hold binding.
bind("rightalt", "voice.hold")
-- bind("ctrl+alt+v", "voice.hold")
-- bind("ctrl+alt+x", "voice.cancel")
-- While holding right Option, tap Shift to choose what happens to the text.
-- bind("rightalt+shift", "voice.mode")

-- Say "Hey Computer" to dictate without a key. Keeps the microphone open and listens on this Mac.
-- Two to four words of your own work too, for example "Hey Axo".
-- option("activation", "on")

-- Recognition language. Omit to use the current locale.
option("locale", "de-DE")
-- Optional interface language (de, en, fr, es, it). Omit to follow macOS.
-- option("language", "en")

-- Apple provides the on-device preview for every model except openai-live.
option("model", "apple")
-- For on-device recognition with dictionary hints, use "apple-dictation".
-- app("com.example.notes", { model = "apple-dictation", locale = "de-DE" })
option("punctuation", "keep")

-- Personal app rules in Settings > Dictation > Field context take precedence.
-- option("context", "local") -- or "off". Cloud access requires one explicit bundle ID.
-- app("com.example.private", { context = "off" })
-- app("com.example.correspondence", { model = "openai", context = "cloud" })
-- "cloud" allows up to 500 UTF-16 units before the cursor for the entire app.

-- Playback while the microphone is active: "off", "lower" or "pause".
-- "pause" uses Mac media controls. Unclear player status falls back to "lower".
-- A fraction of the current output volume, e.g. 0.4 leaves 40% of the original level.
option("playback", "lower")
option("playback_volume", 0.4)
-- app("com.example.editor", { playback = "pause" })
-- app("com.example.chat", { playback = "lower", playback_volume = 0.2 })

-- Exact bundle IDs inherit the global settings. Formatting is always local.
app("com.apple.mail", { punctuation = "sentence", newline = "neue Zeile" })
app("com.apple.dt.Xcode", { punctuation = "trim" })
app("com.apple.MobileSMS", { punctuation = "trim" })

-- Apply whole spellings and variants locally after optional text correction.
-- Use "*" for every app or an exact bundle ID. Variants are optional.
word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})
-- word("com.example.editor", "GitHub")
-- Only cloud=true shares this spelling with the selected cloud speech provider,
-- even when you do not say it. Variants stay local.
-- favorite=true prioritizes approved Groq hints without granting sharing permission.
-- word("com.example.editor", "CodeKit", {"Code Kit"}, {cloud=true, favorite=true})

-- replace() swaps one spoken phrase for one spelling. It ignores case and always stays local.
replace("com.apple.dt.Xcode", "Swift U I", "SwiftUI")

-- Download local models from Settings > Models. Without a custom path,
-- "whisper" uses the installed size (tiny, base, small) and "parakeet" uses TDT v3.
-- option("whisper_size", "base")
-- Optional alternate tools. Use the paths below only for your own installation.
-- option("whisper_binary", "/opt/homebrew/bin/whisper-cli")
-- option("whisper_model", "~/Models/ggml-base.bin")
-- option("parakeet_binary", "~/.local/bin/parakeet-mlx")
-- option("parakeet_model", "~/Models/parakeet-tdt-0.6b-v3")
-- option("external_binary", "~/.local/bin/my-recognizer")
-- app("com.example.editor", { model = "parakeet", locale = "de-DE" })
-- app("com.example.notes", { model = "whisper", locale = "en-GB" })

-- Optional cloud transcription. Save the API key in Settings first.
-- This sends the recording for this app to OpenAI when you finish.
-- app("com.example.chat", { model = "openai", locale = "en-US" })

-- Optional live transcription. Streams audio to OpenAI while you speak.
-- API charges can apply even if you cancel. The default stays local.
-- app("com.example.live", { model = "openai-live", locale = "de-DE" })

-- Groq uses its own key in Settings. The preview stays local until release.
-- app("com.example.mail", { model = "groq-whisper-large-v3", locale = "de-DE" })
-- app("com.example.team", { model = "groq-whisper-large-v3-turbo", locale = "de-DE" })

-- Optional text correction after local recognition. Sign in under Settings > ChatGPT.
-- Only enable it for apps whose dictated text you want to send to ChatGPT.
-- app("com.example.writer", { model = "apple", rewrite = "chatgpt" })

-- Modes edit the finished text. "proofread" and "english" work on this Mac.
-- option("mode", "proofread") -- Start every dictation with it. "off" keeps the words as spoken.
-- app("com.apple.Terminal", { mode = "off" })
-- mode("spanish", { title = "Español", engine = "translate", locale = "es-ES" })

-- These modes send the finished text to ChatGPT, but only when you choose them.
-- mode("mail", { title = "E-mail", engine = "chatgpt",
--   prompt = "Rewrite the text as a polite e-mail with a greeting and a closing. Add no subject line and no placeholders." })
-- mode("shorten", { title = "Shorten", engine = "chatgpt",
--   prompt = "Summarize the text in one or two short sentences. Keep names, dates and numbers." })
