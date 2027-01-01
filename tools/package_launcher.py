"""Build, sign and verify both launchers independently of the game."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import urllib.request

from build_linux_launcher import bundle
from package_game import ROOT, sign

BINARY = "WorldRaceLauncher.exe"
TICKET = "WorldRaceLauncher.update"
# Keep Stable.update pinned to 1.0.6. Older clients download that version
# automatically, even if they first reconnect after subsequent releases.
PROJECT = (ROOT / "Launcher/Repository.txt").read_text(encoding="utf-8").strip()
LINUX = "WorldRaceLauncher-Linux.pyz"
PACKAGES = (
    (BINARY, TICKET, "Available.update", ("README.md", "Launcher/README.md", "docs/Build.md")),
    (LINUX, "WorldRaceLauncher-Linux.update", "Available-Linux.update", ("README.md", "docs/Linux.md")),
)


def version():
    code = (ROOT / "Launcher/Program.cs").read_text(encoding="utf-8")
    match = re.search(r'AssemblyVersion\("(\d+\.\d+\.\d+)\.0"\)', code)
    if not match:
        raise ValueError("Missing launcher version")
    return match.group(1)


def record(image, number):
    data = image.read_bytes()
    if not 1024 <= len(data) <= 32*1024**2:
        raise ValueError("Unexpected launcher size")
    if image.name == LINUX:
        # This command only runs on local build output, never a remote file.
        output = subprocess.check_output([sys.executable, "-I", image, "--version"], timeout=15)
        if output.strip() != f"World Race Launcher {number}".encode():
            raise ValueError("The launchers must have the same version")
    elif image.name != BINARY or not data.startswith(b"MZ"):
        raise ValueError("Expected a Windows launcher executable")
    return {"component": image.stem, "format": 1, "version": number,
            "size": len(data), "sha": hashlib.sha256(data).hexdigest()}


def build(dest, number):
    dest.mkdir(parents=True, exist_ok=False)
    subprocess.run(["powershell.exe", "-NoProfile", "-File", ROOT / "tools/build_launcher.ps1",
                    "-Target", dest], check=True)
    bundle(dest)
    for binary, ticket, _, _ in PACKAGES:
        data = record(dest / binary, number)
        signed = dest / ticket
        with tempfile.TemporaryDirectory(dir=dest) as tmp:
            path = Path(tmp) / "launcher.json"
            path.write_bytes(json.dumps(data, separators=(",", ":")).encode())
            sign("-InputFile", path, "-OutputFile", signed)
        signed.write_bytes(signed.read_bytes().replace(b"\r\n", b"\n"))
        if verified(signed, binary) != data:
            raise ValueError("Signed package mismatch")
        print(f"{binary} {number}   {data['size']} bytes   {data['sha']}")


def verified(path, binary):
    sign("-Verify", path)
    result = json.loads(base64.b64decode(path.read_bytes().splitlines()[1], validate=True))
    if result.get("component") != Path(binary).stem or result.get("format") != 1:
        raise ValueError("Wrong update channel")
    return result


def activate(dest, number):
    base = f"https://github.com/{PROJECT}/releases/download/launcher-v{number}/"
    channels, documents = {}, {}
    for binary, ticket, channel, docs in PACKAGES:
        data = verified(dest / ticket, binary)
        if data != record(dest / binary, number):
            raise ValueError("Launcher package does not match the source version")
        path = ROOT / "Launcher" / channel
        if path.exists():
            before = verified(path, binary)
            if before != data and tuple(map(int, before["version"].split("."))) >= tuple(map(int, number.split("."))):
                raise ValueError("The new launcher version must be higher")
        for filename in (ticket, binary):
            expected = (dest / filename).read_bytes()
            with urllib.request.urlopen(base + filename, timeout=45) as response:
                if (not response.url.startswith("https://") or
                        response.read(len(expected) + 1) != expected):
                    raise ValueError(f"Unexpected download for {filename}")
        channels[path] = (dest / ticket).read_bytes()
        for rel in docs:
            path = ROOT / rel
            text = documents.get(path, path.read_text(encoding="utf-8"))
            text, count = re.subn(r"https://github\.com/[\w.-]+/[\w.-]+/releases/"
                                  r"(?:latest/download|download/(?:launcher-)?v\d+\.\d+\.\d+)/" + re.escape(binary),
                                  base + binary, text)
            if not count:
                raise ValueError(f"Missing download link for {binary} in {rel}")
            documents[path] = text
    # Neither platform is activated until all four public downloads match.
    for path, data in channels.items():
        path.write_bytes(data)
    for path, text in documents.items():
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
