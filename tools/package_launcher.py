"""Build the standalone launcher and its signed update record."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.request

from package_game import ROOT, sign

BINARY = "WorldRaceLauncher.exe"
TICKET = "WorldRaceLauncher.update"
# Keep Stable.update pinned to 1.0.6. Older clients download that version
# automatically, even if they first reconnect after subsequent releases.
CHANNEL = ROOT / "Launcher/Available.update"
PROJECT = (ROOT / "Launcher/Repository.txt").read_text(encoding="utf-8").strip()


def version():
    code = (ROOT / "Launcher/Program.cs").read_text(encoding="utf-8")
    match = re.search(r'AssemblyVersion\("(\d+\.\d+\.\d+)\.0"\)', code)
    if not match:
        raise ValueError("Missing launcher version")
    return match.group(1)


def record(image, number):
    data = image.read_bytes()
    if not 1024 <= len(data) <= 32*1024**2 or not data.startswith(b"MZ"):
        raise ValueError("Expected a Windows launcher executable")
    return {"component": "WorldRaceLauncher", "format": 1, "version": number,
            "size": len(data), "sha": hashlib.sha256(data).hexdigest()}


def build(dest, number):
    dest.mkdir(parents=True, exist_ok=False)
    subprocess.run(["powershell.exe", "-NoProfile", "-File", ROOT / "tools/build_launcher.ps1",
                    "-Target", dest], check=True)
    data = record(dest / BINARY, number)
    with tempfile.TemporaryDirectory(dir=dest) as tmp:
        path = Path(tmp) / "launcher.json"
        path.write_bytes(json.dumps(data, separators=(",", ":")).encode())
        sign("-InputFile", path, "-OutputFile", dest / TICKET)
    signed = dest / TICKET
    signed.write_bytes(signed.read_bytes().replace(b"\r\n", b"\n"))
    sign("-Verify", signed)
    print(f"Launcher {number}   {data['size']} bytes   {data['sha']}")


def verified(path):
    sign("-Verify", path)
    result = json.loads(base64.b64decode(path.read_bytes().splitlines()[1], validate=True))
    if result.get("component") != "WorldRaceLauncher" or result.get("format") != 1:
        raise ValueError("Wrong update channel")
    return result


def activate(dest, number):
    data = verified(dest / TICKET)
    if data != record(dest / BINARY, number):
        raise ValueError("Launcher package does not match the source version")
    if CHANNEL.exists():
        before = verified(CHANNEL)
        if before != data and tuple(map(int, before["version"].split("."))) >= tuple(map(int, number.split("."))):
            raise ValueError("The new launcher version must be higher")
    base = f"https://github.com/{PROJECT}/releases/download/launcher-v{number}/"
    for filename in (TICKET, BINARY):
        expected = (dest / filename).read_bytes()
        with urllib.request.urlopen(base + filename, timeout=45) as response:
            if (not response.url.startswith("https://") or
                    response.read(len(expected) + 1) != expected):
                raise ValueError(f"Unexpected download for {filename}")
    # Only switch the download links once both files are publicly available.
    updates = {}
    for rel in ("README.md", "Launcher/README.md", "docs/Build.md"):
        path = ROOT / rel
        text, count = re.subn(r"https://github\.com/[\w.-]+/[\w.-]+/releases/"
                              r"(?:latest/download|download/launcher-v\d+\.\d+\.\d+)/WorldRaceLauncher\.exe",
                              base + BINARY, path.read_text(encoding="utf-8"))
        if count == 0:
            raise ValueError(f"Missing download link in {rel}")
        updates[path] = text
    CHANNEL.write_bytes((dest / TICKET).read_bytes())
    for path, text in updates.items():
        path.write_text(text, encoding="utf-8", newline="\n")
    print(f"Verified the public downloads and selected launcher {number} locally.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--activate", action="store_true")
    args = parser.parse_args()
    number = version()
    dest = (args.output or ROOT/"Build"/"Releases"/("launcher-v"+number)).resolve()
    if args.activate:
        activate(dest, number)
    else:
        build(dest, number)


if __name__ == "__main__":
    main()
