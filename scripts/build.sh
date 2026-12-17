#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
xcodegen generate
xcodebuild -quiet -project HyprMac.xcodeproj -scheme HyprMac -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/xcode build

bundle=.build/xcode/Build/Products/Release/HyprMac.app
cli=.build/release/hyprmacctl
bash scripts/check-icon.sh "$bundle"
choice="$HOME/.config/hyprmac/signing-identity"
identity="-"
if [[ -n "${HYPRMAC_SIGN_IDENTITY+x}" ]]; then
  identity="$HYPRMAC_SIGN_IDENTITY"
elif [[ -f "$choice" ]]; then
  identity=$(cat "$choice")
fi
if [[ -z "$identity" ]]; then
  echo "An empty signing identity is not allowed" >&2
  exit 1
fi

# Always sign both products, even if an incremental build reused a previous signature.
codesign --force --timestamp=none --sign "$identity" "$bundle"
codesign --force --timestamp=none --sign "$identity" --identifier de.frankhildebrandt.HyprMac.cli "$cli"
codesign --verify --strict "$bundle"
codesign --verify --strict "$cli"
package="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf -- "$package"' EXIT
mkdir "$package/HyprMac"
ditto "$bundle" "$package/HyprMac/HyprMac.app"
cp "$cli" Examples/config.lua Docs/GettingStarted.md Docs/Lua.md "$package/HyprMac/"
ditto -c -k --keepParent "$package/HyprMac" .build/HyprMac-arm64.zip
