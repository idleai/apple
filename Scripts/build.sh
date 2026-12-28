#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=15.0
mode=${1:-release}
case "$mode" in
  debug) flags=(); export IDLE_BINDINGS_PROFILE=dev ;;
  release) flags=(--release); export IDLE_BINDINGS_PROFILE=release ;;
  *) echo "Usage: Scripts/build.sh [debug|release]" >&2; exit 2 ;;
esac
Scripts/bindings.sh
(cd Native && cargo build --locked ${flags[@]+"${flags[@]}"})
(cd .deps/spec && cargo +1.97.0 build --locked --release --bin spec)
swift build --disable-automatic-resolution -c "$mode" --product Idle
bin=$(swift build --disable-automatic-resolution -c "$mode" --show-bin-path)
app="$PWD/.build/Idle.app"
contents="$app/Contents"
mkdir -p "$contents"/{MacOS,Helpers,Resources}
swift Scripts/icon.swift "$PWD/Generated/Idle.iconset"
iconutil -c icns Generated/Idle.iconset -o "$contents/Resources/Idle.icns"
cp LICENSE "$contents/Resources/LICENSE"
python3 Scripts/notices.py "$contents/Resources/ThirdPartyNotices.txt"
cp Info.plist "$contents/Info.plist"
cp "$bin/Idle" "$contents/MacOS/Idle"
cp "Native/target/$mode/idle-mac-host" .deps/spec/target/release/spec "$contents/Helpers/"
for file in "$contents"/Helpers/* "$contents/MacOS/Idle"; do
    if [[ "$mode" == release ]]; then strip -x "$file"; fi
    codesign --force --sign - "$file"
done
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
echo "$app"
