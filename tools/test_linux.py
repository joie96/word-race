"""Offline release and installer tests. No network, external keys or game required."""
from pathlib import Path
import contextlib
import copy
import hashlib
import io
import json
import random
import struct
import sys
import tempfile
import unittest
import zlib
from unittest.mock import patch

import package_game as game
from pck_layout import Layout
sys.path.insert(0, str(game.ROOT/"Launcher"))
import linux_store as client

MIB = 1024**2


def pck(path, entries):
    records = []
    with path.open("wb") as stream:
        stream.write(bytes(112))
        for name, value in entries:
            encoded = name.encode()
            records.append(struct.pack("<I", len(encoded)) + encoded +
                           struct.pack("<QQ16sI", stream.tell()-112, len(value),
                                       hashlib.sha256(value).digest()[:16], 0))
            stream.write(value)
        start = stream.tell()
        stream.write(struct.pack("<I", len(records)) + b"".join(records))
        stream.seek(0)
        stream.write(struct.pack("<4s5IQQ", b"GDPC", 4, 4, 8, 0, 2, 112, start))


class SharedTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.win, self.linux, self.home = (self.root/n for n in ("win", "linux", "user"))
        self.calls = []
        self.games = {}
        rng = random.Random(37)
        data = [("a", rng.randbytes(550000)), ("b", rng.randbytes(3*MIB)), ("c", b"same"*502)]
        for folder, runtime, content in (
            (self.win, game.FILES[0], data+[("shader.d3d12.cache", b"W"*2*MIB)]),
            (self.linux, game.LINUX_FILES[0], [data[2], ("cache", b"L"*104), data[1], data[0]])
        ):
            folder.mkdir()
            (folder/runtime).write_bytes(runtime.encode()*300)
            (folder/"Licenses.txt").write_bytes(b"license")
            pck(folder/"WorldRace.pck", content)
        self.win_release, self.release = self.package("1.0.0")
        # Only the installer behavior is mocked at its authentication boundary.
        # The public smoke test uses signed production manifests and OpenSSL.
        fake = patch.object(client, "verify", lambda raw: client.validate(self.games[raw]))
        fake.start()
        self.addCleanup(fake.stop)

    def package(self, version, previous=None):
        output = self.root/version
        output.mkdir()
        notes = dict(version=version, en=["Sample"], de=["Test"])
        layout = Layout(self.win/"WorldRace.pck", self.linux/"WorldRace.pck")
        with contextlib.redirect_stdout(io.StringIO()), patch.object(game, "MAX_CHUNK", MIB):
            windows = game.publish_data(self.win, output, notes, self.win_release if previous else None,
                                        layout=layout)
            linux = game.publish_data(self.linux, output, notes, previous, linux=True,
                                      shared=windows, layout=layout)
        self.games[version.encode()] = linux
        return windows, linux

    @contextlib.contextmanager
    def fetch(self, package, start, end):
        self.calls.append((package["name"], start, end))
        with (self.root/package["version"]/package["name"]).open("rb") as stream:
            stream.seek(start)
            yield stream

    def install(self, version=b"1.0.0"):
        folder = client.install(self.home, version, lambda _: None, self.fetch)
        for name in game.LINUX_FILES:
            self.assertEqual((self.linux/name).read_bytes(), (folder/name).read_bytes())
        return folder

    def test_game_package_contains_only_game_files(self):
        output = self.root/"joint"
        version = json.loads((game.ROOT/"Launcher/Notes.json").read_text(encoding="utf-8"))["version"]
        for target in (self.win, self.linux):
            (target/"Licenses.txt").write_text(f"World Race {version} sample", encoding="utf-8")

        def manifest(folder, name, data):
            (folder/name).write_text(data["version"], encoding="ascii")

        def native(plan, notices, platform, folder):
            self.assertEqual(notices, (self.win/"Licenses.txt").read_bytes())
            source, name = (self.win, game.FILES[0]) if platform == "Windows" else (self.linux, game.LINUX_FILES[0])
            self.check_plan(plan, source, folder)
            (folder/name).write_bytes(b"native sample")

        args = ["package_game.py", "--source", str(self.win),
                "--linux-source", str(self.linux), "--output", str(output)]
        with patch.object(sys, "argv", args), patch.object(game, "write_manifest", manifest), \
                patch.object(game.portable, "export", native), contextlib.redirect_stdout(io.StringIO()):
            game.main()
        files = {f.name for f in output.iterdir()}
        required = {game.MANIFEST, game.LINUX_MANIFEST, "WorldRace.exe", "WorldRace.x86_64"}
        self.assertTrue(required <= files)
        self.assertTrue(any(f.endswith(".bin") for f in files))
        for filename in files - required:
            self.assertRegex(filename, r"^WorldRace-(?:Linux-)?[0-9]{3}\.bin$")

    def check_plan(self, plan, source, folder):
        data = bytearray(plan["size"])
        for package in plan["packages"]:
            with (folder/package["name"]).open("rb") as stream:
                for block in package["blocks"]:
                    stream.seek(block["offset"])
                    encoded = stream.read(block["size"])
                    self.assertEqual(hashlib.sha256(encoded).hexdigest(), block["encoded"])
                    raw = zlib.decompress(b"\x78\x9c" + encoded + bytes.fromhex(block["adler"]))
                    written = hashlib.sha256()
                    for src, dst, size in block["writes"]:
                        data[dst:dst+size] = raw[src:src+size]
                        written.update(raw[src:src+size])
                    self.assertEqual(written.hexdigest(), block["written"])
        self.assertEqual(hashlib.sha256(data).hexdigest(), plan["sha"])
        self.assertEqual(data, (source/"WorldRace.pck").read_bytes())

    def test_portable_rejects_bad_inputs(self):
        folder = self.root/"1.0.0"
        bad = copy.deepcopy(self.release)
        bad["files"][1]["blocks"][0]["writes"][0][1] += 1
        with self.assertRaises(ValueError):
            game.portable.collect(bad, [folder])
        bad = copy.deepcopy(self.release)
        for package in bad["packages"]:
            package["name"] = "../wrong.bin"
        with self.assertRaises(ValueError):
            game.portable.collect(bad, [folder])

    def test_matching_export_filters(self):
        presets = (game.ROOT/"Game/export_presets.cfg").read_text(encoding="utf-8").splitlines()
        for key in ("include_filter=", "exclude_filter="):
            rules = [line for line in presets if line.startswith(key)]
            self.assertEqual(len(rules), 2)
            self.assertEqual(rules[0], rules[1])

    def test_scatter_and_cold_install(self):
        shared = {p["sha"] for p in self.win_release["packages"]} & {p["sha"] for p in self.release["packages"]}
        self.assertTrue(shared)
        self.assertLess(sum(p.stat().st_size for p in (self.root/"1.0.0").glob("*Linux*.bin")), 20000)
        self.install()
        self.assertTrue(any("Linux" not in name for name, *_ in self.calls))
        self.assertTrue(any("Linux" in name for name, *_ in self.calls))

    def test_repair_and_patch(self):
        folder = self.install()
        self.calls.clear()
        self.install()
        self.assertEqual(self.calls, [])
        (folder/game.LINUX_FILES[0]).write_bytes(b"damaged")
        self.install()
        self.assertTrue(self.calls and all("Linux" in name for name, *_ in self.calls))
        (self.linux/game.LINUX_FILES[0]).write_bytes(b"new engine")
        self.package("1.0.1", self.release)
        self.calls.clear()
        self.install(b"1.0.1")
        self.assertTrue(self.calls and all("Linux" in name for name, *_ in self.calls))
        with self.assertRaises(ValueError):
            self.install()

    def test_invalid_span_or_path(self):
        for bad in ("overlap", "source", "name", "folder", "version"):
            data = copy.deepcopy(self.release)
            piece = data["files"][1]["blocks"][0]
            if bad == "overlap":
                piece["writes"].append(piece["writes"][0])
            elif bad == "source":
                piece["writes"][0][0] = -1
            elif bad == "name":
                data["packages"][0]["name"] = "../bad.bin"
            elif bad == "folder":
                data["files"][0]["name"] = "../bad"
            else:
                data["packages"][0]["version"] = "9.0.0"
            with self.assertRaises(ValueError):
                client.validate(data)

    def test_resume_and_reject_corruption(self):
        calls = []
        @contextlib.contextmanager
        def fail(package, start, end):
            calls.append(package["name"])
            if len(calls) > 1:
                raise ValueError("Disconnect")
            with self.fetch(package, start, end) as src:
                yield src
        with self.assertRaises(ValueError):
            client.install(self.home, b"1.0.0", lambda _: None, fail)
        self.assertIsNone(client.installed(self.home)[0])
        self.calls.clear()
        self.install()
        self.assertNotIn(calls[0], [name for name, *_ in self.calls])
        block = self.release["files"][0]["blocks"][0]
        with self.assertRaises(ValueError):
            client.unpack(block, game.compressed(b"untrusted"))

    def test_legacy_windows_manifest(self):
        output = self.root/"old"
        output.mkdir()
        recipe = game.publish_data(self.win, output, {"version":"1.0.0","en":["Test"],"de":["Test"]})
        self.assertEqual(recipe["format"], 1)
        self.assertTrue(all("Linux" not in p["name"] for p in recipe["packages"]))
        for file in recipe["files"]:
            assembled = bytearray()
            for block in file["blocks"]:
                p = recipe["packages"][block["pack"]]
                with (output/p["name"]).open("rb") as source:
                    source.seek(block["offset"])
                    assembled.extend(client.unpack(block, source.read(block["size"])))
            self.assertEqual(assembled, (self.win/file["name"]).read_bytes())


if __name__ == "__main__":
    unittest.main()
