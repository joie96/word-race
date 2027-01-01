"""Verify the canopy geometry, planter contacts and the two glasshouses.

Run after the world, Orchard and Voyager exports and bouquet.py. The
default (or --strict) reads placements. --apply is a guarded, repeatable
replay of the authored tree poses on the original greenhouse planters.
All roots stay in their own planter. The number of plants, the dome,
the flowers, the racing line and the camera volumes are unchanged.
"""
from functools import lru_cache
import json
from pathlib import Path
import struct
import sys
import numpy as np
from mathutils.kdtree import KDTree

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from setting import ASSETS,OUT,read,Setting
from clearance import mesh,driving_zone
from mesh_table import MeshTable
from audit_footings import portions,clusters
from bouquet import WORLD,glasshouse,parts,wind
from plant_sweep import DIR,blocked,foliage_motion

ORCHARD=MeshTable(OUT/"Orchard.glb")
FORM={"RainTree":"HighAlbizia","Kapok":"HighKapok"}
NAMES=("Canopy","RainTree","Kapok","HighAlbizia","HighKapok","Raincrown","Acacia")
# Sum of the extrema of the two waves in leaf_motion.gdshaderinc. The
# upper branches here have height 54.6, even if a plant is smaller.
SWAY=np.array([.758,.319,.151])


@lru_cache(None)
def component(name,level):
    label=name+("_Form"+str(level) if level else "")
    source=ORCHARD if name=="Acacia" else WORLD
    v,t=source.geometry(label)
    args=source.shapes[label]["attributes"]
    uv=source.table(args["TEXCOORD_0"])
    code=uv[t[:,0],0]
    if name=="Acacia":
        mask=np.floor(code)==57
        chart=source.table(args["TEXCOORD_1"])
    else:
        mask=code<0.
        chart=np.stack([-uv[:,0]-1.,uv[:,1]],axis=-1)
    return v.astype(float),t.astype(int),mask,chart


def sockets(name,level):
    v,t,mask,chart=component(name,level)
    tiles=chart[t[mask]]
    column=3 if name=="Acacia" else (2 if name=="Canopy" else (1 if "Kapok" in name else 0))
    assert np.all(np.floor(tiles[:,:,0]*4)==column),(name,level,"chart edge")
    assert np.all(np.ptp(np.floor(tiles[:,:,1]*2),axis=1)==0),(name,level,"crossed atlas seam")
    u=.5-np.mod(tiles[:,:,0]*4.,1.)
    h=1.-np.mod(tiles[:,:,1]*2.,1.)
    bottom=abs(h-(.001 if name=="Acacia" else .015))<.000003
    # In the two most distant forms the midline is inside each triangle.
    # Recover it from the two corners instead of relying on vertex order.
    if level<2:
        ids=np.unique(t[mask][bottom&(abs(u)<.000001)])
        roots=v[ids]
    else:
        ids=bottom.sum(1)==2
        roots=v[t[mask][ids]][bottom[ids]].reshape(-1,2,3).mean(1)
    roots=np.unique(np.round(roots,4),axis=0)
    count={"Acacia":27,"Raincrown":1452}.get(name,749)
    assert len(roots)==count,(name,level,"sprig bases",len(roots))
    wood=mesh(v,t[~mask].tolist())
    # Nearest surface distance also counts the radius of a solid twig
    # around a socket on the centreline. The widest join is 13 cm.
    assert max(wood.find_nearest(p)[-1] for p in roots)<.131,(name,level,"broken stem")
    return roots


def wood_connections(name,level):
    # Reconnect seam vertices before checking the physical intersections.
    # A branch that starts in an empty canopy can appear to float when the
    # camera looks upwards or when its parent drops to the next LOD.
    v,t,mask,_=component(name,level)
    t=t[~mask]
    ids=np.unique(t)
    pieces=list(portions(v[ids],np.searchsorted(ids,t)))
    groups=clusters(pieces)
    if name!="Raincrown":
        assert len(np.unique(groups))==1,(name,level,"loose wood")
        return
    for j in range(4):
        label="Strangler"+("_Form"+str(j) if j else "")
        trunk,tri=WORLD.geometry(label)
        stem=mesh(trunk,tri.tolist())
        connected={groups[i] for i,(_,b,_,_) in enumerate(pieces) if stem.overlap(b)}
        assert connected==set(groups.tolist()),(name,level,label,"loose branch")


def audit_models():
    for name in NAMES:
        for level in range(4):wood_connections(name,level)
        points=sockets(name,0)
        tree=KDTree(len(points))
        for i,p in enumerate(points):tree.insert(p,i)
        tree.balance()
        for level in (1,2,3):
            lower=sockets(name,level)
            used=set()
            for p in lower:
                _,index,distance=tree.find(p)
                assert distance<.0006,(name,level,"root moved",distance)
                used.add(index)
            assert len(used)==len(points)
        print(name,len(points),"growth points in all four levels",flush=True)


# Use small spatial sections of each flower. Group by triangle centroid but
# include all three corners and their full range of motion at every LOD.
@lru_cache(None)
def layers(breed):
    pieces={}
    for i in range(4):
        v,f,t,petal=parts(breed,i)
        t=t[petal]
        centres=v[t].mean(axis=1)
        cells=np.floor(centres/3.5).astype(int)
        unique,ids=np.unique(cells,axis=0,return_inverse=True)
        for group,idx in enumerate(unique):
            points=v[np.unique(t[ids==group])]
            pieces.setdefault(tuple(idx),[]).append(points)
    out=[]
    for group in pieces:
        xyz=np.vstack(pieces[group])
        out.append((xyz,wind(breed,xyz)))
    return out


def patches(bodies):
    blobs=[]
    labels=[]
    for b in bodies:
        r=b.m[:3]@DIR;a=b.m[3]@DIR
        for xyz,limit in layers(b.name):
            out=xyz@r
            pad=limit@np.abs(r)
            bounds=np.array([(out-pad).min(0)-.025,(out+pad).max(0)+.025])
            blobs.append(bounds+a)
            labels.append(b.id)
    return np.array(blobs),np.asarray(labels)


def road_edges(key,dome):
    hdr,data=read(ASSETS/'roads'/(key+'.road'))
    v,t=driving_zone(hdr,data.reshape(-1,15).astype(float))[:2]
    all_tri=v[np.array(t)]
    # Include any triangle crossing the bounds, even if all its vertices
    # lie outside the glasshouse.
    lo=dome[3]-145.
    hi=dome[3]+145.
    mask=((all_tri.min(1)<=hi)&(all_tri.max(1)>=lo)).all(1)
    tri=all_tri[mask]
    fields=tri@DIR
    return np.stack((fields.min(1),fields.max(1)),axis=1)


def layout(key,apply):
    path=ASSETS/"Scenery"/(key+".scape")
    head,raw=read(path)
    assert head["size"]==0 and path.read_bytes()[:4]==b'WRS2'
    table={}
    groups={}
    cursor=0
    for name,count in head['table'].items():
        rows=raw[cursor:cursor+count*12].reshape(-1,4,3).copy()
        cursor+=count*12
        if name in FORM:
            assert apply,"Run --apply after the base greenhouse placements"
            name=FORM[name]
        assert name not in table
        table[name]=count
        groups[name]=rows
    assert cursor==len(raw)
    plan=json.loads((HERE/"conservatory.json").read_bytes())[key]
    trees=[]
    for base,name in FORM.items():
        for j,row in enumerate(groups[name]):
            orig,target=np.array(plan.pop(base+str(j)),dtype="<f4")
            if not np.array_equal(row,target):
                assert apply and np.allclose(row,orig,rtol=0.,atol=.00002),(key,name,j,"unexpected input")
                row[:]=target
            trees.append((name,j,row.astype(float),orig[3]))
    assert not plan and len(trees)==18
    head["table"]=table
    code=json.dumps(head,separators=(',',':')).encode()
    data=b'WRS2'+struct.pack('<I',len(code))+code+np.vstack(list(groups.values())).astype('<f4').tobytes()
    return trees,path,data


def verify(key,apply):
    trees,path,data=layout(key,apply)
    s=Setting(key,{})
    pots=s.anchors("Planter")
    dome=s.anchors("Biosphere")[0]
    scale=np.linalg.inv(dome[:3])/[80.,80.,87.]
    v,t=WORLD.geometry("Planter")
    pot=mesh(v,t.tolist())
    flowers,_=glasshouse(key)
    heads,labels=patches(flowers)
    road=road_edges(key,dome)
    worst=0.
    fixed=set()
    for name,j,m,root in trees:
        i=np.linalg.norm(pots[:,3]-root,axis=1).argmin()
        assert np.linalg.norm(pots[i,3]-root)<.001 and i not in fixed
        fixed.add(i)
        inv=np.linalg.inv(pots[i,:3])
        assert np.linalg.det(m[:3])>0.
        for k in range(4):
            part=component(name,k)
            swept=foliage_motion(WORLD,name,k,part)
            v,t,mask,_=part
            near=t[(v[t,1]<12.).any(axis=1)]
            local=(v@m[:3]+m[3]-pots[i,3])@inv
            assert pot.overlap(mesh(local,near.tolist())),(key,name,j,k,"pot")
            # Rings on the dome have 36 sides, spaced 2.46/22 radians.
            # The reserved rim includes cage thickness and the leaf sway.
            tips=(swept[0][np.unique(swept[1][mask])]@m[:3]+m[3]-dome[3])@scale
            hull=np.abs(tips)+SWAY@np.abs(m[:3]@scale)
            radius=np.linalg.norm(hull,axis=1).max()
            assert radius<.9795 and hull[:,2].max()<.925,(key,name,j,k,radius,"glazing")
            worst=max(worst,radius)
            other=blocked(heads,swept,m,SWAY)
            assert other is None,(key,name,j,k,labels[other],"flower")
            assert blocked(road,swept,m,SWAY) is None,(key,name,j,k,"road")
    print(key,len(trees),"trees,",len(flowers),"flowers, four LODs, largest swept radius",
          round(float(worst),5),"within glazing",flush=True)
    return path,data


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    assert set(args)<={"--strict","--apply"}
    apply="--apply" in args
    audit_models()
    result=[verify(key,apply) for key in ("sp1","sp2")]
    if apply:
        for path,data in result:
            if data!=path.read_bytes():path.write_bytes(data)
