"""Map Godot 4.8 PCK resources to existing download blocks without rewriting the pack."""
import bisect
import hashlib
import struct
import tempfile


def directory(path):
    """Only plain external GDPC v4 packs are supported. Refuse unknown layouts."""
    with path.open("rb") as stream:
        magic, version, major, minor, patch, flags, base, index = struct.unpack("<4s5IQQ", stream.read(40))
        if (magic, version, flags) != (b"GDPC", 4, 2) or not 40 <= base <= index < path.stat().st_size:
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


def equal_bytes(src, dst, size):
    while size:
        take = min(size, 1024**2)
        if src.read(take) != dst.read(take):
            return False
        size -= take
    return True


class Layout:
    """Map unchanged resources by name and content, regardless of export order."""

    def __init__(self, windows, linux):
        original, target = directory(windows), directory(linux)
        self.windows, self.linux = windows, linux
        self.matches = []
        self.gaps = []
        cursor = literal = 0
        with windows.open("rb") as src, linux.open("rb") as dst:
            for name in sorted(target, key=lambda n: target[n][0]):
                start, size, fingerprint = target[name]
                old = original.get(name)
                if not size or not old or old[1:] != (size, fingerprint):
                    continue
                src.seek(old[0])
                dst.seek(start)
                if not equal_bytes(src, dst, size):
                    continue
                if start < cursor:
                    raise ValueError("Overlapping PCK resources")
                if cursor < start:
                    self.gaps.append((literal, cursor, start - cursor))
                    literal += start - cursor
                self.matches.append((old[0], start, size))
                cursor = start + size
            self.gaps.append((literal, cursor, linux.stat().st_size - cursor))
        self.matches.sort()
        self.ends = [start + length for start, _, length in self.matches]

    def shared(self, offset, length):
        i = bisect.bisect_right(self.ends, offset)
        return i < len(self.matches) and self.matches[i][0] < offset + length

    @staticmethod
    def scatter(blocks, ranges):
        """For each compressed block, record source offset, target offset, byte count."""
        index, end = 0, 0
        for block in blocks:
            start, end = end, end + block["length"]
            writes = []
            while index < len(ranges):
                src, dst, size = ranges[index]
                if src >= end:
                    break
                left, right = max(src, start), min(src + size, end)
                if right > left:
                    writes.append([left - start, dst + left - src, right - left])
                if src + size > end:
                    break
                index += 1
            if writes:
                yield block, writes
        if index != len(ranges):
            raise ValueError("Incomplete block coverage")

    def blocks(self, windows_record, store, chunks, pool, compress, output):
        with self.windows.open("rb") as src:
            if hashlib.file_digest(src, "sha256").hexdigest() != windows_record["sha"]:
                raise ValueError("The reference PCK does not match the signed Windows release")
        for piece, writes in self.scatter(windows_record["blocks"], self.matches):
            yield dict(store(piece["sha"], piece["length"], None), writes=writes)
        # Only platform-specific resources, small alignment gaps, the header
        # and directory need new storage. Preserve every byte of the native PCK.
        with tempfile.TemporaryFile(dir=output) as literals, self.linux.open("rb") as src:
            for _, offset, size in self.gaps:
                src.seek(offset)
                while size:
                    chunk = src.read(min(size, 1024**2))
                    if not chunk:
                        raise ValueError("Truncated Linux PCK")
                    literals.write(chunk)
                    size -= len(chunk)
            literals.seek(0)
            pieces = (store(hashlib.sha256(part).hexdigest(), len(part), pool.submit(compress, part))
                      for part in chunks(literals))
            for piece, writes in self.scatter(pieces, self.gaps):
                yield dict(piece, writes=writes)
