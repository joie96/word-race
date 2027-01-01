"""Verify the cold and warm starts of an exported World Race build.

Both profiles live in temporary Build subdirectories. Never delete or edit
player or driver caches. Test the actual EXE for startup, then run a menu
driver against the same exported resources and bytecode in the Godot host
(export templates do not run external --script files).
"""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "Build"
RUNNER = ROOT / "tools/render_windows.py"
DRIVE = ROOT / "Game/tests/test_boot.gd"


def snapshot(profile):
    """Only track immutable shader bytecode, never a driver's mutable PSO cache."""
    records = {}
    for path in profile.rglob("*.cache"):
        if "shader_cache" in path.parts:
            info = path.stat()
            records[path.relative_to(profile)] = (info.st_mtime_ns, info.st_size,
                                                  hashlib.sha256(path.read_bytes()).digest())
    return records


def verify(package, directory, drive, size):
    label = "garage" if drive else "menu"
    entry = (["--path", str(package), "--main-pack", str(package / "WorldRace.pck"),
              "--script", str(DRIVE)] if drive else
             ["--package", str(package / "WorldRace.exe")])
    with tempfile.TemporaryDirectory(dir=BUILD, prefix="QA") as home:
        profile = Path(home)
        env = dict(os.environ, APPDATA=home)
        before = None
        for turn in ("first", "second"):
            log = directory / f"shaders_{label}_{turn}.log"
            opts = ["--resolution", size, "--max-fps", "120", "--disable-vsync",
                    "--verbose", "--log-file", str(log),
                    "--quit-after", "1000" if drive else "160", "--", "--test", "--silent"]
            if size == "3840x2160":
                opts.append("--4k")
            subprocess.run([sys.executable, str(RUNNER), *entry, *opts], check=True,
                           cwd=ROOT, env=env, timeout=360)
            value = log.read_text(encoding="utf-8-sig", errors="replace")
            marker = "BOOT OK " if drive else "Completed load for: 'res://menu/menu.tscn'"
            if marker not in value or re.search(r"^(SCRIPT |SHADER )?ERROR:", value, re.M):
                raise RuntimeError(f"Incomplete startup, see {log}")
            misses = re.findall(r"Shader cache miss for (\S+)", value)
            shaders = snapshot(profile)
            if misses and not shaders:
                raise RuntimeError(f"No bytecode cached for {label}, see {log}")
            print(f"{label} {turn}: {len(misses)} cache misses for {len(set(misses))} "
                  f"unique keys, {len(shaders)} local shader files", flush=True)
            if drive:
                for step in re.findall(r"^BOOT .+? ms", value, re.M):
                    print(" ", step)
            if turn == "second" and (misses or shaders != before):
                raise RuntimeError(f"Second launch did not reuse its shader cache, see {log}")
            before = shaders
    print(f"{label} cache reused, temporary profile released", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", type=Path, default=BUILD / "WorldRace")
    parser.add_argument("--logs", type=Path, default=BUILD)
    parser.add_argument("--4k", dest="uhd", action="store_true")
    args = parser.parse_args()
    package, logs = args.package.resolve(), args.logs.resolve()
    if not package.is_relative_to(BUILD) or not logs.is_relative_to(BUILD):
        parser.error("Use build and log directories under Build")
    if not all((package / ("WorldRace." + ext)).is_file() for ext in ("exe", "pck")):
        parser.error(f"Missing package under {package}")
    logs.mkdir(parents=True, exist_ok=True)
    for drive in (False, True):
        verify(package, logs, drive, "3840x2160" if args.uhd else "1920x1080")
    print("Both warm starts verified, 0 failures")


if __name__ == "__main__":
    main()
