"""Check the support of the detailed outcrops in the mountain, ice and desert races.

Read Godot trials of the selected variants. Test one connected rock body
at a time, so that a pillar at the edge cannot hang over the hillside with
no support. UV seams stay split in-game. Shared edges and overlapping
bodies count as contacts only on this offline copy.
"""
from pathlib import Path
import sys
import numpy as np
from mathutils.bvhtree import BVHTree

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from audit_specimens import FOLDER,stream
from setting import Setting,OUT,read
from habitat import Habitat,Library,library,CELLS


def portions(v,faces):
    # First reconnect coincident vertices at hard normals and UV seams.
    _,index=np.unique(v,axis=0,return_inverse=True)
    index=index.reshape(-1)
    groups=np.arange(index.max()+1)
    def root(i):
        while i!=groups[i]:
            groups[i]=groups[groups[i]]
            i=groups[i]
        return i
    faces=np.asarray(faces)
    for a,b,c in index[faces]:
        groups[root(b)]=root(a)
        groups[root(c)]=root(a)
    label=np.array([root(i) for i in index])
    for n in np.unique(label):
        ids=np.flatnonzero(label==n)
        tri=faces[label[faces[:,0]]==n]
        if len(tri)==0:continue
        x=v[ids]
        mesh=BVHTree.FromPolygons(x.tolist(),np.searchsorted(ids,tri).tolist(),all_triangles=True)
        yield x,mesh,x.min(0),x.max(0)


def clusters(parts):
    """Connect UV islands by exact position and overlapping metal or rock."""
    group=np.arange(len(parts))
    lo=np.stack([r[2] for r in parts])
    hi=np.stack([r[3] for r in parts])
    for j,(_,b,l,h) in enumerate(parts):
        for i in np.flatnonzero(((hi[:j]>=l)&(lo[:j]<=h)).all(1)):
            if group[i]!=group[j] and b.overlap(parts[i][1]):
                group[group==group[i]]=group[j]
    return group


def connected(v,faces,kind):
    parts=list(portions(v,faces))
    group=clusters(parts)
    assert len(np.unique(group))==1,"unsupported fragment in "+kind
    print(len(parts),"pieces form a joined",kind)


def supports(v,faces):
    connected(v,faces,"rock assembly")
    low=np.flatnonzero(v[:,1]<0.)
    assert len(low)
    return v,np.asarray(faces).tolist(),v[low]


def seated(env,body,m,resolutions=(1,2)):
    v,tri,base=body
    feet=base@m[:3]+m[3]
    land=env.s.land
    # The rendered terrain uses two grids. Contact can occur at a different
    # part of a flared base on the coarser of the two.
    uv=feet[:,[0,2]]
    if all((feet[:,1]+.02<land.heights(uv,stride)).any() for stride in resolutions):return True
    # A column may be rooted in a vertical wall with the valley far
    # beneath it. Intersect the actual rock triangles in cliff space.
    xyz=v@m[:3]+m[3]
    a,b=xyz.min(0),xyz.max(0)
    x,z=(a[[0,2]]//CELLS).astype(int)
    end_x,end_z=(b[[0,2]]//CELLS).astype(int)
    seen=set()
    for i in range(x,end_x+1):
        for j in range(z,end_z+1):
            for name,pose,inv,lo,hi,_ in env.cells.get((i,j),()):
                if id(pose) in seen or (a>hi).any() or (b<lo).any():continue
                seen.add(id(pose))
                local=(xyz-pose[3])@inv
                lump=BVHTree.FromPolygons(local.tolist(),tri,all_triangles=True)
                if lump.overlap(library().collider(name)):return True
    return False


def validate(name,layers):
    bodies=[]
    for level,(v,tri) in enumerate(layers):
        print(name,level,end=" ")
        bodies.append(supports(v,tri))
    return bodies


def check(key,old,new,peaks,meshes):
    s=Setting(key,{})
    env=Habitat(s,peaks,580.)
    info,raw=read(OUT/(key+'.decor'))
    start=0
    for name,row in info["models"].items():
        if name==old:break
        start+=row[0]
    assert name==old
    original=raw.reshape(-1,4,3)[start:start+row[0]]
    poses=np.fromfile(FOLDER/(key+"-"+new+".poses"),dtype="<f4").reshape(-1,4,3)
    upgraded={tuple(p.ravel()) for p in poses}
    assert upgraded and len(upgraded)==len(poses)
    checks=used=0
    errors=[]
    for i,m in enumerate(original):
        kind=new if tuple(m.ravel()) in upgraded else old
        used+=int(kind==new)
        for lod,body in enumerate(meshes[kind]):
            checks+=1
            if not seated(env,body,m):
                errors.append((kind,lod,i,np.round(m[3].astype(float),2).tolist()))
    assert used==len(poses),key+" stale placements"
    print(key,len(original),"locations,",used,"native models,",checks,"checks,",len(errors),"unsupported",flush=True)
    for item in errors[:16]:print(*item,flush=True)
    return len(errors)


def debris():
    # Cliffs keep a fixed placement. Loose material instead follows the
    # actual elevation and normal of the terrain grid used in each preset.
    families={"SandTable":"red-sandstone-mesa","SandSpire":"red-sandstone-hoodoo",
              "SandSlabs":"red-sandstone-fallen-slabs","GneissBank":"rock-outcrop"}
    shapes={name:validate(name,stream(asset+"-stone")[1]) for name,asset in families.items()}
    failures=0
    for key in ("clng","ed1","ed2","om1"):
        s=Setting(key,{})
        env=Habitat(s,"Mesa Butte Plateau Stack Karst Basalt Crag Ridge Limestone TwinBluff BlueDivide SlateBridge FlueRidge FumeArch",2000.)
        issues=[]
        checks=0
        names=("GneissBank",) if key=="om1" else ("SandTable","SandSpire","SandSlabs")
        for name in names:
            sloped=name in ("SandSlabs","GneissBank")
            grids=[(".poses",(1,)),(".coarse",(2,))] if sloped else [(".poses",(1,2))]
            for suffix,resolutions in grids:
                poses=np.fromfile(FOLDER/(key+"-"+name+suffix),dtype="<f4").reshape(-1,4,3)
                assert len(poses)
                for lod,body in enumerate(shapes[name]):
                    for i,m in enumerate(poses):
                        checks+=1
                        if not seated(env,body,m,resolutions):
                            issues.append((name,suffix,i,lod,np.round(m[3].astype(float),2).tolist()))
        print(key,checks,"rock checks,",len(issues),"unsupported",flush=True)
        for item in issues[:16]:print(*item,flush=True)
        failures+=len(issues)
    return failures


def fitted(kit,name):
    library=Library(OUT/(kit+'.glb'))
    return validate(name,[library.geometry(name+s) for s in ("","_Form1","_Form2","_Form3")])


def joined_buildings():
    """Check all four exported forms, including stone below the terrain."""
    kit=Library()
    for family in ("Terminal","Lotus"):
        for suffix in ("","_Form1","_Form2","_Form3"):
            label=family+suffix
            v,faces=kit.geometry(label)
            assert np.isfinite(v).all()
            tri=v[np.asarray(faces)]
            area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
            assert area.min()>1e-8,label+" degenerate triangle"
            connected(v,faces,label)


if __name__=="__main__":
    joined_buildings()
    assets={"CoolColumns":validate("CoolColumns",stream("basalt-columns-stone")[1]),
            "SnowCrest":validate("SnowCrest",stream("snowy-boulder-stone")[1]),
            "Moraine":fitted("Tundra","Moraine"),"BasaltOrgan":fitted("Summit","BasaltOrgan")}
    n=check("om2","BasaltOrgan","CoolColumns","Karst Basalt Crag Butte Stack Ridge Tor",assets)
    for key in ("ic1","ic2"):
        n+=check(key,"Moraine","SnowCrest","Horn Col Cirque Massif Saddle Shelf Schist Ridge Iceberg Shiver Crust Basalt",assets)
    n+=debris()
    if n and "--strict" in sys.argv:raise RuntimeError("Rock footings outside terrain")
