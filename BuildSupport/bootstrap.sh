#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .deps

# Keep source dependencies private to this checkout. Never reset a working tree.
checkout() {
    local name=$1 revision=$2 dir=".deps/$1" staging
    if [[ ! -e "$dir" && ! -L "$dir" ]]; then
        staging=$(mktemp -d ".deps/.$name.XXXXXX")
        git init -q --object-format="${3:-sha1}" "$staging"
        git -C "$staging" remote add origin "https://github.com/idleai/$name.git"
        git -C "$staging" fetch --depth=1 --no-tags origin "$revision"
        git -C "$staging" checkout --quiet --detach "$revision"
        mv "$staging" "$dir"
    fi
    if [[ ! -d "$dir/.git" || "$(git -C "$dir" rev-parse HEAD)" != "$revision" ]] ||
        [[ -n "$(git -C "$dir" status --porcelain --untracked-files=all)" ]]; then
        echo "$dir must be a clean checkout of $revision. Move it aside and retry." >&2
        exit 1
    fi
    echo "$name $revision"
}

checkout editchain 4b4990b202a3e045f428933bf326a58405f80697
checkout host-tools 50b234c13de4e226bbb62aed94c2a7d7d31be2db
checkout app-core 9eb63c96257d8829cc22f2be87d304c685b9f138
checkout spec 69779473115da6705cd942c18ae904afb038db8f6cf0da1d2ba1f623ff849cbe sha256
