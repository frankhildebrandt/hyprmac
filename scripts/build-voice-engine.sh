#!/bin/bash
# Build the arm64 worker from a checksum-pinned SDK, without installing model weights.
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="$1"
version=v2.0.4
cache=".build/voice-engine/$version"
mkdir -p "$cache" "$bundle/Contents/Helpers" "$bundle/Contents/Resources/VoiceLicenses"
sdk="$(mktemp -d .build/speech-sdk.XXXXXX)"
trap 'rm -rf -- "$sdk"' EXIT

fetch() {
  local sum="$1" name="$2" url="$3"
  if ! echo "$sum  $cache/$name" | shasum -c -s - 2>/dev/null; then
    curl -fsSL --proto '=https' --proto-redir '=https' --max-time 180 --retry 2 "$url" -o "$sdk/item"
    echo "$sum  $sdk/item" | shasum -c -
    mv "$sdk/item" "$cache/$name"
  fi
}

archive="sherpa-onnx-$version-osx-arm64-static-no-tts-lib.tar.bz2"
fetch c59422852f4af8d8efbc797785b9e0c0b09c973b2fc01020b375f33b08e71d2c "$archive" \
  "https://github.com/k2-fsa/sherpa-onnx/releases/download/$version/$archive"
fetch 584fab7e0a2e5efc2655fcf181f5949bf2fb506fbec0994c042cdf57b3ed277b c-api.h \
  "https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/$version/sherpa-onnx/c-api/c-api.h"
while read -r sum name url; do
  fetch "$sum" "$name" "$url"
  cp "$cache/$name" "$bundle/Contents/Resources/VoiceLicenses/"
done < VoiceEngine/Licenses.txt
cp VoiceEngine/Models.txt "$bundle/Contents/Resources/VoiceLicenses/"
bash scripts/check-voice-engine.sh "$cache"
tar -xjf "$cache/$archive" -C "$sdk" --strip-components=1
helper="$bundle/Contents/Helpers/hyprvoice-asr"
xcrun swiftc -O -swift-version 6 -package-name HyprVoice -target arm64-apple-macos26.0 \
  -import-objc-header "$cache/c-api.h" Sources/HyprVoice/OfflineAudio.swift VoiceEngine/main.swift \
  "$sdk"/lib/*.a -lc++ -framework Accelerate -framework CoreML -framework Foundation \
  -Xlinker -dead_strip -o "$helper"
codesign --force --options runtime --timestamp=none --sign - "$helper"
