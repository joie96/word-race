"""Signed updates for the standalone Linux zipapp, independent of game updates."""
import hashlib
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tempfile
from urllib.request import Request, urlopen

from linux_store import BASE, PROJECT, MIB, authenticate, number

VERSION = "1.0.11"
BINARY = "WorldRaceLauncher-Linux.pyz"
COMPONENT = "WorldRaceLauncher-Linux"
CHANNEL = f"https://raw.githubusercontent.com/{PROJECT}/main/Launcher/Available-Linux.update"
LIMIT = 8192


def running_copy():
    # A source checkout must never be replaced with a binary.
    name = getattr(__loader__, "archive", None)
    if not name:
        return None
    path = Path(name).absolute()
    if path.suffix != ".pyz" or not path.is_file():
        return None
    return path, path.lstat()


def validate(raw):
    record = authenticate(raw, LIMIT)
    if (not isinstance(record, dict) or record.get("component") != COMPONENT or
            record.get("format") != 1 or type(record.get("size")) is not int or
            not 1024 <= record["size"] <= 32*MIB or
            not isinstance(record.get("sha"), str) or not re.fullmatch("[0-9a-f]{64}", record["sha"]) or
            not isinstance(record.get("version"), str) or
            ".".join(map(str, number(record["version"]))) != record["version"]):
        raise ValueError("Invalid Linux launcher update")
    return record


def read_url(url, limit, timeout):
    request = Request(url, headers={"Cache-Control": "no-cache", "Accept-Encoding": "identity"})
    with urlopen(request, timeout=timeout) as response:
        if not response.url.startswith("https://") or response.status != 200:
            raise OSError("Invalid launcher download response")
        raw = response.read(limit+1)
        if len(raw) > limit:
            raise ValueError("Oversized launcher download")
        return raw


def check():
    raw = read_url(CHANNEL, LIMIT, 8)
    version = validate(raw)["version"]
    if number(version) > number(VERSION):
        return version, raw
    return None


def check_target(snapshot):
    if snapshot is None:
        raise ValueError("Run the downloaded .pyz to update the launcher")
    path, original = snapshot
    now = path.lstat()
    if (not stat.S_ISREG(now.st_mode) or now.st_nlink != 1 or
            not os.path.samestat(original, now) or now.st_mtime_ns != original.st_mtime_ns or
            now.st_size != original.st_size or now.st_ctime_ns != original.st_ctime_ns):
        raise ValueError("The launcher file changed or is a link. Reopen the original .pyz.")
    if ((hasattr(os, "getuid") and now.st_uid != os.getuid()) or
            not os.access(path.parent, os.W_OK) or not os.access(path, os.W_OK)):
        raise PermissionError("Keep the launcher in a writable folder owned by your account.")
    return path


def install(snapshot, offer):
    """Call only after confirming the exact version shown in the UI or terminal."""
    path = check_target(snapshot)
    version, raw = offer
    record = validate(raw)
    if version != record["version"] or number(version) <= number(VERSION):
        raise ValueError("Expected the newer version you selected")
    url = f"{BASE}download/launcher-v{version}/{BINARY}"
    payload = read_url(url, record["size"], 45)
    if len(payload) != record["size"] or hashlib.sha256(payload).hexdigest() != record["sha"]:
        raise ValueError("Launcher checksum mismatch")

    # Stage next to the original for atomic replacement. Test the signed new
    # program before switching, without taking the running instance's game lock.
    with tempfile.TemporaryDirectory(dir=path.parent, prefix=".world-race-") as directory:
        staged = Path(directory)/BINARY
        with staged.open("xb") as stream:
            stream.write(payload)
            stream.flush()
            os.fsync(stream.fileno())
        staged.chmod(snapshot[1].st_mode & 0o777)
        probe = subprocess.run([sys.executable, "-I", str(staged), "--version"],
                               capture_output=True, timeout=12)
        if probe.returncode or probe.stdout.strip() != f"World Race Launcher {version}".encode():
            raise ValueError("The new launcher could not start. Your previous version is unchanged.")
        check_target(snapshot)
        os.replace(staged, path)
    return path
