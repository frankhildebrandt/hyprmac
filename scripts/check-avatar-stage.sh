#!/bin/bash
# Test and bundle the stage, then draw it in WebKit without opening a window.
set -euo pipefail
cd "$(dirname "$0")/.."
stage="$PWD/.build/avatar-stage"
npm --prefix AvatarStage ci --no-audit --no-fund
npm --prefix AvatarStage test
npm --prefix AvatarStage run build
HYPRAVATAR_STAGE="$stage" swift test --filter theBundledStageDrawsTheFigureInFrontOfTheBackdrop
