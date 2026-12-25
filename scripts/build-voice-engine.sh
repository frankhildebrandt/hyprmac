#!/bin/bash
# Build the arm64 worker and add the activation word model, both checksum-pinned.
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
model=sherpa-onnx-kws-zipformer-zh-en-3M-2025-12-20
fetch 68447f4fbc67e70eee3a93961f36e81e98f47aef73ce7e7ca00885c6cd3616a6 "$model.tar.bz2" \
  "https://github.com/k2-fsa/sherpa-onnx/releases/download/kws-models/$model.tar.bz2"
fetch 584fab7e0a2e5efc2655fcf181f5949bf2fb506fbec0994c042cdf57b3ed277b c-api.h \
  "https://raw.githubusercontent.com/k2-fsa/sherpa-onnx/$version/sherpa-onnx/c-api/c-api.h"
while read -r sum name url; do
  fetch "$sum" "$name" "$url"
  cp "$cache/$name" "$bundle/Contents/Resources/VoiceLicenses/"
done < VoiceEngine/Licenses.txt
cp VoiceEngine/Models.txt "$bundle/Contents/Resources/VoiceLicenses/"
bash scripts/check-voice-engine.sh "$cache"
tar -xjf "$cache/$archive" -C "$sdk" --strip-components=1

# Only the small model for the activation word belongs in the app.
word="$bundle/Contents/Resources/ActivationWord"
mkdir -p "$sdk/word" "$word"
tar -xjf "$cache/$model.tar.bz2" -C "$sdk/word" --strip-components=1
part=epoch-13-avg-2-chunk-16-left-64
cp "$sdk/word/encoder-$part.int8.onnx" "$word/encoder.onnx"
cp "$sdk/word/decoder-$part.onnx" "$word/decoder.onnx"
cp "$sdk/word/joiner-$part.int8.onnx" "$word/joiner.onnx"
cp "$sdk/word/tokens.txt" "$word/tokens.txt"
helper="$bundle/Contents/Helpers/hyprvoice-asr"
xcrun swiftc -O -swift-version 6 -package-name HyprVoice -target arm64-apple-macos26.0 \
  -import-objc-header "$cache/c-api.h" Sources/HyprVoice/OfflineAudio.swift \
  VoiceEngine/ActivationWord.swift VoiceEngine/main.swift \
  "$sdk"/lib/*.a -lc++ -framework Accelerate -framework CoreML -framework Foundation \
  -Xlinker -dead_strip -o "$helper"
codesign --force --options runtime --timestamp=none --sign - "$helper"
