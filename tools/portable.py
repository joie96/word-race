"""Build the native Godot game with its data-loading scene embedded.

Compile the authenticated release recipe into fixed byte ranges. Both desktop
exports stream existing release assets. No executable code or URLs are selected
by a remote manifest at runtime.
"""
import argparse
import contextlib
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import zlib

import build
import build_linux

ROOT = build.ROOT
SOURCE = ROOT/"tools/portable"
RELEASES = ROOT/"Build/Releases"


def check_number(value):
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", value):
        raise ValueError("Invalid release number")
    return value


def collect(recipe, sources):
    """Derive zlib trailers and resume checks from the exact published bytes."""
    version = check_number(recipe["version"])
    _, pack, notices = recipe["files"]
    packages = recipe["packages"]
    paths = {}
    ranges = {}
    targets = []
    position = 0

    def decode(block):
        index = block["pack"]
        if index not in paths:
            p = packages[index]
            tag = check_number(p["version"])
            if not re.fullmatch(r"WorldRace-(?:Linux-)?\d{3}\.bin", p["name"]):
                raise ValueError("Unexpected package name")
            for folder in (*sources, RELEASES/f"v{tag}", RELEASES/f"v{tag}-linux-x64", RELEASES/f"v{tag}-linux"):
                path = folder / p["name"]
                if path.is_file() and path.stat().st_size == p["size"] and build.assets.digest(path) == p["sha"]:
                    paths[index] = stack.enter_context(path.open("rb"))
                    break
            else:
                raise ValueError(f"Missing original release package v{tag}/{p['name']}")
        stream = paths[index]
        stream.seek(block["offset"])
        encoded = stream.read(block["size"])
        raw = zlib.decompress(encoded, -15)
        if len(raw) != block["length"] or hashlib.sha256(raw).hexdigest() != block["sha"]:
            raise ValueError("Published block verification failed")
        return raw, hashlib.sha256(encoded).hexdigest()

    with contextlib.ExitStack() as stack:
        for block in pack["blocks"]:
            raw, encoded_hash = decode(block)
            writes = block.get("writes", [[0, position, len(raw)]])
            position += len(raw)
            covered = hashlib.sha256()
            for src, dst, size in writes:
                if size <= 0 or not 0 <= src <= len(raw)-size:
                    raise ValueError("Invalid input range")
                targets.append((dst, size))
                covered.update(memoryview(raw)[src:src+size])
            # Godot expects the zlib wrapper around each raw DEFLATE block.
            # Precompute the checksum once rather than looping in GDScript.
            ranges.setdefault(block["pack"], []).append({
                "offset": block["offset"], "size": block["size"], "length": len(raw),
                "adler": f"{zlib.adler32(raw):08x}", "encoded": encoded_hash,
                "written": covered.hexdigest(), "writes": writes,
            })
        license_text = b"".join(decode(b)[0] for b in notices["blocks"])
    if hashlib.sha256(license_text).hexdigest() != notices["sha"]:
        raise ValueError("Invalid notices")
    end = 0
    for dst, size in sorted(targets):
        if dst != end:
            raise ValueError("Missing or overlapping output")
        end += size
    if end != pack["size"]:
        raise ValueError("Wrong final size")
    download = []
    for index, blocks in ranges.items():
        p = packages[index]
        blocks.sort(key=lambda b: b["offset"])
        download.append({"version": p["version"], "name": p["name"], "size": p["size"], "blocks": blocks})
    return {"version": version, "size": pack["size"], "sha": pack["sha"],
            "packages": download, "project": (ROOT/"Launcher/Repository.txt").read_text().strip()}, license_text


def from_receipt(path, sources=()):
    import package_game as game
    names = game.LINUX_FILES if path.name == game.LINUX_MANIFEST else game.FILES
    return collect(game.authenticated(path, names), (path.parent, *sources))


def export(recipe, license_text, platform, output, *, logs=None):
    """Export a native single-file runtime, keeping the large PCK external."""
    version = check_number(recipe["version"])
    target = output/("WorldRace.exe" if platform == "Windows" else "WorldRace.x86_64")
    if target.exists():
        raise FileExistsError(target)
    console, _ = build.editor_pair(None)
    if platform == "Windows":
        template = build.export_template(None)
    elif platform == "Linux":
        template = build.SDK/build_linux.TEMPLATE
        if not build.matches(template, build_linux.TEMPLATE):
            build.unpack(build.TEMPLATE_ZIP, ["templates/"+build_linux.TEMPLATE], None)
    else:
        raise ValueError("Unexpected desktop target")
    output.mkdir(parents=True, exist_ok=True)
    target = target.resolve()
    with tempfile.TemporaryDirectory(dir=ROOT/"Build", prefix="portable-export-") as directory:
        temp = Path(directory)
        project = temp/"Game"
        shutil.copytree(SOURCE, project)
        art = ROOT/"Artwork"
        (project/"assets").mkdir()
        for source, dest in (("Logos/WorldRace.ico", "assets/WorldRace.ico"),
                             ("Logos/WR-256.png", "assets/WorldRace.png"),
                             ("Library/Frostfall-Rim-1920x1080.jpg", "art.jpg")):
            shutil.copyfile(art/source, project/dest)
        config = (ROOT/"Game/project.godot").read_text(encoding="utf-8")
        config = re.sub(r'^config/version=.*$', f'config/version="{version}"', config, flags=re.M)
        config = re.sub(r'^run/main_scene=.*$', 'run/main_scene="res://entry.tscn"', config, flags=re.M)
        (project/"project.godot").write_text(config, encoding="utf-8", newline="\n")
        preset = (ROOT/"Game/export_presets.cfg").read_text(encoding="utf-8").split("[preset.1]")
        index = 0 if platform == "Windows" else 1
        config = ("[preset.1]" if index else "") + preset[index]
        config = config.replace("preset.1", "preset.0").replace("binary_format/embed_pck=false", "binary_format/embed_pck=true")
        config = config.replace("shader_baker/enabled=true", "shader_baker/enabled=false")
        for key, value in (("exclude_filter", ""), ("include_filter", "*.plan,*.txt"),
                           ("custom_template/release", template.as_posix()), ("export_path", target.as_posix()),
                           ("application/file_version", version+".0"), ("application/product_version", version+".0")):
            config = re.sub(r"^"+re.escape(key)+"=.*$", f'{key}="{value}"', config, flags=re.M)
        (project/"export_presets.cfg").write_text(config, encoding="utf-8", newline="\n")
        (project/"data.plan").write_bytes(json.dumps(dict(recipe, platform=platform), separators=(",", ":")).encode())
        (project/"Licenses.txt").write_bytes(license_text)
        env = dict(os.environ, APPDATA=str(temp/"AppData"), XDG_DATA_HOME=str(temp/"Data"))
        for step, args in (("import", ["--import"]),
                           ("export", ["--export-release", "Windows Desktop" if not index else "Linux", target])):
            log = temp/(step+".log")
            result = subprocess.run([console, "--headless", "--path", project, "--log-file", log, *args],
                                    env=env, cwd=temp, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            text = result.stdout.decode("utf-8", errors="replace")
            if log.exists():
                text += "\n"+log.read_text(encoding="utf-8", errors="replace")
            if logs:
                (logs/(platform+"-"+step+".log")).write_text(text, encoding="utf-8")
            if result.returncode or re.search(r"^(SCRIPT |SHADER )?ERROR:", text, re.M):
                errors = [line for line in text.splitlines() if "ERROR" in line or "Warning" in line]
                raise RuntimeError(f"Godot {step} failed: "+("\n".join(errors) or text[-2500:])[:2500])
    with target.open("rb") as stream:
        header = stream.read(64)
        if not (header.startswith(b"MZ") if not index else
                header.startswith(b"\x7fELF\x02\x01") and header[18:20] == b"\x3e\x00"):
            raise ValueError("Missing native runtime")
        stream.seek(-4, 2)
        if stream.read(4) != b"GDPC":
            raise ValueError("Native runtime missing embedded game data")
    print(f"{target.name}  {version}  {target.stat().st_size} bytes  {build.assets.digest(target)}")
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("receipt", type=Path)
    parser.add_argument("--target", choices=["Windows", "Linux"], required=True)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--packages", type=Path, action="append", default=[])
    args = parser.parse_args()
    export(*from_receipt(args.receipt, args.packages), args.target, args.output or args.receipt.parent)


if __name__ == "__main__":
    main()
