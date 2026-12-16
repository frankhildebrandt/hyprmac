#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
xcodegen generate
xcodebuild -quiet -project HyprMac.xcodeproj -scheme HyprMac -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/xcode build

bundle=.build/xcode/Build/Products/Release/HyprMac.app
codesign --verify --strict "$bundle"
package="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf -- "$package"' EXIT
mkdir "$package/HyprMac"
ditto "$bundle" "$package/HyprMac/HyprMac.app"
cp .build/release/hyprmacctl Examples/config.lua Docs/GettingStarted.md "$package/HyprMac/"
ditto -c -k --keepParent "$package/HyprMac" .build/HyprMac-arm64.zip
