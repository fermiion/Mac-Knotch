#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
temp="${TMPDIR:-/tmp}/KnotchCompile-$UID"
mkdir -p "$temp/Modules"
sparkle=$(./Scripts/sparkle.sh)
flags=(-F "$sparkle" -framework Sparkle -parse-as-library -swift-version 5 -module-name MacKnotch -target arm64-apple-macos14.0 -module-cache-path "${KNOTCH_CACHE:-$temp/Modules}")
if [[ ${1:-} = test ]]; then
  swiftc "${flags[@]}" -Xlinker -rpath -Xlinker "$sparkle" -DVERIFY Sources/*.swift Tests/*.swift -o "$temp/Checks"
  mkdir -p "${2:-$temp}"
  "$temp/Checks" "$temp" "${2:-$temp}"
  if [[ ${CHECK_LIFECYCLE:-0} = 1 ]]; then
    "$temp/Checks" "$temp" "${2:-$temp}" --panel-clicks
    "$temp/Checks" "$temp" "${2:-$temp}" --transport-clicks
    "$temp/Checks" "$temp" "${2:-$temp}" --lifecycle | tee "$temp/lifecycle.log"
    grep -q "PASS · AppKit delivered willTerminate" "$temp/lifecycle.log"
  fi
  exit 0
fi
output="${1:-$PWD/build.noindex}"
dest="$output/Mac Knotch.app"
mkdir -p "$dest/Contents/MacOS" "$dest/Contents/Resources"
swiftc "${flags[@]}" -Xlinker -rpath -Xlinker @executable_path/../Frameworks -O -whole-module-optimization Sources/*.swift -o "$temp/MacKnotch"
cp "$temp/MacKnotch" "$dest/Contents/MacOS/Mac Knotch"
cp Info.plist "$dest/Contents/"
printf 'APPL????' >"$dest/Contents/PkgInfo"
ditto Resources "$dest/Contents/Resources"
./build-media.sh "$dest"
ditto "$sparkle/Sparkle.framework" "$dest/Contents/Frameworks/Sparkle.framework"
cp "$sparkle/LICENSE" "$dest/Contents/Resources/Sparkle-LICENSE.txt"
codesign --force --sign - "$dest"
codesign --verify --strict --deep "$dest"
"$dest/Contents/MacOS/Mac Knotch" --check
echo "Built $dest"
