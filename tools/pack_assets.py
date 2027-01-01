"""Prepare the independent assets branch, or pin its reviewed commit in main."""
from argparse import ArgumentParser
from collections import defaultdict
from fnmatch import fnmatchcase
from pathlib import Path
import hashlib
import json
import re
import subprocess
import tempfile
import zipfile

from assets import DATA, ROOT, INDEX, check_name, digest, valid_commit, LIMIT, location

# Keep each Git blob below the 50 MiB warning threshold, even for large libraries.
PART = LIMIT - 1024**2
STORED = {".jpg", ".ogg", ".png"}


def category(path):
    if path.parts[0] == "audio":
        return "music" if "cups" in path.parts else "audio"
    if path.suffix == ".light":
        return "lighting"
    if path.parts[0] == "Scenery":
        return "detail" if path.parts[1] == "Detail" else "terrain"
    return {"Vehicles": "vehicles", "miniatures": "miniatures",
            "Tracks": "previews", "surfaces": "surfaces", "Specimens": "nature",
            "Skies": "nature"}.get(path.parts[0], "course")


def groups():
    # Match the same inactive circuits and retired models as the export preset.
    preset = (ROOT / "Game/export_presets.cfg").read_text(encoding="utf-8")
    patterns = re.search(r'^exclude_filter="([^"]*)"', preset, re.M)[1].split(",")
    exact = set(patterns)
    globs = [p for p in patterns if any(c in p for c in "*?[")]
    grouped = defaultdict(list)
    for src in sorted(DATA.rglob("*"), key=lambda f: f.as_posix()):
        if not src.is_file():
            continue
        name = src.relative_to(DATA).as_posix()
        key = "assets/" + name.removesuffix(".import")
        if key in exact or any(fnmatchcase(key, g) for g in globs):
            continue
        check_name(name)
        if src.resolve() != src or (src.suffix == ".import" and not src.with_suffix("").is_file()):
            raise ValueError(f"Linked file or orphan import: {src}")
        grouped[category(Path(name))].append(src)
    if not grouped:
        raise ValueError("No editor data in Game/assets")
    # Keep already published files together so adding a car or a track
    # doesn't change the boundaries of every later archive.
    previous = json.loads(INDEX.read_text(encoding="utf-8")) if INDEX.exists() else {}
    names = {}
    if previous.get("format") == 2:
        for name, pack in previous["archives"].items():
            for member in pack["files"]:
                names[member] = name
    for group, files in sorted(grouped.items()):
        assigned = defaultdict(list)
        fresh = []
        prefix = f"wr-{group}-"
        for src in files:
            name = names.get(src.relative_to(DATA).as_posix(), "")
            if name.startswith(prefix):
                assigned[name].append(src)
            else:
                fresh.append(src)
        for name, members in sorted(assigned.items()):
            # A large single input can be split after compression. Move
            # overflow entries instead of shifting subsequent volumes.
            total = 0
            for src in members:
                if total and total + src.stat().st_size > PART:
                    fresh.append(src)
                else:
                    yield name, src
                    total += src.stat().st_size
        volume, size = 0, 0
        for src in fresh:
            length = src.stat().st_size
            if length <= 0:
                raise ValueError(f"Empty source: {src}")
            if not size or size + length > PART:
                volume += 1
                while f"{prefix}{volume:03}.zip" in assigned:
                    volume += 1
                size = 0
            yield f"{prefix}{volume:03}.zip", src
            size += length


def write_if_changed(dest, data):
    if not dest.exists() or dest.read_bytes() != data:
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(data)


def create(target):
    if target == ROOT or target.is_relative_to(DATA):
        raise ValueError("Use a separate assets checkout, never the main checkout or its game data")
    target.mkdir(parents=True, exist_ok=True)
    if any(target.iterdir()) and not (target / "manifest.json").is_file():
        if any(f.name != ".git" for f in target.iterdir()):
            raise ValueError("Use an empty folder or the existing assets branch")
    archives = defaultdict(list)
    for name, src in groups():
        archives[name].append(src)
    index = {"format": 2, "archives": {}}
    expected = set()
    for name, files in archives.items():
        checksums = {}
        with tempfile.TemporaryFile() as output:
            with zipfile.ZipFile(output, "w", allowZip64=False) as archive:
                for src in files:
                    data = src.read_bytes()
                    relative = src.relative_to(DATA).as_posix()
                    checksums[relative] = hashlib.sha256(data).hexdigest()
                    info = zipfile.ZipInfo(relative, (1980, 1, 1, 0, 0, 0))
                    info.create_system = 0
                    method = zipfile.ZIP_STORED if src.suffix in STORED else zipfile.ZIP_DEFLATED
                    archive.writestr(info, data, compress_type=method, compresslevel=5)
            size = output.tell()
            parts = (size + LIMIT - 1) // LIMIT
            output.seek(0)
            sha = hashlib.sha256()
            for i in range(parts):
                data = output.read(LIMIT)
                sha.update(data)
                path = location(name, i, parts)
                expected.add(path)
                write_if_changed(target / path, data)
            index["archives"][name] = {"size": size, "sha256": sha.hexdigest(), "files": checksums}
            print(f"{name}   {size / 1024**2:.1f} MiB   {len(files)} inputs", flush=True)
    write_if_changed(target / "manifest.json", (json.dumps(index, indent=2) + "\n").encode())
    write_if_changed(target / ".gitattributes", b"*.zip* binary\n*.json text eol=lf\n*.md text eol=lf\n")
    write_if_changed(target / "README.md", (
        "# World Race game assets\n\n"
        "This branch contains versioned inputs for the Godot editor. "
        "For the game, launcher and build instructions, switch to **main**.\n\n"
        "Run `python tools/build.py` on main to fetch the matching revision. "
        "It checks the archives and files, joins split volumes and extracts the data. "
        "Keep original file names and subdirectories for offline installs.\n\n"
        "See `docs/Licenses.txt` on main for credits and third-party notices.\n").encode())
    for path in target.glob("*/wr-*.zip*"):
        if path.relative_to(target).as_posix() not in expected:
            print("Review obsolete volume before committing:", path)
    print(f"{len(expected)} volumes, {sum(len(m) for m in archives.values())} files in {target}")


def pin(target):
    def git(*args):
        return subprocess.check_output(["git", "-C", str(target), *args])
    if git("branch", "--show-current").strip() != b"assets" or git("status", "--porcelain").strip():
        raise ValueError("Pin a clean checkout of the assets branch")
    manifest = json.loads(git("show", "HEAD:manifest.json"))
    commit = valid_commit(git("rev-parse", "HEAD").decode().strip())
    if manifest.get("format") != 2 or not manifest["archives"]:
        raise ValueError("Missing versioned assets")
    stored = set(git("ls-files", "-z").decode().split("\0"))
    for name, pack in manifest["archives"].items():
        sha = hashlib.sha256()
        size = pack["size"]
        count = (size + LIMIT - 1) // LIMIT
        for i in range(count):
            path = location(name, i, count)
            if path not in stored:
                raise ValueError(f"Not tracked: {path}")
            chunk = (target / path).read_bytes()
            if len(chunk) != min(LIMIT, size - i*LIMIT):
                raise ValueError(f"Size mismatch: {path}")
            sha.update(chunk)
        if sha.hexdigest() != pack["sha256"]:
            raise ValueError(f"Checksum mismatch: {name}")
    INDEX.write_text(json.dumps({"commit": commit, **manifest}, indent=2) + "\n",
                     encoding="utf-8", newline="\n")
    print(f"Pinned {commit} in {INDEX}")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path, help="separate assets branch checkout")
    parser.add_argument("--pin", action="store_true", help="pin the committed and reviewed branch in main")
    options = parser.parse_args()
    (pin if options.pin else create)(options.folder.resolve())
