#!/bin/bash
# Inspect the built app and CLI without launching the graphical app.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="$1"
cli="$2"

otool -L "$bundle/Contents/MacOS/HyprAvatar" | grep 'WebKit.framework/' >/dev/null
for file in index.html stage.css stage.js Three.txt; do
  cmp ".build/avatar-stage/$file" "$bundle/Contents/Resources/Stage/$file"
done
diff -r AvatarStage/addons "$bundle/Contents/Resources/Stage/addons"
# Without this text macOS ends the app as soon as it asks for the microphone.
[[ -n "$(plutil -extract NSMicrophoneUsageDescription raw -o - "$bundle/Contents/Info.plist")" ]]
for language in en de fr es it; do
  plutil -extract NSMicrophoneUsageDescription raw -o - "$bundle/Contents/Resources/$language.lproj/InfoPlist.strings" >/dev/null
done
# A hardened app hears nothing without the first entitlement and does not reach BetterCam without the second.
entitlements="$(codesign -d --entitlements - --xml "$bundle" 2>/dev/null)"
[[ "$(plutil -extract 'com\.apple\.security\.device\.audio-input' raw -o - - <<<"$entitlements")" == true ]]
[[ "$(plutil -extract 'com\.apple\.security\.application-groups.0' raw -o - - <<<"$entitlements")" == *.de.bettercam.camera ]]
bash scripts/bundle-help.sh "$bundle" "$cli" | grep 'avatar scene set <scene>' >/dev/null
echo "Verified avatar bundle, stage files, WebKit linkage and CLI."
