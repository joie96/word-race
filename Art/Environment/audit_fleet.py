"""Audit the swept envelopes of the research boats, jets and satellites.

Run after test_specimens.gd --specimen-layout. The companion audit_specimens
checks road clearance and camera space. Here we also check other craft,
landmarks, outcrops, the tunnel shells and the four dive sites.
"""
from functools import lru_cache
from pathlib import Path
from itertools import combinations
import sys
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
sys.path.insert(0,str(HERE.parent))
from clearance import RES,lib,parse,mesh,driving_zone
from audit_specimens import TRAVEL,arrangements,stream,FOLDER,bounds_triangles
from audit_tunnels import tubes
from encounters import ENVELOPES,survey_sites
from grounding import Landscape
from habitat import Library

KIT=RES/"Scenery"
NATIVE=arrangements()


def placements(header,rows):
    offset=0
    for name,value in header.get("table",header.get("models")).items():
        count=value[0] if isinstance(value,list) else value
        limit=offset+count*12
        if count:yield name,rows[offset:limit].astype(float).reshape(-1,4,3)
        offset=limit


@lru_cache(maxsize=32)
def native(asset,slot):
    return stream(asset+"-"+slot)


def poses(key,name):
    return np.fromfile(FOLDER/(key+"-"+name+".poses"),dtype="<f4").astype(float).reshape(-1,4,3)


class Sweep:
    def __init__(self,name,index,pose):
        asset,slots,_=NATIVE[name]
        assert slots==["hull"]
        bound,_=native(asset,"hull")
        self.pose=pose
        self.origin=pose[3]
        self.inv=np.linalg.inv(pose[:3])
        self.tag=f"{name}-{index}"
        self.low,self.high=bound+np.array([-TRAVEL[name],TRAVEL[name]])
        vertices,self.tri=bounds_triangles(self.low,self.high)
        self.points=vertices@pose[:3]+self.origin
        self.a=self.points.min(0)
        self.b=self.points.max(0)
        self.local=mesh(vertices,self.tri)
        self.world=mesh(self.points,self.tri)

    def collision(self,v,tri,pad=0.):
        # The local slab test rejects empty corners of tilted world bounds.
        p=(v-self.origin)@self.inv
        a=self.low-pad
        b=self.high+pad
        if (p.max(0)<a).any() or (p.min(0)>b).any():return False
        if np.logical_and(p>=a,p<=b).all(axis=1).any():return True
        tree=mesh(p,tri.tolist() if isinstance(tri,np.ndarray) else tri)
        box=mesh(*bounds_triangles(a,b)) if pad else self.local
        return bool(box.overlap(tree))

    def occluded(self,land,water):
        # Both supported terrain strides, including interior grid cells.
        if self.b[1]>=water-.8:return "surface"
        grid=np.mgrid[0:1:13j,0:1:17j].reshape(2,-1).T
        xz=self.a[[0,2]]+grid*(self.b-self.a)[[0,2]]
        for stride in (1,2):
            h=land.heights(xz,stride=stride)
            if np.max(h)>=self.a[1]-.8:return "seabed"
        return ""


def craft(key,header,rows):
    result=[]
    for name,group in placements(header,rows):
        if name not in TRAVEL:continue
        real=poses(key,name)
        assert len(group)==len(real)
        if name=="Nautilus":
            assert np.allclose(group,np.reshape(list(survey_sites(key)),(-1,4,3)),atol=.0002)
            assert all(np.linalg.norm(a[3]-b[3])>=178 for a,b in combinations(group,2))
        if name=="Shuttle":
            group[group[:,1,1]<0,:2]*=-1.
            assert np.all(real[:,1,1]>=0.)
        # Rendering cells can change the order but not centre or heading.
        ids=np.argmin(np.linalg.norm(real[:,None,3]-group[None,:,3],axis=2),axis=0)
        assert len(np.unique(ids))==len(group) and np.allclose(group,real[ids],rtol=0.,atol=.0003)
        result.extend(Sweep(name,i,pose) for i,pose in enumerate(real[ids]))
    return result


@lru_cache(maxsize=8)
def artist(kit):
    return Library(KIT/"Detail"/(kit+".glb"))


def surroundings(key,header,rows):
    for name,group in placements(header,rows):
        if name in TRAVEL:continue
        if name=="Buoy":
            yield name,group,[artist("Collection").geometry("BeaconA")],.78
            continue
        if name in NATIVE and name not in ENVELOPES:continue
        stages=[name]+[name+"_Form"+str(i) for i in range(1,4)]
        yield name,group,[lib[s] for s in stages if s in lib],0.
    for suffix in ("","-collection"):
        info,data=parse(KIT/"Detail"/(key+suffix+".decor"))
        source=artist(info["kit"])
        for name,group in placements(info,data):
            if name in NATIVE:continue
            parts=info.get("finishes",{}).get(name,{name:None})
            stages=[part+suffix for part in parts for suffix in ("","_Form1","_Form2","_Form3")]
            forms=[source.geometry(s) for s in stages if s in source.shapes]
            yield name,group,forms,.78 if name=="Beacon" else 0.
    for file in sorted(FOLDER.glob(key+"-*.poses")):
        name=file.stem.split("-",1)[1]
        if name in TRAVEL or name in ENVELOPES:continue
        asset,slots,sway=NATIVE[name]
        forms=[layer for slot in slots for layer in native(asset,slot)[1]]
        yield name,poses(key,name),forms,{"IslandMaple":1.54,"IslandBorder":2.64}.get(name,1.7*sway)


def contacts(key):
    header,rows=parse(KIT/(key+".scape"))
    hulls=craft(key,header,rows)
    assert hulls,key
    reports=[]
    if header["size"]:
        land=Landscape(header,rows)
        for ship in hulls:
            if ship.tag.startswith("Lifeboat-"):
                assert abs(ship.origin[1]-header["water"]-.2)<.001
                continue
            hit=ship.occluded(land,header["water"])
            if hit:reports.append((ship.tag,hit))
    if header["tubes"]:
        road,tracks=parse(RES/"roads"/(key+".road"))
        _,_,links,_=driving_zone(road,tracks.reshape(-1,15).astype(float))
        for route,start,stop,_,a,b,wall,*_ in tubes(links,header):
            for ship in hulls:
                if np.all(ship.a<=b) and np.all(ship.b>=a) and ship.world.overlap(wall):
                    reports.append((ship.tag,"tube",route,start,stop))
    for one,two in combinations(hulls,2):
        if np.all(one.a<=two.b) and np.all(one.b>=two.a) and one.collision(two.points,two.tri):
            reports.append((one.tag,two.tag))
    checks=0
    for name,transforms,layers,margin in surroundings(key,header,rows):
        assert layers,(name,key)
        for j,(v,tri) in enumerate(layers):
            lo,hi=v.min(0),v.max(0)
            center=((lo+hi)*.5)@transforms[:,:3]+transforms[:,3]
            half=((hi-lo)*.5+margin)@np.abs(transforms[:,:3])
            a,b=center-half,center+half
            for ship in hulls:
                ids=np.where(((b>=ship.a)&(a<=ship.b)).all(1))[0]
                for i in ids:
                    t=transforms[i]
                    checks+=1
                    pad=margin*np.linalg.norm(t[:3]@ship.inv,axis=0).max()*1.74
                    if ship.collision(v@t[:3]+t[3],tri,pad):
                        reports.append((ship.tag,name,i,j))
    print(key,len(hulls),"moving hulls,",checks,"close shapes,",len(reports),"conflicts",flush=True)
    for conflict in reports[:24]:print(key,*conflict,flush=True)
    return len(reports)


if __name__=="__main__":
    issues=sum(contacts(code) for code in ("sc1","sc2","vc1","vc2","sp1","sp2"))
    if issues and "--strict" in sys.argv:raise RuntimeError("Craft overlap their surroundings")
