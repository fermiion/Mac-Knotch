#!/bin/bash
# Fetch the official distribution once. Verify the archive before every extraction.
set -euo pipefail
version=2.11.0
sha=34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e
cache="$(cd "$(dirname "$0")/.." && pwd)/build.noindex/deps"
mkdir -p "$cache"
cd "$cache"
file="Sparkle-$version.tar.xz"
if [[ ! -f "$file" ]]; then
    tmp=$(mktemp "$file.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    curl --proto '=https' --proto-redir '=https' -fLsS --retry 2 --max-time 180 \
        "https://github.com/sparkle-project/Sparkle/releases/download/$version/$file" -o "$tmp"
    echo "$sha  $tmp" | shasum -a 256 -c - >&2
    mv "$tmp" "$file"
fi
echo "$sha  $file" | shasum -a 256 -c - >&2
dest="$cache/Sparkle-$version"
mkdir -p "$dest"
tar -xJf "$file" -C "$dest" Sparkle.framework bin LICENSE
codesign --verify --deep --strict "$dest/Sparkle.framework"
echo "$dest"
