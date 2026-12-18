#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
app=.build/xcode/Build/Products/Release/HyprTerm.app
codesign --verify --deep --strict "$app"
test -x "$app/Contents/MacOS/HyprTermFixture"
shasum -a 256 "$app/Contents/MacOS/HyprTerm" "$app/Contents/MacOS/HyprTermFixture"
exec /usr/bin/python3 -IS - "$app/Contents/MacOS/HyprTerm" <<'PY'
import os
import subprocess
import sys
import tempfile

with tempfile.TemporaryDirectory(prefix="hyprterm-smoke-") as home:
    env = {"HOME": home, "CFFIXED_USER_HOME": home, "TMPDIR": home + "/",
           "PATH": "/usr/bin:/bin", "LANG": "en_US.UTF-8"}
    try:
        result = subprocess.run([os.path.abspath(sys.argv[1]), "--smoke"], cwd=home, env=env,
                                stdin=subprocess.DEVNULL, timeout=10)
    except subprocess.TimeoutExpired:
        sys.exit("HyprTerm smoke timed out")
    sys.exit(0 if result.returncode == 0 else 1)
PY
