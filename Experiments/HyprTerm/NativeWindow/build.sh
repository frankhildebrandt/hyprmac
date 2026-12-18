#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
if [[ ! -f ../GhosttyMetal/.build/native/lib/libhypr-metal.a || ! -f ../GhosttyVT/.build/vt/include/ghostty/vt.h ]]; then
    echo "Run bash ../GhosttyMetal/prepare.sh first." >&2
    exit 1
fi

xcodegen generate
xcodebuild -project HyprTerm.xcodeproj -scheme HyprTerm -configuration Release \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/xcode \
    -jobs 3 -quiet build
app=.build/xcode/Build/Products/Release/HyprTerm.app
codesign --verify --deep --strict --verbose=2 "$app"
test -x "$app/Contents/MacOS/HyprTermFixture"
printf '%s\n' "$PWD/$app"
