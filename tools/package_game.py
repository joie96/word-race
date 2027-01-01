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

from pck_layout import Layout
import portable

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = "WorldRace.update"
FILES = ("WorldRace.exe", "WorldRace.pck", "Licenses.txt")
LINUX_FILES = ("WorldRace.x86_64", "WorldRace.pck", "Licenses.txt")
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


def publish_data(source, output, notes, previous=None, workers=4, *,
                 linux=False, shared=None, layout=None):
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
    if shared and (not linux or shared["version"] != version):
        raise ValueError("Share only the matching signed Windows release")
    old = {}
    for baseline in (previous, shared):
        if baseline:
            for record in baseline["files"]:
                for piece in record["blocks"]:
                    old[piece["sha"]] = (baseline["packages"][piece["pack"]], piece)

    # Legacy Windows launchers require numeric file names. Separate the streams
    # without changing that contract. Linux packages use a distinct namespace.
    packages, records, seen, inherited = [], [], {}, {}
    streams = {}

    def close_package(kind):
        index, target, state = streams.pop(kind)
        target.close()
        pack = packages[index]
        pack["sha"] = state.hexdigest()
        print(f"{pack['name']}  {pack['size']/MIB:.1f} MiB", flush=True)

    def store(key, raw, encoded, kind=False):
        if key in seen:
            return seen[key]
        if key in old:
            origin, block = old[key]
            if origin["sha"] not in inherited:
                inherited[origin["sha"]] = len(packages)
                packages.append(origin)
            block = dict(block, pack=inherited[origin["sha"]])
            block.pop("writes", None)
        else:
            data = encoded.result()
            if kind in streams and packages[streams[kind][0]]["size"] + len(data) > PACK_LIMIT:
                close_package(kind)
            if kind not in streams:
                sequence = len(packages) - len(inherited) + 1
                if sequence > 999:
                    raise ValueError("Too many data packages")
                prefix = "WorldRace-Linux" if linux else "WorldRace"
                name = f"{prefix}-{sequence:03}.bin"
                target = (output / name).open("xb")
                streams[kind] = len(packages), target, hashlib.sha256()
                packages.append({"version": version, "name": name, "size": 0})
            index, target, state = streams[kind]
            pack = packages[index]
            block = {"sha": key, "length": raw, "pack": index,
                     "offset": pack["size"], "size": len(data)}
            target.write(data)
            state.update(data)
            pack["size"] += len(data)
        seen[key] = block
        return block

    try:
        # Keep the queue bounded, even when packing a 7 GB game.
        with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
            for name in (LINUX_FILES if linux else FILES):
                blocks, sha, pending = [], hashlib.sha256(), collections.deque()
                file = source / name
                if linux and layout and name == "WorldRace.pck":
                    blocks = list(layout.blocks(shared["files"][1], store, chunks, pool, compressed, output))
                    with file.open("rb") as stream:
                        sha = hashlib.file_digest(stream, "sha256")
                    records.append({"name": name, "size": file.stat().st_size,
                                    "sha": sha.hexdigest(), "blocks": blocks})
                    continue
                position = 0
                with file.open("rb") as stream:
                    for part in chunks(stream):
                        sha.update(part)
                        key = hashlib.sha256(part).hexdigest()
                        job = None if key in old or key in seen else pool.submit(compressed, part)
                        common = bool(layout and not linux and (name == "Licenses.txt" or
                                      (name == "WorldRace.pck" and layout.shared(position, len(part)))))
                        position += len(part)
                        pending.append((key, len(part), job, common))
                        if len(pending) >= workers + 2:
                            blocks.append(store(*pending.popleft()))
                blocks.extend(store(*item) for item in pending)
                if not blocks:
                    raise ValueError(f"Empty file: {file}")
                records.append({"name": name, "size": file.stat().st_size,
                                "sha": sha.hexdigest(), "blocks": blocks})
                print(f"{name}  {len(blocks)} blocks", flush=True)
    finally:
        for kind in list(streams):
            close_package(kind)
    recipe = {"format": 1, "version": version, "en": notes["en"], "de": notes["de"],
              "packages": packages, "files": records}
    if linux:
        recipe["format"] = 2
        recipe["platform"] = "linux-x86_64"
    return recipe


def sign(*args):
    subprocess.run(["powershell.exe", "-NoProfile", "-File", str(ROOT / "tools/sign_release.ps1"),
                    *map(str, args)], check=True)


def authenticated(path, names):
    if not path:
        return None
    sign("-Verify", path.resolve())
    data = json.loads(base64.b64decode(path.read_bytes().splitlines()[1], validate=True))
    if data["format"] != (2 if names == LINUX_FILES else 1) or tuple(f["name"] for f in data["files"]) != names:
        raise ValueError(f"Wrong release type: {path}")
    return data


def write_manifest(output, name, data):
    with tempfile.TemporaryDirectory(dir=output) as temp:
        recipe = Path(temp)/"release.json"
        recipe.write_bytes(json.dumps(data, separators=(",", ":"), ensure_ascii=False).encode())
        sign("-InputFile", recipe, "-OutputFile", output / name)
    sign("-Verify", output / name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / "Build/WorldRace")
    parser.add_argument("--previous", type=Path)
    platforms = parser.add_mutually_exclusive_group()
    platforms.add_argument("--linux-source", type=Path, default=ROOT / "Build/Linux",
                           help="native Linux export, packaged together with Windows by default")
    platforms.add_argument("--windows-only", action="store_true", help="explicitly skip Linux")
    parser.add_argument("--previous-linux", type=Path)
    parser.add_argument("--windows-manifest", type=Path, help="add Linux to an already signed Windows release")
    parser.add_argument("--output", type=Path)
    parser.add_argument("--workers", type=int, choices=range(1, 9), default=4)
    args = parser.parse_args()
    if args.windows_only:
        args.linux_source = None
    notes = json.loads((ROOT / "Launcher/Notes.json").read_text(encoding="utf-8"))
    version = notes["version"]
    if f'config/version="{version}"' not in (ROOT / "Game/project.godot").read_text(encoding="utf-8").splitlines():
        parser.error("Patch notes do not match the game version")
    if (args.windows_manifest or args.previous_linux) and not args.linux_source:
        parser.error("Linux inputs cannot be used with --windows-only")
    if args.windows_manifest and args.previous:
        parser.error("Cannot both rebuild and reuse a Windows release")
    for folder in (args.linux_source, None if args.windows_manifest else args.source):
        if folder and not (folder / FILES[2]).is_file():
            parser.error(f"Build the game in {folder} before packaging")
        if folder and not (folder / FILES[2]).read_text(encoding="utf-8-sig").startswith("World Race "+version+" "):
            parser.error("Rebuild before packaging a different version")
    previous = authenticated(args.previous, FILES)
    previous_linux = authenticated(args.previous_linux, LINUX_FILES)
    windows = authenticated(args.windows_manifest, FILES)
    if windows and windows["version"] != version:
        parser.error("The existing Windows release does not match the source version")
    suffix = "-linux" if windows else ""
    output = (args.output or ROOT/"Build"/"Releases"/("v"+version+suffix)).resolve()
    output.mkdir(parents=True, exist_ok=False)
    layout = Layout(args.source/"WorldRace.pck", args.linux_source/"WorldRace.pck") if args.linux_source else None
    programs = []
    if not windows:
        windows = publish_data(args.source, output, notes, previous, args.workers, layout=layout)
        write_manifest(output, MANIFEST, windows)
        programs.append(("Windows", windows))
    if args.linux_source:
        linux = publish_data(args.linux_source, output, notes, previous_linux, args.workers,
                             linux=True, shared=windows, layout=layout)
        hashes = {b["sha"] for f in windows["files"] for b in f["blocks"]}
        blocks = [b for f in linux["files"] for b in f["blocks"]]
        common = sum(b["size"] for b in blocks if b["sha"] in hashes)
        total = sum(b["size"] for b in blocks)
        print(f"Shared payload: {common/MIB:.2f} of {total/MIB:.2f} MiB ({100*common/total:.2f}%)")
        if common < .80 * total:
            raise ValueError("Unexpected duplication. Check export order and asset settings before signing.")
        write_manifest(output, LINUX_MANIFEST, linux)
        programs.append(("Linux", linux))

    # Each game download can fetch its exact PCK without a separate installer.
    sources = [output, *(p.parent for p in (args.windows_manifest, args.previous, args.previous_linux) if p)]
    for platform, recipe in programs:
        portable.export(*portable.collect(recipe, sources), platform, output)
    size = sum(p.stat().st_size for p in output.glob("*.bin"))
    print(f"v{version}: {size/MIB:.1f} MiB of new data. Review before publishing {output}")


if __name__ == "__main__":
    main()
