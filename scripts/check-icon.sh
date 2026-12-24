#!/bin/bash
# Check the compiled app without launching it or contacting Launch Services.
set -euo pipefail
contents="${1:?Expected the path to an app bundle}/Contents"
name=$(plutil -extract CFBundleIconName raw -o - "$contents/Info.plist")
file=$(plutil -extract CFBundleIconFile raw -o - "$contents/Info.plist")
[[ "$name" == "AppIcon" && "${file%.icns}" == "$name" ]]
test -s "$contents/Resources/Assets.car"
test -s "$contents/Resources/$name.icns"
echo "Verified app icon metadata, compiled catalog and ICNS fallback."
