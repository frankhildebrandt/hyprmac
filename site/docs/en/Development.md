# Development

[Overview](../../../README.md) · [Get started](GettingStarted.md) · [System architecture](Architecture.md)

This chapter is for anyone who changes or releases HyprMac. To build the app,
see [Build HyprMac separately](GettingStarted.md#build-hyprmac-separately).

## Verification

### Without windows

Building, running Swift tests, and checking formatting leave the desktop unchanged.

```sh
swift build
swift test
xcrun swift-format lint --strict --recursive Sources Tests App Avatar Browser Voice VoiceEngine Updates Package.swift
bash scripts/build.sh
```

`swift test` checks HyprVoice with simulated recordings, tools and network replies.
Three further tests recognize real speech on the Mac. They create their audio file
without playing sound.

The first uses the installed German Apple model to check live preview and insertion into
a test target, once continuously and once with a simulated mid-sentence interruption.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/Anna.wav --file-format=WAVE --data-format=LEI16@16000 "Heute ist ein schöner Tag. Wir treffen uns um fünf Uhr. Bitte schick mir die Datei."
HYPRVOICE_TEST_AUDIO="$PWD/.build/voice-checks/Anna.wav" swift test --filter appleSpeechRecognizesSyntheticGerman
```

The other two require **Apple Dictation** configured for German. The second test runs the
same recording with “Sabrina Maier” and “Sabrina Meyer” as alternate hints, once from the
dictionary and once from a simulated field. Results can vary with the version of the
speech model.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/names.wav --file-format=WAVE --data-format=LEI16@16000 "Sabrina Meier und Markus Schmitt arbeiten bei Meier Consulting."
HYPRVOICE_DICTATION_AUDIO="$PWD/.build/voice-checks/names.wav" swift test --filter appleDictationRecognizesSyntheticNames
```

The third test releases the key immediately after the final sound and checks the word
“testen”. For **Apple Dictation** only, HyprVoice appends 250 milliseconds of digital
silence. The microphone doesn't stay open any longer.

```sh
mkdir -p .build/voice-checks
say -v Anna -o .build/voice-checks/ending.wav --file-format=WAVE --data-format=LEI16@16000 "Wir müssen das Projekt heute noch testen."
HYPRVOICE_DICTATION_END_AUDIO="$PWD/.build/voice-checks/ending.wav" swift test --filter appleDictationFinishesTheLastWordOnRelease
```

### With visible test windows

**Before each run on a shared Mac, get permission from the person at the computer.**
Even isolated helper windows can cover work in progress and take focus.

`python3 scripts/test-app.py` uses a temporary directory, a dedicated app process, and
a separate helper process. The test limits window management to the helper's PID and
registers no global key bindings. The app process needs Accessibility access.
The test checks tiling, workspace switching, live reload, restarting with open windows,
events, MCP, and preservation of externally minimized windows. For Master, it uses
windows with minimum widths of 35 and 75 percent of the work area and checks the
switch between a stack and columns.

With `python3 scripts/test-app.py --workspaces`, the helper opens two windows on the
main display. The test distributes them across two workspaces, switches via CLI and MCP,
and checks destination names, focus, minimization, and the return trip through an empty
workspace. It sends no keystrokes.

`python3 scripts/test-app.py --workspace-rules` requires at least two active displays.
The test opens two helper windows per display, moves a visible workspace via Lua reload,
and checks history, manual layout, minimization, and the return trip via CLI and MCP.
The test configuration lives in the temporary directory.

With `python3 scripts/test-app.py --keyboard`, the helper opens two windows per display.
The test uses CLI and MCP to check focus changes, maximization and restoration, swapping,
resizing, and, with multiple displays arranged side by side, moving between displays.
It sends no global keystrokes.

Use `python3 scripts/test-app.py --recovery` to trigger a real crash of the isolated
app process via SIGTRAP. The test checks recovery, the one-minute safeguard, pausing,
and quitting. macOS may create a diagnostic report for the test app.

With `python3 scripts/test-app.py --gestures`, the private session holds a test gesture
between two signals. Only the helper process changes the test window being dragged.
The test compares the preview with the final sizes and checks toggling via CLI and MCP
and direct adjustment with and without an allowlist.
`python3 scripts/test-app.py --gesture-displays` checks moves between displays with
two windows per display. Neither test sends global mouse events.

Use `python3 scripts/test-app.py --drops` to test moving windows with two dedicated
test windows per display. The test also compares native desktops with MCP output.
If the main display has multiple desktops, it checks pinning and unpinning a test window.

Two separate runs test previews using only the helper's windows.
`python3 scripts/test-app.py --stream` checks handoff, direction reversal, and disabling
the preview. If permission is missing, it checks direct AX placement.
`python3 scripts/test-app.py --stream-displays` requires permission and opens two test
windows per display.

`python3 scripts/test-browser.py` opens two browser windows with local test pages. With
`--tiling`, it also checks the [title bar switch](BrowserInteraction.md#title-bar-when-tiled)
with an isolated HyprMac process. Both apps must be built, and HyprMac needs Accessibility
access. Pins have [their own WebKit test](HyprBrowser.md#separate-webkit-test-for-pins).

## Build the shared DMG

Build from the repository root on Apple Silicon with macOS 26 or later.
You need Xcode, XcodeGen, Python 3.9 or later and the Homebrew package `luajit`.
The first build downloads Sparkle 2.11.0 and the dependencies for HyprTerm and
HyprVoice. The scripts verify the Sparkle archive using SHA-256.
The local test creates an ad hoc signed image with the suffix `-local`.
The optional package test mounts it read-only and runs only the four Lua
interpreters. Only use this test with your own build.

```sh
python3 scripts/dmg --local
HYPRMAC_TEST_DMG="$PWD/.build/HyprMac-0.2.0-arm64-local.dmg" swift test --filter theSuiteInstallsFourIndependentAppsWithTheirOwnLuaInterpreters
```

For distribution, select a **Developer ID Application** identity as described
in [Stable local signing](GettingStarted.md#stable-local-signing). The script reads
`HYPRMAC_SIGN_IDENTITY` or `~/.config/hyprmac/signing-identity`. Create the
Keychain profile once. Replace `ACCOUNT` and `TEAMID` with your Apple Account
and team ID. Enter the app-specific password only at the hidden prompt. Skip
the first line if the profile already exists.

```sh
xcrun notarytool store-credentials HyprMac --apple-id ACCOUNT --team-id TEAMID
python3 scripts/dmg --release HyprMac
python3 scripts/dmg --verify .build/HyprMac-0.2.0-arm64.dmg
```

The private Sparkle key for account `de.frankhildebrandt.HyprMac.updates`
must also be in the local Keychain. Before signing, the script checks that
the public key matches `scripts/dmg/updates.py`. Keep the key available for
future releases. For your own distribution, use your own
[Sparkle keys](https://sparkle-project.org/documentation/) and feed URLs.

A release requires a clean Git checkout. The script exports `HEAD`, rebuilds
the four apps and signs all executables with the hardened runtime and secure
timestamps. HyprVoice receives the microphone entitlement from
`Voice/HyprVoice.entitlements`, and the check fails without it.
The script then signs the DMG and sends only that image to
[Apple for notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow).
After acceptance, it staples the ticket, checks the image and apps with Gatekeeper
and writes the `.sha256` file for the final DMG in `.build`. If interrupted after
submission, the pending image remains at the printed path and the submission ID
appears in the output. Use `--verify` to repeat verification without another
upload.

After stapling, the script uses Sparkle to sign the final DMG bytes and
each of the four XML feeds. Each feed contains the matching app’s bundle ID
and build number. The version of HyprMac is set in
[Version.xcconfig](../../../Sources/HyprMacKit/Version.xcconfig), which also applies to the MCP
server in `hyprmacctl`. For future releases, increment `CURRENT_PROJECT_VERSION`
for each updated app and choose a new DMG version. Publish the DMG, checksum,
`HyprMac.xml`, `HyprBrowser.xml`, `HyprTerm.xml` and `HyprVoice.xml` together
as the latest stable GitHub release under the matching tag, such as `v0.2.0`.
Keep the file names and signed contents unchanged.
