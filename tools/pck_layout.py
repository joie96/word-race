"""Split verified external Godot exports into two native games and four shared packs."""
import hashlib
import json
import shutil
import struct
import zlib

WINDOWS = "WorldRace.exe"
LINUX = "WorldRace.x86_64"
PACKS = tuple(f"WorldRace-Data-{n:02d}.pck" for n in range(1, 5))
INDEX = "shared_packs.json"
HEADER = 112
LIMIT = 2**31


def directory(path):
    """Only plain external GDPC v4 packs are supported. Refuse unknown layouts."""
    with path.open("rb") as stream:
        magic, version, major, minor, patch, flags, base, index = struct.unpack("<4s5IQQ", stream.read(40))
        if (magic, version, flags) != (b"GDPC", 4, 2) or not HEADER <= base <= index < path.stat().st_size:
            raise ValueError(f"Unsupported Godot pack: {path}")
        stream.seek(index)
        count, = struct.unpack("<I", stream.read(4))
        records = {}
        for _ in range(count):
            length, = struct.unpack("<I", stream.read(4))
            if not 0 < length <= 16384:
                raise ValueError("Invalid resource name length")
            name = stream.read(length).rstrip(b"\0").decode()
            offset, size, fingerprint, attributes = struct.unpack("<QQ16sI", stream.read(36))
            if name in records or base + offset + size > index or attributes:
                raise ValueError(f"Unsupported resource entry: {name}")
            records[name] = (base + offset, size, fingerprint)
        if stream.read(1):
            raise ValueError("Unexpected data after PCK directory")
        return records


def partition(windows, linux, win, lin):
    """Keep scripts, project settings, remaps, shader caches and OS differences native."""
    parts = [[] for _ in PACKS]
    with windows.open("rb") as src, linux.open("rb") as dst:
        for name, (start, size, fingerprint) in sorted(win.items(), key=lambda row: row[1][0]):
            if not name.startswith(("assets/", ".godot/imported/")) or "WorldRace." in name:
                continue
            other = lin.get(name)
            if not other or other[1:] != (size, fingerprint):
                continue
            # Verify actual bytes, including resources with a blank export fingerprint.
            src.seek(start)
            dst.seek(other[0])
            while size:
                n = min(size, 1024**2)
                a, b = src.read(n), dst.read(n)
                if len(a) != n or a != b:
                    raise ValueError(f"Conflicting common resource: {name}")
                size -= n
            # The bucket must not change when an unrelated texture is edited.
            key = zlib.crc32(("World Race\n" + name).encode("utf-8"))
            parts[key % len(parts)].append(name)
    return parts


def _copy_range(src, dst, start, size):
    src.seek(start)
    while size:
        block = src.read(min(size, 1024**2))
        if not block:
            raise ValueError("Truncated source PCK")
        dst.write(block)
        size -= len(block)


def write_pack(target, source, entries, names, runtime=None, companions=None):
    """Write GDPC v4 with relative offsets, plus Godot's embedded footer for the game."""
    with source.open("rb") as src, target.open("xb") as dst:
        if runtime:
            with runtime.open("rb") as executable:
                shutil.copyfileobj(executable, dst, 1024**2)
            dst.write(bytes(-dst.tell() % 8))
        start = dst.tell()
        hdr = bytearray(src.read(HEADER))
        struct.pack_into("<Q", hdr, 24, HEADER)
        dst.write(hdr)
        table = {}
        for name in sorted(names):
            pos, size, fingerprint = entries[name]
            table[name] = (dst.tell() - start - HEADER, size, fingerprint)
            _copy_range(src, dst, pos, size)
            dst.write(bytes(-dst.tell() % 16))
        if companions is not None:
            data = json.dumps(companions, separators=(",", ":"), sort_keys=True).encode()
            # Match the resource fingerprint field of Godot's GDPC directory.
            table[INDEX] = (dst.tell() - start - HEADER, len(data), hashlib.md5(data, usedforsecurity=False).digest())
            dst.write(data)
            dst.write(bytes(-dst.tell() % 16))
        index = dst.tell() - start
        directory_bytes = bytearray(struct.pack("<I", len(table)))
        for key in sorted(table):
            raw = key.encode()
            raw += bytes(-len(raw) % 4)
            directory_bytes += struct.pack("<I", len(raw)) + raw + struct.pack("<QQ16sI", *table[key], 0)
        dst.write(directory_bytes)
        if runtime:
            dst.write(struct.pack("<Q4s", dst.tell() - start, b"GDPC"))
        size = dst.tell()
        if size >= LIMIT:
            raise ValueError(f"{target.name} exceeds the GitHub asset limit")
        dst.seek(start + 32)
        dst.write(struct.pack("<Q", index))
    if runtime:
        target.chmod(0o755)
    print(f"{target.name}: {size:,} bytes, {len(table)} resources", flush=True)
    return {"size_bytes": size, "index": index, "sha256": hashlib.sha256(directory_bytes).hexdigest()}


def build(windows, linux, dest):
    """Create the exact runnable files used for both direct and managed installations."""
    notices = windows / "Licenses.txt"
    if notices.read_bytes() != (linux / notices.name).read_bytes():
        raise ValueError("The two platforms must have the same license notices")
    sources = [folder / "WorldRace.pck" for folder in (windows, linux)]
    win, lin = maps = [directory(p) for p in sources]
    for folder, runtime, header, entries in ((windows, WINDOWS, b"MZ", win),
                                             (linux, LINUX, b"\x7fELF\x02\x01", lin)):
        with (folder / runtime).open("rb") as image:
            if not image.read(64).startswith(header):
                raise ValueError(f"Wrong native game binary: {runtime}")
        if INDEX in entries or "core/start.tscn.remap" not in entries:
            raise ValueError(f"Rebuild {runtime} with the local pack entry scene")
    parts = partition(*sources, win, lin)
    common = set().union(*parts)
    if not all(parts) or sum(win[n][1] for n in common) < 0.8 * min(p.stat().st_size for p in sources):
        raise ValueError("Unexpected duplication. Check both exports before signing.")
    companions = []
    for output, names in zip(PACKS, parts, strict=True):
        info = write_pack(dest/output, sources[0], win, names)
        actual = directory(dest/output)
        if actual.keys() != set(names) or any(actual[n][1:] != win[n][1:] for n in names):
            raise ValueError(f"Invalid common PCK: {output}")
        companions.append(info)
    for src, entries, exe in zip(sources, maps, [WINDOWS, LINUX], strict=True):
        write_pack(dest/exe, src, entries, entries.keys() - common, src.parent/exe, companions)
    shutil.copyfile(notices, dest/notices.name)
