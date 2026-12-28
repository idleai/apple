#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=15.0
Scripts/bindings.sh
(cd Native && cargo fmt --check && cargo clippy --locked --all-targets -- -D warnings && cargo build --locked)
(cd .deps/spec && cargo +1.97.0 build --locked --release --bin spec)
swift test --disable-automatic-resolution
