"""Test the Windows launcher with disposable keys and local synthetic release files."""
import argparse
import hashlib
import shutil
import ctypes
import os
from pathlib import Path
import random
import subprocess
import tempfile
import json

import package_game as game
import package_launcher as launcher

ROOT = game.ROOT
BUILD = ROOT/'Build'
COMPILER = Path(os.environ['WINDIR'])/'Microsoft.NET/Framework64/v4.0.30319/csc.exe'


def command(*args):
    subprocess.run(args, cwd=ROOT, check=True)


def script(name, *args):
    command('powershell.exe', '-NoProfile', '-File', ROOT / 'tools' / name, *args)


def preview(where, runner):
    import render_windows as desktop
    where = where.resolve()
    if not where.is_relative_to(BUILD) or runner.name != "LauncherTests.exe":
        raise ValueError("Keep the launcher previews in a private Build subdirectory")
    where.mkdir(parents=True, exist_ok=True)
    cmd = ctypes.create_unicode_buffer(subprocess.list2cmdline([str(runner), "preview", str(where), str(runner.parent / "input")]))
    with desktop.test_desktop() as name, desktop.test_job() as job:
        result = desktop.run_test(runner, cmd, runner.parent, name, job, desktop.ShutdownGuard(None))
        log = runner.parent / "preview.log"
        if log.exists():
            print(log.read_text(encoding="utf-8"))
        if result:
            raise RuntimeError(f"Launcher preview failed ({result})")
    for mode in ("installed", "update", "install", "progress", "offline", "source"):
        if (where / (mode+".png")).stat().st_size < 20000:
            raise ValueError("Launcher preview image missing")


def launcher_samples(root, key):
    # Harmless test images signed with a disposable key. They carry the real
    # assembly name, and no part of the production key is used in this test.
    current = launcher.version()
    parts = current.split(".")
    parts[-1] = str(int(parts[-1]) + 1)
    newer = ".".join(parts)
    (root / "next.txt").write_text(newer, encoding="ascii")
    for number in ("1.0.2", "1.0.3", current, newer):
        output = root / ("launcher-" + number)
        output.mkdir()
        source = output/"test.cs"
        source.write_text(f'[assembly:System.Reflection.AssemblyVersion("{number}.0")]\n'
                          'class Image { public static void Main() {} }', encoding="ascii")
        exe = output / launcher.BINARY
        command(COMPILER, "/nologo", "/target:winexe", f"/out:{exe}", source)
        data = launcher.record(exe, number)
        recipe = output / "record.json"
        recipe.write_bytes(json.dumps(data, separators=(",", ":")).encode())
        script("sign_release.ps1", "-InputFile", recipe, "-OutputFile", output/launcher.TICKET, *key)


def test(where=None):
    BUILD.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=BUILD, prefix="launcher-test-") as directory:
        root = Path(directory)
        public = root / "test.xml"
        key = ["-KeyDirectory", root, "-PublicKey", public]
        script("sign_release.ps1", "-Initialize", *key)
        script("build_launcher.ps1", "-Tests", "-Target", root, "-TestPublicKey", public)
        runner = root/"LauncherTests.exe"
        base = root/"input"
        base.mkdir()
        rng = random.Random(61)
        # A windowless stand-in records the working directory used by Play.
        sample = root / "test_game.cs"
        sample.write_text('class TestGame { static void Main() { '
                          'System.IO.File.WriteAllText("started.txt", System.Environment.CurrentDirectory); '
                          '} }', encoding="ascii")
        command(COMPILER, "/nologo", "/target:winexe", "/out:" + str(base / "WorldRace.exe"), sample)
        for i, name in enumerate(game.pck_layout.PACKS):
            (base/name).write_bytes(b"OO" + rng.randbytes((25 if i == 0 else 1)*1024**2))
        (base/"Licenses.txt").write_bytes(b"sample text")
        notes = json.loads((ROOT/"Launcher/Notes.json").read_text(encoding="utf-8"))
        # A small signed pre-split installation exercises upgrade and rollback.
        version = "0.9.9"
        old = root/version
        old.mkdir()
        package = bytearray()
        files = []
        for name in ("WorldRace.exe", "WorldRace.pck", "Licenses.txt"):
            data = ("legacy " + name).encode()
            encoded = game.compressed(data)
            sha = hashlib.sha256(data).hexdigest()
            block = dict(sha=sha, length=len(data), pack=0, size=len(encoded), offset=len(package))
            package += encoded
            files.append(dict(name=name, size=len(data), sha=sha, blocks=[block]))
        (old/"WorldRace-001.bin").write_bytes(package)
        receipt = dict(notes, version=version, format=1, files=files, packages=[
            dict(name="WorldRace-001.bin", size=len(package), sha=hashlib.sha256(package).hexdigest(), version=version)])
        recipe = root/"legacy.json"
        recipe.write_text(json.dumps(receipt), encoding="utf-8")
        script("sign_release.ps1", "-InputFile", recipe, "-OutputFile", old/game.MANIFEST, *key)
        previous = None
        for version in ("1.0.0", "1.0.1"):
            if previous:
                (base/"Licenses.txt").write_bytes(b"updated notes")
                with (base/game.pck_layout.PACKS[0]).open("r+b") as pck:
                    pck.seek(64000)
                    pck.write(b"changed the handling")
            output = root/version
            output.mkdir()
            if previous is None:
                for name in game.FILES:
                    shutil.copyfile(base/name, output/name)
            previous = game.publish_data(base, output, {**notes, "version": version}, previous)
            recipe = root / "recipe.json"
            recipe.write_text(json.dumps(previous), encoding="utf-8")
            script("sign_release.ps1", "-InputFile", recipe, "-OutputFile", output/game.MANIFEST, *key)
        assert all(p.suffix in (".bin", ".update") for p in (root/"1.0.1").iterdir())
        launcher_samples(root, key)
        command(runner, "cycle", root)
        if where:
            preview(where, runner)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", type=Path, help="preview folder below Build, on an isolated Windows desktop")
    opts = parser.parse_args()
    test(opts.preview)
