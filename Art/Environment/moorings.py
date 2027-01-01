"""Audit the fixed moorings once both sea routes and their details exist.

'--fit' keeps a subset of the existing anchors. Never adjust a road, the
shape of the sea floor, or a nearby animal. The high quality CC0 buoy and
the smaller buoys share the same swept dimensions and material in the game.
"""
from collections import Counter
import json
import struct
import sys
import numpy as np
from mesh_table import ASSETS,MeshTable

SEA=ASSETS/"Scenery"
FLOATS=("Beacon","Buoy","Lifeboat")
GUESTS=("Nautilus","BannerFish","MoonRay","NightBells","GreenTurtle")
BUOY=np.array([2.62,7.99,2.4])
BOAT=np.array([2.59,4.87,8.15])


class PlacementFile:
    def __init__(self,file):
        self.path=file
        data=file.read_bytes()
        self.magic=data[:4]
        assert self.magic in (b'WRS2',b'WRD1')
        p=8+struct.unpack_from("<I",data,4)[0]
        self.meta=json.loads(data[8:p])
        self.table=self.meta.get('models',self.meta.get('table'))
        self.poses={}
        for name,value in self.table.items():
            n=value[0] if isinstance(value,list) else value
            self.poses[name]=np.frombuffer(data,"<f4",count=n*12,offset=p).reshape(-1,4,3)
            p+=n*48
        self.rest=data[p:]

    def store(self,keep):
        changed=False
        for name,ids in keep.items():
            if name not in self.table:continue
            if len(ids)==len(self.poses[name]):continue
            assert len(ids)>0 and ids==sorted(set(ids))
            self.poses[name]=self.poses[name][ids]
            if isinstance(self.table[name],list):
                self.table[name][0]=len(ids)
            else:self.table[name]=len(ids)
            changed=True
        if not changed:return
        metadata=json.dumps(self.meta,separators=(',',':')).encode()
        raw=b''.join(m.tobytes() for m in self.poses.values())
        self.path.write_bytes(self.magic+struct.pack("<I",len(metadata))+metadata+raw+self.rest)

    def geometry(self):
        kit=self.meta.get("kit")
        lib=MeshTable(SEA/"Detail"/(kit+".glb")) if kit else MeshTable()
        for name,rows in self.poses.items():
            if name in FLOATS or name in GUESTS:continue
            parts=self.meta.get("finishes",{}).get(name,{name:None})
            for part in parts:
                for suffix in ("","_Form1","_Form2","_Form3"):
                    tag=part+suffix
                    if tag not in lib.shapes:
                        assert suffix,tag
                        continue
                    bounds=lib.box(tag)
                    centre=bounds.mean(0)@rows[:,:3]+rows[:,3]
                    size=(bounds[1]-bounds[0])*.5@np.abs(rows[:,:3])
                    yield name,tag,rows,centre-size,centre+size,lib


def overlap(v,r):
    # Separating axes of the local box and each triangle. Reject the
    # axis-aligned slabs first, then the face normal and nine edge axes.
    v=v[((v.max(1)>=-r)&(v.min(1)<=r)).all(1)]
    if not len(v):return False
    edges=np.roll(v,-1,axis=1)-v
    normals=np.cross(edges[:,0],edges[:,1])
    v=v[np.abs((v[:,0]*normals).sum(1))<=np.abs(normals)@r]
    if not len(v):return False
    if (np.abs(v)<=r).all(2).any():return True
    edges=np.roll(v,-1,axis=1)-v
    for axis in np.eye(3):
        directions=np.cross(edges,axis)
        dots=directions@v.transpose(0,2,1)
        extent=np.abs(directions)@r
        valid=((dots.min(2)<=extent)&(dots.max(2)>=-extent)).all(1)
        if not np.any(valid):return False
        v,edges=v[valid],edges[valid]
    return True


def openings(key,height):
    # Same horizontal section of the slanted tube as Landscape.water.
    data=(ASSETS/"roads"/(key+".road")).read_bytes()
    end=8+int.from_bytes(data[4:8],"little")
    head=json.loads(data[8:end])
    records=np.frombuffer(data,"<f4",offset=end).astype(float).reshape(-1,15)
    start=0
    for link in head['links']:
        rows=records[start:start+link['count']]
        start+=link['count']
        centre=rows[:,:3]+1.35*rows[:,6:9]
        for i in np.flatnonzero(np.diff(centre[:,1]>=height)):
            a,b=centre[i:i+2]
            axis=rows[i,[3,5]]
            axis=axis*min(1.,.974/max(1e-8,np.linalg.norm(axis)))
            yield (a+(b-a)*((height-a[1])/(b[1]-a[1])))[[0,2]],axis


def reason(name,pose,placed,holes,obstacles):
    offset=pose[3]
    scale=np.linalg.norm(pose[1])
    boat=name=="Lifeboat"
    radius=(10.7 if boat else 3.9)*scale
    for centre,axis in holes:
        d=offset[[0,2]]-centre
        if np.sqrt(max(0.,d@d-(d@axis)**2))<16.+radius:return "tunnel"
    for old,extent,kind in placed:
        gap=19.5 if boat or kind=="Lifeboat" else 17.5
        if np.linalg.norm(old-offset)<max(radius+extent,gap):return kind
    half=BOAT if boat else BUOY
    width=half@np.abs(pose[:3])
    inv=np.linalg.inv(pose[:3])
    for family,tag,instances,low,high,lib in obstacles:
        near=np.where(((high>=offset-width-1.)&(low<=offset+width+1.)).all(1))[0]
        if not len(near):continue
        v,tri=lib.geometry(tag)
        for i in near:
            other=instances[i]
            local=v@(other[:3]@inv)+(other[3]-offset)@inv
            if overlap(local[tri],half+.62/scale):return family
    placed.append((offset,radius,name))
    return None


def audit(key,fit=False):
    stage=PlacementFile(SEA/(key+".scape"))
    collection=PlacementFile(SEA/"Detail"/(key+"-collection.decor"))
    small=PlacementFile(SEA/"Detail"/(key+".decor"))
    water=stage.meta["water"]
    holes=list(openings(key,water))
    obstacles=[part for source in (stage,collection,small) for part in source.geometry()]
    keep={}
    placed=[]
    total=0
    # Give launches priority over navigation marks, then preserve the
    # channel markers already checked against the depth of the banks.
    for name in ("Lifeboat","Beacon","Buoy"):
        rows=(collection if name=="Beacon" else stage).poses[name]
        assert np.allclose(rows[:,3,1],water+{"Lifeboat":.2,"Beacon":-.18,"Buoy":0.}[name])
        keep[name]=[]
        skipped=Counter()
        for i,pose in enumerate(rows):
            conflict=reason(name,pose.astype(float),placed,holes,obstacles)
            if conflict:skipped[conflict]+=1
            else:keep[name].append(i)
        print(key,name,len(keep[name]),"of",len(rows),"clear",dict(skipped),flush=True)
        total+=sum(skipped.values())
    if fit and total:
        for source in (stage,collection):source.store(keep)
        return audit(key,False)
    return total


if __name__=="__main__":
    conflicts=sum(audit(key,"--fit" in sys.argv) for key in ("sc1","sc2"))
    if conflicts and "--strict" in sys.argv:raise RuntimeError("Overlapping moorings")
