# Dictate with HyprVoice

Place the cursor in a text field. Hold **Right Option (⌥)**, speak and
release the key to insert the text. As you speak, the latest lines appear
next to the field. The waveform responds to your voice. Select **×** to
discard the dictation. The shortcut takes effect when you enable the template.

HyprVoice runs in the menu bar on Apple silicon with macOS 26 or later.
You can build and run [HyprMac](GettingStarted.md), [HyprBrowser](BrowserGettingStarted.md),
[HyprTerm](HyprTerm.md) and [HyprAvatar](HyprAvatar.md) independently.

## Build and launch

Drag `HyprVoice.app` from the
[shared DMG](https://github.com/frankhildebrandt/hyprmac/releases/latest) to **Applications**.
The app includes LuaJIT and a local speech engine. Set up speech models in
Settings. The `Extras` folder contains `voice.lua` and `hyprmacctl`.
Use the menu bar icon to [check for updates and enable daily checks](GettingStarted.md#updates-with-sparkle).

### Build HyprVoice separately

You need Xcode with the macOS 26 SDK, Swift 6.2 or later, XcodeGen and,
for the Lua configuration, LuaJIT at `/opt/homebrew/opt/luajit/bin/luajit`.
Run the build from the [repository](https://github.com/frankhildebrandt/hyprmac) root.

```sh
brew install xcodegen luajit
bash scripts/build.sh HyprVoice
```

The first build downloads the static arm64 library from
[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.4),
the matching C header and license files. It checks their SHA-256 digests and
builds the local speech helper. The app archive contains no model weights.

Unzip `.build/HyprVoice-arm64.zip` and drag `HyprVoice.app` to
**Applications**. The archive also contains `hyprmacctl`, the guide and
`voice.lua`.

### First launch

Open HyprVoice. Settings appear on first launch.

1. Choose **Use template**. HyprVoice validates the [template](../../../Examples/voice.lua)
   and creates `~/.config/hyprvoice/config.lua` only if the file is missing.
   Without an active `bind(...)`, all keys remain available.
2. Allow HyprVoice to use the **Microphone**. If **Accessibility** says
   “Shortcut and insertion via HyprMac”, HyprMac's existing permission is
   enough. Otherwise, grant HyprVoice access in **System Settings → Privacy
   & Security → Accessibility**. Restart HyprVoice after granting access if needed.
3. Under **Models**, check **On-device preview**. **Prepare** can download
   the corresponding Apple speech model. Once you see **Ready**, you can dictate.
4. For example, open an empty TextEdit document and dictate “Hallo neue
   Zeile bis morgen”. The template turns “neue Zeile” into a line break only
   in Mail. Use the waveform icon to open settings or to start, insert or
   cancel a dictation without using the shortcut.

## Accessibility through HyprMac

HyprVoice uses its own permission when available. Otherwise, it connects
to HyprMac when it is running, even if you open HyprMac later. Both apps
must be signed with the same Apple team ID and Hardened Runtime enabled.
Ad hoc builds require a separate permission for HyprVoice.

HyprMac observes Right Option when bound in Lua and remembers the input field
for one dictation. HyprVoice receives the target app, the insertion point
and the window bounds when the app provides them.
HyprMac receives no audio. HyprVoice sends the final text over a private local
channel to HyprMac for insertion. HyprMac checks the window, field and selection
again. It inserts the text into
[the original field](#the-dictation-stays-with-its-field) even if another window
has the focus by then. Otherwise, HyprVoice offers **Copy**. Quitting HyprMac
during recording cancels the recording.

## Keyboard and preview

`rightalt` waits 160 milliseconds. Pressing another key cancels the attempt
so you can still type special characters. HyprVoice leaves Option key events
intact. For a different shortcut, replace the `bind` in your personal file.
You can assign one shortcut to `voice.hold` per configuration.

```lua
bind("ctrl+alt+v", "voice.hold")
bind("ctrl+alt+x", "voice.cancel")
```

While you dictate, the upper panel shows elapsed recording time and your
voice waveform. Once the recognizer returns the first words, a separate
text panel opens below. It grows to three lines. New words appear character
by character. Older lines move up and fade away. Corrections from the
recognizer appear immediately.

The timer stops when you release the key. While HyprVoice processes the
text, three dots replace the waveform and light up in turn. With
**Reduce motion**, all three stay evenly lit.

The text panel lets clicks through. The panel above accepts them only while
you can choose a [mode](#modes-for-the-finished-text) there. Both fit the space around the text field
and leave the insertion point clear where possible. If the app reports
only the size and position of its window, the panels appear near the
bottom center of that window when space allows. Translucent macOS
material picks up the colors behind the panels without requiring Screen
Recording permission. **Reduce transparency** makes the panels opaque.
With **Reduce motion**, words appear immediately and the level meter
responds without moving sideways.

Hover over the HyprVoice menu bar icon to check the target app, language
and model. Its menu also offers **Insert** and **Cancel**. Confirmations,
errors and **Copy** appear in an interactive panel when needed.

Dictations are limited to five minutes. Reaching the time limit discards
the recording.

If the final transcript contains control characters, HyprVoice does not insert
it and reports an error. Tabs become spaces.

If the recording is silent or the final transcript is empty, the overlay
and any preview disappear when you release the key. The text field and
clipboard stay unchanged. Empty audio packets at the start or end are harmless.

If the audio input stops or sends incomplete packets, HyprVoice reopens
it in the background up to twice during recording. An error appears only
after three failed attempts. Missing microphone permission is reported
immediately.

The dictation keeps the earlier words, the model and the original time limit.
Once sound returns, HyprVoice inserts the result as usual when you release
the key. Words spoken during the brief interruption may be missing. If you
release the key before sound returns, nothing is inserted. Even with
`openai-live`, HyprVoice uses one connection and never resends earlier audio.

The preview uses [Apple’s on-device speech recognition](https://developer.apple.com/videos/play/wwdc2025/277/) by default.
It is optional for Whisper, Parakeet, custom tools, `openai` and both Groq models. With these
models you only see the final text if a matching Apple model is unavailable.
With `openai-live`, OpenAI provides both the preview and the final text.
Individual words can still change before you release the key.

## Activation word

Say **“Hey Computer”** to start a dictation without holding a key. The activation
word is off until you turn it on in **Settings → Dictation** or in Lua. In Lua you
can also choose your own words.

```lua
option("activation", "Hey Axo")
```

`"on"` stands for “Hey Computer”, `"off"` turns the activation word off.

Say “Hey Computer”, wait briefly for the panel and then speak. The text goes to
the field that has the focus at that moment. A pause of two seconds ends the
dictation. If you say nothing for six seconds, HyprVoice discards it.

- HyprVoice keeps the microphone open for this. macOS shows the orange dot meanwhile.
- A small model in the app listens on your Mac. Until the activation word, no
  sound is stored or sent. After that, the model in your settings applies, which
  means the cloud for `openai` or Groq.
- HyprVoice does not listen during a dictation, during sleep or while the
  display is off.
- With a Bluetooth microphone selected, the activation word stays off. An open
  microphone would otherwise degrade the sound of the headphones all the time.

### Your own activation word

Use two to four words with at least six letters in total, without digits or
punctuation. Umlauts and ß are allowed. HyprVoice refuses single or very short
words, because they would start a dictation in normal conversations.

Not every word works equally well. The model only knows English sounds, and
HyprVoice derives them from the German spelling. This is how often it understood
nine synthetic German voices:

| Activation word | Recognized |
| --- | --- |
| Hey Computer | 7 to 8 of 9 |
| Hey Axo | 4 to 7 of 9 |
| Hey Jarvis | 2 of 9 |
| Hey Hyper | 1 of 9 |

There was no false alarm in a good nine minutes of text read aloud. Similar
greetings can trigger HyprVoice, though. For “Hey Axo”, examples are the German
“Hey Axel” and “Hey, exakt so”. Your voice may
do better or worse, so try it. If HyprVoice rarely reacts, spell the word the way
you say it, or pick one with clear consonants such as K, P, T or X. Loud
surroundings and voices from loudspeakers can trigger or disturb the activation
word.

## Temporary settings

Choose **Settings → Dictation**. Change the speech model, spoken language,
final period, mode, activation word and app language independently. Each selection overrides Lua
rules for all apps starting with the next dictation. Other rules remain
in effect. Lua changes continue to load. **Back to Lua** or quitting discards
your selection. The file stays unchanged. Downloaded models and personal
dictionary entries remain available.

## Music and videos during recording

Choose **Settings → Audio** to control playback during dictation. The choice
lasts until you select **Back to Lua** or quit. Set defaults and exceptions
for the app you dictate into in `~/.config/hyprvoice/config.lua`.

```lua
option("playback", "lower")
option("playback_volume", 0.4)
app("com.example.editor", { playback = "pause" })
app("com.example.chat", { playback = "lower", playback_volume = 0.2 })
app("com.example.call", { playback = "off" })
```

- **Lower volume** (`lower`) reduces playback on the current output device to
  40% of its previous level by default. `playback_volume` ranges from `0` to `1`.
  Core Audio’s private ducking function leaves the volume slider untouched
  and also works on fixed-level USB outputs. HyprVoice releases the attenuation
  when you release the key, cancel or encounter a recording error. If Core
  Audio rejects ducking, HyprVoice uses the volume control when available
  and only restores its previous value if you have left it unchanged.
- **Pause** (`pause`) uses the Mac media controls for players such as Spotify
  or a browser video. The private macOS interface can hide the player or
  its status. In that case, **Lower volume** applies at the configured level.
  Paused players stay paused. After sending a pause command, HyprVoice only
  requests playback if macOS still reports the same player process as paused.
  If the status is unclear at the end of recording, you can resume manually.
- **Off** (`off`) leaves volume and playback alone.

If you already have an app rule, add the fields to the same `app(...)` call.

## Rules by app

Changes to the Lua file apply to the next dictation. Errors leave the last
valid configuration in place. The menu, Settings and `hyprmacctl voice reload`
then name the line and the reason, such as `config.lua:12: Unknown voice option`.
They never show the Lua source or values from it, because it can contain keys.
`locale` sets the spoken language. `language`
only affects the interface. By default, HyprVoice follows macOS and falls
back to English if none of its supported languages match.

```lua
bind("rightalt", "voice.hold")
option("locale", "de-DE")
option("model", "apple")
option("punctuation", "keep")
word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})

app("com.apple.mail", { newline = "neue Zeile", punctuation = "sentence" })
app("com.apple.dt.Xcode", { locale = "en-US", punctuation = "trim" })
replace("com.apple.dt.Xcode", "Swift U I", "SwiftUI")
app("com.apple.MobileSMS", { punctuation = "trim" })
```

`app` uses the exact bundle ID and inherits any unspecified defaults.
Use one rule for each app. For example, find Mail’s ID with
`osascript -e 'id of app "Mail"'`. Your Mac processes the final text locally.

- `replace` matches whole terms locally regardless of case. `"*"` applies everywhere,
  otherwise use the exact bundle ID. HyprVoice reports patterns such as
  `"com.example.*"` as an error.
  An app rule takes precedence for the same term. When several terms start
  at the same position, the longest wins. Replacements apply once to the
  spoken text. If “Visual Studio Code” becomes “VS Code”, a separate rule
  for “Code” leaves that spelling intact.
- `newline` replaces the spoken phrase with a line break.
- `punctuation` preserves punctuation with `keep`. `trim` removes a single
  trailing period. `sentence` adds a period after a letter or digit.
- `option("language", "de")` sets the interface language. Available values
  are `de`, `en`, `fr`, `es` and `it`.

## Personal dictionary

Open **Settings → Dictionary → Add word**. Enter a **Preferred spelling**
such as `HyprVoice` and put each recognition variant on its own line.
Choose **All apps** or **One app** and the exact bundle ID, such as
`com.apple.mail`. Save the entry. Choose **Edit word** to change or remove
it later. Search also finds variants and bundle IDs.

Personal entries survive restarts and **Back to Lua**. HyprVoice saves them
atomically in `~/.hyprvoice/dictionary.json` as unencrypted JSON accessible
only to your user (`0600`, up to 1 MiB). The Lua file stays untouched.
Choose **Personal copy** to copy a Lua entry with cloud sharing turned off.

You can also define words in `~/.config/hyprvoice/config.lua`.

```lua
word("*", "HyprVoice", {"Hyper Voice", "Hyper-Voice", "HyperVoice"})
word("com.apple.mail", "GitHub")
word("com.example.editor", "CodeKit", {"Code Kit"}, {cloud=true, favorite=true})
```

With every speech model, HyprVoice applies the dictionary on your Mac to
the final text after optional ChatGPT correction. Even without variants,
`github` becomes `GitHub` in Mail. Matches are case-insensitive and cover
whole words or phrases. “Hyper Voices” stays unchanged. When several
phrases start at the same position, the longest wins. HyprVoice processes
the original text once and leaves replacement text intact.

1. Target app rules take precedence over `"*"`. Within each scope, personal
   entries come first, followed by Lua `word` entries and then `replace`.
2. If a higher-priority rule claims the preferred spelling, it overrides
   the entire lower-priority entry. If only a variant conflicts, the other
   variants remain active. In both cases the lower-priority permission to
   share is suspended. Changing or removing an entry can restore earlier
   sharing permissions.
3. In the same source and scope, each phrase may belong to only one
   dictionary entry. Each spelling or variant can have up to 128 characters
   and 512 UTF-8 bytes. Leading or trailing whitespace, line breaks and
   control characters are invalid.

### Sharing individual spellings

Cloud sharing is off by default. **Your selected cloud speech provider may
receive an approved spelling even if you never say it.** Enable sharing
for an individual word in the editor or use `{cloud=true}` in Lua.
Only the booleans `true` and `false` are valid. Without variants, use
`word("*", "CodeKit", {}, {cloud=true})`. Changing the spelling or target
in the editor turns sharing off. Sharing never selects a cloud model.

- GPT-Transcribe receives approved spellings as `keywords[]`.
  GPT-Live-Transcribe receives `transcription.keywords` after HyprVoice
  rechecks the target when the session opens. HyprVoice excludes spellings
  containing `<`, `>`, CR or LF from OpenAI hints.
- Groq Whisper Large V3 and Turbo receive a `prompt` containing whole
  spellings. The limit is 224 UTF-8 bytes including separators. Spellings
  that do not fit remain local.

HyprVoice never sends variants, `replace` rules or app IDs as hints. ChatGPT
receives no dictionary list. When correction is on, the transcript itself
can contain words you dictated.

Both files reload automatically. A running dictation keeps its local rules
and favorites.
New sharing permissions take effect with the next dictation. HyprVoice
rechecks existing permissions before sending. Hints already sent cannot be
recalled. If either file is invalid, the last working local rules remain in
effect and cloud hints pause. HyprVoice never overwrites a broken dictionary
file.

### How Groq hints are selected

Choose **Favorite for Groq** in the dictionary or use `favorite=true` in
Lua to raise a spelling’s priority. Sharing still requires separate consent.
HyprVoice ranks eligible spellings locally, using each criterion to break
ties in the previous one.

1. A spelling or variant matches a whole word or phrase in the text before
   the cursor approved for cloud use. A potentially clipped match at the
   start of the excerpt does not count.
2. App-specific entries come before global entries.
3. Favorites come before other entries.
4. More frequent use in this app comes first, then the original order.

For field matches and word counts, the longest matching phrase at each
position wins. For example, if “Voice” is a variant of the shared spelling
“HyprVoice” and “Voice Memos” is a local entry, “Voice Memos” raises neither
the rank nor the count of “HyprVoice”.

HyprVoice reserves up to 96 of the 224 UTF-8 bytes for the end of the
sentence. Either part can use the space the other leaves free. Oversized
entries are skipped. Only Groq uses this order.

After successful insertion, HyprVoice counts each shared spelling in the
inserted text once per dictation and app, regardless of the recognition
model. Field text, previews, cancellations, timeouts and manual copies
never count. `~/.hyprvoice/word-usage.json` stores up to 4,096 counts with
SHA-256 hashes of the app and dictionary rule (file mode `0600`, directory
mode `0700`). Hashes do not encrypt the data. The file contains no
dictations, excerpts or timestamps. At the limit of 4,096, existing counts
continue to increase. New counts start only when space becomes available.

When loading valid rules, HyprVoice removes counts for entries no longer
approved. Editing an entry’s variants resets its counts. Changing its
favorite status preserves them. HyprVoice ignores damaged count files.
To clear all counts, choose
**Settings → Dictionary → Reset word counts** and confirm on your Mac.
Favorites and permissions stay unchanged. Dictations already in progress
will not contribute to the new counts.

## Text before the cursor

Go to **Settings → Dictation → Field context** and choose an app or enter
its bundle ID. Open **App rules** to review configured apps. Select a rule
and confirm it. The rule applies to the **entire app**, including all sites
and profiles in a browser.

- **Local only** is the default. **Apple Dictation** extracts potential
  names and terms such as SwiftUI from the text before the cursor. Your
  dictionary entries take priority. The original **Apple** model, Whisper,
  Parakeet and external tools receive no field text.
- **Allow cloud** also lets the selected cloud speech provider receive the
  excerpt. It may include names you entered in the dictionary for local
  correction only. Sharing dictionary entries alone never grants access
  to field text.
- **Off** skips reading the field. Your dictionary still applies.
- **Lua** removes this app’s saved rule. The Lua rule applies again and
  may itself allow cloud access.

HyprVoice saves app rules in `~/.hyprvoice/field-context.json` and leaves
your Lua file unchanged. A saved rule takes priority, even after restarting
or selecting **Back to Lua** for temporary settings. Without a saved rule,
you can configure context as follows. Combine all options for an app in
a single `app(...)` call.

```lua
option("context", "local")
app("com.example.editor", { model = "apple-dictation", context = "local" })
app("com.example.chat", { model = "openai", context = "cloud" })
app("com.example.private", { context = "off" })
```

If `~/.hyprvoice/field-context.json` is damaged or readable by other users,
field context stays off in every app. The menu bar icon then shows a warning triangle.

`option("context", ...)` accepts only `"off"` and `"local"`. The `"cloud"`
mode requires a specific bundle ID. It does not change the selected model.
If you later switch to a cloud model, existing permissions also apply to
the new provider. HyprVoice reminds you when you change models.

Once per dictation at most, HyprVoice requests up to 500 UTF-16 units before
the cursor. An emoji can take several units. When HyprMac handles field
access, it returns only this excerpt over the private connection. With an
older HyprMac version, insertion still works without the excerpt. HyprVoice
continues without context for selections, protected fields, ambiguous focus,
unsupported range queries or slow replies. If the excerpt reaches the limit,
Apple Dictation skips a possibly truncated first word.
HyprVoice does not store the excerpt, expose it to CLI or
MCP clients or send it separately to optional ChatGPT text correction. The
model can use words from the excerpt in the transcript.

`apple-dictation` uses hints at the start. `openai-live` sends the approved
excerpt once when connecting. `openai` and both Groq models send it on
release. For Groq, approved words and the end of the sentence share a
224-byte UTF-8 budget. Revoking permission stops the next transmission.
It cannot recall data already sent.

## Models and privacy

`apple` is the default. In **Settings → Models**, macOS prepares the Apple model
for the selected language. For Whisper or Parakeet, choose **Download**, then
**Use** after the download finishes. You can cancel an active download.
HyprVoice verifies each complete model before installing it in
`~/Library/Application Support/HyprVoice/Models`.

**Apple Dictation** (`apple-dictation`) is a second on-device option.
Under **Models**, choose the language, select **Prepare** if needed, then
**Use**. To select it for just one app, set `model = "apple-dictation"` in
that app’s Lua rule instead. The original `apple` model remains the default.

Apple Dictation receives up to 100 [vocabulary hints](https://developer.apple.com/documentation/speech/analysiscontext/contextualstrings)
per dictation, starting with spellings for the active app, followed by global
entries. HyprVoice can use remaining slots for terms from the
[text before the cursor](#text-before-the-cursor). Short names and technical
terms work best. Recognition can still vary. For all models,
HyprVoice replaces variants such as “Hyper Voice” locally after recognition,
including entries beyond the first 100.

The app downloads multilingual INT8 models from Hugging Face on request.
Whisper comes in [Tiny](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-tiny)
(104 MB), [Base](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-base)
(161 MB) and [Small](https://huggingface.co/csukuangfj/sherpa-onnx-whisper-small)
(375 MB) sizes. [Parakeet TDT 0.6B v3](https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8)
(672 MB) detects the language automatically. The bundled helper runs recognition
on your Mac. It splits longer dictations at quiet points where possible.
Words near a split can be less accurate.

Without a custom model path, `whisper` uses the downloaded Base model.
Use `option("whisper_size", "small")` to choose another size. Valid values
are `tiny`, `base` and `small`. Without a custom path, `parakeet` uses the
downloaded v3 model. HyprVoice warns you if the selected model is missing.
For your own tools and weights, use absolute paths or `~/` instead.
Selecting a model in the app takes precedence over those paths.

```lua
option("whisper_binary", "/opt/homebrew/bin/whisper-cli")
option("whisper_model", "~/Models/ggml-base.bin")
option("parakeet_binary", "~/.local/bin/parakeet-mlx")
option("parakeet_model", "~/Models/parakeet-tdt-0.6b-v3")
option("external_binary", "~/.local/bin/my-recognizer")
app("com.example.editor", { model = "parakeet", locale = "de-DE" })
app("com.example.notes", { model = "whisper", locale = "en-GB" })
```

| Model | Processing |
| --- | --- |
| `apple` | Preview and final result on your device with `SpeechAnalyzer` and `SpeechTranscriber`. |
| `apple-dictation` | On-device preview and final result using `DictationTranscriber` with vocabulary hints. |
| `whisper` | Local model with a language hint. With a custom path, [whisper.cpp](https://github.com/ggml-org/whisper.cpp/tree/master/examples/cli) receives a GGML file. |
| `parakeet` | Local recognition with automatic language detection. With a custom path, [parakeet-mlx](https://github.com/senstella/parakeet-mlx) receives a directory with `config.json` and `model.safetensors`. Here `locale` controls the preview. |
| `external` | Your program receives exactly three arguments in order, the WAV path, the output path for UTF-8 text and the locale. It exits with status 0 on success. |
| `openai` | The OpenAI API processes the finished recording when you release the key. |
| `openai-live` | GPT-Live-Transcribe receives audio as you speak and provides the preview. |
| `groq-whisper-large-v3` | Groq receives the finished recording on release and uses Whisper Large V3. |
| `groq-whisper-large-v3-turbo` | Groq processes the same kind of recording with the faster Turbo variant. |

Local tools receive a private working directory with a WAV file (16 kHz,
mono, 16-bit) for up to 90 seconds. HyprVoice cleans up after completion
or cancellation. The programs run with your user privileges. Check where
they come from and how they use the network. `HF_HUB_OFFLINE=1` does not
block network access.

Under **Settings → General → Manage key**, select **OpenAI** or **Groq**.
Press **⌘V** in the secure field or choose **Paste**. Choose **Save key** to
store the API key in the macOS keychain. Each provider has a separate entry.
Saving a key alone does not enable cloud transcription.

### Groq

Create a [Groq API key](https://console.groq.com/keys) and save it as
described above. Choose **Settings → Dictation → Speech model → Groq · Whisper
Large V3** or **Groq · Whisper Large V3 Turbo**. The choice applies to every
app until you quit or choose **Back to Lua**. You can also select
[Groq models](https://console.groq.com/docs/speech-to-text) for individual apps.

```lua
app("com.example.mail", { model = "groq-whisper-large-v3", locale = "de-DE" })
app("com.example.team", { model = "groq-whisper-large-v3-turbo", locale = "de-DE" })
```

The preview runs locally. On release, HyprVoice checks the text field and
sends the recording and any [approved spellings](#sharing-individual-spellings)
to Groq. It omits the language hint for language codes
longer than two letters. An excerpt of the [text before the cursor](#text-before-the-cursor)
can be included only with separate approval for this app. The app ID and local
replacement rules stay on your Mac. The free plan has [usage limits](https://console.groq.com/docs/rate-limits).
Charges may apply depending on your plan. If an error occurs or you reach
a limit, HyprVoice never retries automatically or sends the audio to another provider.

### OpenAI

The following rule selects OpenAI for this example app only.

```lua
app("com.example.chat", { model = "openai", locale = "en-US" })
```

With `openai`, HyprVoice checks the target again when you release the key,
then sends the completed recording and language to [OpenAI](https://developers.openai.com/api/docs/guides/speech-to-text/)
(`gpt-transcribe`).

For a live preview from OpenAI, choose **Settings → Dictation → Speech
model → GPT-Live-Transcribe**. The selection lasts until you quit or choose
**Back to Lua**. To enable it in a single app, use this rule.

```lua
app("com.example.live", { model = "openai-live", locale = "de-DE" })
```

With `openai-live`, HyprVoice sends audio chunks and your selected language
to the [Realtime API](https://developers.openai.com/api/docs/guides/realtime-transcription)
as you speak. You can use it without an Apple speech model. Releasing the key
finishes the dictation. HyprVoice processes and inserts only the confirmed
final text, without uploading the recording again. If the connection fails,
HyprVoice discards the preview and makes no automatic retry.

Both options use [separate API billing](https://openai.com/api/pricing/).
Audio already sent may incur charges even if you cancel. Both options
support [approved spellings](#sharing-individual-spellings). You can separately
approve [text before the cursor](#text-before-the-cursor) for individual apps.
The app ID and local replacement rules stay on your Mac. Local models
never switch to the cloud automatically.

## Modes for the finished text

A mode edits the dictation with a language model after you release the key.
Without a mode, the text arrives as you spoke it.

| Mode | Effect | Processing |
| --- | --- | --- |
| `proofread` (**Proofread**) | Spelling, punctuation and obvious recognition errors | Apple Intelligence on your Mac |
| `english` (**English**) | Translation into English | Apple's translation on your Mac |

While you speak, the mode appears to the right of the waveform. A click
selects the next one. After the last mode, **As spoken** returns. The choice
applies to this dictation only. A cloud symbol means that the text goes to
ChatGPT. Without an available language model, the button is hidden.

To change the mode with the keyboard, bind it in Lua. `rightalt+shift` needs
`voice.hold` on `rightalt`: hold right Option and tap Shift.

```lua
bind("rightalt", "voice.hold")
bind("rightalt+shift", "voice.mode")
```

`option("mode", ...)` sets the mode every dictation begins with, and `app` the
exception for one app. `"off"` means the text as spoken. Use `mode` to add
your own modes or to change single fields of the built-in ones.

```lua
option("mode", "proofread")
app("com.apple.Terminal", { mode = "off" })

mode("mail", {
  title = "E-Mail", engine = "chatgpt",
  prompt = "Rewrite the text as a polite e-mail with a greeting and a closing. Add no subject line and no placeholders."
})
mode("spanish", { title = "Español", engine = "translate", locale = "es-ES" })
```

- `title` appears in the panel and has at most 24 characters.
- `prompt` describes the task in up to 2000 characters.
- `engine` is `apple` (default), `translate` or `chatgpt`.
- `locale` sets the language of the result. Without it, the text stays in the
  spoken language. `translate` needs `locale` and no `prompt`.

`apple` requires Apple Intelligence. For `translate`, download both languages in
**System Settings → General → Language & Region → Translation Languages**.
`chatgpt` needs the [sign-in](#optional-text-correction-with-chatgpt).

The Apple Intelligence model is small. It adds punctuation reliably but
occasionally swaps a word. When asked to write an e-mail, it answered a dictated
question in our trials instead of keeping it. Prefer `chatgpt` for free
rewriting and read the result before you send it.

If the model gives no answer, takes too long or returns invalid characters,
HyprVoice inserts the text as spoken. `proofread` must not add lines either.
The dictionary, local replacements and `newline` apply afterwards. A translation
also translates the spoken phrase for `newline`. Parakeet detects the language
itself. A mode still follows `locale`.

## Optional text correction with ChatGPT

In **Settings → ChatGPT**, **Continue with ChatGPT** opens the
[official sign-in flow](https://developers.openai.com/siwc/token-sharing-open-source/sign-in)
in your default browser. Eligible Plus and Pro accounts can grant permission
to use their plan. The [preview](https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations)
supports text correction. Choose a separate speech recognition model.
With Apple, local Whisper or Parakeet, audio stays on your Mac.
The OpenAI and Groq audio APIs each require their own API key.

Correction is off by default. Choose **Lua**, **Off** or **All apps**.
When correction is active, the menu bar tooltip shows **+ ChatGPT**
next to the speech model.
This setting and the text model apply until you select **Back to Lua** or quit.
With **Lua**, each app follows its own rule. Extend an existing rule in the same entry.

```lua
app("com.example.writer", { model = "apple", rewrite = "chatgpt" })
app("com.example.private", { rewrite = "off" })
```

`rewrite = "chatgpt"` runs the [mode](#modes-for-the-finished-text) **Proofread**
through ChatGPT and starts every dictation with it. An explicit `mode` wins.

After you release the key, HyprVoice checks the field again. It sends only
the transcript and correction instructions to the
[Responses API](https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference).
The dictionary, local replacements and line breaks apply afterwards. Check corrected names
and code. If plan permission is missing, a request fails or a limit is
reached, the original dictation remains available. Check
[usage](https://chatgpt.com/settings/usage) and select **Reload models**.
HyprVoice never switches to API billing automatically.

HyprVoice keeps separate encrypted registrations on your Mac. The key stays
in Keychain. **Sign out** ends the selected session. The account mapping and
host ID remain available for the next sign-in. If the service fails to
confirm revocation, check the connection in ChatGPT settings. **Back to Lua**
keeps you signed in.

## Insertion and cancellation

HyprVoice checks the app, window, text field and available selection
without reading surrounding text. Only when inserting, HyprVoice or HyprMac
reads the one character before the caret and adds a space if needed, so that two
dictations in a row do not run together. The character is neither stored nor
passed on, and it is read even with field context turned off. If the app does not
report it, the text stays unchanged. Recognition follows the separate rules
for [text before the cursor](#text-before-the-cursor). Recognized secure
fields block recording.

### The dictation stays with its field

A dictation belongs to the field where it began. If another window takes the
focus while you speak or while HyprVoice processes the text, the text still
goes into the original field. The rules of the app where you began keep
applying, including those for cloud models.

- Native text fields receive the text in the background. Your current window
  keeps the focus.
- Web editors and Electron apps need the focus for a moment. HyprVoice brings
  their window to the front, inserts the text and returns to your window. If
  you are typing, it waits up to 1.2 seconds for a pause. Without a pause, your
  window stays in front and the text is ready to copy.

HyprVoice offers **Copy** if the field was closed, its selection changed or a
password field has the focus. The notice appears on the display where you are
working. If the field is no longer available, `openai` and the Groq models send
nothing and the dictation ends with an error. With `openai-live`, HyprVoice
checks the field before every chunk and at the end of the dictation. If the
field is gone, it stops transmitting. Audio already sent cannot be recalled.

### How HyprVoice inserts text

HyprVoice inserts the finished dictation automatically. In Electron apps it
requests access to the focused control through
[Electron](https://www.electronjs.org/docs/latest/tutorial/accessibility) when needed.
It writes directly to native text fields where possible. If the field
explicitly rejects the write, HyprVoice can send `⌘V` to the target process once.

In **Microsoft Teams**, macOS sometimes reports only the window at first.
In that case, HyprVoice requests enhanced accessibility in Teams for the
dictation and briefly waits for a text field with a caret in the same window.
Start speaking when recording begins. Releasing the key earlier cancels
the start. When you finish or cancel, HyprVoice restores the previous settings
for Teams and its embedded web view. If HyprMac handles field detection, it
performs these steps.

In web editors such as the T3 Code chat, HyprVoice invokes the app's Paste
menu command. If the matching menu item is unavailable, HyprVoice sends `⌘V`
only to the target process. It then checks for up to about a second whether
the caret reached the expected position in the same field. It restores the
previous clipboard contents unless you have copied something else.

If HyprVoice cannot confirm insertion, the text stays in the overlay. Check
the field first to avoid pasting twice. Select **×** to dismiss the preview.
If the text is missing, select **Copy** to replace the clipboard contents
with the dictation. HyprVoice never retries an ambiguous write.

### Diagnosing missing text

HyprVoice keeps the last **100 dictation attempts** in
`~/.hyprvoice/diagnostics.json` across restarts. Each attempt adds one
entry when it ends, including failed starts and cancellations. The newest
entry appears last. These commands show the latest attempt and the last
five failures or offers to copy.

```sh
jq '.[-1]' ~/.hyprvoice/diagnostics.json
jq 'map(select(.outcome == "failed" or .outcome == "copyOffered")) | .[-5:]' ~/.hyprvoice/diagnostics.json
```

- `startedAt` gives the start time in UTC. `durationMs`, `processingMs`
  and `insertionMs` measure the total time, processing after release and
  insertion in milliseconds. `stage` gives the last phase reached.
- `access` tells you whether HyprVoice (`local`) or HyprMac (`hyprMac`)
  checked the field. `field.bundle` identifies the target app when available.
  In a browser, you only see the browser's bundle ID.
- `field.focus` distinguishes a missing field (`missingField`) from a
  changed selection (`selectionChanged`). `field.context` describes the
  optional request for text before the cursor. `notRequested` means that
  no request was made. Insertion can still succeed.
- `field.method` distinguishes a direct write (`direct`), a menu command
  (`menu`), a keyboard shortcut (`shortcut`) and manual delivery (`manual`).
  `paste` indicates preparation for a clipboard paste.
- `outcome` gives the result. For `failed`, check `failure`. For
  `copyOffered`, check `field.issue` for a reason. With `unconfirmed`,
  HyprVoice invoked Paste. `field.checks` counts the caret checks and
  `field.confirmation` gives the last result. Check the field before
  pasting manually.

Only your account has access to the file (`0600`) in the private directory
(`0700`). The log excludes audio, transcripts, field and clipboard contents,
window titles and URLs. CLI and MCP do not expose it. Older versions of
HyprMac may omit some technical details. If you delete the file, HyprVoice
recreates it on the next attempt.

## Commands

```sh
hyprmacctl voice status
hyprmacctl voice dictionary
```

The [Command API](Control.md) reports only the current phase, whether
confirmation is pending and whether text is ready to copy. For CLI or MCP
requests, confirm starting, inserting, copying and changes to the dictionary
or field context directly on your Mac. `voice dictionary` opens Settings and returns no entries.
