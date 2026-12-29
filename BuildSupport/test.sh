#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
xcodebuild -project Idle.xcodeproj -scheme IdleMac -configuration Debug \
    -destination 'platform=macOS' -derivedDataPath .build/Xcode \
    -onlyUsePackageVersionsFromResolvedFile test
(cd Native && cargo fmt --check && cargo clippy --locked --all-targets -- -D warnings)
