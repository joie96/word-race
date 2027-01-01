"""Verify the Godot runtime and the embedded World Race Windows icons.

The Windows exporter writes the icon, version and manifest into .rsrc.
Its size can move later sections in the file. Compare their actual contents
with the selected engine template, independently of these offsets.
"""
import argparse
from hashlib import sha256
from pathlib import Path
from struct import unpack_from


def sections(path):
    with path.open("rb") as f:
        f.seek(60)
        f.seek(unpack_from("<I", f.read(4))[0])
        header = f.read(24)
        if header[:4] != b"PE\0\0" or unpack_from("<H", header, 4)[0] != 0x8664:
            raise ValueError(f"{path.name} is not a Windows x64 export")
        count = unpack_from("<H", header, 6)[0]
        f.seek(unpack_from("<H", header, 20)[0], 1)
        table = f.read(count * 40)
        for i in range(count):
            name, size, _, length, offset, flags = unpack_from("<8sIIII12xI", table, 40 * i)
            f.seek(offset)
            data = f.read(length)
            if len(data) != length:
                raise ValueError(f"Incomplete section in {path.name}")
            yield name.rstrip(b"\0").decode("ascii"), size, flags, data


def inspect(path):
    engine, resources = [], b""
    for name, size, flags, data in sections(path):
        if name == ".rsrc":
            resources = data
        else:
            engine.append((name, size, flags, sha256(data).digest()))
    if not resources or not any(name == ".text" for name, *_ in engine):
        raise ValueError(f"Missing runtime sections in {path.name}")
    return engine, resources


def verify(template, runtime, icon):
    engine, _ = inspect(template)
    exported, resources = inspect(runtime)
    if exported != engine:
        raise ValueError("Non-resource section differs from the selected Godot template")
    # Godot 4.8 copies these six frames from an ICO. The standalone icon
    # additionally supplies intermediate sizes for fractional desktop scaling.
    required = {16, 32, 48, 64, 128, 256}
    source = icon.read_bytes()
    reserved, kind, count = unpack_from("<HHH", source)
    if reserved or kind != 1:
        raise ValueError(f"Invalid ICO header in {icon.name}")
    for i in range(count):
        w, h, depth, size, start = unpack_from("<BB4xHII", source, 6 + 16 * i)
        pixels = source[start:start + size]
        if w != h or depth != 32 or not size or len(pixels) != size:
            raise ValueError(f"Invalid ICO frame {i}")
        if pixels in resources:
            required.discard(w or 256)
    if required:
        raise ValueError(f"Missing World Race icon sizes in {runtime.name}: {sorted(required)}")
    print(f"Windows artwork OK, 6 embedded icon sizes and {len(engine)} unchanged engine sections")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for argument in ("template", "runtime", "icon"):
        parser.add_argument(argument, type=Path)
    verify(**vars(parser.parse_args()))
