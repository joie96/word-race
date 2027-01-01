"""Build World Race for Windows x64 from a fresh checkout. Python 3.11+."""
from argparse import ArgumentParser
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

import assets

ROOT = assets.ROOT
BUILD = ROOT / "Build"
SDK = BUILD / "Godot" / "4.8-stable"
UPSTREAM = "godotengine/godot-builds"
EDITOR = "Godot_v4.8-stable_win64.exe"
CONSOLE = "Godot_v4.8-stable_win64_console.exe"
TEMPLATE = "windows_release_x86_64.exe"
# Official Windows editor and standard export templates, not the .NET version.
EDITOR_ZIP = "Godot_v4.8-stable_win64.exe.zip"
TEMPLATE_ZIP = "Godot_v4.8-stable_export_templates.tpz"
HASHES = {
    EDITOR_ZIP: "a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001",
    TEMPLATE_ZIP: "b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78",
    EDITOR: "8c7728414c31641c0ce9411dc0e00f2f06915890d7fbf94e63b6592379ee491c",
    CONSOLE: "ed6b4ff9746751385a42427bc2000307002a220d3672a9aed9c0fea44669527e",
    TEMPLATE: "582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb",
}


def matches(path, name):
    return path.is_file() and assets.digest(path) == HASHES[name]


def unpack(archive, members, local):
    """Pin both the source package and cached executables. Never install globally."""
    SDK.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=SDK) as temp:
        stage = Path(temp)
        if local is None:
            assets.fetch("4.8-stable", archive, stage, UPSTREAM)
        package = (local or stage) / archive
        if not matches(package, archive):
            raise ValueError(f"Missing package or SHA-256 mismatch: {package}")
        with zipfile.ZipFile(package) as source:
            for member in members:
                name = Path(member).name
                target = SDK / name
                if target.exists():
                    if matches(target, name):
                        continue
                    raise ValueError(f"Unexpected local tool. Move it aside before retrying: {target}")
                staged = stage / name
                with source.open(member) as src, staged.open("xb") as file:
                    shutil.copyfileobj(src, file, length=1024**2)
                if not matches(staged, name):
                    raise ValueError(f"Invalid editor component: {name}")
                staged.rename(target)


def editor_pair(local):
    for name in (CONSOLE, "godot_console.exe"):
        found = shutil.which(name)
        if found:
            console = Path(found).resolve()
            editor = console.with_name(console.name.removesuffix("_console.exe") + ".exe")
            if matches(console, CONSOLE) and matches(editor, EDITOR):
                return console, editor
    if not (matches(SDK / CONSOLE, CONSOLE) and matches(SDK / EDITOR, EDITOR)):
        unpack(EDITOR_ZIP, [EDITOR, CONSOLE], local)
    return SDK / CONSOLE, SDK / EDITOR


def export_template(local):
    installed = Path(os.environ["APPDATA"]) / "Godot/export_templates/4.8.stable"
    for folder in (installed, BUILD, SDK):
        if matches(folder / TEMPLATE, TEMPLATE):
            return folder / TEMPLATE
    unpack(TEMPLATE_ZIP, ["templates/" + TEMPLATE], local)
    return SDK / TEMPLATE


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--offline", type=Path, metavar="DIRECTORY",
                        help="read missing project and Godot packages from a local folder only")
    parser.add_argument("--tests", action="store_true", help="run the extended test suite (requires NumPy)")
    parser.add_argument("--headless", action="store_true", help="export without D3D12 shader baking")
    args = parser.parse_args()
    if sys.platform != "win32" or sys.version_info < (3, 11):
        parser.error("Use Windows x64 and Python 3.11 or newer.")
    shell = shutil.which("pwsh.exe") or shutil.which("powershell.exe")
    if not shell:
        parser.error("PowerShell is required.")
    if args.tests and importlib.util.find_spec("numpy") is None:
        parser.error("Install NumPy in this Python environment for --tests.")
    if args.offline and not args.offline.is_dir():
        parser.error("Use --offline with a directory containing the ZIP and TPZ files.")
    console, editor = editor_pair(args.offline)
    template = export_template(args.offline)
    print(f"Godot 4.8 stable verified: {editor}", flush=True)
    assets.restore(json.loads(assets.INDEX.read_text(encoding="utf-8")), local=args.offline)
    command = [shell, "-NoProfile", "-File", str(ROOT / "tools/release.ps1"),
               "-Godot", str(console), "-Template", str(template), "-NoArchive"]
    if not args.tests:
        command.append("-SkipTests")
    if args.headless:
        command.append("-Headless")
    env = dict(os.environ, WORLD_RACE_GODOT_EDITOR=str(editor),
               PYTHONDONTWRITEBYTECODE="1", PYTHONUTF8="1", OPENBLAS_NUM_THREADS="1")
    env["PATH"] = str(Path(sys.executable).parent) + os.pathsep + os.environ["PATH"]
    result = subprocess.call(command, cwd=ROOT, env=env)
    if result or not args.tests:
        return result
    return subprocess.call([sys.executable, "-B", str(ROOT / "tools/test_launcher.py")],
                           cwd=ROOT, env=env)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        sys.exit(f"Build failed: {exc}")
