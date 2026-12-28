#!/bin/bash
# GitHub's macos-26 image is arm64. Keep the CLI version in sync with Native/Cargo.toml.
set -euo pipefail
cd "$(dirname "$0")/../.."
test "$(uname -m)" = arm64
mkdir -p .build-tools/bin
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

install_tool() {
    local name=$1 url=$2 checksum=$3 member=$4
    if ! curl -q --fail --silent --show-error --location --proto '=https' \
        --retry 2 --max-time 60 "$url" -o "$tmp/archive"; then
        echo "::warning::Could not download $name. Using the uncached build path."
        return 0
    fi
    echo "$checksum  $tmp/archive" | shasum -a 256 -c -
    tar -xOf "$tmp/archive" "$member" > "$tmp/$name"
    install -m 755 "$tmp/$name" ".build-tools/bin/$name"
    ".build-tools/bin/$name" --version
}

install_tool sccache \
    https://github.com/mozilla/sccache/releases/download/v0.23.0/sccache-v0.23.0-aarch64-apple-darwin.tar.gz \
    7fb58b9f629842d2922912ba81ef27b06c41f32e2b5b44db389b4a98da55753b \
    sccache-v0.23.0-aarch64-apple-darwin/sccache

if [[ "$1" == Debug ]]; then
    # bindings.sh retains its locked Cargo install if this release is unavailable.
    install_tool boltffi \
        https://github.com/boltffi/boltffi/releases/download/v0.31.0/boltffi-darwin-aarch64.tar.gz \
        77b65825d1d83a3bf91257991c83ea3887ac6bb8c74865430ea2ceaca2b408c3 \
        boltffi
fi
