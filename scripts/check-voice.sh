#!/bin/bash
# Inspect an offline HyprVoice build without launching it or requesting permissions.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="${1:-.build/xcode/Build/Products/Release/HyprVoice.app}"
cli="${2:-.build/release/hyprmacctl}"
plist="$bundle/Contents/Info.plist"
binary="$bundle/Contents/MacOS/HyprVoice"
resources="$bundle/Contents/Resources"
helper="$bundle/Contents/Helpers/hyprvoice-asr"

[[ "$(plutil -extract CFBundleIdentifier raw -o - "$plist")" == de.frankhildebrandt.HyprVoice ]]
[[ "$(plutil -extract LSUIElement raw -o - "$plist")" == true ]]
check_microphone_notice() {
  local notice
  notice="$(plutil -extract NSMicrophoneUsageDescription raw -o - "$1")"
  [[ "$notice" == *OpenAI* && "$notice" == *Groq* ]] || {
    echo "Missing cloud provider in microphone permission text in $1" >&2
    exit 1
  }
}
check_microphone_notice "$plist"
[[ "$(lipo -archs "$binary")" == arm64 ]]
test -x "$helper" || { echo "Missing local speech engine" >&2; exit 1; }
[[ "$(lipo -archs "$helper")" == arm64 ]]
codesign --verify --strict "$helper"
test -s "$resources/VoiceLicenses/onnxruntime-notices.txt"
test -s "$resources/VoiceLicenses/Models.txt"
if find "$bundle" -name '*.onnx' | grep -q .; then
  echo "Model weights do not belong in the app" >&2
  exit 1
fi
otool -L "$binary" | grep 'Speech.framework/' >/dev/null
otool -L "$binary" | grep 'AVFoundation.framework/' >/dev/null
cmp Examples/voice.lua "$resources/voice.lua"
for locale in en de fr es it; do
  strings="$resources/$locale.lproj/InfoPlist.strings"
  check_microphone_notice "$strings"
done
bash scripts/check-icon.sh "$bundle"
codesign --verify --strict "$bundle"
# The hardened runtime expects this entitlement before an app may ask for the microphone.
[[ "$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null \
  | plutil -extract 'com\.apple\.security\.device\.audio-input' raw -o - - || true)" == true ]] || {
  echo "Missing microphone entitlement in $bundle" >&2
  exit 1
}
codesign --verify --strict "$cli"
help="$(bash scripts/bundle-help.sh "$bundle" "$cli")"
for action in status dictionary 'word set <target> <spelling> <variants> <sharing>' 'word remove <target> <spelling>' 'context <bundle> <mode>'; do
  grep -Fq "hyprmacctl voice $action " <<<"$help"
done
echo "Verified HyprVoice, speech frameworks, permission strings, Lua template, signatures and CLI."
