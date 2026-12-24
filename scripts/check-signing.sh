#!/bin/bash
# Check the actual release artifacts against a Developer ID, including any earlier build.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle=.build/xcode/Build/Products/Release/HyprMac.app
cli=.build/release/hyprmacctl
for item in "$bundle" "$bundle/Contents/Frameworks/Sparkle.framework" "$cli"; do
  codesign --verify --strict "$item"
  if ! codesign --verify -R='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$item"; then
    echo "$item is missing a Developer ID Application signature" >&2
    exit 1
  fi
done
if [[ -n "${1:-}" ]]; then
  old=$(codesign -d -r- "$1" 2>&1 | sed -n 's/^designated => //p')
  test -n "$old"
  codesign --verify --strict -R="$old" "$bundle"
fi
echo "Verified Developer ID signatures and supplied requirements."
