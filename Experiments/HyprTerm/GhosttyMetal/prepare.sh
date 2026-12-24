#!/bin/bash
set -euo pipefail

probe=$(cd "$(dirname "$0")" && pwd)

# Build the stock server library first. Keep its verified, temporary source
# tree and compiler until the EXIT trap in the shared script runs.
source "$probe/../GhosttyVT/prepare.sh"
patch -F 0 -p1 < "$probe/Native/offscreen.patch"
cp "$probe/Native/hypr_metal.zig" src/

"$compiler" build hypr-metal -j3 --prefix "$probe/.build/native" \
    -Doptimize=ReleaseFast -Demit-lib-vt=false -Dapp-runtime=none \
    -Drenderer=metal -Dfont-backend=coretext -Dsentry=false -Di18n=false \
    -Demit-macos-app=false -Demit-xcframework=false -Demit-exe=false \
    -Demit-terminfo=false -Demit-termcap=false -Demit-docs=false -Demit-themes=false

# Preserve notices before the verified build dependencies are removed.
python3 "$probe/notices.py" "$work/$zig" "$PWD" "$probe/.build/native/ThirdParty.txt"
bash "$probe/stamp.sh"
