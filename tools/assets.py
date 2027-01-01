"""Restore missing Godot inputs from the pinned assets branch, or audit them offline."""
from argparse import ArgumentParser
from http.client import HTTPException
from pathlib import Path, PureWindowsPath
from urllib.request import Request, urlopen
import hashlib
import json
import os
import re
import shutil
import stat
import sys
import tempfile
import time
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "Game/assets"
INDEX = ROOT / "tools/assets.json"
REPOSITORY = (ROOT / "Launcher/Repository.txt").read_text(encoding="ascii").strip()
ALLOWED = {".glb", ".ico", ".import", ".jpg", ".ogg", ".png", ".res", ".svg", ".tres",
           ".wav", ".decor", ".scape", ".road", ".light", ".shore", ".vap", ".wth"}


def digest(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


LIMIT = 48 * 1024**2


def valid_commit(commit):
    if not isinstance(commit, str) or not re.fullmatch(r"[a-f0-9]{40}", commit):
        raise ValueError(f"Expected a pinned assets commit: {commit}")
    return commit


def location(name, number, count):
    matched = re.fullmatch(r"wr-([a-z]+)-\d{3}\.zip", name)
    if not matched or not 0 <= number < count:
        raise ValueError(f"Invalid volume: {name}")
    suffix = f".{number+1:03}" if count > 1 else ""
    return f"{matched[1]}/{name}{suffix}"


def check_name(name):
    reserved = getattr(os.path, "isreserved", lambda part: PureWindowsPath(part).is_reserved())
    parts = name.split("/")
    if (PureWindowsPath(name).suffix not in ALLOWED or
            any(not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_. -]*", p) or p.endswith((" ", "."))
                or reserved(p) for p in parts)):
        raise ValueError(f"Unexpected resource name: {name}")


def destination(name):
    check_name(name)
    path = DATA / name
    # Reject junctions and symlinks, including links inside the resource tree.
    if path.resolve() != path:
        raise ValueError(f"Linked resource path: {path}")
    return path


def download(url, target, expected=None):
    """Retry transient disconnects without exposing incomplete files to the importer."""
    request = Request(url, headers={"User-Agent": "WorldRace-Build/2.0"})
    for attempt in range(3):
        try:
            with urlopen(request, timeout=120) as response, target.open("xb") as file:
                total = int(response.headers.get("Content-Length", "0"))
                received, report_at = 0, 64 * 1024**2
                while chunk := response.read(1024**2):
                    received += len(chunk)
                    if expected and received > expected:
                        raise ValueError(f"Oversized response for {target.name}")
                    file.write(chunk)
                    if received >= report_at:
                        progress = f" of {total / 1024**2:.0f} MiB" if total else ""
                        print(f"  {received / 1024**2:.0f} MiB{progress}", flush=True)
                        report_at += 64 * 1024**2
                if (total and received != total) or (expected and received != expected):
                    raise OSError(f"Incomplete download ({received} bytes)")
            return
        except FileExistsError:
            raise
        except (OSError, HTTPException) as exc:
            target.unlink(missing_ok=True)
            if attempt == 2 or getattr(exc, "code", 0) in (401, 403, 404):
                raise OSError(f"Could not download {url}. {exc}") from exc
            print(f"Retrying {target.name} after {exc}", flush=True)
            time.sleep(2**attempt)


def fetch(tag, filename, folder, repository):
    """Only the Godot SDK comes from an upstream release."""
    print(f"Downloading {filename} from {repository} ({tag}) ...", flush=True)
    download(f"https://github.com/{repository}/releases/download/{tag}/{filename}", folder / filename)


def assemble(commit, filename, size, folder, local=None):
    """Resolve the exact asset revision, including multi-volume ZIPs."""
    valid_commit(commit)
    count = (size + LIMIT - 1) // LIMIT
    archive = folder / filename
    with archive.open("xb") as output:
        for i in range(count):
            rel = location(filename, i, count)
            expected = min(size - i * LIMIT, LIMIT)
            if local is None:
                part = folder / "part"
                print(f"Downloading {rel} ({expected / 1024**2:.1f} MiB)", flush=True)
                download(f"https://raw.githubusercontent.com/{REPOSITORY}/{commit}/{rel}", part, expected)
            else:
                part = local / rel
            if part.stat().st_size != expected:
                raise ValueError(f"Volume size or SHA-256 mismatch: {rel}")
            with part.open("rb") as source:
                shutil.copyfileobj(source, output, length=1024**2)
            if local is None:
                part.unlink()
    return archive


def install(archive, pack, needed, previous):
    if archive.stat().st_size != pack["size"] or digest(archive) != pack["sha256"]:
        raise ValueError(f"Archive size or SHA-256 mismatch: {archive.name}")
    with zipfile.ZipFile(archive) as source:
        entries = source.infolist()
        if len(entries) != len(pack["files"]) or set(source.namelist()) != pack["files"].keys():
            raise ValueError(f"Unexpected archive contents: {archive.name}")
        for name in needed:
            info = source.getinfo(name)
            if info.is_dir() or stat.S_ISLNK(info.external_attr >> 16):
                raise ValueError(f"Unsafe archive entry: {name}")
            target = destination(name)
            target.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(dir=target.parent) as temp:
                staged = Path(temp) / "resource"
                with source.open(info) as member, staged.open("xb") as file:
                    shutil.copyfileobj(member, file, length=1024**2)
                if digest(staged) != pack["files"][name]:
                    raise ValueError(f"Resource SHA-256 mismatch: {name}")
                # A local edit made while waiting for the download must win.
                if target.exists():
                    if digest(destination(name)) != previous.get(name):
                        raise FileExistsError(f"Local changes to {name}. No file replaced.")
                    staged.replace(target)
                else:
                    staged.rename(target)


def restore(index, check=False, local=None):
    if index.get("format") != 2:
        raise ValueError("Unsupported assets manifest")
    commit = valid_commit(index["commit"])
    # Remember only what the installer last verified. A new source revision
    # can replace known old data but never an unknown or hand-edited input.
    record = ROOT / "Build/verified-assets.json"
    previous = {}
    if not check and record.is_file():
        try:
            values = json.loads(record.read_text(encoding="utf-8"))
            if isinstance(values, dict):
                previous = values
        except (ValueError, OSError):
            pass  # An unreadable receipt grants no overwrite permission.
    verified = {}
    missing, changed, seen = {}, [], set()
    for filename, pack in index["archives"].items():
        location(filename, 0, 1)
        if not 0 < pack["size"] < 2 * 1024**3:
            raise ValueError(f"Invalid archive length: {filename}")
        for name, expected in pack["files"].items():
            if name.casefold() in seen:
                raise ValueError(f"Duplicate resource: {name}")
            seen.add(name.casefold())
            path = destination(name)
            verified[name] = expected
            found = digest(path) if path.exists() else None
            if found == expected:
                continue
            if found is None or found == previous.get(name):
                missing.setdefault(filename, []).append(name)
            else:
                changed.append(name)
    if not seen:
        raise ValueError("Empty asset index")
    if changed:
        raise ValueError(f"{len(changed)} modified resources. Kept local changes. "
                         "Move them aside to restore the pinned version:\n" + "\n".join(changed[:12]))
    if check and missing:
        count = sum(map(len, missing.values()))
        raise ValueError(f"{count} missing resources. Run python tools/assets.py. First missing: "
                         + next(iter(missing.values()))[0])
    for filename, names in missing.items():
        pack = index["archives"][filename]
        build = ROOT / "Build"
        build.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="assets-", dir=build) as temp:
            archive = assemble(commit, filename, pack["size"], Path(temp), local)
            install(archive, pack, names, previous)
        print(f"{filename}   {len(names)} files restored", flush=True)
    if not check and previous != verified:
        record.parent.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(dir=record.parent) as temp:
            staged = Path(temp) / "verified.json"
            staged.write_text(json.dumps(verified, sort_keys=True), encoding="utf-8")
            staged.replace(record)
    print(f"World Race: {len(seen)} verified resources ({commit[:12]}).")


def main():
    parser = ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--check", action="store_true", help="verify the complete data set without downloads")
    source.add_argument("--from", type=Path, dest="local", metavar="DIRECTORY",
                        help="read an offline copy of the assets branch")
    args = parser.parse_args()
    restore(json.loads(INDEX.read_text(encoding="utf-8")), args.check, args.local)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        sys.exit(f"Asset setup failed: {exc}")
