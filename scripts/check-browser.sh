#!/bin/bash
# Inspect the built browser and CLI without launching either graphical app.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="${1:-.build/xcode/Build/Products/Release/HyprBrowser.app}"
cli="${2:-.build/release/hyprmacctl}"
plist="$bundle/Contents/Info.plist"
binary="$bundle/Contents/MacOS/HyprBrowser"

if [[ ! -x "$binary" ]]; then
  echo "Missing browser executable at $binary" >&2
  exit 1
fi
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$plist")" == de.frankhildebrandt.HyprBrowser ]]
[[ "$(lipo -archs "$binary")" == arm64 ]]
otool -L "$binary" | grep 'WebKit.framework/' >/dev/null
bash scripts/check-icon.sh "$bundle"
codesign --verify --strict "$bundle"
codesign --verify --strict "$cli"
bash scripts/bundle-help.sh "$bundle" "$cli" | grep 'browser window activate <window>' >/dev/null
echo "Verified browser bundle, WebKit linkage, signatures and CLI."
