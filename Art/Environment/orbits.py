"""Separate free asteroids from the stations without changing their orbits' style.

Run after clearance.py and the Voyager workshop, before scattering fragments.
Only the translation of a loose Meteor0..5 with insufficient clearance may
change. The receiver's rock, all structures, tracks and other transforms stay fixed.
"""
from pathlib import Path
import struct
import sys
import numpy as np
from mathutils.bvhtree import BVHTree

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from setting import Setting,ASSETS,OUT,read,unit
from habitat import library,Library

STATIONS=("Halo Wheel Citadel Dome Terminal SkyDock Orbiter Dish TrackingBase "
          "Biosphere Meridian BotanicCollar LockRing Collector PrismGate Dynamo "
          "Shuttle Repeater BeamColumn Emitter StartArch Scout LightMast").split()
SHARDS=("Gabbro","LunarGlass","Breccia")


def decorations(key,suffix=""):
    info,data=read(OUT/(key+suffix+".decor"))
    n=0
    for name,row in info["models"].items():
        poses=data[n:n+row[0]*12].reshape(-1,4,3)
        n+=row[0]*12
        yield name,poses
    assert n==len(data)


class Port:
    """Station volumes in their local frame. Includes added aerials, hatches,
    antennae and space for the rotating docks. All numbers are in metres.
    """
    def __init__(self,s):
        self.stations=[]
        self.boxes=[]
        lib=library()
        for name in STATIONS:
            for m in s.anchors(name):self.add(lib,name,m)
        kit=Library(OUT/"Voyager.glb")
        for name,poses in decorations(s.key):
            for m in poses:self.add(kit,name,m)
        self.pos,self.axes,self.half=map(np.array,zip(*self.boxes))
        self.tree={}
        self.views=None
        if s.key=="sp2":
            # The high mast and the central wheel bracket the approach.
            # Preserve the view through the loop for all lanes and both
            # ends of the moving flyby, including while rounding the bend.
            tower=min(s.anchors("Citadel"),key=lambda m:np.linalg.norm(m[3]-[320.,51.,211.]))
            hub=min(s.anchors("Halo"),key=lambda m:np.linalg.norm(m[3]-[198.,26.,254.]))
            views=[]
            for d in (936.,949.,961.,974.,988.):
                base,a,_=s.at(d,2)
                eye=base+5.8*a[1]
                for target,span in ((tower[3],22.),(tower[3]-[0.,36.,0.],16.),
                                    (hub[3],39.)):
                    for t in np.linspace(.19,.97,19):
                        views.append((*((1.-t)*eye+t*target),span*t+8.))
            self.views=np.array(views)

    def add(self,lib,name,m):
        lo,hi=lib.box(name)
        if name in ("Wheel","DockingPods"):
            width=max(abs(lo[0]),abs(lo[2]),hi[0],hi[2])
            lo[[0,2]],hi[[0,2]]=-width,width
        if name=="Halo": # both hatch approaches
            lo[0],hi[0]=-34.,34.
        size=np.linalg.norm(m[:3],axis=1)
        self.boxes.append(((lo+hi)*.5@m[:3]+m[3],m[:3]/size[:,None],(hi-lo)*.5*size))
        self.stations.append((lib,name,m))

    def gap(self,p):
        d=np.abs(np.einsum("ni,nji->nj",p-self.pos,self.axes))-self.half
        return np.linalg.norm(np.maximum(d,0.),axis=1)

    def visible(self,p,r):
        return self.views is None or np.all(np.linalg.norm(self.views[:,:3]-p,axis=1)>self.views[:,3]+r)

    def clear(self,p,r):
        return np.min(self.gap(p))>r+3.5 and self.visible(p,r)

    @staticmethod
    def shape(lib,name,m):
        v,f=lib.geometry(name)
        return BVHTree.FromPolygons((v@m[:3]+m[3]).tolist(),f.tolist(),all_triangles=True)

    def verify(self,lib,name,m,r):
        maybe=np.where(self.gap(m[3])<=r+.1)[0]
        if len(maybe)==0:return set()
        rock=self.shape(lib,name,m)
        hits=set()
        for i in maybe:
            if i not in self.tree:self.tree[i]=self.shape(*self.stations[i])
            if rock.overlap(self.tree[i]):hits.add(self.stations[i][1])
        return hits


def fragments(s,port):
    from collections import Counter
    seen=Counter()
    for name,poses in decorations(s.key,"-collection"):
        if name not in SHARDS:continue
        lib=Library(OUT/"Collection.glb")
        for m in poses:
            seen.update(port.verify(lib,name+"A",m,24.))
    print(s.key,"smaller fragments",dict(seen))
    return sum(seen.values())


def rebuild(key,fit,audit):
    from collections import Counter
    s=Setting(key,{})
    port=Port(s)
    src=ASSETS/"Scenery"/(key+".scape")
    b=bytearray(src.read_bytes())
    off=8+struct.unpack_from("<I",b,4)[0]
    rocks=[]
    for name,total in s.scene["table"].items():
        if name in {"Meteor"+str(i) for i in range(6)}:
            v,_=library().geometry(name)
            for i,m in enumerate(s.anchors(name)):
                radius=np.max(np.linalg.norm(v@m[:3],axis=1))
                rocks.append((name,i,m,radius,off+48*i+36))
        off+=48*total
    near=Counter()
    hits=Counter()
    move=[]
    centres=np.stack([m[3] for _,_,m,_,_ in rocks])
    sizes=np.array([r for _,_,_,r,_ in rocks])
    for j,(name,i,m,r,start) in enumerate(rocks):
        gap=port.gap(m[3])
        if gap.min()>r+3.5:
            if port.visible(m[3],r):continue
            near.update(["Approach"])
        else:near.update([port.stations[gap.argmin()][1]])
        hits.update(port.verify(library(),name,m,r))
        move.append(j)
    print(key,"contacts by mesh",dict(hits),"inside station margin",len(move),dict(near),flush=True)
    if fit and move:
        # Keep each displaced rock close to its original belt. Prefer an
        # empty pocket above or below the track over the middle of a bend.
        for j in sorted(move,key=lambda k:-sizes[k]):
            name,i,m,r,start=rocks[j]
            p=m[3].copy()
            attempt=0
            while attempt<700:
                h=(attempt//27+1)*(18.+.54*r)
                d=unit(np.array([s.rng.uniform(-1.,1.) for _ in range(3)]))
                q=np.array(p+h*d,dtype='<f4')
                attempt+=1
                if s.distance(q)<r+49. or not port.clear(q,r+1.):continue
                if key=="sp2" and np.linalg.norm((q-[168.,-50.,-216.])/[95.,59.,146.])<1.14+r*.016:continue
                if key=="sp1":
                    ramp=s.roads[1][0,:3]
                    fwd=unit((s.roads[1][-1,:3]-ramp)*[1.,0.,1.])
                    y=q[1]-ramp[1]
                    x,z=(q-ramp)@np.cross(fwd,[0.,1.,0.]),(q-ramp)@fwd
                    if -84.-r<z<360.+r and -158.-r<x<133.+r and abs(y)<124.+r:continue
                    if z>=334. and -.96*z<x<.215*z and abs(y)<155. and r>7.:continue
                dists=np.linalg.norm(centres-q,axis=1)-sizes
                dists[j]=np.inf
                if min(dists)<r+.7:continue
                centres[j]=q
                b[start:start+12]=q.tobytes()
                break
            else:raise ValueError((key,name,i))
        assert all(port.clear(q,r) for q,r in zip(centres,sizes))
        src.write_bytes(b)
        return rebuild(key,False,False)
    return len(move)+(fragments(s,port) if audit else 0)


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    count=sum(rebuild(key,"--fit" in args,"--audit" in args) for key in ("sp2","sp1"))
    if count and "--strict" in args:raise RuntimeError("Obstructed station")
