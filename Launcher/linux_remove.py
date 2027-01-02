"""Remove a verified per-user installation, optionally including its local profile."""
import contextlib
import hashlib
import os
from pathlib import Path
import re
import stat

import linux_desktop as shortcuts
from linux_store import FILES, LEGACY_FILES, RECEIPT, atomic, installed, verify

GAME_FILES = set(FILES + LEGACY_FILES) | {RECEIPT}
LANGUAGE = "launcher-language.txt"


class GameRunning(OSError):
    pass


def profile(home):
    # The published desktop export keeps its graphics cache in Graphics26,
    # one directory below the settings shared by the game and launcher.
    return home.parent/"Godot/app_userdata/World Race"


def _safe_parents(home, directory):
    base = home.parent
    current = base
    for part in directory.relative_to(base).parts:
        if part in (".", ".."):
            raise ValueError(f"Unexpected directory: {directory}")
        current = current/part
        if current.is_symlink() or current.is_mount():
            raise ValueError(f"Refusing to follow a link or mount: {current}")


def language_path(home):
    return profile(home)/LANGUAGE


def save_language(home, value):
    path = language_path(home)
    _safe_parents(home, path.parent)
    if path.is_symlink():
        raise ValueError(f"Unexpected link: {path}")
    path.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    atomic(path, value)


def _running():
    for process in Path("/proc").glob("[0-9]*"):
        with contextlib.suppress(OSError):
            if (process.stat().st_uid == os.getuid() and
                    (process/"exe").readlink().name.removesuffix(" (deleted)") == FILES[0]):
                return True
    return False


def _writable(directory):
    if not os.access(directory, os.W_OK | os.X_OK):
        raise PermissionError(f"Cannot remove files in {directory}")


def _profile_items(home):
    # Native editor builds can use the lower-case Godot directory. Never
    # touch another project, a shared driver cache, or a link into it.
    for vendor in ("Godot", "godot"):
        folder = home.parent/vendor/"app_userdata/World Race"
        _safe_parents(home, folder)
        if not folder.exists():
            continue
        _writable(folder.parent)
        _writable(folder)
        for file in folder.iterdir():
            if (file.name == LANGUAGE or
                    re.fullmatch(r"(?:world-race-(?:options|(?:test-)?v?[\d.]+)\.cfg|"
                                 r"ghost-(?:test-)?[\d.]+-\d+\.bin)(?:\.new|\.tmp|\.bak)?", file.name)):
                yield file
            elif re.fullmatch(r"Graphics\d+", file.name):
                _safe_parents(home, file)
                _writable(file)
                for cache in file.iterdir():
                    yield from _graphics_items(home, cache)
                yield file
            else:
                yield from _graphics_items(home, file)
        yield folder


def _graphics_items(home, path):
    if path.name in ("logs", "shader_cache", "pipeline_cache"):
        yield from _cache_items(path)
    elif path.name == "vulkan":
        # Godot creates this folder even when the driver stores no pipelines.
        # Only the game's pipeline files belong to us, never the global cache.
        _safe_parents(home, path)
        if path.is_dir():
            _writable(path)
            for file in path.glob("pipelines.*.cache"):
                if not file.is_dir():
                    yield file
            yield path


def _cache_items(directory):
    if directory.is_symlink() or directory.is_mount() or not directory.is_dir():
        raise ValueError(f"Unexpected cache directory: {directory}")
    _writable(directory)
    for item in directory.iterdir():
        if item.is_dir():
            yield from _cache_items(item)
        else:
            yield item
    yield directory


def _work_files(home, active):
    # An interrupted install can leave a resumable partial download. An old
    # game folder must have its own matching signed receipt before removal.
    for folder in home.iterdir():
        if folder == active or not re.fullmatch(r"(game|pending)-[0-9a-f]{64}", folder.name):
            continue
        _safe_parents(home, folder)
        if not folder.is_dir():
            continue
        pending = folder.name.startswith("pending-")
        if not pending:
            receipt = folder/RECEIPT
            if receipt.is_symlink() or not receipt.is_file():
                continue
            raw = receipt.read_bytes()
            if "game-" + hashlib.sha256(raw).hexdigest() != folder.name:
                continue
            verify(raw)
        _writable(folder)
        for name in sorted(GAME_FILES | ({"resume"} if pending else set())):
            yield folder/name
        yield folder


def _preflight(paths):
    for path in paths:
        try:
            info = path.lstat()
        except FileNotFoundError:
            continue
        if not stat.S_ISDIR(info.st_mode) and not stat.S_ISREG(info.st_mode):
            raise ValueError(f"Unexpected link or file: {path}")


def _remove(paths):
    for path in paths:
        if path.is_symlink():
            raise ValueError(f"Unexpected link: {path}")
        if path.is_dir():
            if not any(path.iterdir()):
                path.rmdir()
        else:
            path.unlink(missing_ok=True)


def uninstall(home, notify, *, delete_profile=False):
    """Caller holds the launcher lock. Validate the removal before changing anything."""
    _safe_parents(home, home)
    active, data = installed(home)
    if not active:
        return "No game installed."
    if _running():
        raise GameRunning("Close World Race before uninstalling.")
    _safe_parents(home, active)
    _writable(home.parent)
    _writable(home)
    _writable(active)
    desktop = list(shortcuts.removal_paths(home, notify))
    for directory in {path.parent for path in desktop}:
        _writable(directory)
    player = list(_profile_items(home)) if delete_profile else []
    work = list(_work_files(home, active))
    payload = [active/file["name"] for file in data["files"]]
    payload.extend([active/RECEIPT, active, home/"active"])
    legacy = home/"language"
    _preflight([*desktop, *player, *work, *payload, legacy, home/"lock"])
    if legacy.is_file() and legacy.stat().st_size <= 8:
        code = legacy.read_bytes().strip()
        if code in (b"en", b"de"):
            if not delete_profile and not language_path(home).exists():
                save_language(home, code)
            legacy.unlink()
    _remove(work)
    _remove(desktop)
    _remove(payload)
    _remove(player)
    _remove([home/"lock", home])
    return ("Game and player profile removed." if delete_profile else
            "Game removed. Player settings and saves kept.")
