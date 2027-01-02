#!/bin/bash
# Regenerate the Swift package interfaces when the pinned Rust API changes.
set -euo pipefail
cd "$(dirname "$0")/.."
root="$PWD"
export PATH="$root/.build-tools/bin:$HOME/.cargo/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export MACOSX_DEPLOYMENT_TARGET=15.0
case "${1:-}" in
    ""|--check) ;;
    *) echo "Usage: BuildSupport/bindings.sh [--check]" >&2; exit 2 ;;
esac
BuildSupport/bootstrap.sh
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
cp BuildSupport/Bindings.lock "$stage/Cargo.lock"
sed -n '/^\[patch.idle-host-tools\]/,$p' Native/Cargo.toml | sed '/^editchain-git =/d; /^editchain-sync =/d; /^\[patch.crates-io\]/,$d; s|\.\./.deps/|../../.deps/|g' >> "$stage/Cargo.toml"
(cd "$stage" && cargo run --locked -p app-core --features typegen --bin codegen -- dist/types)

(cd Native && boltffi --cargo-arg=--locked generate swift)

# These paths must exist at SwiftPM resolution time, before any Xcode build phase.
package="$root/Packages/IdleNative/Sources"
types="$stage/dist/types/swift/AppTypes/Sources"
# Normalize whitespace from both generators for reproducible source diffs.
python3 - "$types/AppTypes/AppTypes.swift" Generated/Native/IdleNativeBoltFFI.swift <<'PYTHON'
from pathlib import Path
import sys
for name in sys.argv[1:]:
    path = Path(name)
    text = path.read_text(encoding="utf-8")
    path.write_text("\n".join(line.rstrip() for line in text.splitlines()).rstrip() + "\n", encoding="utf-8")
PYTHON

sync_source() {
    if [[ "$check" == 1 ]]; then
        diff -ru "$1" "$2" || {
            echo "error: Outdated native bindings. Run BuildSupport/bindings.sh and commit the result." >&2
            exit 1
        }
    elif [[ -d "$1" ]]; then
        mkdir -p "$2"
        rsync -a --delete "$1/" "$2/"
    else
        cp "$1" "$2"
    fi
}
check=0
if [[ "${1:-}" == --check ]]; then check=1; fi
sync_source "$types/Serde" "$package/Serde"
sync_source "$types/AppTypes" "$package/IdleNative/Generated"
sync_source Generated/Native/IdleNativeBoltFFI.swift "$package/AppCoreBindings/IdleNativeBoltFFI.swift"
sync_source Generated/Native/boltffi.h "$package/AppCoreBindingsFFI/boltffi.h"
