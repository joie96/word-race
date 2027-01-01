"""Separate overlapping stones in the two belts without moving the stations.

Use Blender in background mode after orbits.py, the detail kits and the
native specimen import. Default is read-only. --fit edits the translations
of loose stones only. Keep the existing rotations, scale and population.
"""
from pathlib import Path
from functools import lru_cache
import sys
import struct
import numpy as np
from mathutils.bvhtree import BVHTree

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from orbits import Setting,Port,Library,ASSETS,OUT,library,SHARDS
from audit_specimens import stream,arrangements,close_geometry
from clearance import parse,driving_zone,RES

SOURCES=arrangements()
BELT={"Meteor"+str(k) for k in range(6)}


def blocks(path,collection):
    """Expose the exact twelve floats that the renderer will read."""
    header,_=parse(path)
    blob=bytearray(path.read_bytes())
    start=8+struct.unpack_from("<I",blob,4)[0]
    table=header["models" if collection else "table"]
    groups={}
    for name,row in table.items():
        count=row[0] if collection else row
        if name in (SHARDS if collection else BELT):
            groups[name]=np.frombuffer(blob,offset=start,dtype="<f4",count=count*12).reshape(-1,4,3)
        start+=48*count
    assert start<=len(blob)
    return blob,groups


@lru_cache(None)
def forms(name):
    if name in SOURCES:
        model,slots,_=SOURCES[name]
        assert slots==["meteor"]
        return [(v.astype(float)*.1,np.asarray(t)) for v,t in stream(model+"-meteor")[1]]
    if name in SHARDS:
        kit=Library(OUT/"Collection.glb")
        return [kit.geometry(name+"A"+suffix) for suffix in ("","_Form1","_Form2","_Form3")
                if name+"A"+suffix in kit.shapes]
    return [library().geometry(name)]


def directions(count):
    i=np.arange(count,dtype=float)
    y=(2.*i+1.)/count-1.
    r=np.sqrt(1.-y*y)
    angle=i*2.39996323
    return np.stack((r*np.cos(angle),y,r*np.sin(angle)),axis=1)


AXES=np.vstack([np.eye(3),directions(37)])
RAYS=directions(132)


class Stone:
    def __init__(self,name,index,pose):
        self.tag=name+"-"+str(index)
        self.pose=pose
        self.p=pose[3].astype(float)
        self.levels=forms(name)
        self.basis=pose[:3].astype(float)
        cloud=np.vstack([v for v,t in self.levels])@self.basis
        self.radius=np.linalg.norm(cloud,axis=1).max()
        self.low=cloud.min(0)
        self.high=cloud.max(0)
        self.bounds=None
        self._trees=None

    def clear_cache(self):
        self._trees=None
        self.bounds=None

    def slabs(self):
        if self.bounds is None:
            cloud=np.vstack([v for v,t in self.levels])@self.basis
            d=cloud@AXES.T
            self.bounds=(d.min(0),d.max(0))
        return self.bounds

    def trees(self):
        if self._trees is None:
            self._trees=[]
            for vertices,faces in self.levels:
                v=vertices@self.basis+self.p
                self._trees.append((BVHTree.FromPolygons(v.tolist(),faces.tolist(),all_triangles=True),v[0]))
        return self._trees


def buried(point,bvh):
    # A rock enclosed entirely by a larger one has no intersecting faces.
    # Check odd parity on three rays so gaps in an open scan do not count.
    for d in RAYS[::47]:
        pos=point.copy()
        for k in range(64):
            hit,_,_,_=bvh.ray_cast(pos,d,400.)
            if hit is None:break
            pos=np.array(hit)+d*.001
        if k%2==0:return False
    return True


def overlaps(stones):
    centres=np.stack([s.p for s in stones])
    radii=np.array([s.radius for s in stones])
    conflicts=set()
    for j,b in enumerate(stones):
        for i in np.flatnonzero(np.linalg.norm(centres[:j]-b.p,axis=1)<radii[:j]+b.radius):
            a=stones[i]
            offset=b.p-a.p
            if (a.low>b.high+offset).any() or (b.low+offset>a.high).any():continue
            if any(u.overlap(v) or buried(p,v) or buried(q,u)
                   for u,p in a.trees() for v,q in b.trees()):
                conflicts.add((int(i),j))
    for shape in stones:shape.clear_cache()
    return conflicts


def escapes(stones,index,far):
    """For each direction intersect the moving support planes with every
    nearby neighbour. Exit the union of forbidden translation intervals.
    This accounts for the two lobes and the orientation of a long shard
    without pushing it out by the full bounding sphere diameter.
    """
    s=stones[index]
    near=[b for b in stones if b is not s and np.linalg.norm(s.p-b.p)<s.radius+b.radius+far+1.]
    if not near:return [(0.,s.p)]
    low,high=s.slabs()
    nearby=np.stack([b.p for b in near])
    rays=s.p-nearby
    rays=np.vstack([RAYS,rays/np.maximum(np.linalg.norm(rays,axis=1,keepdims=True),.000001)])
    a=(nearby-s.p)@AXES.T
    minimum=a-high+np.stack([b.slabs()[0] for b in near])-.51
    maximum=a-low+np.stack([b.slabs()[1] for b in near])+.51
    speed=rays@AXES.T
    scale=1./np.where(abs(speed)<1e-10,1e-10,speed)
    left=minimum[:,None,:]*scale
    right=maximum[:,None,:]*scale
    start=np.minimum(left,right).max(2)
    stop=np.maximum(left,right).min(2)
    active=stop>=start
    found=[]
    # If the nearest free pocket falls in the approach to a jump or
    # inside a station, continue along that ray to the next opening.
    t=np.zeros(len(rays))
    for k in range(min(38,1+int(far/3.5))):
        for _ in range(len(near)):
            hit=active&(start<=t)&(t<=stop)
            if not hit.any():break
            t=np.maximum(t,np.max(np.where(hit,stop+.028,-1.),axis=0))
        found.extend((t[j],s.p+t[j]*rays[j]) for j in np.flatnonzero((t>0.)&(t<=far)))
        t+=3.5 if k<9 else 6.5
        if t.min()>far:break
    return sorted(found,key=lambda entry:entry[0])


def free(s,port,stone,q):
    r=stone.radius
    if not port.clear(q,r+.38) or s.distance(q)<r+35.:return False
    if s.key=="sp2":
        # The receiver and the loop have to stay recognisable from below.
        return np.linalg.norm((q-[168.,-50.,-216.])/[95.,59.,146.])>=1.14+r*.016
    ramp=s.roads[1][0,:3]
    vector=(s.roads[1][-1,:3]-ramp)*[1.,0.,1.]
    vector/=np.linalg.norm(vector)
    x,y,z=(q-ramp)@np.cross(vector,[0.,1.,0.]),q[1]-ramp[1],(q-ramp)@vector
    # Small chips already inside the launch backdrop may move a few
    # metres further from its optical axis. Keep the centre line clear
    # without pushing a three-metre object a hundred metres down-course.
    if r<6. and np.linalg.norm(q-stone.p)<8.:
        w=stone.p-ramp
        side=w@np.cross(vector,[0.,1.,0.])
        depth=max(15.,w@vector)
        old=(np.hypot(side,w[1])-r)/depth
        if (np.hypot(x,y)-r)/max(15.,z)>=old:return True
    if -84.-r<z<360.+r and -158.-r<x<133.+r and abs(y)<124.+r:return False
    return not (z>=334. and -.96*z<x<.215*z and abs(y)<155. and r>7.)


def settle(s,port,stones,pairs):
    fixed={}
    while pairs:
        freq={}
        for pair in sorted(pairs):
            for i in pair:freq[i]=freq.get(i,0)+1
        ranks=sorted(freq,key=lambda i:(-freq[i],stones[i].radius,i))
        nearby=ranks[0]
        if freq[nearby]==1:
            edge=next(e for e in sorted(pairs) if nearby in e)
            attempts=[nearby,*[i for i in edge if i!=nearby]]
        else:attempts=ranks
        best=None
        for distance in (33.,92.,154.):
            for i in attempts:
                stone=stones[i]
                if best and freq[i]<freq[best[1]]:break
                for t,q in escapes(stones,i,distance):
                    target=q.astype("<f4").astype(float)
                    cost=t*(1.+stone.radius*.021)
                    if best and cost>=best[0]:break
                    if free(s,port,stone,target):
                        best=(cost,i,target,t)
                        break
                if best and freq[best[1]]>1:break
            if best:break
        if not best: raise RuntimeError("No unobstructed slot for "+stones[nearby].tag)
        _,i,target,t=best
        stone=stones[i]
        fixed[stone.tag]=t
        stone.pose[3]=target
        stone.p=target
        stone.clear_cache()
        pairs={edge for edge in pairs if i not in edge}
    return fixed


def check(key,plan,fit):
    s=Setting(key,{})
    port=Port(s)
    sources=[ASSETS/"Scenery"/(key+".scape"),OUT/(key+"-collection.decor")]
    output={}
    stones=[]
    for i,path in enumerate(sources):
        table,parts=blocks(path,i>0)
        output[path]=table
        for label,group in parts.items():
            for j,pose in enumerate(group):
                stones.append(Stone(label,j,pose))
    bad=overlaps(stones)
    print(key,len(stones),"loose rocks,",len(bad),"intersecting pairs",flush=True)
    if bad and (plan or fit):
        fixed=settle(s,port,stones,bad)
        print(key,"changed",len(fixed),"centres, median %.2f m, maximum %.2f m"%(np.median(list(fixed.values())),max(fixed.values())),flush=True)
        for tag,d in sorted(fixed.items()):print(key,tag,round(d,3))
        bad=overlaps(stones)
    road,data=parse(RES/"roads"/(key+".road"))
    query=close_geometry(*driving_zone(road,data.reshape(-1,15).astype(float))[:2])
    for stone in stones:
        assert port.visible(stone.p,stone.radius),stone.tag+" blocks loop"
        nearest=port.gap(stone.p)
        if nearest.min()<stone.radius+3.5:
            for j in np.flatnonzero(nearest<stone.radius+.1):
                surface=port.shape(*port.stations[j])
                assert not any(b.overlap(surface) for b,_ in stone.trees()),stone.tag+" station collision"
        local=query(stone.p+.5*(stone.high+stone.low),.5*(stone.high-stone.low))
        if local:
            assert not any(b.overlap(local[0]) for b,_ in stone.trees()),stone.tag+" track collision"
    if not bad and fit:
        for path,blob in output.items():
            if path.read_bytes()!=blob:path.write_bytes(blob)
    return len(bad)


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    total=sum(check(key,"--plan" in args,"--fit" in args) for key in ("sp1","sp2"))
    if total and "--strict" in args:raise RuntimeError("Colliding loose rocks")
