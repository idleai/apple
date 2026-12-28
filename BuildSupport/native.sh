#!/bin/bash
# Build the one Rust archive used by the Mac app and its tests.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
export PATH="$root/.build-tools/bin:$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export MACOSX_DEPLOYMENT_TARGET=15.0
case "${CONFIGURATION:-Debug}" in
    Debug) profile=dev; mode=debug ;;
    Release) profile=release; mode=release ;;
    *) echo "Unsupported configuration: $CONFIGURATION" >&2; exit 2 ;;
esac
BuildSupport/bootstrap.sh
if ! command -v cargo >/dev/null; then
    echo "error: Install Rust using rustup, then build IdleMac again." >&2
    exit 1
fi
output="${BUILT_PRODUCTS_DIR:-$root/Generated/Link}"
mkdir -p "$output"
# The CI workflow stages a verified archive for this configuration before Xcode runs.
if [[ -n "${IDLE_CI_ARCHIVE:-}" ]]; then
    echo "Linking $CONFIGURATION native library from $IDLE_CI_ARCHIVE"
    cp "$IDLE_CI_ARCHIVE" "$output/libidle_native.a"
    exit 0
fi
cd Native
export CFLAGS="${CFLAGS:-} -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
# Match BoltFFI's generated ABI. Build one archive containing the core and
# both native services, so each Rust dependency is linked exactly once.
export BOLTFFI_BINDING_EXPANSION=1
export BOLTFFI_BINDING_EXPANSION_ROOT="$PWD"
export BOLTFFI_BINDING_EXPANSION_SOURCE="$PWD/src/lib.rs"
export BOLTFFI_BINDING_EXPANSION_SURFACE=native
export BOLTFFI_BINDING_METADATA_FEATURES=
export CARGO_TARGET_DIR="$PWD/target"
slices=()
host=$(rustc -vV | awk '/^host:/ {print $2}')
for arch in ${ARCHS:-$(uname -m)}; do
    case "$arch" in
        arm64) target=aarch64-apple-darwin ;;
        x86_64) target=x86_64-apple-darwin ;;
        *) echo "error: Unsupported macOS architecture $arch" >&2; exit 1 ;;
    esac
    if [[ "$target" == "$host" ]]; then
        cargo rustc --locked --profile "$profile" --lib -- --cfg boltffi_binding_expansion
        slices+=("target/$mode/libidle_native.a")
    else
        cargo rustc --locked --profile "$profile" --lib --target "$target" -- --cfg boltffi_binding_expansion
        slices+=("target/$target/$mode/libidle_native.a")
    fi
done
if [[ ${#slices[@]} == 1 ]]; then
    cp "${slices[0]}" "$output/libidle_native.a"
else
    xcrun lipo -create "${slices[@]}" -output "$output/libidle_native.a"
fi
