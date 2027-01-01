"""Shadow-only meshes for the sun. Run in Blender after building the fleet.

Read the production meshes, keep the outline of each model and collapse
fine details below the sun shadow's physical resolution. Each wheel has
its own local shape so it can still steer, roll and follow the suspension.
This file never writes to the original car assets or driving data.
"""
from pathlib import Path
import json
import re
import struct
import bpy
import bmesh
import numpy as np


GAME=Path(__file__).resolve().parents[2]/"Game"
VEHICLES=GAME/"assets"/"Vehicles"
OUT=GAME/"assets"/"Scenery"/"Detail"/"Shadows.glb"
WHEELS={"FrontLeft","FrontRight","RearLeft","RearRight"}


def source(path):
    with path.open("rb") as file:
        magic,version,size=struct.unpack("<4sII",file.read(12))
        assert magic==b"glTF" and version==2 and size==path.stat().st_size
        size,fmt=struct.unpack("<I4s",file.read(8))
        assert fmt==b"JSON"
        doc=json.loads(file.read(size))
        size,fmt=struct.unpack("<I4s",file.read(8))
        assert fmt==b"BIN\0"
        data=file.read(size)

    def array(index):
        a=doc["accessors"][index]
        view=doc["bufferViews"][a["bufferView"]]
        n={"SCALAR":1,"VEC3":3}[a["type"]]
        dtype=np.dtype({5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]])
        return np.ndarray((a["count"],n),dtype=dtype,buffer=data,
            offset=a.get("byteOffset",0)+view.get("byteOffset",0),
            strides=(view.get("byteStride",n*dtype.itemsize),dtype.itemsize))

    groups={k:([],[]) for k in ["Chassis",*sorted(WHEELS)]}
    for node in doc["nodes"]:
        assert not any(node.get(k) for k in ["children","rotation","matrix"])
        if "mesh" not in node: continue
        key=node["name"] if node["name"] in WHEELS else "Chassis"
        points,indices=groups[key]
        for piece in doc["meshes"][node["mesh"]]["primitives"]:
            p=array(piece["attributes"]["POSITION"])
            if key=="Chassis":
                p=p*np.asarray(node.get("scale",[1.,1.,1.]))+np.asarray(node.get("translation",[0.,0.,0.]))
            faces=array(piece["indices"]).reshape(-1,3).astype(int)
            indices.append(faces+sum(len(v) for v in points))
            points.append(p)
    for key,(points,indices) in groups.items():
        p,t=np.vstack(points),np.vstack(indices)
        yield key,p[:,[0,2,1]]*np.array([1.,-1.,1.]),t


def shell(name,kind,p,t):
    # Weld the UV and paint seams so adjacent panels remain watertight.
    # The scale is in metres. Only vertices closer than .25 mm are joined.
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(p.tolist(),[],t.tolist(),shade_flat=False)
    mesh.update()
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00025)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context="VERTS")
    bm.to_mesh(mesh)
    bm.free()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    modifier=obj.modifiers.new("Sun outline","DECIMATE")
    # Keep vents, headrests, exhausts and raised spoilers. The stencil
    # here is much finer than the projected texels of a 4096 sun atlas.
    keep=max(9600,len(t)*.142) if kind=="Chassis" else max(672,len(t)*.104)
    modifier.ratio=min(1.,keep/max(1,len(mesh.polygons)))
    modifier.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    mesh=obj.data
    mesh.validate(clean_customdata=True)
    mesh.update(calc_edges=True,calc_edges_loose=True)
    assert not mesh.validate(),name
    positions=np.empty(len(mesh.vertices)*3,np.float32)
    mesh.vertices.foreach_get("co",positions)
    positions=positions.reshape(-1,3)
    delta=np.abs(np.array([p.min(0),p.max(0)])-np.array([positions.min(0),positions.max(0)]))
    if delta.max()>.062:
        raise ValueError(f"{name} outside tolerance {delta.max():.4f}")
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles),delta.max()


def build():
    bpy.ops.object.select_all(action="DESELECT")
    fleet=(GAME/"race"/"fleet.gd").read_text(encoding="utf-8")
    keys=sorted(set(re.findall(r'"(\w+)"',fleet.split("const FILES := [")[1].split("]")[0])))
    total,casts=0,0
    worst=0.
    for model in keys:
        previous=0
        count=0
        for key,p,t in source(VEHICLES/(model+".glb")):
            n,err=shell(model+key,key,p,t)
            count+=n
            previous+=len(t)
            worst=max(worst,err)
        total+=previous
        casts+=count
        print("CAST",model,previous,count,flush=True)
    result=bpy.ops.export_scene.gltf(filepath=str(OUT),
        export_format='GLB',use_selection=True,export_yup=True,export_apply=True,
        export_texcoords=False,export_normals=False,export_tangents=False,
        export_materials='NONE',export_animations=False,export_cameras=False,export_lights=False)
    assert "FINISHED" in result
    print("CASTS",len(keys),"shapes",total,"to",casts,"max outside difference",worst,flush=True)


if __name__=="__main__":
    build()
