#!/bin/bash
# Test and bundle the stage, then draw it with the example add-ons in WebKit without opening a window.
# It also makes short films and a PDF and reads them again.
# HYPRAVATAR_PICTURES names a folder that keeps the pictures of the hologram for open points.
set -euo pipefail
cd "$(dirname "$0")/.."
stage="$PWD/.build/avatar-stage"
npm --prefix AvatarStage ci --no-audit --no-fund
npm --prefix AvatarStage test
npm --prefix AvatarStage run build
HYPRAVATAR_STAGE="$stage" swift test --filter "StageRenderTests|AddonRenderTests|FilmRenderTests|SlidesRenderTests|DesignRenderTests|TakeRenderTests|LiveRenderTests"
# On their own, because their large pictures and further stages would slow down the tests above that watch the clock.
HYPRAVATAR_STAGE="$stage" swift test --skip-build --filter "OpenPointsRenderTests|MirrorRenderTests|CameraOutputTests"
