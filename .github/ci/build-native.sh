#!/bin/bash
# Called only after an exact native cache miss.
set -euo pipefail
cd "$(dirname "$0")/../.."
case "$1" in Debug|Release) ;; *) exit 2 ;; esac
export CONFIGURATION="$1" CARGO_INCREMENTAL=0
export BUILT_PRODUCTS_DIR="$PWD/.build/native/$CONFIGURATION"
# Discard a partial restore before producing a fresh archive.
rm -rf "$BUILT_PRODUCTS_DIR"

# Persist only sccache's compressed objects, after the job has passed.
export SCCACHE_DIR="$PWD/.build/sccache" SCCACHE_CACHE_SIZE=1G
if [[ -x .build-tools/bin/sccache ]] && .build-tools/bin/sccache --start-server; then
    export RUSTC_WRAPPER="$PWD/.build-tools/bin/sccache"
    trap '"$RUSTC_WRAPPER" --stop-server || true' EXIT
fi

if [[ "$CONFIGURATION" == Debug ]]; then
    BuildSupport/bindings.sh --check
fi
BuildSupport/native.sh
