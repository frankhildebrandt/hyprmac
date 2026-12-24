#!/bin/bash
# Check the product's CLI surface without consulting any installed or running applications.
set -euo pipefail
bundle="${1%/}"
cli="$2"
name="$(basename "$bundle" .app)"
session="$(uuidgen)"
root="/private/tmp/hyprmac-$session"
mkdir -m 700 "$root"
trap 'rm -rf -- "$root"' EXIT
contents="$root/Applications/$name.app/Contents"
mkdir -p "$contents/MacOS" "$contents/Resources"
cp "$bundle/Contents/Info.plist" "$contents/"
cp "$bundle/Contents/MacOS/$name" "$contents/MacOS/"
cp "$bundle/Contents/Resources/HyprTools.json" "$contents/Resources/"
HYPRMAC_TEST_SESSION="$session" "$cli" --help
