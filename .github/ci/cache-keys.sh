#!/bin/bash
# Run on a clean checkout. Hash tracked paths, modes and blob IDs, never build output.
set -euo pipefail
cd "$(dirname "$0")/../.."
case "$1" in Debug|Release) ;; *) exit 2 ;; esac
git diff --exit-code >&2
digest() { shasum -a 256 | cut -d ' ' -f 1; }
tracked() { git ls-files --stage -z -- "$@" | digest; }

tools=$({
    uname -m
    xcodebuild -version
    xcrun --sdk macosx --show-sdk-build-version
    swift --version 2>&1
    rustc -vV
} | digest)
platform="$tools-$1"

# Debug also certifies that the checked-in bindings match the generator.
native=$(tracked Native rust-toolchain.toml BuildSupport/{native.sh,NativeInputs.xcfilelist,bootstrap.sh,bindings.sh,Bindings.lock} \
    .github/ci .github/workflows/macos.yml project.yml \
    Packages/IdleNative/Sources/{AppCoreBindings,AppCoreBindingsFFI,IdleNative/Generated,Serde})
locks=$(tracked Native/{Cargo.toml,Cargo.lock,.cargo} BuildSupport/Bindings.lock)
packages=$(tracked ':(glob)**/Package.resolved' ':(glob)**/Package.swift')
swift=$(tracked Apps Packages Tests Idle.xcodeproj project.yml .github/ci/macos.xcconfig)

echo "native=native-v1-$platform-$native"
echo "rust=sccache-v1-$platform-$locks"
echo "rust_prefix=sccache-v1-$platform-"
echo "xcode=xcode-v1-$platform-$packages-$swift"
echo "xcode_prefix=xcode-v1-$platform-$packages-"
echo "platform=$platform"
