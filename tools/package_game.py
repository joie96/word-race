"""Create signed Windows release files. Publishing to GitHub is a separate step."""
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

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "WorldRace.update"
FILES = ("WorldRace.exe", "WorldRace.pck", "Licenses.txt")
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


def publish_data(source, output, notes, previous=None, workers=4):
    version = notes["version"]
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        raise ValueError("Use a three-part numeric version")
    if previous and tuple(map(int, previous["version"].split("."))) >= tuple(map(int, version.split("."))):
        raise ValueError("An update must have a newer version")
    for lang in ("en", "de"):
        if not 1 <= len(notes[lang]) <= 3 or any(not 1 <= len(s) <= 75 for s in notes[lang]):
            raise ValueError("Use one to three short patch notes per language")
    # Keep references to earlier release data. A patch includes new bytes
    # only. A brand new player can install straight from the newest recipe.
    old = {}
    if previous:
        for record in previous["files"]:
            for piece in record["blocks"]:
                old[piece["sha"]] = (previous["packages"][piece["pack"]], piece)
    packages, records, seen, inherited = [], [], {}, {}
    sequence, pack = 0, None
    target = None
    state = None

    def close_package():
        if target is not None and not target.closed:
            target.close()
            pack["sha"] = state.hexdigest()
            print(f"{pack['name']}  {pack['size']/MIB:.1f} MiB", flush=True)

    def store(key, raw, encoded):
        nonlocal pack, sequence, target, state
        if key in seen:
            return seen[key]
        if key in old:
            origin, block = old[key]
            if origin["sha"] not in inherited:
                inherited[origin["sha"]] = len(packages)
                packages.append(origin)
            block = dict(block, pack=inherited[origin["sha"]])
        else:
            data = encoded.result()
            if pack is None or pack["size"] + len(data) > PACK_LIMIT:
                close_package()
                sequence += 1
                name = f"WorldRace-{sequence:03}.bin"
                target = (output / name).open("xb")
                state = hashlib.sha256()
                pack = {"version": version, "name": name, "size": 0}
                packages.append(pack)
                pack["index"] = len(packages)-1
            block = {"sha": key, "length": raw, "pack": pack["index"],
                     "offset": pack["size"], "size": len(data)}
            target.write(data)
            state.update(data)
            pack["size"] += len(data)
        seen[key] = block
        return block

    try:
        # Keep the queue bounded, even when packing a 7 GB game.
        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
            for name in FILES:
                blocks, sha, pending = [], hashlib.sha256(), collections.deque()
                file = source / name
                with file.open("rb") as stream:
                    for part in chunks(stream):
                        sha.update(part)
                        key = hashlib.sha256(part).hexdigest()
                        job = None if key in old or key in seen else pool.submit(compressed, part)
                        pending.append((key, len(part), job))
                        if len(pending) >= workers + 2:
                            blocks.append(store(*pending.popleft()))
                blocks.extend(store(*item) for item in pending)
                if not blocks:
                    raise ValueError(f"Empty file: {file}")
                records.append({"name": name, "size": file.stat().st_size,
                                "sha": sha.hexdigest(), "blocks": blocks})
                print(f"{name}  {len(blocks)} blocks", flush=True)
    finally:
        close_package()
    for package in packages:
        package.pop("index", None)
    return {"format": 1, "version": version, "en": notes["en"], "de": notes["de"],
            "packages": packages, "files": records}


def sign(*args):
    subprocess.run(["powershell.exe", "-NoProfile", "-File", str(ROOT / "tools/sign_release.ps1"),
                    *map(str, args)], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "Build/WorldRace")
    parser.add_argument("--previous", type=Path, help="verified .update from the previous release")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--workers", type=int, choices=range(1, 9), default=4)
    args = parser.parse_args()
    notes = json.loads((ROOT / "Launcher/Notes.json").read_text(encoding="utf-8"))
    version = notes["version"]
    expected = f'config/version="{version}"'
    if expected not in (ROOT / "Game/project.godot").read_text(encoding="utf-8").splitlines():
        parser.error("Patch notes do not match the game version")
    if not (args.source / FILES[2]).read_text(encoding="utf-8-sig").startswith("World Race "+version+" "):
        parser.error("Rebuild before packaging a different version")
    previous = None
    if args.previous:
        sign("-Verify", args.previous.resolve())
        previous = json.loads(base64.b64decode(args.previous.read_bytes().splitlines()[1], validate=True))
    output = (args.output or ROOT/"Build"/"Releases"/("v"+version)).resolve()
    output.mkdir(parents=True, exist_ok=False)
    manifest = publish_data(args.source, output, notes, previous, args.workers)
    with tempfile.TemporaryDirectory(dir=output) as temp:
        recipe = Path(temp)/"release.json"
        recipe.write_bytes(json.dumps(manifest, separators=(",", ":"), ensure_ascii=False).encode())
        sign("-InputFile", recipe, "-OutputFile", output / MANIFEST)
    sign("-Verify", output / MANIFEST)
    size = sum(p["size"] for p in manifest["packages"] if p["version"] == version)
    print(f"v{version}: {size/MIB:.1f} MiB of new data. Review before publishing {output}")


if __name__ == "__main__":
    main()
