"""Build the native Linux x86-64 game on Linux or cross-export on Windows."""
import argparse
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tempfile

import assets
import build

ROOT, SDK = build.ROOT, build.SDK
GAME = ROOT / "Game"
OUTPUT = ROOT / "Build/Linux"
EDITOR = "Godot_v4.8-stable_linux.x86_64"
TEMPLATE = "linux_release.x86_64"
build.HASHES.update({
    EDITOR + ".zip": "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893",
    EDITOR: "282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a",
    TEMPLATE: "b82e14a8372e07ac58abf333459175bbe2c156e2c66258390dcc7adb4900a535",
})


def tools(local):
    if sys.platform == "win32":
        console, editor = build.editor_pair(local)
    else:
        if not build.matches(SDK/EDITOR, EDITOR):
            build.unpack(EDITOR + ".zip", [EDITOR], local)
        editor = console = SDK/EDITOR
        editor.chmod(0o755)
    if not build.matches(SDK/TEMPLATE, TEMPLATE):
        build.unpack(build.TEMPLATE_ZIP, ["templates/" + TEMPLATE], local)
    return console, editor


def export(local, headless):
    console, editor = tools(local)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    assets.restore(json.loads(assets.INDEX.read_text(encoding="utf-8")), local=local)
    runtime = OUTPUT/"WorldRace.x86_64"
    pack = OUTPUT/"WorldRace.pck"
    logs = ROOT/"Build/LinuxLogs"
    logs.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT/"Build") as temp:
        # Keep editor templates, test saves and graphics caches outside the player profile.
        env = dict(os.environ, APPDATA=temp, XDG_DATA_HOME=temp, XDG_CONFIG_HOME=temp,
                   XDG_CACHE_HOME=temp, WORLD_RACE_GODOT_EDITOR=str(editor))
        private = Path(temp)/("Godot" if sys.platform == "win32" else "godot")/"export_templates/4.8.stable"
        private.mkdir(parents=True)
        shutil.copyfile(SDK/TEMPLATE, private/TEMPLATE)
        if sys.platform != "win32":
            (private/TEMPLATE).chmod(0o755)

        def run(name, options, gpu=False):
            log = logs/(name+".log")
            if gpu and sys.platform == "win32":
                cmd = [sys.executable, "-B", ROOT/"tools/render_windows.py"]
            else:
                cmd = [console] if gpu else [console, "--headless"]
            print(f"Godot {name} (log: {log})", flush=True)
            with (logs/(name+".out")).open("wb") as out:
                result = subprocess.run([*cmd, "--log-file", log, *options], env=env, cwd=ROOT,
                                        stdout=out, stderr=subprocess.STDOUT)
            text = log.read_text(encoding="utf-8", errors="replace")
            if result.returncode or any(line.startswith(("ERROR:", "SHADER ERROR:", "SCRIPT ERROR:"))
                                        for line in text.splitlines()):
                raise RuntimeError(f"{name} failed, see {log}")
            return text

        run("import", ["--path", GAME, "--import"])
        render = [] if headless else ["--rendering-driver", "vulkan", "--resolution", "1152x648", "--verbose"]
        log = run("export", ["--path", GAME, *render, "--export-release", "Linux", runtime,
                             "--", "--test", "--silent"], not headless)
        if not headless and (".vulkan.cache" not in log or "baking_shaders" not in log):
            raise RuntimeError("Missing Vulkan shader cache")
        if not build.matches(runtime, TEMPLATE) or not pack.stat().st_size:
            raise RuntimeError("The Linux runtime or game pack is missing or invalid")
        run("notices", ["--path", GAME, "--script", "res://tests/notices.gd", "--", "--linux"])
        if not (OUTPUT/"Licenses.txt").stat().st_size:
            raise RuntimeError("Missing notices")
        run("smoke", ["--path", OUTPUT, "--main-pack", pack, "--quit-after", "10", "--", "--silent"])
        if sys.platform == "linux":
            runtime.chmod(0o755)
            subprocess.run([runtime, "--headless", "--quit-after", "10", "--", "--silent"],
                           check=True, env=env, cwd=OUTPUT, timeout=120)
    print(f"Linux game ready in {OUTPUT}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", type=Path)
    parser.add_argument("--headless", action="store_true", help="skip Vulkan shader baking")
    args = parser.parse_args()
    if sys.platform not in ("win32", "linux") or platform.machine().lower() not in ("amd64", "x86_64"):
        parser.error("Use an x86-64 Linux or Windows build host")
    export(args.offline, args.headless)
