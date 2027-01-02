"""Per-user launcher copy and desktop entries for the installed Linux game."""
import hashlib
import os
from pathlib import Path
import re
import stat
import sys
import zipfile

from linux_store import FILES, MIB, atomic, number, resource
import linux_update as updater

ICON = "WorldRace.png"
GAME_ENTRY = "io.github.joie96.WorldRace.desktop"
LAUNCHER_ENTRY = "io.github.joie96.WorldRace.Launcher.desktop"
MARK = b"X-WorldRace-Managed="


def data_home():
    configured = Path(os.environ.get("XDG_DATA_HOME", ""))
    return configured if configured.is_absolute() else Path.home()/".local/share"


def logo():
    if hasattr(__loader__, "archive"):
        return resource(ICON)
    return (Path(__file__).resolve().parents[1]/"Artwork/Logos/WR-256.png").read_bytes()


def _value(path):
    value = os.fspath(path)
    if not os.path.isabs(value) or any(ord(char) < 32 for char in value):
        raise ValueError("Invalid application path")
    return value.replace("\\", "\\\\")


def _argument(path):
    # The desktop file parser removes one layer of backslash escaping before
    # decoding Exec. No shell is involved, and a literal percent uses %%.
    value = _value(path).replace("\\", "\\\\").replace("%", "%%")
    for special in ('"', '$', chr(96)):
        value = value.replace(special, '\\\\' + special)
    return '"' + value + '"'


def _entry(home, game, launcher):
    working = ""
    if launcher:
        name = "World Race Launcher"
        description = "Install, update or repair World Race"
        german = "World Race installieren, aktualisieren oder reparieren"
        command = f"{_argument(sys.executable)} -I {_argument(home/updater.BINARY)}"
    else:
        name = "World Race"
        description = "Play World Race"
        german = "World Race spielen"
        # GIO checks the executable before expanding %% and desktop file
        # executable names cannot contain '='. Keep unusual paths in Path.
        if "%" in str(game) or "=" in str(game):
            working = f"Path={_value(game)}\n"
            command = "/usr/bin/env -- ./" + FILES[0]
        else:
            command = _argument(game/FILES[0])
    body = (f"[Desktop Entry]\nType=Application\nName={name}\n"
            f"Comment={description}\nComment[de]={german}\n"
            f"{working}Exec={command}\nIcon={_value(home/ICON)}\n"
            "Terminal=false\nCategories=Game;ArcadeGame;\n").encode()
    return body + MARK + hashlib.sha256(body).hexdigest().encode() + b"\n"


def _owned_entry(data):
    body, sep, checksum = data.rpartition(MARK)
    return bool(sep and body.startswith(b"[Desktop Entry]\n") and
                checksum == hashlib.sha256(body).hexdigest().encode() + b"\n")


def _contents(path, maximum):
    try:
        info = path.lstat()
    except FileNotFoundError:
        return None
    if not stat.S_ISREG(info.st_mode) or info.st_size > maximum or info.st_nlink != 1:
        raise ValueError(f"Unexpected file or link: {path}")
    return path.read_bytes()


def _launcher_version(path):
    # Recognize the installed zipapp without executing an unknown local file.
    try:
        with zipfile.ZipFile(path) as archive:
            for name in ("Repository.txt", "UpdateKey.pem", "linux_update.py"):
                if archive.getinfo(name).file_size > 128*1024:
                    return None
            if (archive.read("Repository.txt") != resource("Repository.txt") or
                    archive.read("UpdateKey.pem") != resource("UpdateKey.pem")):
                return None
            match = re.search(rb'^VERSION = "([0-9.]+)"', archive.read("linux_update.py"), re.M)
            return number(match[1].decode()) if match else None
    except (KeyError, ValueError, zipfile.BadZipFile):
        return None


def _copy(home, snapshot):
    source, before = snapshot
    target = home/updater.BINARY
    data = _contents(source, 32*MIB)
    after = source.lstat()
    if (data is None or len(data) != before.st_size or not os.path.samestat(before, after) or
            before.st_mtime_ns != after.st_mtime_ns or before.st_ctime_ns != after.st_ctime_ns):
        raise ValueError("The launcher changed during installation")
    if target != source:
        present = _contents(target, 32*MIB)
        if present is not None and data != present:
            version = _launcher_version(target)
            if version is None:
                raise ValueError(f"Another file occupies {target}")
            if version > number(updater.VERSION):
                return snapshot  # A previous download must never replace a newer copy.
        if data != present:
            atomic(target, data)
    return target, target.lstat()


def register(home, game, snapshot, warn):
    """Refresh after install, repair, update or first launch with an existing game."""
    if not game or not snapshot:
        return snapshot
    try:
        snapshot = _copy(home, snapshot)
        icon = home/ICON
        image = logo()
        existing = _contents(icon, MIB)
        if existing is None:
            atomic(icon, image)
        elif existing != image:
            raise ValueError(f"Another file occupies {icon}")
        folder = home.parent/"applications"
        if folder.is_symlink():
            raise ValueError(f"Unexpected link: {folder}")
        folder.mkdir(parents=True, exist_ok=True)
        for name in (GAME_ENTRY, LAUNCHER_ENTRY):
            path = folder/name
            entry = _entry(home, game, name == LAUNCHER_ENTRY)
            present = _contents(path, 64*1024)
            if present is not None and not _owned_entry(present):
                warn(f"Keeping a custom menu entry: {path}")
            elif present != entry:
                atomic(path, entry)
    except (OSError, ValueError) as exc:
        # A read-only desktop menu must never invalidate a verified game.
        warn(str(exc))
    return snapshot


def removal_paths(home, warn):
    """Identify files we created, without touching downloads or custom entries."""
    icon = logo()
    folder = home.parent/"applications"
    paths = (folder/GAME_ENTRY, folder/LAUNCHER_ENTRY, home/ICON, home/updater.BINARY)
    for path in paths:
        if path.parent == folder and folder.is_symlink():
            warn(f"Keeping a linked menu directory: {folder}")
            continue
        try:
            data = _contents(path, 32*MIB if path.name == updater.BINARY else MIB)
            if data is None:
                continue
            if path.name == updater.BINARY:
                owned = _launcher_version(path) is not None
            elif path.name == ICON:
                owned = data == icon
            else:
                owned = _owned_entry(data)
            if owned:
                yield path
        except (NotADirectoryError, ValueError) as exc:
            warn(str(exc))
