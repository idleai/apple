#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
output="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
mkdir -p "$output"
swift BuildSupport/icon.swift "$DERIVED_FILE_DIR/Idle.iconset"
iconutil -c icns "$DERIVED_FILE_DIR/Idle.iconset" -o "$output/Idle.icns"
python3 BuildSupport/notices.py "$output/ThirdPartyNotices.txt"
