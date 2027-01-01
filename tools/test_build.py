"""Offline regression tests for the source checkout and the data installer."""
import ast
import contextlib
import csv
import hashlib
import io
import json
from pathlib import Path
import re
import struct
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import assets
import build


class DownloadTests(unittest.TestCase):
    def test_repository(self):
        self.assertRegex(assets.REPOSITORY, r"^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$")

    def test_public_downloads(self):
        for repo, tag, filename in [
            (build.UPSTREAM, "4.8-stable", build.EDITOR_ZIP),
            (build.UPSTREAM, "4.8-stable", build.TEMPLATE_ZIP),
        ]:
            with self.subTest(filename=filename), tempfile.TemporaryDirectory() as temp:
                data = b"data" * 300000
                stream = io.BytesIO(data)
                stream.headers = {"Content-Length": str(len(data))}
                with patch.object(assets, "urlopen", return_value=stream) as download:
                    with contextlib.redirect_stdout(io.StringIO()):
                        assets.fetch(tag, filename, Path(temp), repo)
                request = download.call_args.args[0]
                self.assertEqual(request.full_url,
                                 f"https://github.com/{repo}/releases/download/{tag}/{filename}")
                self.assertFalse(request.has_header("Authorization"))
                self.assertEqual((Path(temp) / filename).read_bytes(), data)

    def test_pinned_split_volume(self):
        chunks = [b"1234", b"5678", b"90"]
        def serve(url, target, length):
            i = len(calls)
            calls.append(url)
            self.assertEqual(length, len(chunks[i]))
            target.write_bytes(chunks[i])
        calls = []
        commit = "b" * 40
        with tempfile.TemporaryDirectory() as temp, patch.object(assets, "LIMIT", 4), \
                patch.object(assets, "download", side_effect=serve):
            result = assets.assemble(commit, "wr-data-001.zip", 10, Path(temp))
            self.assertEqual(result.read_bytes(), b"".join(chunks))
            self.assertEqual(calls, [
                f"https://raw.githubusercontent.com/{assets.REPOSITORY}/{commit}/data/wr-data-001.zip.{i:03}"
                for i in range(1, 4)
            ])
        for invalid in ("main", "assets", "../bad", "A"*40, "abc"):
            with self.assertRaises(ValueError):
                assets.valid_commit(invalid)
        with self.assertRaises(ValueError):
            assets.location("../wr-data-001.zip", 0, 1)

    @staticmethod
    def incomplete_stream():
        stream = io.BytesIO(b"short")
        stream.headers = {"Content-Length": "99"}
        return stream

    @patch.object(assets.time, "sleep", return_value=None)
    def test_interrupted_download(self, _sleep):
        with tempfile.TemporaryDirectory() as temp, patch.object(assets, "urlopen", side_effect=lambda *a, **k: self.incomplete_stream()):
            with contextlib.redirect_stdout(io.StringIO()), self.assertRaisesRegex(OSError, "Incomplete"):
                assets.fetch("4.8-stable", "editor.zip", Path(temp), build.UPSTREAM)


class RestoreTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.data = self.root / "Game/assets"
        self.enterContext(patch.multiple(assets, ROOT=self.root, DATA=self.data))
        self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.fetch = self.enterContext(patch.object(assets, "download", side_effect=AssertionError))
        (self.root / "course").mkdir()
        self.archive = self.root / "course/wr-course-001.zip"
        self.members = {"roads/test.road": b"data", "Tracks/image.jpg.import": b"metadata"}
        self.index = {"format": 2, "commit": "a" * 40, "archives": {self.archive.name: self.pack(self.members)}}

    def pack(self, files):
        with zipfile.ZipFile(self.archive, "w") as archive:
            for name, value in files.items():
                archive.writestr(name, value)
        return {"sha256": assets.digest(self.archive), "size": self.archive.stat().st_size,
                "files": {p: hashlib.sha256(v).hexdigest() for p, v in files.items()}}

    def test_partial_and_repeat(self):
        assets.restore(self.index, local=self.root)
        for name, data in self.members.items():
            self.assertEqual((self.data / name).read_bytes(), data)
        path = self.data / "roads/test.road"
        timestamp = path.stat().st_mtime_ns
        missing = self.data / "Tracks/image.jpg.import"
        missing.unlink()
        with self.assertRaisesRegex(ValueError, "missing resources"):
            assets.restore(self.index, check=True)
        assets.restore(self.index, local=self.root)
        self.assertEqual(path.stat().st_mtime_ns, timestamp)
        self.archive.unlink()
        assets.restore(self.index)
        self.fetch.assert_not_called()

    def test_no_overwrite_of_working_files(self):
        path = self.data / "roads/test.road"
        path.parent.mkdir(parents=True)
        path.write_bytes(b"edited")
        with self.assertRaisesRegex(ValueError, "modified"):
            assets.restore(self.index, local=self.root)
        self.assertEqual(path.read_bytes(), b"edited")
        self.assertFalse((self.data / "Tracks").exists())

    def test_update_only_verified_previous_files(self):
        assets.restore(self.index, local=self.root)
        keep = self.data / "Tracks/image.jpg.import"
        timestamp = keep.stat().st_mtime_ns
        road = self.data / "roads/test.road"
        self.index["commit"] = "b" * 40
        self.index["archives"][self.archive.name] = self.pack({**self.members, "roads/test.road": b"next"})
        with self.assertRaisesRegex(ValueError, "modified"):
            assets.restore(self.index, check=True)
        self.assertEqual(road.read_bytes(), b"data")
        assets.restore(self.index, local=self.root)
        self.assertEqual(road.read_bytes(), b"next")
        self.assertEqual(keep.stat().st_mtime_ns, timestamp)
        road.write_bytes(b"edited")
        self.index["archives"][self.archive.name] = self.pack(self.members)
        with self.assertRaisesRegex(ValueError, "modified"):
            assets.restore(self.index, local=self.root)
        self.assertEqual(road.read_bytes(), b"edited")

    def test_asset_edited_during_update(self):
        assets.restore(self.index, local=self.root)
        road = self.data / "roads/test.road"
        self.index["archives"][self.archive.name] = self.pack({**self.members, "roads/test.road": b"next"})
        original = assets.assemble
        def edit(*args):
            road.write_bytes(b"concurrent edit")
            return original(*args)
        with patch.object(assets, "assemble", side_effect=edit), self.assertRaises(FileExistsError):
            assets.restore(self.index, local=self.root)
        self.assertEqual(road.read_bytes(), b"concurrent edit")

    def test_hash_before_unpack(self):
        self.archive.write_bytes(b"broken")
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            assets.restore(self.index, local=self.root)
        self.assertFalse(self.data.exists())

    def test_unknown_files_rejected_even_with_matching_archive_hash(self):
        info = self.pack({**self.members, "other.gd": b"script"})
        info["files"].pop("other.gd")
        self.index["archives"][self.archive.name] = info
        with self.assertRaisesRegex(ValueError, "contents"):
            assets.restore(self.index, local=self.root)
        self.assertFalse(self.data.exists())

    def test_unsafe_resource_names(self):
        for name in ("../file.jpg", "c:/file.jpg", r"folder\file.jpg", "/file.jpg", "a//b.ogg",
                     "nul.ogg", "x:secret.png", "X./example.png", "project.godot", "test.exe"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                assets.check_name(name)

    def test_sdk_digest_before_executables(self):
        (self.root / build.EDITOR_ZIP).write_bytes(b"not Godot")
        sdk = self.root / "sdk"
        with patch.object(build, "SDK", sdk), self.assertRaisesRegex(ValueError, "SHA-256"):
            build.unpack(build.EDITOR_ZIP, [build.EDITOR, build.CONSOLE], self.root)
        self.assertFalse(list(sdk.iterdir()))


class IndexTests(unittest.TestCase):
    def test_published_notices(self):
        root = assets.ROOT
        project = (root / "Game/project.godot").read_text(encoding="utf-8-sig")
        version = next(s.split('"')[1] for s in project.splitlines() if s.startswith('config/version="'))
        lines = (root / "docs/Licenses.txt").read_text(encoding="utf-8-sig").splitlines()
        self.assertIn(f"World Race {version} ", lines[0])
        self.assertTrue(any(line.startswith("Godot Engine ") for line in lines))
        # A new source or credit must reach the human-readable copy too.
        published = set(lines)
        for manifest in (root / "Art/Environment").glob("*.csv"):
            with manifest.open(encoding="utf-8-sig", newline="") as stream:
                records = csv.DictReader(stream)
                if {"source", "artist"}.issubset(records.fieldnames or []):
                    for row in records:
                        self.assertIn(row["artist"] + "  " + row["source"], published, manifest.name)

    def test_catalogue(self):
        """Check UI labels against physical resource keys without running the editor."""
        def values(file, key):
            text = (assets.ROOT / "Game" / file).read_text(encoding="utf-8")
            match = re.search(r"^const " + key + r" := (\[.*?\])", text, re.S | re.M)
            self.assertIsNotNone(match, (file, key))
            return ast.literal_eval(match[1])

        def distinct(names):
            self.assertEqual(len(names), len({n.strip().casefold() for n in names}))
            self.assertTrue(all(n.strip() and n == n.strip() for n in names))

        packs = json.loads(assets.INDEX.read_text(encoding="utf-8"))["archives"]
        members = {member for pack in packs.values() for member in pack["files"]}
        fleet = "race/fleet.gd"
        clubs = values(fleet, "CLUBS")
        names = values(fleet, "NAMES")
        distinct(clubs)
        distinct(names)
        self.assertEqual((len(clubs), len(names)), (5, 37))
        # The four airborne team panels are selected by course in the scenery.
        panels = {m for m in members if m.startswith("data/radio_") and m.endswith(".svg")}
        club_panels = {"data/radio_" + club.lower().replace(" ", "_") + ".svg" for club in clubs}
        scene = (assets.ROOT / "Game/world/landscape.gd").read_text(encoding="utf-8")
        self.assertEqual(len(panels), 4)
        self.assertLessEqual(panels, club_panels)
        self.assertEqual(panels, set(re.findall(r"res://assets/(data/radio_\w+\.svg)", scene)))
        for model, pilot, team, group, file in zip(
                names, values(fleet, "PILOTS"), values(fleet, "TEAMS"),
                values(fleet, "DIVISION"), values(fleet, "FILES"), strict=True):
            self.assertTrue(pilot.strip(), model)
            self.assertEqual(team, clubs[group], model)
            self.assertIn(f"Vehicles/{file}.glb", members, model)

        tour = "core/world_tour.gd"
        keys = values("race/course.gd", "KEYS") + values(tour, "KEYS")
        titles = values("race/course.gd", "NAMES") + values(tour, "NAMES")
        distinct(titles)
        distinct(keys)
        self.assertEqual(len(keys), len(titles))
        active = values(tour, "ACTIVE")
        self.assertEqual(len(active), len(set(active)))
        self.assertEqual(values(tour, "CUPS")[0], "Highway 35")
        for track in active:
            member = f"roads/{keys[track]}.road"
            self.assertIn(member, members)
            road = assets.DATA / member
            if road.is_file():
                with road.open("rb") as stream:
                    magic, size = struct.unpack("<4sI", stream.read(8))
                    self.assertEqual(magic, b"WRG2")
                    self.assertLess(size, 4 * 1024**2)
                    info = json.loads(stream.read(size))
                self.assertEqual(info["name"], titles[track], member)

    def test_release_index(self):
        index = json.loads(assets.INDEX.read_text(encoding="utf-8"))
        self.assertEqual(index["format"], 2)
        assets.valid_commit(index["commit"])
        seen = set()
        for filename, pack in index["archives"].items():
            self.assertRegex(filename, r"^wr-[a-z]+-\d{3}\.zip$")
            self.assertLess(pack["size"], 2 * 1024**3)
            self.assertRegex(pack["sha256"], r"^[a-f0-9]{64}$")
            for name, checksum in pack["files"].items():
                assets.check_name(name)
                self.assertNotIn(name.casefold(), seen)
                seen.add(name.casefold())
                self.assertRegex(checksum, r"^[a-f0-9]{64}$")
        for name in seen:
            if name.endswith(".import"):
                self.assertIn(name.removesuffix(".import"), seen)
            elif name.endswith((".png", ".jpg", ".svg", ".ogg", ".wav", ".glb")):
                self.assertIn(name + ".import", seen)
        roads = {Path(p).stem for p in seen if p.endswith(".road")}
        self.assertEqual(len(roads), 56)
        for road in roads:
            self.assertIn(f"scenery/{road}.light", seen)
            self.assertIn(f"scenery/{road}.scape", seen)
        self.assertIn("worldrace.ico", seen)

    @unittest.skipUnless((assets.ROOT / ".git").exists(), "Not a Git checkout")
    def test_source_checkout(self):
        # Check the staged version, even before a commit. No dependence on
        # assets, generated caches or the size of the local work directory.
        git = ["git", "-C", str(assets.ROOT)]
        records = subprocess.check_output(git + ["ls-files", "--stage", "-z"]).split(b"\0")
        entries = [record.split(b"\t", 1) for record in records if record]
        ids = b"".join(meta.split()[1] + b"\n" for meta, _ in entries)
        sizes = subprocess.check_output(git + ["cat-file", "--batch-check=%(objectsize)"], input=ids)
        for (_, name), size in zip(entries, sizes.splitlines(), strict=True):
            path = name.decode("utf-8")
            self.assertLess(int(size), 50 * 1024**2, path)
            self.assertNotRegex(path, r"(?i)^(Build|Original|Reference|Game/(assets|\.godot))/")
            self.assertNotRegex(path, r"(?i)\.(exe|pck|dll|tpz|zip|blend\d*|glb|mp4|wav|ogg)$")
        samples = ["Build/WorldRace/WorldRace.exe", "Build/WorldRace/WorldRace.pck",
                   "Game/.godot/imported/cache.ctex", "Game/assets/Scenery/Worlds.glb",
                   "Original/data", "Reference/video", "Game/export_credentials.cfg"]
        ignored = subprocess.check_output(git + ["check-ignore", "--no-index", *samples])
        self.assertCountEqual(ignored.decode().splitlines(), samples)


if __name__ == "__main__":
    unittest.main()
