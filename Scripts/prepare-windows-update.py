#!/usr/bin/env python3
"""Sign the committed Windows build in a separate windows-dist checkout."""
import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("distribution", type=Path)
parser.add_argument("source", help="Source commit from the successful Windows job")
parser.add_argument("sha256", help="SHA-256 printed by the Windows job")
args = parser.parse_args()
out = args.distribution.resolve()


def git(folder, *command):
    return subprocess.check_output(["git", "-C", folder, *command], text=True).strip()


if git(out, "branch", "--show-current") != "windows-dist" or git(out, "status", "--porcelain"):
    raise SystemExit("Commit the tested EXE in a clean windows-dist checkout first.")
if not re.fullmatch("[0-9a-f]{40}", args.source):
    raise SystemExit("Supply the full source commit ID.")
revision = git(out, "rev-parse", "HEAD")
project = git(root, "show", args.source + ":Windows/MacKnotch.csproj")
version = ET.fromstring(project).findtext("./PropertyGroup/Version")
old = json.loads((out / "version.json").read_text())["version"]
if not re.fullmatch(r"\d+\.\d+\.\d+\.\d+", version) or tuple(map(int, version.split("."))) <= tuple(map(int, old.split("."))):
    raise SystemExit("Expected a newer four-part Windows version.")
exe = out / "Mac-Knotch.exe"
data = exe.read_bytes()
digest = hashlib.sha256(data).hexdigest()
if digest != args.sha256.lower() or data[:2] != b"MZ" or version.encode("utf-16le") not in data:
    raise SystemExit("Windows EXE version or SHA-256 mismatch.")

key = Path(os.environ.get("KNOTCH_WINDOWS_SIGNING_KEY", root.parent / ".mac-knotch-signing/windows-update.key")).resolve()
if key.is_relative_to(root) or key.is_relative_to(out) or key.stat().st_mode & 0o077:
    raise SystemExit("Use an owner-only signing key outside both checkouts.")
payload = f"Mac-Knotch/win-x64/v1\n{version}\n{len(data)}\n{digest}\n{args.source}\n{revision}\n".encode("ascii")
signature = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", key], input=payload)
info = dict(version=version, size=len(data), sha256=digest, source=args.source, revision=revision,
            signature=base64.b64encode(signature).decode("ascii"))
with tempfile.TemporaryDirectory() as tmp:
    manifest = Path(tmp) / "version.json"
    manifest.write_text(json.dumps(info, separators=(",", ":")) + "\n")
    # Verify against the public key embedded in the client before publishing.
    subprocess.run(["dotnet", "run", "--project", root / "Tests/WindowsUpdates", "--",
                    "--verify", manifest, exe], check=True, cwd=root)
    (out / "version.json").write_bytes(manifest.read_bytes())
(out / "SHA256SUMS").write_text(f"{digest}  Mac-Knotch.exe\n")
print("Signed Windows build", version, "from", args.source, "with payload at", revision)
