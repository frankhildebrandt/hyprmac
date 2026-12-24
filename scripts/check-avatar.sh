#!/bin/bash
# Inspect the built app and CLI without launching the graphical app.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="${1:-.build/xcode/Build/Products/Release/HyprAvatar.app}"
cli="${2:-.build/release/hyprmacctl}"
binary="$bundle/Contents/MacOS/HyprAvatar"

[[ "$(plutil -extract CFBundleIdentifier raw -o - "$bundle/Contents/Info.plist")" == de.frankhildebrandt.HyprAvatar ]]
[[ "$(lipo -archs "$binary")" == arm64 ]]
otool -L "$binary" | grep 'WebKit.framework/' >/dev/null
for file in index.html stage.css stage.js Three.txt; do
  cmp ".build/avatar-stage/$file" "$bundle/Contents/Resources/Stage/$file"
done
bash scripts/check-icon.sh "$bundle"
# Without this text macOS ends the app as soon as it asks for the microphone.
[[ -n "$(plutil -extract NSMicrophoneUsageDescription raw -o - "$bundle/Contents/Info.plist")" ]]
for language in en de fr es it; do
  plutil -extract NSMicrophoneUsageDescription raw -o - "$bundle/Contents/Resources/$language.lproj/InfoPlist.strings" >/dev/null
done
bash scripts/bundle-help.sh "$bundle" "$cli" | grep 'avatar scene set <scene>' >/dev/null
echo "Verified avatar bundle, stage files, WebKit linkage and CLI."
