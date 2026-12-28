#!/bin/bash
# Shared by the Xcode native target and standalone SwiftPM development.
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
Scripts/bootstrap.sh
if ! command -v cargo >/dev/null; then
    echo "error: Install Rust using rustup, then build IdleMac again." >&2
    exit 1
fi
if [[ "$(boltffi --version 2>/dev/null || true)" != "boltffi 0.31.0" ]]; then
    cargo install boltffi_cli --locked --version 0.31.0 --root "$root/.build-tools"
fi

# Generate the Crux wire types with the pinned app-core generator. Work on a
# private copy so Cargo's local dependency overrides never touch a checkout.
stage="$root/Generated/Core"
mkdir -p "$stage"
rsync -a --delete .deps/app-core/crates/ "$stage/crates/"
rsync -a .deps/app-core/{Cargo.toml,README.md,rust-toolchain.toml,.cargo} "$stage/"
cp Scripts/Bindings.lock "$stage/Cargo.lock"
sed -n '/^\[patch.idle-host-tools\]/,$p' Native/Cargo.toml | sed '/^editchain-git =/d; s|\.\./.deps/|../../.deps/|g' >> "$stage/Cargo.toml"
(cd "$stage" && cargo run --locked -p app-core --features typegen --bin codegen -- dist/types)

output="${BUILT_PRODUCTS_DIR:-$root/Generated/Link}"
mkdir -p "$output"
cd Native
export CFLAGS="${CFLAGS:-} -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET"
boltffi --cargo-arg=--locked generate swift
cat > "$root/Generated/Native/module.modulemap" <<'EOF'
module AppCoreBindingsFFI {
    header "boltffi.h"
    link "idle_native"
    export *
}
EOF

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
