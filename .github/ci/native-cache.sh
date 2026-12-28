#!/bin/bash
# Match the library and committed interfaces to the last verified generation.
set -euo pipefail
cd "$(dirname "$0")/../.."
case "$2" in Debug|Release) ;; *) exit 2 ;; esac
configuration=$2
key=$3
dir=".build/native/$configuration"
archive="$dir/libidle_native.a"

manifest() {
    echo "$key"
    shasum -a 256 "$archive" || return 1
    if [[ "$configuration" == Debug ]]; then
        # bindings.sh --check compared these files with both generators on the original build.
        git ls-files -z -- Packages/IdleNative/Sources/{AppCoreBindings,AppCoreBindingsFFI,IdleNative/Generated,Serde} |
            xargs -0 shasum -a 256
    fi
}

case "$1" in
    verify)
        if [[ "${4:-}" == true && -f "$archive" && -s "$archive" && -f "$dir/manifest" &&
              ! -L "$dir" && ! -L "$archive" && ! -L "$dir/manifest" ]] &&
            current=$(manifest) && cmp -s "$dir/manifest" - <<< "$current"; then
            echo "hit=true"
        else
            echo "hit=false"
        fi
        ;;
    record)
        test -s "$archive"
        xcrun lipo "$archive" -verify_arch "$(uname -m)"
        manifest > "$dir/manifest"
        ;;
    *) exit 2 ;;
esac
