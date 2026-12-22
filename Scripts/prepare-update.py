#!/usr/bin/env python3
"""Prepare signed files in a dedicated updates checkout. Never push from here."""
import os
import plistlib
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from email.utils import formatdate
from pathlib import Path
from xml.sax.saxutils import escape

root = Path(__file__).resolve().parents[1]
if len(sys.argv) != 4:
    sys.exit("Usage: prepare-update.py verified-app verified-dmg updates-directory")
app, image, out = (Path(path).resolve() for path in sys.argv[1:])
key = Path(os.environ.get("KNOTCH_SIGNING_KEY", root.parent / ".mac-knotch-signing/update.key")).resolve()
if not key.is_file() or key.stat().st_mode & 0o077 or out in key.parents:
    sys.exit("Use an owner-only signing key outside the updates directory.")
if image.suffix != ".dmg" or out == root or root in out.parents:
    sys.exit("Provide a DMG and a separate distribution directory.")
subprocess.run(["codesign", "--verify", "--strict", "--deep", app], check=True)
subprocess.run(["hdiutil", "verify", image], check=True, stdout=subprocess.DEVNULL)
info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
build = info["CFBundleVersion"]
version = escape(info["CFBundleShortVersionString"])
bundle = info["CFBundleIdentifier"]
base = "https://raw.githubusercontent.com/fermiion/Mac-Knotch/updates/"
if (not build.isdecimal() or bundle != "local.macknotch.desktop" or
    info["SUFeedURL"] != base + "appcast.xml" or not info["SURequireSignedFeed"]
    or not info["SURequireFeedBundleIdentifier"] or not info["SUVerifyUpdateBeforeExtraction"]):
    sys.exit("Unexpected app or feed configuration.")
out.mkdir(parents=True, exist_ok=True)
feed = out / "appcast.xml"
folder = out / ("build-" + build)
if feed.exists():
    old = ET.parse(feed).findtext("channel/item/{http://www.andymatuschak.org/xml-namespaces/sparkle}version")
    if int(old) >= int(build):
        sys.exit("Increase CFBundleVersion before publishing.")
if folder.exists():
    sys.exit("This build is already staged.")
dist = Path(subprocess.check_output([root / "Scripts/sparkle.sh"], text=True).strip())
sign = [dist / "bin/sign_update", "--ed-key-file", key]
sig = subprocess.check_output(sign + ["-p", image], text=True).strip()
subprocess.run(sign + ["--verify", image, sig], check=True)
# Confirm the packaged public key trusts this exact DMG before preparing a feed.
subprocess.run(["swift", "-module-cache-path", root / "build.noindex/UpdateModules", root / "Scripts/verify-update.swift", info["SUPublicEDKey"], sig, image], check=True)
with tempfile.TemporaryDirectory(dir=out) as tmp:
    xml = Path(tmp) / "appcast.xml"
    xml.write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Mac Knotch</title>
    <sparkle:bundleIdentifier>{bundle}</sparkle:bundleIdentifier>
    <item>
      <title>Mac Knotch {version} (build {build})</title>
      <pubDate>{formatdate(usegmt=True)}</pubDate>
      <sparkle:version>{build}</sparkle:version>
      <sparkle:shortVersionString>{version}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>{escape(info["LSMinimumSystemVersion"])}</sparkle:minimumSystemVersion>
      <enclosure url="{base}{folder.name}/Mac-Knotch.dmg" length="{image.stat().st_size}" type="application/octet-stream" sparkle:edSignature="{sig}"/>
    </item>
  </channel>
</rss>
''', encoding="utf-8")
    subprocess.run(sign + [xml], check=True)
    subprocess.run(sign + ["--verify", xml], check=True)
    ET.parse(xml)
    folder.mkdir()
    shutil.copyfile(image, folder / "Mac-Knotch.dmg")
    shutil.copyfile(image, Path(tmp) / "Mac-Knotch.dmg")
    (Path(tmp) / "Mac-Knotch.dmg").replace(out / "Mac-Knotch.dmg")
    xml.replace(feed)
print(f"Signed build {build} in {out}")
