"""Model preparation for small, close-up parts of the scenery.

Run Blender as in atelier.py, but point --python at this module. The input
glTFs are CC0. Their image references point to the exact maps shipped in the
game, so the source archive does not contain a second copy of the pixels.
Only positions, normals, triangles and the authored UVs enter the mesh
library. Each circuit chooses its own colours and paint response at runtime.
"""
from pathlib import Path
import math
import sys
import json
from collections import defaultdict
import bpy
import numpy as np
from mathutils import Quaternion

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from setting import Setting, OUT, COURSES, ASSETS
import workshop, atelier

MODEL={}
VARIANTS=[]
COATS={}
LIB="Collection"
SOURCE=HERE/"Models"


class Source:
    def __init__(self,name):
        self.name=name
        self.doc=json.loads((SOURCE/(name+".gltf")).read_bytes())
        assert len(self.doc["buffers"])==1
        self.buf=(SOURCE/(name+".bin")).read_bytes()
        assert len(self.buf)==self.doc["buffers"][0]["byteLength"]

    def read(self,index):
        acc=self.doc["accessors"][index]
        view=self.doc["bufferViews"][acc["bufferView"]]
        components={"SCALAR":1,"VEC3":3,"VEC2":2}[acc["type"]]
        dtype=np.dtype({5123:"<u2",5125:"<u4",5126:"<f4"}[acc["componentType"]])
        stride=view.get("byteStride",components*dtype.itemsize)
        return np.ndarray((acc["count"],components),dtype=dtype,buffer=self.buf,
            offset=acc.get("byteOffset",0)+view.get("byteOffset",0),strides=(stride,dtype.itemsize))

    def coating(self,index):
        material=self.doc["materials"][index]
        ix=material["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        image=self.doc["images"][self.doc["textures"][ix]["source"]]["uri"]
        assert image.endswith("_diff_2k.jpg")
        name=Path(image).name[:-12]
        for tag in ["diff","nor_gl","rough" if name=="rock_moss_set_01" else "arm"]:
            assert (ASSETS/"miniatures"/(name+"_"+tag+"_2k.jpg")).is_file(),name
        return name

    def parts(self,ids):
        out=defaultdict(list)
        for i in ids:
            node=self.doc["nodes"][i]
            mesh=self.doc["meshes"][node["mesh"]]
            scale=np.array(node.get("scale",[1.,1.,1.]))
            x,y,z,w=node.get("rotation",[0.,0.,0.,1.])
            matrix=np.asarray(Quaternion((w,x,y,z)).to_matrix()).T
            for part in mesh["primitives"]:
                assert part.get("mode",4)==4
                attrs=part["attributes"]
                points=(self.read(attrs["POSITION"])*scale)@matrix
                if len(ids)>1: points+=np.array(node.get("translation",[0.,0.,0.]))
                normals=(self.read(attrs["NORMAL"])/scale)@matrix
                normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1.e-6)
                faces=self.read(part["indices"]).reshape(-1,3).astype(np.int32)
                uv=self.read(attrs["TEXCOORD_0"]).astype(float)
                uv[:,1]=1.-uv[:,1]
                out[self.coating(part["material"])].append((points,faces,normals,uv))
        return out

    def form(self,name,pieces,span,kind=0,motion=0,origin="floor",shadow=True):
        groups=self.parts(pieces)
        points=np.vstack([m[0] for group in groups.values() for m in group])
        low,high=points.min(axis=0),points.max(axis=0)
        centre=(low+high)*.5
        factor=span/max(high-low)
        if origin=="floor":centre[1]=low[1]
        elif origin=="anchor":centre[:]=0.
        elif origin=="beam":centre[1]=.0
        else:assert origin=="centre"
        if origin=="floor" and self.name in ["quiver_tree_01","fir_sapling","flower_gazania","anthurium_botany_01","calathea_orbifolia_01","fern_02"]:
            centre[[0,2]]=0.
        COATS[name]={}
        geometry,triangles=[],[]
        for n,(material,parts) in enumerate(sorted(groups.items())):
            key=name+chr(ord('A')+n)
            COATS[name][key]=material
            rows=[];index=0
            for vertices,faces,normals,tex in parts:
                rows.append(faces+index)
                index+=len(vertices)
            points=(np.vstack([part[0] for part in parts])-centre)*factor
            normals=np.vstack([part[2] for part in parts])
            uv=np.vstack([part[3] for part in parts])
            faces=np.vstack(rows)
            if key=="SpruceB":
                from conifer import bake_fir
                layers=bake_fir(points,normals,uv,faces,OUT/"FirBranches.png")
                for level,replacement in enumerate(layers):
                    shape=key+"_Form"+str(level+1)
                    VARIANTS.append(shape)
                    prepare(shape,*replacement)
                    print("LOD",shape,len(replacement[3]),flush=True)
            vertices,faces=prepare(key,points,normals,uv,faces)
            triangles.append(faces+sum(len(v) for v in geometry))
            geometry.append(vertices)
        v,t=np.vstack(geometry),np.vstack(triangles)
        MODEL[name]=(v,t,kind,motion,shadow)
        print("PART",name,len(t),v.min(axis=0).round(2),v.max(axis=0).round(2),flush=True)


def axes(raw):
    return raw[:,[0,2,1]]*np.array([1.,-1.,1.])


def prepare(key,points,normals,uv,tri):
    # Keep every source triangle and split normal. The engine builds
    # lower-detail index buffers at import and selects per viewport.
    mesh=bpy.data.meshes.new(key+"Shape")
    mesh.from_pydata(axes(points).tolist(),[],tri.tolist(),shade_flat=False)
    mesh.update()
    shape=bpy.data.objects.new(key,mesh)
    bpy.context.collection.objects.link(shape)
    channel=mesh.uv_layers.new(name="Coating")
    channel.data.foreach_set("uv",uv[tri.ravel()].astype("f").ravel())
    mesh.normals_split_custom_set_from_vertices(axes(normals).tolist())
    mesh.calc_loop_triangles()
    p=np.empty(len(mesh.vertices)*3,dtype=np.float32)
    mesh.vertices.foreach_get("co",p)
    q=np.empty(len(mesh.loop_triangles)*3,dtype=np.int32)
    mesh.loop_triangles.foreach_get("vertices",q)
    p=p.reshape(-1,3)[:,[0,2,1]]*np.array([1.,1.,-1.])
    assert np.all(np.isfinite(p)) and len(q)>0
    return p,q.reshape(-1,3)


def cut():
    bpy.ops.object.select_all(action="DESELECT")
    # Two scales of fronds. The sculpted tree crowns and trumpet orchids
    # remain larger than these clusters, even at their smallest sites.
    fern=Source("fern_02")
    fern.form("SpearFern",[0],5.4,motion=1)
    fern.form("CurledFern",[2],3.7,motion=1)
    cal=Source("calathea_orbifolia_01")
    cal.form("PrayerPlant",[0],4.7,motion=1)
    cal.form("RoundLeaf",[2],3.2,motion=1)
    Source("anthurium_botany_01").form("LaceLeaf",[0],5.6,motion=1)
    blooms=Source("flower_gazania")
    blooms.form("CapeGold",[5],2.42,motion=1)
    blooms.form("CapeBud",[1],1.7,motion=1)
    moss=Source("rock_moss_set_01")
    moss.form("MossStone",[2],6.1)
    moss.form("MossBank",[0],9.5)
    for num,name,width in [(1,"Gabbro",17.),(3,"LunarGlass",12.),(7,"Breccia",8.)]:
        Source("moon_rock_%02d"%num).form(name,[0],width,kind=1,origin="centre")
    Source("lambis_shell").form("Conch",[0],5.6)
    Source("ocean_buoy").form("Beacon",[0],9.2,kind=1,motion=2,origin="anchor")
    Source("namaqualand_boulder_03").form("Sandstone",[0],11.6,kind=1)
    Source("quiver_tree_01").form("QuiverTree",[0],10.6,kind=1)
    Source("fir_sapling").form("Spruce",[1],7.65,kind=1)
    pipes=Source("modular_industrial_pipes_01")
    pipes.form("Feeder",[1],7.82,origin="centre")
    pipes.form("BentFeed",[2],5.25,origin="centre")
    pipes.form("Header",[3],2.39,origin="centre")
    pipes.form("CheckValve",[6],1.52,origin="centre")
    Source("overhead_crane").form("GantryLift",[0,1,2],29.,kind=1,origin="beam")
    Source("industrial_caged_sconce").form("CageLight",[0],1.57,origin="anchor",shadow=False)
    Source("barrel_03").form("CoolantDrum",[0],2.3)
    workshop.make()
    for name in atelier.MODELS:
        MODEL[name]=atelier.MODELS[name]
        bpy.data.objects[name].select_set(True)
    for parts in COATS.values():
        for key in parts:bpy.data.objects[key].select_set(True)
    for key in VARIANTS:bpy.data.objects[key].select_set(True)
    result=bpy.ops.export_scene.gltf(filepath=str(OUT/(LIB+".glb")),
        export_format='GLB',use_selection=True,export_yup=True,export_apply=True,
        export_texcoords=True,export_tangents=False,export_materials='NONE',
        export_cameras=False,export_lights=False,export_animations=False)
    assert "FINISHED" in result
    print("LIBRARY",len(MODEL),"forms",sum(len(parts) for parts in COATS.values()),"meshes",sum(len(p[1]) for p in MODEL.values()),"triangles",flush=True)


def safety_meshes():
    """Conservative bounds speed up testing thousands of tree placements.
    Retain the exact triangle soup for open structures above the track.
    These proxies never reach the asset files or the physics simulation.
    """
    estimates=MODEL.copy()
    for name in ("Spruce","QuiverTree","Sandstone","LaceLeaf","MossBank","Conch","Beacon"):
        p,t,kind,motion,cast=MODEL[name]
        lo,hi=p.min(axis=0),p.max(axis=0)
        box=np.array([[x,y,z] for x in (lo[0],hi[0]) for y in (lo[1],hi[1]) for z in (lo[2],hi[2])])
        faces=[]
        for a,b,c,d in ((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)):
            faces+=[(a,b,c),(a,c,d)]
        estimates[name]=(box,np.array(faces),kind,motion,cast)
    return estimates


def install(keys):
    from sites import stage
    used=set()
    for kit,courses in COURSES.items():
        for key in courses:
            if "all" not in keys and key not in keys and kit not in keys:continue
            s=Setting(key,safety_meshes())
            stage(s)
            assert s.deco, key
            used.update(s.write(LIB,"-collection",{"finishes":{name:COATS[name] for name in s.deco if name in COATS}}))
    if "all" in keys and set(MODEL)!=used:
        raise ValueError("Unused assemblies: "+str(sorted(set(MODEL)-used)))


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else ["all"]
    cut()
    if "meshes" not in args:install(args)
