#!/bin/bash
# Record the sources and products of the native bridge.
# With --check, fail if any of them changed or is missing since then.
set -euo pipefail

cd "$(dirname "$0")"
stamp=.build/native/Stamp.sha256
if [[ "${1:-}" == --check ]]; then
    shasum -a 256 -c --status "$stamp" 2>/dev/null
else
    headers=$(find ../GhosttyVT/.build/vt/include -name '*.h')
    # Without the last step an interrupted run would leave a shorter, but valid list.
    # shellcheck disable=SC2086
    shasum -a 256 ../GhosttyVT/prepare.sh prepare.sh notices.py Native/* $headers \
        .build/native/ThirdParty.txt .build/native/lib/libhypr-metal.a > "$stamp.new"
    mv "$stamp.new" "$stamp"
fi
