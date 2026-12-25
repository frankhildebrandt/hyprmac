#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
target="${1:-HyprMac}"
case "$target" in
  HyprMac) files=(Examples/config.lua Docs/GettingStarted.md Docs/Lua.md) ;;
  HyprBrowser) files=(Examples/browser.lua Docs/BrowserGettingStarted.md) ;;
  HyprVoice) files=(Examples/voice.lua Docs/HyprVoice.md) ;;
  HyprAvatar) files=(Examples/avatar.lua Docs/HyprAvatar.md Docs/AvatarTalks.md) ;;
  *) echo "Expected HyprMac, HyprBrowser, HyprVoice or HyprAvatar" >&2; exit 2 ;;
esac
swift build -c release --product hyprmacctl
bash scripts/prepare-sparkle.sh
if [[ "$target" == HyprAvatar ]]; then bash scripts/check-avatar-stage.sh; fi
xcodegen generate
xcodebuild -quiet -project HyprMac.xcodeproj -scheme "$target" -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/xcode build

bundle=".build/xcode/Build/Products/Release/$target.app"
cli=.build/release/hyprmacctl
test -s "$bundle/Contents/Resources/HyprTools.json"
[[ "$(plutil -extract CFBundleDevelopmentRegion raw -o - "$bundle/Contents/Info.plist")" == en ]] || {
  echo "$target: expected CFBundleDevelopmentRegion to be en" >&2
  exit 1
}
[[ "$(plutil -extract CFBundleIdentifier raw -o - "$bundle/Contents/Info.plist")" == "de.frankhildebrandt.$target" ]] || {
  echo "$target: expected CFBundleIdentifier to be de.frankhildebrandt.$target" >&2
  exit 1
}
[[ "$(lipo -archs "$bundle/Contents/MacOS/$target")" == arm64 ]] || {
  echo "$target: expected an executable for arm64 only" >&2
  exit 1
}
for language in en de fr es it; do
  strings="$bundle/Contents/Resources/$language.lproj/Localizable.strings"
  test -s "$strings" || { echo "Missing translations: $strings" >&2; exit 1; }
  plutil -lint -s "$strings"
done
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
if [[ "$target" == HyprVoice ]]; then
  codesign --force --timestamp=none --options runtime --sign "$identity" \
    "$bundle/Contents/Helpers/hyprvoice-asr"
fi
if [[ "$identity" != "-" && -d "$bundle/Contents/Frameworks/Sparkle.framework" ]]; then
  bash scripts/sign-sparkle.sh "$bundle" "$identity"
fi
signing=(codesign --force --timestamp=none --sign "$identity")
if [[ "$identity" != "-" && ( "$target" == HyprMac || "$target" == HyprVoice || "$target" == HyprAvatar ) ]]; then
  signing+=(--options runtime)
fi
if [[ "$target" == HyprVoice ]]; then signing+=(--entitlements Voice/HyprVoice.entitlements); fi
if [[ "$target" == HyprAvatar ]]; then signing+=(--entitlements Avatar/HyprAvatar.entitlements); fi
"${signing[@]}" "$bundle"
codesign --force --timestamp=none --sign "$identity" --identifier de.frankhildebrandt.HyprMac.cli "$cli"
codesign --verify --strict "$bundle"
codesign --verify --strict "$cli"
package="$(mktemp -d .build/package.XXXXXX)"
trap 'rm -rf -- "$package"' EXIT
if [[ "$target" == HyprBrowser ]]; then bash scripts/check-browser.sh "$bundle" "$cli"; fi
if [[ "$target" == HyprAvatar ]]; then bash scripts/check-avatar.sh "$bundle" "$cli"; fi
if [[ "$target" == HyprVoice ]]; then bash scripts/check-voice.sh "$bundle" "$cli"; fi
mkdir "$package/$target"
ditto "$bundle" "$package/$target/$target.app"
cp "$cli" "$package/$target/"
revision="$(git rev-parse --verify HEAD 2>/dev/null || echo main)"
python3 scripts/package-guides.py "$revision" "$package/$target" "${files[@]}"
ditto -c -k --keepParent "$package/$target" ".build/$target-arm64.zip"
echo ".build/$target-arm64.zip"
