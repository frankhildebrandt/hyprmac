#!/bin/bash
# Xcode runs this phase before signing, including for a standalone HyprTerm build.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration=release
if [[ "$CONFIGURATION" == Debug ]]; then configuration=debug; fi
swift run -c "$configuration" HyprToolCatalog "$PRODUCT_NAME" \
  "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
