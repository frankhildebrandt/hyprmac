#!/bin/bash
# Keep the framework and release tools on the same upstream binary release.
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.11.0
checksum=f5328479d1cc4474e22ee872b4bba05f1db736490aedf9edfa50cf07f98a6c15
base="https://github.com/sparkle-project/Sparkle/releases/download/$version"
mkdir -p .build/sparkle
cd .build/sparkle
archive="Sparkle-$version.zip"
if [[ ! -f "$archive" ]]; then
    download=$(mktemp tmp.XXXXXXXX)
    trap 'rm -f -- "$download"' EXIT
    curl -fsSL --retry 3 --proto '=https' --proto-redir '=https' \
        "$base/Sparkle-for-Swift-Package-Manager.zip" -o "$download"
    echo "$checksum  $download" | shasum -a 256 -c -
    mv "$download" "$archive"
fi
echo "$checksum  $archive" | shasum -a 256 -c -
ditto -x -k "$archive" sdk
