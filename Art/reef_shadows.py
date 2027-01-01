"""Bake the seabed's contact shadows after the final placement pass.

Only the existing WRS2 sky exposure channel is replaced. Rebuild the base
exposure from the road and scenery each time so repeated runs do not stack.
Run with --write to update the two ocean levels, or without it to verify.
"""
import argparse
import json
import struct
import numpy as np
from grounding import Landscape
from Environment.mesh_table import ASSETS, MeshTable

SCENERY = ASSETS / "Scenery"
# Effective shadow radius in metres at unit scale.
ROOTS = {"Reef": 1.65, "ChimneySponge": 4.65, "Tangles": 2.7, "FanCoral": 2.25}


def read(path, tag):
    blob = path.read_bytes()
    if blob[:4] != tag:
        raise ValueError(f"Unknown format in {path}")
    end = 8 + struct.unpack_from("<I", blob, 4)[0]
    return json.loads(blob[8:end]), blob, end


def instances(header, data, offset, table):
    poses = {}
    for family, spec in header[table].items():
        count = spec[0] if table == "models" else spec
        poses[family] = np.frombuffer(data, "<f4", count * 12, offset).reshape(count, 4, 3)
        offset += count * 48
    return poses, offset


def contact(land, size, groups, detail):
    # Work in texels of the existing ambient map, including the shared
    # last row and column. Exclude growth attached to roofs and cliffs.
    pixel = land.step * (land.n-1) / (size-1)
    shade = np.zeros((size, size), dtype=np.float32)
    for name, radius in ROOTS.items():
        poses = groups[name] if name in groups else detail[name]
        for mat in poses:
            pos = mat[3]
            xz = pos[[0, 2]]
            scale = np.linalg.norm(mat[0])
            if abs(pos[1] - land.heights(xz)) > 3.8 * scale:
                continue
            x, y = (xz-land.corner) / pixel
            r = max(.86, radius * scale / pixel)
            reach = 2.35*r
            left, right = max(0, int(x-reach)), min(size, int(x+reach)+1)
            top, bottom = max(0, int(y-reach)), min(size, int(y+reach)+1)
            if right <= left or bottom <= top:
                continue
            row, col = np.ogrid[top:bottom, left:right]
            d2 = ((col-x)**2 + (row-y)**2) / (r*r)
            shade[top:bottom, left:right] += .93*np.exp(-d2*.91)

    # Each limestone cluster has seven irregular columns. Project just
    # the part that meets the local terrain, even on a steep bank.
    verts, _ = MeshTable(SCENERY / "Detail/Pelagic.glb").geometry("ReefPlinth")
    stone = np.zeros_like(shade)
    for mat in detail["ReefPlinth"]:
        p = verts @ mat[:3] + mat[3]
        xz = p[:, [0, 2]]
        height = p[:, 1] - land.heights(xz)
        x, y = np.rint((xz-land.corner) / pixel).astype(int).T
        valid = (x>=0) & (x<size) & (y>=0) & (y<size)
        np.maximum.at(stone, (y[valid], x[valid]), np.exp(-.044*height[valid]**2))
    for axis in (0, 1):
        # No wraparound on the outside of the heightfield.
        pad = np.pad(stone, [(2, 2) if i == axis else (0, 0) for i in range(2)])
        stone = sum(w*np.take(pad, np.arange(size)+i, axis=axis)
                    for i, w in enumerate((1, 4, 6, 4, 1))) / 16.
    return .29 + .71*np.exp(-shade-1.87*stone)


def bake(key, write):
    path = SCENERY / (key+".scape")
    scene, blob, start = read(path, b"WRS2")
    groups, offset = instances(scene, blob, start, "table")
    land = Landscape(scene, np.frombuffer(blob, "<f4", offset=start))
    info, raw, head = read(SCENERY / "Detail" / (key+".decor"), b"WRD1")
    detail, end = instances(info, raw, head, "models")
    assert info["course"] == key and end == len(raw)
    roads, raw, head = read(ASSETS / "roads" / (key+".road"), b"WRG2")
    frames = np.frombuffer(raw, "<f4", offset=head).reshape(-1,15).astype(float)
    paths = []
    pos = 0
    for link in roads["links"]:
        end = pos+link["count"]
        if not link["air"]:
            paths.append(frames[pos:end:6, :3])
        pos = end
    assert pos == len(frames)
    size, base = land.bake(groups, paths)
    stop = offset + size*size
    assert size == scene["occlusion"] and stop + (-size*size)%4 + land.ground.nbytes == len(blob)
    sky = np.frombuffer(base, np.uint8).reshape(size, size)
    after = np.rint(np.maximum(33., sky * contact(land, size, groups, detail))).astype("u1")
    before = np.frombuffer(blob, np.uint8, size*size, offset).reshape(size, size)
    # Float32 rounding during the original scene export can move an
    # isolated texel by one grey level. Preserve those texels on disk.
    diff = np.abs(before.astype(np.int16)-after)
    changed = np.count_nonzero(diff > 1)
    after[diff <= 1] = before[diff <= 1]
    print(key, "pixels to update", changed, "shaded by the reef", np.count_nonzero(after < sky))
    if write and changed:
        updated = blob[:offset] + after.tobytes() + blob[stop:]
        tmp = path.with_suffix(".scape.tmp")
        with tmp.open("xb") as f:
            f.write(updated)
        tmp.replace(path)
    return changed


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    mismatches = sum(bake(key, args.write) for key in ("sc2", "sc1"))
    if mismatches and not args.write:
        raise SystemExit("Seabed shadows need updating")
