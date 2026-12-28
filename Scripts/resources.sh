#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
mkdir -p Generated/Resources
swift Scripts/icon.swift Generated/Idle.iconset
iconutil -c icns Generated/Idle.iconset -o Generated/Resources/Idle.icns
python3 Scripts/notices.py Generated/Resources/ThirdPartyNotices.txt
