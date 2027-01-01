"""Build signed Windows and Linux recipes using a shared pool of game blocks."""
import argparse
import base64
import collections
import concurrent.futures
import hashlib
import json
from pathlib import Path
import re
import subprocess
import tempfile
import zlib

import pck_layout

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "WorldRace.update"
FILES = (pck_layout.WINDOWS, *pck_layout.PACKS, "Licenses.txt")
LINUX_FILES = (pck_layout.LINUX, *pck_layout.PACKS, "Licenses.txt")
LINUX_MANIFEST = "WorldRace-Linux.update"
MIB = 1024**2
# Find a repeatable boundary in the content. Insertions near the start of
# a PCK should invalidate only the local blocks, not all subsequent data.
ANCHOR = re.compile(rb"\xce\x67[\x08\x55\xa5\xfe]")
MIN_CHUNK, MAX_CHUNK, PACK_LIMIT = 2*MIB, 16*MIB, 960*MIB


def chunks(stream):
    tail = b""
    while True:
        buf = tail + stream.read(MAX_CHUNK - len(tail))
        if not buf:
            break
        match = ANCHOR.search(buf, MIN_CHUNK)
        end = match.end() if match else len(buf)
        yield buf[:end]
        tail = buf[end:]


def compressed(block):
    codec = zlib.compressobj(5, zlib.DEFLATED, -15)
    return codec.compress(block) + codec.flush()


def publish_data(source, output, notes, previous=None, workers=4, *, linux=False, shared=None):
    """A full release is directly playable. A patch stores only new deflate blocks."""
    version = notes["version"]
    if not re.fullmatch(r"[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}", version):
        raise ValueError("Use a three-part numeric version")
    if previous and tuple(map(int, previous["version"].split("."))) >= tuple(map(int, version.split("."))):
        raise ValueError("An update must have a newer version")
    for lang in ("en", "de"):
        if not 1 <= len(notes[lang]) <= 3 or any(not 1 <= len(s) <= 75 for s in notes[lang]):
            raise ValueError("Use one to three short patch notes per language")
    if shared and (not linux or shared["version"] != version):
        raise ValueError("Only reuse files from the same game version")
    names = LINUX_FILES if linux else FILES
    packages, records, seen, inherited = [], [], {}, {}
    sequence = 0

    def reference(package):
        key = (package["version"], package["name"])
        if key not in inherited:
            inherited[key] = len(packages)
            packages.append(package)
        return inherited[key]

    def reuse(file, baseline):
        blocks = []
        for b in file["blocks"]:
            p = baseline["packages"][b["pack"]]
            blocks.append(dict(b, pack=reference(p)))
        return dict(file, blocks=blocks)

    old = {}
    if previous:
        for record in previous["files"]:
            for b in record["blocks"]:
                old[b["sha"]] = (previous["packages"][b["pack"]], b)

    stream = None

    def finish():
        nonlocal stream
        if stream is not None:
            stream.close()
            package["sha"] = digest.hexdigest()
            print(f"{package['name']}  {package['size']/MIB:.1f} MiB", flush=True)
            stream = None

    def store(key, length, encoded):
        nonlocal stream, package, digest, sequence, active
        if key in seen:
            return seen[key]
        if key in old:
            origin, block = old[key]
            block = dict(block, pack=reference(origin))
        else:
            data = encoded.result()
            if stream is not None and package["size"] + len(data) > PACK_LIMIT:
                finish()
            if stream is None:
                sequence += 1
                if sequence > 999:
                    raise ValueError("Too many data packages")
                prefix = "WorldRace-Linux" if linux else "WorldRace"
                name = f"{prefix}-{sequence:03}.bin"
                stream = (output / name).open("xb")
                package = {"version": version, "name": name, "size": 0}
                digest = hashlib.sha256()
                active = reference(package)
            block = {"sha": key, "length": length, "pack": active,
                     "offset": package["size"], "size": len(data)}
            stream.write(data)
            digest.update(data)
            package["size"] += len(data)
        seen[key] = block
        return block

    package = digest = active = None
    try:
        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
            for i, name in enumerate(names):
                # Both platforms read exactly the same files from the same directory.
                if shared and i:
                    expected = shared["files"][i]
                    if name != expected["name"] or (source/name).stat().st_size != expected["size"]:
                        raise ValueError("Inconsistent shared payload")
                    records.append(reuse(expected, shared))
                    continue
                blocks, sha, pending = [], hashlib.sha256(), collections.deque()
                position = 0
                if previous is None:
                    raw = {"version": version, "name": name, "raw": True}
                    index = reference(raw)
                with (source/name).open("rb") as file:
                    for part in chunks(file):
                        sha.update(part)
                        key = hashlib.sha256(part).hexdigest()
                        if previous is None:
                            blocks.append({"sha": key, "length": len(part), "pack": index,
                                           "offset": position, "size": len(part)})
                        else:
                            job = None if key in old or key in seen else pool.submit(compressed, part)
                            pending.append((key, len(part), job))
                            if len(pending) >= workers + 2:
                                blocks.append(store(*pending.popleft()))
                        position += len(part)
                blocks.extend(store(*item) for item in pending)
                if not 0 < position < 2**31:
                    raise ValueError(f"Invalid release file size for {name}")
                if previous is None:
                    raw.update(size=position, sha=sha.hexdigest())
                records.append({"name": name, "size": position, "sha": sha.hexdigest(), "blocks": blocks})
                print(f"{name}  {len(blocks)} blocks", flush=True)
    finally:
        finish()
    return {"format": 3, "platform": "linux-x86_64" if linux else "windows-x86_64",
            "version": version, "en": notes["en"], "de": notes["de"],
            "packages": packages, "files": records}


def sign(*args):
    subprocess.run(["powershell.exe", "-NoProfile", "-File", str(ROOT / "tools/sign_release.ps1"),
                    *map(str, args)], check=True)


def authenticated(path, names):
    if not path:
        return None
    sign("-Verify", path.resolve())
    data = json.loads(base64.b64decode(path.read_bytes().splitlines()[1], validate=True))
    platform = "linux-x86_64" if names == LINUX_FILES else "windows-x86_64"
    if (data["format"] != 3 or data["platform"] != platform or
            tuple(f["name"] for f in data["files"]) != names):
        raise ValueError(f"Wrong release type: {path}")
    return data


def write_manifest(output, name, data):
    with tempfile.TemporaryDirectory(dir=output) as temp:
        recipe = Path(temp)/"release.json"
        recipe.write_bytes(json.dumps(data, separators=(",", ":"), ensure_ascii=False).encode())
        sign("-InputFile", recipe, "-OutputFile", output / name)
    sign("-Verify", output / name)


def write_pair(source, output, notes, previous=None, previous_linux=None, workers=4):
    if (previous is None) != (previous_linux is None):
        raise ValueError("A patch needs both signed baseline manifests")
    if previous and (previous["version"] != previous_linux["version"] or
                     [f["sha"] for f in previous["files"][1:]] !=
                     [f["sha"] for f in previous_linux["files"][1:]]):
        raise ValueError("Different patch baselines")
    windows = publish_data(source, output, notes, previous, workers)
    linux = publish_data(source, output, notes, previous_linux, workers, linux=True, shared=windows)
    write_manifest(output, MANIFEST, windows)
    write_manifest(output, LINUX_MANIFEST, linux)
    return windows, linux


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT/"Build/WorldRace")
    parser.add_argument("--linux-source", type=Path, default=ROOT/"Build/Linux")
    parser.add_argument("--previous", type=Path, help="directory with both signed manifests of the preceding game")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--workers", type=int, choices=range(1, 9), default=4)
    args = parser.parse_args()
    notes = json.loads((ROOT / "Launcher/Notes.json").read_text(encoding="utf-8"))
    version = notes["version"]
    if f'config/version="{version}"' not in (ROOT / "Game/project.godot").read_text(encoding="utf-8").splitlines():
        parser.error("Patch notes do not match the game version")
    for folder in (args.source, args.linux_source):
        if not (folder/"Licenses.txt").read_text(encoding="utf-8-sig").startswith("World Race "+version+" "):
            parser.error("Rebuild before packaging a different version")
    previous = authenticated(args.previous/MANIFEST, FILES) if args.previous else None
    previous_linux = authenticated(args.previous/LINUX_MANIFEST, LINUX_FILES) if args.previous else None
    output = (args.output or ROOT/"Build"/"Releases"/("v"+version)).resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    if output.exists():
        parser.error(f"Output already exists: {output}")
    with tempfile.TemporaryDirectory(dir=output.parent, prefix="game-stage-") as work:
        stage = Path(work)/"release"
        stage.mkdir()
        source = stage
        if previous:
            source = Path(work)/"game"
            source.mkdir()
        pck_layout.build(args.source, args.linux_source, source)
        write_pair(source, stage, notes, previous, previous_linux, args.workers)
        stage.rename(output)
    print(f"v{version}: {sum(p.stat().st_size for p in output.iterdir())/MIB:.1f} MiB in {output}")


if __name__ == "__main__":
    main()
