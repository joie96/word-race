"""Read the triangulated single-material GLBs exported by the art tools.

Blender's collision checks and the offline placement pass both use the same
source vertices, in the engine's coordinate system (Y up, forward along -Z).
"""
from pathlib import Path
import json
import struct
import numpy as np

ASSETS=Path(__file__).resolve().parents[2]/"Game/assets"


class MeshTable:
    def __init__(self,filename=ASSETS/"Scenery/Worlds.glb"):
        self.filename=filename
        with self.filename.open("rb") as f:
            assert f.read(4)==b"glTF"
            f.seek(12)
            n,tag=struct.unpack("<I4s",f.read(8))
            assert tag==b"JSON"
            data=json.loads(f.read(n))
            self.start=f.tell()+8
        self.shapes={node["name"]:data["meshes"][node["mesh"]]["primitives"][0]
                     for node in data["nodes"] if "mesh" in node}
        self.buffers=data["bufferViews"]
        self.arrays=data["accessors"]

    def table(self,i):
        acc=self.arrays[i]
        view=self.buffers[acc["bufferView"]]
        dtype={5123:'<u2',5125:'<u4',5126:'<f4'}[acc["componentType"]]
        assert "byteStride" not in view
        start=self.start+view.get("byteOffset",0)+acc.get("byteOffset",0)
        size={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[acc["type"]]
        count=acc["count"]*size
        # Positions and triangle indices both come in triples.
        return np.fromfile(self.filename,dtype=dtype,offset=start,count=count).reshape(-1,3 if size==1 else size)

    def geometry(self,name):
        shape=self.shapes[name]
        return self.table(shape["attributes"]["POSITION"]),self.table(shape["indices"])

    def box(self,name):
        acc=self.arrays[self.shapes[name]["attributes"]["POSITION"]]
        return np.asarray([acc["min"],acc["max"]])
