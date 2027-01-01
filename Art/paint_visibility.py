"""Bake light access on our finished vehicle meshes with Blender 4.5.

Run after the GLB exports. The closed body and wheels are occluders. Only
static painted parts get a visibility channel. Existing UVs, tyre data,
indices, geometry, material names and the authoring files stay unchanged.

blender --background --factory-startup --python Art/paint_visibility.py -- --all
"""
from argparse import ArgumentParser
import json
from pathlib import Path
import struct
import sys
import time
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

BASE = Path(__file__).resolve().parents[1]
FOLDER = BASE / "Game/assets/Vehicles"
EXCLUDED = {"Underframe", "SurfKit", "Reefline"}
SURFACES = {"Pearl enamel", "Pacific enamel", "Competition stripe", "Sunburst",
            "Machined alloy", "Satin alloy", "Surf white", "Carbon", "Titanium",
            "Race blade", "Canopy", "Smoked canopy"}
MAGIC = "wr_visibility_v1"


def read(path):
    b = path.read_bytes()
    magic, version, size, head, kind = struct.unpack_from("<4sIII4s", b)
    assert (magic, version, size, kind) == (b"glTF", 2, len(b), b"JSON")
    doc = json.loads(b[20:20+head])
    size, fmt = struct.unpack_from("<I4s", b, 20+head)
    assert fmt == b"BIN\0" and len(doc["buffers"]) == 1
    data = b[28+head:28+head+size]
    assert len(data) == size
    return doc, data


def write(path, doc, data):
    doc["buffers"][0]["byteLength"] = len(data)
    head = json.dumps(doc, ensure_ascii=False, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    header = struct.pack("<4sIII4s", b"glTF", 2, len(head)+len(data)+28, len(head), b"JSON")
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".visibility-tmp")
    temp.write_bytes(header+head+struct.pack("<I4s", len(data), b"BIN\0")+data)
    new, check = read(temp)
    assert len(check) == new["buffers"][0]["byteLength"] and new == doc
    temp.replace(path)


def array(doc, data, index):
    a = doc["accessors"][index]
    v = doc["bufferViews"][a["bufferView"]]
    size = {"VEC3": 3, "SCALAR": 1}[a["type"]]
    dtype = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    assert "byteStride" not in v and v.get("buffer", 0) == 0
    return np.frombuffer(data, dtype, a["count"]*size,
                         v.get("byteOffset", 0)+a.get("byteOffset", 0)).reshape(-1, size)


def geometry(doc, data):
    faces, xyz, targets, offsets = [], [], [], 0
    for node in doc["nodes"]:
        assert not set(node)-{"mesh", "name", "translation", "scale"}
        pos = np.array(node.get("translation", [0, 0, 0]), np.float32)
        scale = np.array(node.get("scale", [1, 1, 1]), np.float32)
        for part in doc["meshes"][node["mesh"]]["primitives"]:
            attributes = part["attributes"]
            material = doc["materials"][part["material"]]["name"]
            points = array(doc, data, attributes["POSITION"])*scale+pos
            triangles = array(doc, data, part["indices"]).reshape(-1, 3).astype(np.int32)
            if material not in {"Number tab", "Marker"}:
                xyz.append(points)
                faces.append(triangles+offsets)
                offsets += len(points)
            if material in SURFACES and "translation" not in node:
                assert "COLOR_0" not in attributes
                normals = array(doc, data, attributes["NORMAL"])/scale
                normals /= np.maximum(1e-8, np.linalg.norm(normals, axis=1, keepdims=True))
                targets.append((part, points, normals, triangles))
    tree = BVHTree.FromPolygons(np.concatenate(xyz).tolist(),
                                np.concatenate(faces).tolist(), all_triangles=True)
    return tree, targets


def visibility(tree, targets, count):
    # Same world directions on both sides of any UV seam. Cosine
    # weighting favours open space along the panel's own normal.
    index = np.arange(count*2, dtype=np.float64)+.5
    azimuth = index*2.399963229728653
    z = 1.-index/count
    r = np.sqrt(np.maximum(0., 1.-z*z))
    rays = np.column_stack((r*np.cos(azimuth), r*np.sin(azimuth), z))
    vectors = [Vector(v) for v in rays.tolist()]
    surfaces = np.vstack([np.column_stack((p, n)) for _, p, n, _ in targets])
    unique, reverse = np.unique(surfaces.round(5), axis=0, return_inverse=True)
    result = np.ones(len(unique), np.float32)
    cast = tree.ray_cast
    for j, v in enumerate(unique.tolist()):
        n = Vector(v[3:])
        p = Vector(v[:3])+n*.008
        weight = shade = 0.
        for ray in vectors:
            cosine = ray.dot(n)
            if cosine <= .02:
                continue
            weight += cosine
            distance = cast(p, ray, .55)[3]
            if distance is not None:
                # The narrow line at a seam needs more contrast than the
                # broad soft shadow behind a spoiler or inside a wheel arch.
                shade += cosine*(1.-distance/.55)**2
        result[j] = 1.-min(1., shade/max(1e-5, weight))
    values = result[reverse.reshape(-1)]
    offset = 0
    for part, vertices, normals, faces in targets:
        ao = values[offset:offset+len(vertices)]
        offset += len(vertices)
        # A short edge-aware filter removes sampling noise on fillets.
        # Avoid smearing an enclosed panel across a long, flat polygon.
        ends = faces[:, [1, 2, 0]].ravel()
        starts = faces.ravel()
        delta = vertices[starts]-vertices[ends]
        near = np.exp(-np.sum(delta*delta, axis=1)/.004)
        near *= np.maximum(0., np.sum(normals[starts]*normals[ends], axis=1))**4
        smooth = np.bincount(starts, near*ao[ends], len(ao))
        strength = np.bincount(starts, near, len(ao))
        filtered = (smooth+3.*ao)/(strength+3.)
        colors = np.full((len(ao), 4), 255, np.uint8)
        colors[:, :3] = np.rint(filtered[:, None]*255.).astype(np.uint8)
        yield part, colors


def bake(src, dst, count):
    started = time.monotonic()
    doc, data = read(src)
    if doc["asset"].get("extras", {}).get(MAGIC):
        print(src.stem, "already baked", flush=True)
        return
    tree, targets = geometry(doc, data)
    assert targets and len(data) % 4 == 0
    samples = []
    output = bytearray(data)
    for part, colors in visibility(tree, targets, count):
        samples.append(colors[:, 0])
        view = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(output),
                                   "byteLength": colors.nbytes, "target": 34962})
        part["attributes"]["COLOR_0"] = len(doc["accessors"])
        doc["accessors"].append({"bufferView": view, "componentType": 5121,
                                 "normalized": True, "count": len(colors), "type": "VEC4"})
        output.extend(colors.tobytes())
    values = np.hstack(samples)
    doc["asset"].setdefault("extras", {})[MAGIC] = count
    write(dst, doc, bytes(output))
    print(src.stem, len(values), "vertices, visibility", np.percentile(values, [5, 50, 95]).round(1),
          round(time.monotonic()-started, 2), "s", flush=True)


if __name__ == "__main__":
    parser = ArgumentParser()
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--output", type=Path, default=FOLDER)
    parser.add_argument("--rays", type=int, default=36)
    parser.add_argument("models", nargs="*")
    opts = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
    for path in sorted(FOLDER.glob("*.glb")):
        if path.stem not in EXCLUDED and (opts.all or path.stem in opts.models):
            bake(path, opts.output/path.name, opts.rays)
