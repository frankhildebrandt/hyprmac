#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
xcodegen generate
xcodebuild -quiet -project HyprMac.xcodeproj -scheme HyprMac -configuration Release \
  -derivedDataPath .build/xcode build
