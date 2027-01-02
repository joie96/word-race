"""Per-user desktop integration. All files and menu entries are disposable."""
from contextlib import redirect_stdout
import io
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

from build_linux_launcher import bundle

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"Launcher"))
import linux
import linux_desktop as desktop
import linux_update as updater
import linux_remove as removal


@unittest.skipUnless(sys.platform == "linux", "Tests the Linux applications menu")
class DesktopTests(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.home = self.root/"My games – Démo"/"world-race"
        self.apps = self.home.parent/"applications"
        self.game = self.home/("game-" + "a"*64)
        self.game.mkdir(parents=True)
        self.target = self.home/updater.BINARY
        self.entries = [self.apps/desktop.GAME_ENTRY, self.apps/desktop.LAUNCHER_ENTRY]
        with redirect_stdout(io.StringIO()):
            self.download = bundle(self.root)
        self.source = self.download, self.download.lstat()
        self.notes = []

    def register(self):
        return desktop.register(self.home, self.game, self.source, self.notes.append)

    def remove_entries(self):
        for file in list(desktop.removal_paths(self.home, self.notes.append)):
            file.unlink()

    def installation(self):
        self.register()
        (self.home/"active").write_text(self.game.name)
        (self.home/"lock").touch()
        (self.game/removal.RECEIPT).write_text("test")
        for file in removal.FILES:
            (self.game/file).write_text("game")
        pending = self.home/("pending-" + "0"*64)
        pending.mkdir()
        (pending/"resume").write_bytes(b"partial")
        (pending/removal.FILES[0]).touch()
        self.player = removal.profile(self.home)
        self.player.mkdir(parents=True)
        for file in ("world-race-options.cfg", "world-race-3.8.0.cfg",
                     "world-race-test-3.7.0.cfg", "ghost-3.8.0-6.bin"):
            (self.player/file).write_bytes(b"my data")
        for kind in ("logs", "shader_cache"):
            cache = self.player/"Graphics26"/kind
            cache.mkdir(parents=True)
            (cache/"entry").write_bytes(b"cached")
        (self.player/"Graphics26"/"vulkan").mkdir()
        data = {"files": [{"name": name} for name in removal.FILES]}
        manifest = patch.object(removal, "installed", return_value=(self.game, data))
        self.addCleanup(manifest.stop)
        manifest.start()

    def uninstall(self, erase=False, running=False):
        with patch.object(removal, "_running", return_value=running):
            return linux.action(self.home, "uninstall", notify=self.notes.append, delete_profile=erase)

    def test_removal_keeps_progress_by_default(self):
        self.installation()
        (self.home/"language").write_text("de")
        files = {f: f.read_bytes() for f in self.player.rglob("*") if f.is_file()}
        self.uninstall()
        self.assertFalse(self.home.exists())
        self.assertFalse(any(f.exists() for f in self.entries))
        self.assertTrue(self.download.exists())
        self.assertEqual(removal.language_path(self.home).read_text(), "de")
        for path, original in files.items():
            self.assertEqual(path.read_bytes(), original)

    def test_explicit_profile_removal_only_for_this_game(self):
        self.installation()
        removal.save_language(self.home, b"en")
        other = self.player.parent/"Another project"
        other.mkdir()
        (other/"world-race-options.cfg").write_bytes(b"keep")
        self.uninstall(erase=True)
        self.assertFalse(self.home.exists())
        self.assertFalse(self.player.exists())
        self.assertEqual((other/"world-race-options.cfg").read_bytes(), b"keep")

    def test_graphics_cleanup_keeps_custom_files_and_shared_driver_cache(self):
        self.installation()
        graphics = self.player/"Graphics26"/"vulkan"
        cache = graphics/"pipelines.forward_plus.test_gpu.cache"
        cache.write_bytes(b"compiled pipelines")
        personal = graphics/"other.cache"
        personal.write_bytes(b"personal")
        shared = self.root/".cache"/"mesa_shader_cache_db"
        shared.mkdir(parents=True)
        (shared/"index").write_bytes(b"shared")
        self.uninstall(erase=True)
        self.assertFalse(cache.exists())
        self.assertEqual(personal.read_bytes(), b"personal")
        self.assertEqual((shared/"index").read_bytes(), b"shared")

    def test_unrelated_user_files_survive_both_removals(self):
        self.installation()
        personal = (self.home/"notes.txt", self.game/"my-file",
                    self.player/"world-race-personal.cfg", self.player/"Graphics26"/"drawing.png")
        for file in personal:
            file.write_bytes(b"keep")
        self.uninstall(erase=True)
        self.assertFalse(self.target.exists())
        self.assertFalse((self.player/"world-race-options.cfg").exists())
        self.assertFalse((self.home/"active").exists())
        for file in personal:
            self.assertEqual(file.read_bytes(), b"keep")

    def test_running_game_and_linked_cache_stop_removal_before_any_changes(self):
        self.installation()
        with self.assertRaises(removal.GameRunning):
            self.uninstall(erase=True, running=True)
        link = self.player/"Graphics26"/"shader_cache"/"external"
        link.symlink_to(self.download)
        with self.assertRaises(ValueError):
            self.uninstall(erase=True)
        for file in (*self.entries, self.download, self.target, self.home/"active",
                     self.player/"world-race-options.cfg", self.game/removal.FILES[0]):
            self.assertTrue(file.is_file())

    def test_missing_game_does_not_remove_profile(self):
        removal.save_language(self.home, b"de")
        self.uninstall(erase=True)
        self.assertEqual(removal.language_path(self.home).read_bytes(), b"de")

    def test_read_only_menu_blocks_removal_before_touching_saves(self):
        self.installation()
        original = os.access
        with patch.object(os, "access", side_effect=lambda p, m: p != self.apps and original(p, m)):
            with self.assertRaises(PermissionError):
                self.uninstall(erase=True)
        self.assertTrue((self.player/"world-race-options.cfg").exists())
        self.assertTrue((self.home/"active").exists())
        self.assertTrue(self.target.exists())

    def test_xdg_locations(self):
        for value in ("", "relative/path"):
            with patch.dict(os.environ, XDG_DATA_HOME=value, HOME=str(self.root)):
                self.assertEqual(desktop.data_home(), self.root/".local/share")
        with patch.dict(os.environ, XDG_DATA_HOME=str(self.home.parent)):
            self.assertEqual(desktop.data_home(), self.home.parent)

    def test_install_update_and_remove_from_installed_copy(self):
        snapshot = self.register()
        self.assertEqual(snapshot[0], self.target)
        self.assertEqual(updater.check_target(snapshot), self.target)
        self.assertEqual(self.target.read_bytes(), self.download.read_bytes())
        self.download.unlink()
        self.assertIn(updater.VERSION, subprocess.check_output(
            [sys.executable, "-I", self.target, "--version"], text=True))
        self.assertEqual((self.home/desktop.ICON).read_bytes(), desktop.logo())
        original = [e.stat().st_ino for e in self.entries]
        self.source = snapshot
        self.register()
        self.assertEqual(original, [e.stat().st_ino for e in self.entries])
        game, launcher = (e.read_text() for e in self.entries)
        self.assertIn(str(self.game/"WorldRace.x86_64"), game)
        self.assertNotIn(".pyz", game)
        self.assertIn(str(self.target), launcher)
        self.assertNotIn(str(self.download), launcher)
        self.assertIn("Terminal=false", launcher)
        self.game = self.home/("game-" + "b"*64)
        self.game.mkdir()
        self.entries[1].unlink()
        self.register()
        self.assertIn(str(self.game), self.entries[0].read_text())
        self.assertTrue(self.entries[1].exists())
        (self.home/"language").write_text("de")
        self.remove_entries()
        self.assertFalse(any(f.exists() for f in [self.target, *self.entries, self.home/desktop.ICON]))
        self.assertEqual((self.home/"language").read_text(), "de")
        self.assertFalse(self.notes)

    def test_source_checkout_and_missing_game(self):
        self.assertIsNone(desktop.register(self.home, self.game, None, self.notes.append))
        self.assertEqual(desktop.register(self.home, None, self.source, self.notes.append), self.source)
        self.assertFalse(self.apps.exists())
        self.assertFalse(self.target.exists())

    def test_unrelated_files_and_edited_shortcut_are_preserved(self):
        self.apps.mkdir()
        first, second = self.entries
        first.write_text("[Desktop Entry]\nName=Personal\n")
        self.register()
        self.assertTrue(self.notes)
        second.write_text(second.read_text() + "Hidden=true\n")
        self.register()
        other = self.apps/"example.desktop"
        other.write_text("Another app")
        self.remove_entries()
        self.assertIn("Personal", first.read_text())
        self.assertIn("Hidden=true", second.read_text())
        self.assertEqual(other.read_text(), "Another app")
        self.assertTrue(self.download.is_file())

    def test_an_unrelated_launcher_or_a_link_is_not_replaced_or_deleted(self):
        original = self.root/"personal"
        original.write_bytes(b"untouched")
        for kind in ("file", "link", "hardlink"):
            with self.subTest(kind=kind):
                self.notes.clear()
                if kind == "file":
                    self.target.write_bytes(b"unrelated")
                elif kind == "link":
                    self.target.symlink_to(original)
                else:
                    os.link(original, self.target)
                initial = self.target.read_bytes()
                self.register()
                self.remove_entries()
                self.assertTrue(self.notes)
                self.assertEqual(self.target.read_bytes(), initial)
                self.assertEqual(original.read_bytes(), b"untouched")
                self.target.unlink()

    def test_read_only_menu_does_not_prevent_copying_launcher(self):
        self.apps.write_text("An existing file")
        self.assertEqual(self.register()[0], self.target)
        self.assertTrue(self.notes)
        self.assertEqual(self.target.read_bytes(), self.download.read_bytes())
        self.assertEqual(self.apps.read_text(), "An existing file")

    def test_changed_download_is_not_installed(self):
        self.download.write_bytes(b"modified")
        self.register()
        self.assertTrue(self.notes)
        self.assertFalse(self.target.exists())

    def test_old_download_cannot_roll_back_launcher(self):
        self.register()
        old = self.target.read_bytes()
        new = self.download.read_bytes()
        self.download.write_bytes(new + b"\n")
        self.source = self.download, self.download.lstat()
        with patch.object(updater, "VERSION", "0.1.0"):
            self.register()
        self.assertEqual(self.target.read_bytes(), old)

    def test_one_directory_per_game_version(self):
        # A failed game update cannot repoint the desktop menu to partial data.
        self.register()
        previous = self.entries[0].read_bytes()
        with patch.object(linux, "install", side_effect=ValueError("Invalid game download")):
            with self.assertRaises(ValueError):
                linux.action(self.home, "install", b"broken")
        self.assertEqual(self.entries[0].read_bytes(), previous)

    @unittest.skipUnless(shutil.which("desktop-file-validate") and shutil.which("gio"),
                         "Install desktop-file-utils and GLib to exercise the menu")
    def test_application_menu_launches_the_native_game(self):
        self.home = self.root/'Tests $HOME & 95%= "ß"'/"world-race"
        self.game = self.home/"game-folder"
        self.game.mkdir(parents=True)
        exe = self.game/"WorldRace.x86_64"
        exe.write_text('#!/bin/sh\nprintf "%s" "$(readlink -f "$0")" > "$WR_TEST_OUTPUT"\n')
        exe.chmod(stat.S_IRWXU)
        self.register()
        self.assertFalse(self.notes)
        folder = self.home.parent/"applications"
        for entry in folder.glob("*.desktop"):
            subprocess.run(["desktop-file-validate", entry], check=True)
        result = self.root/"output"
        env = dict(os.environ, WR_TEST_OUTPUT=str(result), XDG_DATA_HOME=str(self.home.parent))
        subprocess.run(["gio", "launch", folder/desktop.GAME_ENTRY], env=env, check=True, timeout=15)
        for _ in range(100):
            if result.is_file() and result.stat().st_size:
                break
            time.sleep(.025)
        self.assertEqual(result.read_text(), str(exe))


if __name__ == "__main__":
    unittest.main()
