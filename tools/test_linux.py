"""Offline checks for playable packages, platform sharing and signed-update layouts."""
import contextlib
import copy
import hashlib
import io
from pathlib import Path
import random
import shutil
import struct
import sys
import tempfile
import unittest
from unittest.mock import patch

import package_game as game
import pck_layout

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
        self.home = self.root/"user"
        self.calls = []
        self.games = {}
        rng = random.Random(37)
        self.source = self.root/"data"
        self.source.mkdir()
        for i, name in enumerate(game.FILES + (pck_layout.LINUX,)):
            (self.source/name).write_bytes(rng.randbytes(3*MIB if i == 1 else 12000))
        self.base = self.package("1.0.0")
        # Isolate installer behavior. Separate tests check the actual signed releases.
        fake = patch.object(client, "verify", lambda raw: client.validate(self.games[raw]))
        fake.start()
        self.addCleanup(fake.stop)

    def package(self, version, previous=(None, None)):
        output = self.root/version
        output.mkdir()
        notes = dict(version=version, en=["Sample"], de=["Test"])
        if previous[0] is None:
            for src in self.source.iterdir():
                shutil.copyfile(src, output/src.name)
        with contextlib.redirect_stdout(io.StringIO()), patch.object(game, "MAX_CHUNK", MIB), \
             patch.object(game, "write_manifest", lambda folder, name, data: (folder/name).write_text(version)):
            windows, linux = game.write_pair(self.source, output, notes, *previous)
        self.games[version.encode()] = linux
        return windows, linux

    @contextlib.contextmanager
    def fetch(self, package, start, end):
        self.calls.append((package["name"], start, end))
        with (self.root/package["version"]/package["name"]).open("rb") as stream:
            stream.seek(start)
            yield stream

    def install(self, version=b"1.0.0", home=None):
        folder = client.install(home or self.home, version, lambda _: None, self.fetch)
        for name in game.LINUX_FILES:
            self.assertEqual((self.source/name).read_bytes(), (folder/name).read_bytes())
        return folder

    def test_direct_and_managed_have_identical_contents(self):
        self.assertEqual({f.name for f in (self.root/"1.0.0").iterdir()},
                         {*game.FILES, pck_layout.LINUX, game.MANIFEST, game.LINUX_MANIFEST})
        self.assertEqual(self.base[0]["packages"][1:], self.base[1]["packages"][1:])
        self.install()
        self.assertCountEqual([c[0] for c in self.calls], game.LINUX_FILES)
        self.calls.clear()
        self.install()
        self.assertFalse(self.calls)

    def test_delta_chains_and_fresh_install(self):
        self.install()
        previous = self.base
        for seq, name in enumerate((pck_layout.PACKS[0], pck_layout.LINUX), 1):
            version = f"1.0.{seq}"
            with (self.source/name).open("r+b") as output:
                output.seek(650)
                output.write(b"changed")
            previous = self.package(version, previous)
            files = list((self.root/version).iterdir())
            self.assertTrue(all(f.suffix in (".bin", ".update") for f in files))
            self.assertTrue(any(f.suffix == ".bin" for f in files))
            self.calls.clear()
            self.install(version.encode())
            self.assertTrue(self.calls)
            self.assertTrue(all(name.endswith(".bin") for name, _, _ in self.calls))
            self.assertLess(sum(end-start for _, start, end in self.calls), 2*MIB)
            self.install(version.encode(), self.root/("fresh-"+version))
        with self.assertRaises(ValueError):
            self.install(b"1.0.0")

    def test_repair(self):
        directory = self.install()
        (directory/pck_layout.PACKS[1]).write_bytes(b"bad")
        self.calls.clear()
        self.install()
        self.assertEqual([x[0] for x in self.calls], [pck_layout.PACKS[1]])

    def test_legacy_linux_scatter_and_upgrade(self):
        legacy = self.root/"0.9.9"
        legacy.mkdir()
        data = bytearray()
        files = []
        for name in client.LEGACY_FILES:
            block = name.encode()
            compressed = game.compressed(block)
            content = block[1:]+block[:1] if name.endswith(".pck") else block
            part = dict(length=len(block), size=len(compressed), offset=len(data), pack=0,
                        sha=hashlib.sha256(block).hexdigest())
            if content != block:
                part["writes"] = [[1, 0, len(block)-1], [0, len(block)-1, 1]]
            files.append(dict(name=name, size=len(content), sha=hashlib.sha256(content).hexdigest(), blocks=[part]))
            data.extend(compressed)
        (legacy/"WorldRace-001.bin").write_bytes(data)
        meta = dict(name="WorldRace-001.bin", size=len(data), version="0.9.9", sha=hashlib.sha256(data).hexdigest())
        self.games[b"old"] = dict(format=2, platform="linux-x86_64", version="0.9.9", files=files, packages=[meta])
        old = client.install(self.home, b"old", lambda _: None, self.fetch)
        self.assertEqual((old/"WorldRace.pck").read_bytes(), b"orldRace.pckW")
        (old/"player").write_bytes(b"kept")
        self.install()
        self.assertEqual([p.name for p in old.iterdir()], ["player"])

    def test_resume_and_reject_corrupt_download(self):
        @contextlib.contextmanager
        def fail(package, start, end):
            if self.calls:
                raise ValueError("Disconnect")
            with self.fetch(package, start, end) as src:
                yield src
        with self.assertRaises(ValueError):
            client.install(self.home, b"1.0.0", lambda _: None, fail)
        self.assertIsNone(client.installed(self.home)[0])
        self.calls.clear()
        self.install()
        self.assertNotIn(pck_layout.LINUX, [name for name, *_ in self.calls])
        with (self.root/"1.0.0"/pck_layout.PACKS[1]).open("r+b") as f:
            f.write(b"corrupted")
        with self.assertRaises(ValueError):
            self.install(home=self.root/"damaged")
        with self.assertRaises(ValueError):
            client.unpack(self.base[1]["files"][0]["blocks"][0], game.compressed(b"untrusted"))

    def test_reject_invalid_recipes(self):
        for bad in ("layout", "size", "name", "folder", "version", "platform", "raw"):
            data = copy.deepcopy(self.base[1])
            piece = data["files"][1]["blocks"][0]
            if bad == "layout":
                piece["writes"] = [[0, 0, 2]]
            elif bad == "size":
                piece["size"] -= 1
            elif bad == "name":
                data["packages"][0]["name"] = "../wrong.bin"
            elif bad == "folder":
                data["files"][0]["name"] = "../wrong"
            elif bad == "version":
                data["packages"][0]["version"] = "9.0.0"
            elif bad == "platform":
                data["platform"] = "windows-x86_64"
            else:
                data["packages"][0]["raw"] = False
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                client.validate(data)

    def test_split_exports(self):
        common = [(f"assets/map_{i}.road", bytes([i])*10000) for i in range(32)]
        out, win, linux = (self.root/s for s in ("out", "win", "linux"))
        out.mkdir()
        for folder, runtime, header in [(win, pck_layout.WINDOWS, b"MZ"), (linux, pck_layout.LINUX, b"\x7fELF\x02\x01")]:
            folder.mkdir()
            (folder/runtime).write_bytes(header)
            (folder/"Licenses.txt").write_text("Sample")
            entries = common + [("core/start.tscn.remap", b"main"), ("assets/different", header)]
            pck(folder/"WorldRace.pck", entries if folder == win else reversed(entries))
        with contextlib.redirect_stdout(io.StringIO()):
            pck_layout.build(win, linux, out)
        union = {}
        for name in pck_layout.PACKS:
            entries = pck_layout.directory(out/name)
            self.assertFalse(entries.keys() & union.keys())
            union.update(entries)
        self.assertEqual(union.keys(), dict(common).keys())
        for runtime in [pck_layout.WINDOWS, pck_layout.LINUX]:
            data = (out/runtime).read_bytes()
            self.assertTrue(data.endswith(b"GDPC"))
            self.assertIn(b"core/start.tscn.remap", data)
            self.assertIn(b"assets/different", data)
            self.assertIn(b"shared_packs.json", data)
            self.assertNotIn(b"assets/map_1.road", data)

    def test_matching_export_filters(self):
        presets = (game.ROOT/"Game/export_presets.cfg").read_text(encoding="utf-8").splitlines()
        for key in ("include_filter=", "exclude_filter="):
            rules = [line for line in presets if line.startswith(key)]
            self.assertEqual(len(rules), 2)
            self.assertEqual(rules[0], rules[1])


if __name__ == "__main__":
    unittest.main()
