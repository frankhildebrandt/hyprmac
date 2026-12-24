#!/bin/bash
# Record the sources and products of the native bridge.
# With --check, fail if any of them changed or is missing since then.
set -euo pipefail

cd "$(dirname "$0")"
stamp=.build/native/Stamp.sha256
if [[ "${1:-}" == --check ]]; then
    shasum -a 256 -c --status "$stamp" 2>/dev/null
else
    shasum -a 256 ../GhosttyVT/prepare.sh prepare.sh notices.py Native/* \
        ../GhosttyVT/.build/vt/include/ghostty/vt.h \
        .build/native/ThirdParty.txt .build/native/lib/libhypr-metal.a > "$stamp"
fi
