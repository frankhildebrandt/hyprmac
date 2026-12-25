#!/bin/bash
# Inspect an offline HyprVoice build without launching it or requesting permissions.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="$1"
cli="$2"
plist="$bundle/Contents/Info.plist"
binary="$bundle/Contents/MacOS/HyprVoice"
resources="$bundle/Contents/Resources"
helper="$bundle/Contents/Helpers/hyprvoice-asr"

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
test -x "$helper" || { echo "Missing local speech engine" >&2; exit 1; }
[[ "$(lipo -archs "$helper")" == arm64 ]]
codesign --verify --strict "$helper"
test -s "$resources/VoiceLicenses/onnxruntime-notices.txt"
test -s "$resources/VoiceLicenses/Models.txt"
for file in encoder.onnx decoder.onnx joiner.onnx tokens.txt; do
  test -s "$resources/ActivationWord/$file"
done
if find "$bundle" -name '*.onnx' -not -path '*/ActivationWord/*' | grep -q .; then
  echo "Only the activation word model belongs in the app" >&2
  exit 1
fi
otool -L "$binary" | grep 'Speech.framework/' >/dev/null
otool -L "$binary" | grep 'AVFoundation.framework/' >/dev/null
cmp Examples/voice.lua "$resources/voice.lua"
for locale in en de fr es it; do
  strings="$resources/$locale.lproj/InfoPlist.strings"
  check_microphone_notice "$strings"
done
# The hardened runtime expects this entitlement before an app may ask for the microphone.
[[ "$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null \
  | plutil -extract 'com\.apple\.security\.device\.audio-input' raw -o - - || true)" == true ]] || {
  echo "Missing microphone entitlement in $bundle" >&2
  exit 1
}
help="$(bash scripts/bundle-help.sh "$bundle" "$cli")"
for action in status dictionary 'word set <target> <spelling> <variants> <sharing>' 'word remove <target> <spelling>' 'context <bundle> <mode>'; do
  grep -Fq "hyprmacctl voice $action " <<<"$help"
done
echo "Verified HyprVoice, speech frameworks, permission strings, Lua template, entitlement and CLI."
