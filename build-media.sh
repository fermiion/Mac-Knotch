#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
dest="$1/Contents"
src=Vendor/MediaRemoteAdapter
framework="$dest/Frameworks/MediaRemoteAdapter.framework"
version="$framework/Versions/A"
mkdir -p "$version/Resources" "$dest/Resources"
clang -target arm64-apple-macos14 -O2 -fobjc-arc -fvisibility=default -dynamiclib \
  -I"$src/include" -I"$src/src" "$src"/src/{adapter,private,utility}/*.m \
  Sources/PlaybackQueue.m -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
  -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter \
  -o "$version/MediaRemoteAdapter"
cat >"$version/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleName</key><string>MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>0.9.1</string>
<key>CFBundleVersion</key><string>0.9.1</string>
</dict></plist>
PLIST
ln -sfn A "$framework/Versions/Current"
ln -sfn Versions/Current/MediaRemoteAdapter "$framework/MediaRemoteAdapter"
ln -sfn Versions/Current/Resources "$framework/Resources"
cp "$src/bin/mediaremote-adapter.pl" "$dest/Resources/"
cp "$src/LICENSE" "$dest/Resources/MediaRemoteAdapter-LICENSE.txt"
codesign --force --sign - "$framework"
codesign --verify --strict "$framework"
