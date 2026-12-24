#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
if ! bash ../GhosttyMetal/stamp.sh --check; then
    echo "Run bash ../GhosttyMetal/prepare.sh first." >&2
    exit 1
fi

bash ../../../scripts/prepare-sparkle.sh
xcodegen generate
xcodebuild -project HyprTerm.xcodeproj -scheme HyprTerm -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/xcode \
    -jobs 3 -quiet build
app=.build/xcode/Build/Products/Release/HyprTerm.app
codesign --verify --deep --strict --verbose=2 "$app"
test -x "$app/Contents/MacOS/HyprTermFixture"
test -s "$app/Contents/Resources/HyprTools.json"
bash ../../../scripts/check-icon.sh "$app"
printf '%s\n' "$PWD/$app"
