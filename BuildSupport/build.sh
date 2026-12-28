#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-release}" in
    debug) configuration=Debug ;;
    release) configuration=Release ;;
    *) echo "Usage: BuildSupport/build.sh [debug|release]" >&2; exit 2 ;;
esac
xcodebuild -project Idle.xcodeproj -scheme IdleMac -configuration "$configuration" \
    -destination 'platform=macOS' -derivedDataPath .build/Xcode \
    -onlyUsePackageVersionsFromResolvedFile build
products="$PWD/.build/Xcode/Build/Products/$configuration"
app="$products/Idle.app"
codesign --verify --deep --strict "$app"
if [[ "$configuration" == Release ]]; then
    # Xcode links the archive directly. Package that same archive and module
    # for consumers that need an XCFramework outside this source tree.
    staging=$(mktemp -d "$products/idle-native.XXXXXX")
    trap 'rm -rf "$staging"' EXIT
    mkdir -p "$staging/Headers"
    cp Packages/IdleNative/Sources/AppCoreBindingsFFI/{boltffi.h,module.modulemap} "$staging/Headers/"
    xcodebuild -create-xcframework -library "$products/libidle_native.a" \
        -headers "$staging/Headers" -output "$staging/IdleNative.xcframework"
    rsync -a --delete "$staging/IdleNative.xcframework/" "$products/IdleNative.xcframework/"
    echo "$products/IdleNative.xcframework"
fi
echo "$app"
