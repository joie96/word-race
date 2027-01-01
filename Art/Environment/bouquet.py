"""Check the real flowers in both greenhouses, including their moving petals.

Run in Blender after clearance.py, the detail kits and the placement pass.
Default is read-only. --apply restores only the approved directions from
bouquet.json. Each record contains the fixed root, the initial three basis
vectors and the chosen three after rotating in the pot. No racing geometry
or instance counts change. Verify the whole arrangement before writing.
"""
from pathlib import Path
from functools import lru_cache
import sys
import struct
import json
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from setting import OUT,ASSETS,read,Setting
from mesh_table import MeshTable
from audit_footings import connected
from clearance import driving_zone,mesh
from plant_sweep import DIR

POTS={"Orchid","OrchidSpray","Starvine","Trumpet"}
LILIES={"CometLily","SolarLily"}
DECOR=MeshTable(OUT/"Voyager.glb")
WORLD=MeshTable()

def blooms(path,extras):
    header,_=read(path)
    blob=bytearray(path.read_bytes())
    start=8+struct.unpack_from("<I",blob,4)[0]
    table=header["models" if extras else "table"]
    groups={}
    for name,row in table.items():
        count=row[0] if extras else row
        if name in (LILIES if extras else POTS):
            groups[name]=np.frombuffer(blob,offset=start,dtype="<f4",count=count*12).reshape(-1,4,3)
        start+=48*count
    assert start<=len(blob)
    return blob,groups


@lru_cache(None)
def parts(name,lod):
    lily=name in LILIES
    source=DECOR if lily else WORLD
    label=name+("_Form"+str(lod) if lod else "")
    vertices,triangles=source.geometry(label)
    slots=source.table(source.shapes[label]["attributes"]["TEXCOORD_0"])[:,0].astype(int)
    # Inspect the flowers including supporting stalks. Lower foliage growing
    # together at the roots does not count as a collision of the blooms.
    code=slots[triangles[:,0]]
    assert (slots[triangles]==code[:,None]).all()
    petal=np.isin(code,[13,32,33,44,45,56,59] if lily else [12,30,5,8])
    if lily:
        keep=~np.isin(code,[34,57])
    elif name in ("Orchid","OrchidSpray"):
        keep=~np.isin(code,[10,11])
    else:
        keep=code!=11
    return vertices.astype(float),triangles,triangles[keep],petal[keep]


class Flower:
    def __init__(self,name,index,pose):
        self.name=name
        self.id=f"{name}{index}"
        self.into=pose
        self.m=pose.astype(float)
        self.position=self.m[3].copy()

    def orient(self,data):
        root,old,new=[np.array(q,dtype='<f4').reshape(-1,3) for q in data]
        assert np.allclose(self.position,root[0],rtol=0.,atol=.002),self.id
        assert np.allclose(new.T@new,old.T@old,atol=3.e-6)
        assert np.linalg.det(new)>0.
        if np.array_equal(self.into[:3],new):return
        assert np.allclose(self.into[:3],old,rtol=0.,atol=.00002),self.id
        self.m[:3]=new
        self.into[:3]=new


def glasshouse(key):
    bodies=[]
    files=[]
    for path,extra in [(ASSETS/"Scenery"/(key+".scape"),False),(OUT/(key+".decor"),True)]:
        blob,groups=blooms(path,extra)
        files.append((path,blob))
        for name,group in groups.items():
            for j,matrix in enumerate(group):
                bodies.append(Flower(name,j,matrix))
    return bodies,files



def wind(name,v):
    # The displacement factor is clamped in blossom.gdshaderinc. The
    # whole rectangle includes every combination of phase and wave time.
    if name in LILIES:return np.broadcast_to([.2412,0.,.0975],v.shape)
    if name in ("Starvine","Trumpet"):
        t=np.clip((v[:,1]-13.)/18.,0.,1.)
        w=.331+1.47*t*t*(3.-2.*t)
        return w[:,None]*[.177,0.,.133]
    return np.broadcast_to([.177,0.,.133],v.shape)


@lru_cache(None)
def joints(name):
    points={}
    for level in range(4):
        v,_,tri,petals=parts(name,level)
        c=v[tri].mean(1)
        # Each triangle goes into one height band regardless of the
        # extent of that face. Both heads of Trumpet get their own bands.
        h=c[:,1]
        # Refine each 5 m band once. This separates the shoulder of a
        # seed pod from its much narrower tip. Keep the whole triangle,
        # including its full wind envelope, in the chosen band.
        grade=np.floor(h/2.5).astype(int).clip(0,13)
        if name=="Trumpet":grade+=14*((h>=19.)&(c[:,0]>0))
        grade+=32*petals
        for k in np.unique(grade):
            points.setdefault(k,[]).append(v[np.unique(tri[grade==k])])
    groups=[]
    for k in sorted(points,reverse=True):
        xyz=np.vstack(points[k])
        amp=wind(name,xyz)
        groups.append((k>=32,xyz,amp))
    return groups


def form(name,m):
    vs=joints(name)
    local=m[:3]@DIR
    offset=m[3]@DIR
    low=[]
    high=[]
    for petal,v,pad in vs:
        s=v@local
        w=pad@np.abs(local)
        low.append((s-w).min(0))
        high.append((s+w).max(0))
    return np.array(low)+offset-.012,np.array(high)+offset+.012,sum(x[0] for x in vs)


def cross(a,b):
    lo,hi,p=a
    x,y,q=b
    m=np.minimum(hi[:,None,:3]-x[:,:3],y[:,:3]-lo[:,None,:3]).min(-1)
    m[p:,q:]=-1.
    i,j=np.where(m>=0.)
    if not len(i):return 0.
    h=np.minimum(hi[i]-x[j],y[j]-lo[i]).min(-1)
    return max(0.,float(h.max()))


def problems(items):
    pairs=[]
    for j,item in enumerate(items):
        for other in items[:j]:
            score=cross(item.zone,other.zone)
            if score:pairs.append((item,other,score))
    return pairs


def road_setup(key):
    head,data=read(ASSETS/'roads'/(key+'.road'))
    v,t=driving_zone(head,data.reshape(-1,15).astype(float))[:2]
    tri=v[np.asarray(t)]
    low=tri.min(1)
    high=tri.max(1)
    def close(p,r):
        ids=np.flatnonzero(((high>=p-r)&(low<=p+r)).all(1))
        if not len(ids):return None
        support=(tri[ids].reshape(-1,3)@DIR).reshape(len(ids),3,-1)
        return support.min(1),support.max(1),len(ids)
    return close


def verify(key,apply):
    bodies,files=glasshouse(key)
    if apply:
        turns=json.loads((HERE/"bouquet.json").read_bytes())[key]
        for b in bodies:
            if b.id in turns:b.orient(turns.pop(b.id))
        assert not turns
    models={}
    scene=Setting(key,models)
    head,_=read(OUT/(key+'.decor'))
    pots=scene.anchors("Planter")
    x,t=WORLD.geometry("Planter")
    pot=mesh(x,t.tolist())
    road=road_setup(key)
    for b in bodies:
        distances=np.linalg.norm(pots[:,3]-b.position,axis=1)
        support=pots[distances.argmin()]
        inv=np.linalg.inv(support[:3])
        for k in range(4):
            v,f,*_=parts(b.name,k)
            local=(v@b.m[:3]+b.position-support[3])@inv
            assert pot.overlap(mesh(local,f.tolist())),(key,b.id,"outside pot",k)
            if b.name in LILIES:
                label=b.name+str(k)
                models[label]=v,f,*head["models"][b.name][1:]
                assert scene.safe(label,b.m),(key,b.id,"camera clearance",k)
        b.zone=form(b.name,b.m)
        low,high,_=b.zone
        nearby=road(b.position,np.maximum(b.position-low[:,:3].min(0),high[:,:3].max(0)-b.position))
        assert nearby is None or not cross(b.zone,nearby),(key,b.id,"road clearance")
    bad=problems(bodies)
    if bad:raise ValueError([(a.id,b.id,round(d,4)) for a,b,d in bad])
    print(key,len(bodies),"flowers supported at four levels, no overlapping moving blooms")
    return files


if __name__=="__main__":
    for species in sorted(POTS|LILIES):
        for level in range(4):
            v,f,*_=parts(species,level)
            connected(v,f,species+" "+str(level))
    write="--apply" in sys.argv
    files=[pair for course in ("sp1","sp2") for pair in verify(course,write)]
    if write:
        for path,blob in files:
            if blob!=path.read_bytes():path.write_bytes(blob)
