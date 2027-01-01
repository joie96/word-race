"""Adapt CC0 reef and wetland plants to the existing landscape sockets.

The game uses the regular native plant importer. Each plant has one draw
surface with three index buffers and a single UV chart at each distance.
Run from the root with Blender 4.5 in background mode.
"""
from pathlib import Path
import csv
from hashlib import sha256
import struct
import sys
import json

import bpy
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from mesh_table import MeshTable
from audit_footings import portions,clusters
from audit_specimens import FOLDER,stream

KELP="kelp-seaweed"
FAN="coral-fan-purple"
REED="reed"
CUTS={KELP:(.019,.064),FAN:(.047,.139),REED:(.009,.033)}
FRACTIONS={KELP:(1.,.352,.114),FAN:(1.,.449,.154),REED:(1.,.486,.152)}


def verify(source):
    rows={}
    with (HERE/"seabed.csv").open("r",encoding="utf-8",newline="") as src:
        for row in csv.DictReader(src):
            if row["asset"]!=source:continue
            path=HERE.parents[1]/row["file"]
            assert row["license"]=="CC0-1.0" and sha256(path.read_bytes()).hexdigest()==row["sha256"]
            rows[row["channel"]]=path
    model=rows.pop("model")
    assert set(rows)=={"pigment","relief_map","gloss"}
    return model,{k:path.name for k,path in rows.items()}


def fixed(source,path):
    ref=MeshTable(path)
    name=next(iter(ref.shapes))
    x,f=ref.geometry(name)
    x=x.astype(float)
    uv=ref.table(ref.shapes[name]["attributes"]["TEXCOORD_0"])
    normals=ref.table(ref.shapes[name]["attributes"]["NORMAL"]).astype(float)
    if source==KELP:
        # One frond of the published mesh ends 18 mm short of its
        # stem. Extend its petiole smoothly, including both UV seams.
        leaf,trunk=sorted(portions(x,f),key=lambda p:len(p[0]))
        assert len(leaf[0])==292 and len(trunk[0])==17054
        d,p,t=min(((gap,point,np.asarray(q)) for point in leaf[0]
                   for q,_,_,gap in (trunk[1].find_nearest(point),)),key=lambda a:a[0])
        assert .018<d<.0182
        on_leaf=set(map(tuple,leaf[0]))
        selected=np.asarray([tuple(v) in on_leaf for v in x])
        weight=np.clip(1.-np.linalg.norm(x[selected]-p,axis=1)/.151,0.,1.)
        x[selected]+=2.36*(t-p)*(weight*weight*(3.-2.*weight))[:,None]
        # Fit the rooted silhouette to the existing roughly 18 m plant.
        x[:,1]-=x.min(0)[1]
        scale=np.array([9.34,9.82,9.55])
        basal=1.36
    elif source==REED:
        scale=np.array([5.11,3.015,5.07])
        basal=.414
    else:
        # Recess the layered base. Preserve the existing fan width, its
        # cupped profile, and the original height above the sea floor.
        scale=np.array([14.51,13.54,10.55])
        basal=2.616
    x*=scale
    x[:,1]-=basal
    normals/=scale
    normals/=np.maximum(1.e-10,np.linalg.norm(normals,axis=1)[:,None])
    return x,f.astype(int),uv,normals


def weld_shoots(points,triangles,standalone=False):
    """Bridge tiny decimation gaps without welding normals or UV seams.

    Move a disconnected tip as a unit toward the closest attached piece.
    Check triangle contact after each shift. UV seams that share a
    position get the very same offset.
    """
    from mathutils.bvhtree import BVHTree
    target=points.astype(float).copy()
    largest=0.
    for step in range(10):
        parts=list(portions(target,triangles))
        links=clusters(parts)
        base={k for k,q in zip(links,parts) if q[2][1]<0.}
        if standalone:
            base={links[max(range(len(parts)),key=lambda i:len(parts[i][0]))]}
        assert base
        separate=sorted(set(links)-base)
        if not separate:break
        owner={tuple(v):k for k,row in zip(links,parts) for v in row[0]}
        keys=np.array([owner.get(tuple(v),-1) for v in target])
        joined=np.isin(keys,list(base))
        feet=triangles[joined[triangles[:,0]]]
        tree=BVHTree.FromPolygons(target.tolist(),feet.tolist(),all_triangles=True)
        for k in separate:
            group=np.flatnonzero(keys==k)
            v=target[group]
            pool=[]
            for p in v:
                q,n,j,d=tree.find_nearest(p)
                if d is not None:pool.append((d,p,np.asarray(q)))
            dist,p,q=min(pool,key=lambda a:a[0])
            r=(q-p)/max(.000001,dist)
            drift=min(.009,max(.0021,.19*dist))
            target[group]+=(q-p)+drift*r
            largest=max(largest,dist)
        print("Reattached",len(separate),"clumps, largest gap",round(largest,5),flush=True)
    assert largest<.246
    # Keep duplicate positions exactly coincident after reducing to float.
    points[:]=target


def mesh_arrays(data,fraction):
    x,faces,uv,normals=data
    _,indices,ids=np.unique(x,axis=0,return_index=True,return_inverse=True)
    src=bpy.data.meshes.new("ReefMesh")
    src.from_pydata(x[indices].tolist(),[],ids.reshape(-1)[faces].tolist())
    src.update()
    tex=src.uv_layers.new(name="Skin")
    tex.data.foreach_set("uv",uv[faces].astype("<f4").ravel())
    src.polygons.foreach_set("use_smooth",np.ones(len(faces),dtype=bool))

    obj=bpy.data.objects.new("Plant",src)
    bpy.context.collection.objects.link(obj)
    if fraction<1.:
        reduce=obj.modifiers.new("Distance","DECIMATE")
        reduce.ratio=fraction
        reduce.use_collapse_triangulate=True
    graph=bpy.context.evaluated_depsgraph_get()
    view=obj.evaluated_get(graph)
    mesh=view.to_mesh()
    mesh.calc_loop_triangles()
    mesh.calc_tangents()
    assert len(mesh.loop_triangles)*3==len(mesh.loops)
    def array(values,key,width):
        data=np.empty(len(values)*width,dtype="<f4")
        values.foreach_get(key,data)
        return data.reshape(-1,width)
    positions=array(mesh.vertices,"co",3)
    idx=np.empty(len(mesh.loops),dtype="<i4")
    mesh.loops.foreach_get("vertex_index",idx)
    coordinates=array(mesh.uv_layers.active.data,"uv",2)
    normal=array(mesh.loops,"normal",3)
    if fraction==1.:
        assert np.allclose(positions[idx],x[faces.reshape(-1)],atol=.00001)
        normal=normals[faces.reshape(-1)].astype("<f4")
    tangent=array(mesh.loops,"tangent",3)
    sign=array(mesh.loops,"bitangent_sign",1)
    raw=np.column_stack([positions[idx],normal,tangent,sign,coordinates])
    view.to_mesh_clear()
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.meshes.remove(src)
    # Share vertices with identical normal and chart, preserving seams.
    _,sel,t=np.unique(raw.round(6),return_index=True,return_inverse=True,axis=0)
    a=raw[sel]
    face=t.reshape(-1,3)[:,[0,2,1]]
    # A few needle-thin UV islands collapse at a seam during reduction.
    # Reconstruct a unit tangent basis there rather than stretching relief
    # across a black triangle. Preserve the mirrored chart handedness.
    n=a[:,3:6]
    length=np.linalg.norm(n,axis=1)
    for i in np.flatnonzero(length<.1):
        near=face[(face==i).any(1)].ravel()
        j=near[np.argmax(length[near])]
        n[i]=n[j] if length[j]>.1 else np.array([0.,1.,0.])
    n/=np.linalg.norm(n,axis=1)[:,None]
    t=a[:,6:9]
    t-=n*(t*n).sum(1)[:,None]
    for i in np.flatnonzero(np.linalg.norm(t,axis=1)<.1):
        t[i]=np.cross(n[i],np.eye(3)[np.argmin(np.abs(n[i]))])
    t/=np.linalg.norm(t,axis=1)[:,None]
    a[:,9]=np.where(a[:,9]<0.,-1.,1.)
    assert np.isfinite(a).all()
    return a,face


def check(key,pts,tri):
    components=list(portions(pts,tri))
    groups=clusters(components)
    count=len(np.unique(groups))
    print("GROWTH",key,len(tri),len(components),count,pts.min(0).round(2),pts.max(0).round(2),flush=True)
    if count!=1:
        for k in np.unique(groups):
            v=np.vstack([q[0] for q,g in zip(components,groups) if g==k])
            print("PORTION",len(v),v.min(0),v.max(0),flush=True)
    return count==1


def bake(name):
    key=name+"-fronds"
    src,maps=verify(name)
    data=fixed(name,src)
    meta={"name":name,"key":key,"slot":"fronds","maps":maps,"mask":False,"lods":[]}
    values=[]
    clouds=[]
    start=0
    good=True
    for level,fraction in enumerate(FRACTIONS[name]):
        verts,tri=mesh_arrays(data,fraction)
        pos,norm,tan,uv=np.split(verts,[3,6,10],axis=1)
        if name==REED:weld_shoots(pos,tri,True)
        good=check(key,pos,tri) and good
        assert np.all(np.abs(np.linalg.norm(norm,axis=1)-1.)<.003)
        assert np.all(np.abs(np.linalg.norm(tan[:,:3],axis=1)-1.)<.003)
        foot,span={KELP:(.97,14.97),FAN:(3.14,11.16),REED:(.084,4.11)}[name]
        h=np.clip((pos[:,1]-foot)/span,0.,1.)
        weights=np.column_stack([h*h*(3.-2.*h),h])
        paint=np.full((len(pos),4),255,dtype="u1")
        paint[:,3]=0
        values.extend(np.asarray(attr,dtype="<f4").tobytes() for attr in [pos,norm,tan,uv,weights])
        values.extend([paint.tobytes(),np.asarray(tri+start,dtype="<i4").tobytes()])
        clouds.append(pos)
        start+=len(pos)
        meta["lods"].append({"vertices":len(pos),"indices":tri.size,"cut":CUTS[name][level-1] if level else 0.})
    assert good,key
    p=np.vstack(clouds)
    meta["bounds"]=np.hstack([p.min(0),p.max(0)]).tolist()
    header=json.dumps(meta,separators=(',',':')).encode()
    return key,b"WRP1"+struct.pack("<I",len(header))+header+b"".join(values)


def main():
    FOLDER.mkdir(exist_ok=True,parents=True)
    plants=dict(bake(name) for name in (KELP,FAN,REED))
    for key,body in plants.items():
        path=FOLDER/(key+".wrp")
        if "--strict" in sys.argv:
            assert path.read_bytes()==body,key
        else:path.write_bytes(body)
        for pts,tri in stream(key)[1]:
            assert check(key,pts,tri)
    if "--strict" not in sys.argv:
        (FOLDER/"parts.json").write_text(json.dumps(list(plants)),encoding="utf-8")


if __name__=="__main__":
    main()
