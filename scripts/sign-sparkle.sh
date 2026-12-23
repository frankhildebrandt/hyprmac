#!/bin/bash
# The hardened runtime only loads frameworks signed by the same team as the app.
# Sign the embedded Sparkle from its innermost executables out, before the app itself.
set -euo pipefail
framework="$1/Contents/Frameworks/Sparkle.framework"
identity="$2"
version="$framework/Versions/B"
for part in "$version/XPCServices/Downloader.xpc" "$version/XPCServices/Installer.xpc" \
  "$version/Autoupdate" "$version/Updater.app" "$framework"; do
  codesign --force --timestamp=none --options runtime --preserve-metadata=entitlements \
    --sign "$identity" "$part"
done
