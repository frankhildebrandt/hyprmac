#!/bin/bash
# Inspect the built browser and CLI without launching either graphical app.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="$1"
cli="$2"

otool -L "$bundle/Contents/MacOS/HyprBrowser" | grep 'WebKit.framework/' >/dev/null
bash scripts/bundle-help.sh "$bundle" "$cli" | grep 'browser window activate <window>' >/dev/null
echo "Verified browser bundle, WebKit linkage and CLI."
