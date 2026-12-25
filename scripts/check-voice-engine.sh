#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
sdk="$1"
work="$(mktemp -d .build/voice-mock.XXXXXX)"
trap 'rm -rf -- "$work"' EXIT
xcrun clang -Wall -Wextra -Werror -I "$sdk" -c VoiceEngine/Tests/Mock.c -o "$work/mock.o"
xcrun swiftc -swift-version 6 -package-name HyprVoice -import-objc-header "$sdk/c-api.h" \
  Sources/HyprVoice/OfflineAudio.swift VoiceEngine/ActivationWord.swift VoiceEngine/main.swift \
  "$work/mock.o" -o "$work/mock"
(
  cd "$work"
  ./mock whisper de audio.wav first.txt encoder decoder tokens.txt
  ./mock parakeet de audio.wav second.txt encoder decoder joiner tokens.txt
  [[ "$(cat first.txt)" == 'Wörter Wörter' ]]
  cmp first.txt second.txt
  if ./mock whisper de missing.wav failed.txt encoder decoder tokens.txt; then exit 1; fi
  test ! -f failed.txt
  sounds=$'HH EY1\nHH AY1'
  head -c 9600 /dev/zero | ./mock listen encoder decoder joiner tokens.txt "$sounds"
  if head -c 6400 /dev/zero | ./mock listen encoder decoder joiner tokens.txt "$sounds"; then exit 1; fi
  if ./mock listen encoder decoder joiner tokens.txt </dev/null; then exit 1; fi
)
echo "Verified Whisper, Parakeet, long audio and the activation word against the mock C API."
