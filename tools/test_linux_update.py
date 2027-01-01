"""Offline Linux self-update checks with a throwaway signing key and real zipapp."""
import base64
import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from build_linux_launcher import bundle

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"Launcher"))
import linux
import linux_store
import linux_update as update

from linux_update import read_url


class LauncherTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temp.cleanup)
        cls.root = Path(temp.name)
        cls.key = cls.root/"test.key"
        subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-out", cls.key],
                       check=True, capture_output=True)
        cls.public = subprocess.check_output(["openssl", "pkey", "-in", cls.key, "-pubout"])
        with contextlib.redirect_stdout(io.StringIO()):
            cls.image = bundle(cls.root).read_bytes()
        cls.version = update.VERSION

    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=self.root)
        self.addCleanup(temp.cleanup)
        self.target = Path(temp.name)/"World Race (1).pyz"
        self.original = b"previous launcher"
        self.target.write_bytes(self.original)
        self.snapshot = self.target, self.target.lstat()
        self.start = contextlib.ExitStack()
        self.addCleanup(self.start.close)
        self.start.enter_context(patch.object(linux_store, "resource", return_value=self.public))
        self.start.enter_context(patch.object(update, "VERSION", "1.0.0"))
        self.start.enter_context(patch.object(update, "running_copy", return_value=self.snapshot))
        self.http = self.start.enter_context(patch.object(update, "read_url"))
        self.ticket = self.sign()
        self.offer = self.version, self.ticket

    def sign(self, **overrides):
        data = {"format": 1, "component": update.COMPONENT, "version": self.version,
                "size": len(self.image), "sha": hashlib.sha256(self.image).hexdigest()}
        payload = json.dumps({**data, **overrides}).encode()
        sig = subprocess.check_output(["openssl", "dgst", "-sha256", "-sign", self.key], input=payload)
        return base64.b64encode(sig) + b"\n" + base64.b64encode(payload) + b"\n"

    def test_only_metadata_before_consent(self):
        self.http.return_value = self.ticket
        self.assertEqual(update.check(), self.offer)
        self.http.assert_called_once_with(update.CHANNEL, update.LIMIT, 8)
        self.assertEqual(self.target.read_bytes(), self.original)

    def test_terminal_requires_explicit_consent(self):
        self.http.return_value = self.ticket
        for tty, answer in ((True, ""), (True, "no"), (False, "yes")):
            with patch.object(sys.stdin, "isatty", return_value=tty), patch("builtins.input", return_value=answer):
                self.assertEqual(linux.update_in_terminal(), "Launcher unchanged.")
        self.assertEqual(self.http.call_count, 3)
        self.assertEqual(self.target.read_bytes(), self.original)

    def test_confirm_install_and_probe(self):
        self.http.side_effect = [self.ticket, self.image]
        with patch.object(sys.stdin, "isatty", return_value=True), patch("builtins.input", return_value="y"):
            self.assertIn(self.version, linux.update_in_terminal())
        self.assertEqual(self.http.call_args.args[0],
                         f"{linux_store.BASE}download/launcher-v{self.version}/{update.BINARY}")
        self.assertEqual(self.target.read_bytes(), self.image)
        self.assertEqual(list(self.target.parent.iterdir()), [self.target])
        output = subprocess.check_output([sys.executable, "-I", self.target, "--version"])
        self.assertEqual(output.strip(), f"World Race Launcher {self.version}".encode())

    def test_unchanged_or_older_version(self):
        for version in ("0.9.9", "1.0.0"):
            self.http.return_value = raw = self.sign(version=version)
            self.assertIsNone(update.check())
            with self.assertRaises(ValueError):
                update.install(self.snapshot, (version, raw))
        self.assertEqual(self.http.call_count, 2)

    def test_reject_wrong_component_invalid_fields_or_tampered_signature(self):
        bad = bytes([ord("A") if self.ticket[0] != ord("A") else ord("B")]) + self.ticket[1:]
        for raw in (bad, self.sign(component="WorldRaceLauncher"), self.sign(component="WorldRace"),
                    self.sign(version="../3"), self.sign(version="01.0.8"), self.sign(size=0),
                    self.sign(sha="broken"), self.sign(size=33*1024**2), b"x"*(update.LIMIT+1)):
            with self.assertRaises(ValueError):
                update.install(self.snapshot, (self.version, raw))
        with self.assertRaises(ValueError):
            update.install(self.snapshot, ("9.9.9", self.ticket))
        self.http.assert_not_called()

    def test_failure_leaves_original(self):
        for response in (self.image[:10], b"x"+self.image[1:], OSError("disconnected")):
            self.http.side_effect = [response]
            with self.assertRaises((ValueError, OSError)):
                update.install(self.snapshot, self.offer)
            self.assertEqual(self.target.read_bytes(), self.original)
        self.http.side_effect = [self.image, self.image]
        with self.assertRaises(ValueError):
            update.install(self.snapshot, ("9.9.9", self.sign(version="9.9.9")))
        with patch.object(os, "replace", side_effect=PermissionError("read only")), self.assertRaises(OSError):
            update.install(self.snapshot, self.offer)
        self.assertEqual(self.target.read_bytes(), self.original)
        self.assertEqual(list(self.target.parent.iterdir()), [self.target])

    def test_changed_target_and_source_checkout(self):
        with self.assertRaises(ValueError):
            update.install(None, self.offer)
        self.target.write_bytes(b"replaced while running")
        with self.assertRaises(ValueError):
            update.install(self.snapshot, self.offer)
        self.http.assert_not_called()
        self.assertEqual(self.target.read_bytes(), b"replaced while running")

    def test_reject_links(self):
        other = self.target.with_name("another.pyz")
        os.link(self.target, other)
        with self.assertRaises(ValueError):
            update.install((other, other.lstat()), self.offer)
        self.http.assert_not_called()

    def test_unsafe_response_or_oversized_download(self):
        with patch.object(update, "urlopen") as opener:
            response = opener.return_value.__enter__.return_value
            response.status = 200
            response.url = "http://example.invalid"
            with self.assertRaises(OSError):
                read_url(update.CHANNEL, 10, 1)
            response.url = "https://example.invalid"
            response.read.return_value = b"x"*11
            with self.assertRaises(ValueError):
                read_url(update.CHANNEL, 10, 1)
            response.read.assert_called_once_with(11)


if __name__ == "__main__":
    unittest.main()
