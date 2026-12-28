#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
Scripts/bootstrap.sh
export MACOSX_DEPLOYMENT_TARGET=15.0
export PATH="$root/.build-tools/bin:$PATH"
if [[ "$(boltffi --version 2>/dev/null || true)" != "boltffi 0.31.0" ]]; then
    cargo install boltffi_cli --locked --version 0.31.0 --root "$root/.build-tools"
fi
# Build bindings in isolation. The upstream generator owns and replaces its dist folder.
stage="$root/Generated/Core"
mkdir -p "$stage"
rsync -a --delete .deps/app-core/crates/ "$stage/crates/"
rsync -a .deps/app-core/{Cargo.toml,README.md,rust-toolchain.toml,.cargo,scripts} "$stage/"
# Link the same local crates in the generated shell and the effect adapter.
cp Scripts/Bindings.lock "$stage/Cargo.lock"
sed -n '/^\[patch.idle-host-tools\]/,$p' Native/Cargo.toml | sed '/^editchain-git =/d; s|\.\./\.deps/|../../.deps/|g' >> "$stage/Cargo.toml"
cd "$stage"
cargo tree -p app-core --locked | grep -E 'idle-history-native|editchain-engine'
bash scripts/build-bindings.sh
mkdir -p "$root/Generated/Link"
ln -sf ../Core/dist/native/libapp_core_bindings.a "$root/Generated/Link/libapp_core_bindings.a"
