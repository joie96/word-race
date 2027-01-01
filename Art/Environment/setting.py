"""Place decorative models and reject intersections with the racing corridor.

Project space is X right, Y up, -Z forward. Frames are row-major here, rows
are the three basis columns and origin used by Godot. This module never writes
the layout, scenery, colliders or gameplay graph.
"""
import json
import math
from math import sin, cos, pi, tau
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
import numpy as np
from pathlib import Path
import random
import struct
from grounding import Landscape

ASSETS = Path(__file__).resolve().parents[2]/"Game/assets"
OUT = ASSETS/"Scenery/Detail"
COURSES = {
    "reactor": ["clng"], "sunbird": ["ed1","ed2"],
    "zephyr": ["vc2","vc1"], "voyager": ["sp2","sp1"],
    "summit": ["om1","om2"], "pelagic": ["sc2","sc1"],
    "tundra": ["ic2","ic1"], "orchard": ["vj2","vj1"]
}
UP = np.array([0.,1.,0.])
ZERO = np.zeros(3)


def read(path):
    b = path.read_bytes()
    end = 8+struct.unpack_from("<I",b,4)[0]
    return json.loads(b[8:end]),np.frombuffer(b,dtype="<f4",offset=end)


def unit(direction):
    return direction/max(np.linalg.norm(direction),1.e-6)


def heading(fwd,up=UP):
    right = unit(np.cross(fwd,up))
    return np.stack((right,up,np.cross(right,up)))


def angle(turn):
    c,s = cos(turn),sin(turn)
    return np.array([[c,0.,s],[0.,1.,0.],[-s,0.,c]])


def scale_basis(basis,scale):
    return basis * (float(scale) if np.isscalar(scale) else np.array(scale)[:,None])


def envelope(links,roads,profile):
    """Cover both inner and outer paths, ramps, airborne paths, landing plates
    and the full quarter pipe. There is also space above and behind the roof
    for the chase camera and generous headroom in the direction of a stunt.
    """
    base = 0
    points,triangles = [],[]
    def strip(surface):
        nonlocal base
        n,m,_ = surface.shape
        idx = np.arange(n*m).reshape(n,m)[:-1,:-1].ravel()+base
        triangles.append(np.column_stack((idx,idx+1,idx+m)))
        triangles.append(np.column_stack((idx+m,idx+1,idx+1+m)))
        base += n*m
        points.append(surface.reshape(-1,3))
    for k,e in enumerate(links):
        a = roads[k]
        origin,up = a[:,:3],a[:,6:9]
        right = np.cross(a[:,3:6],up)
        width = a[:,9:10]+.86
        roof = 10.1 if e["air"] else 5.85
        section = np.stack([origin+up*h+right*width*side for h,side in
              [(-.86,-1),(.1,-1),(roof,-1),(roof,1),(.1,1),(-.86,1),(-.86,-1),
               (1.7,-1),(1.7,1),(.1,1),(.1,-1)]],axis=1)
        if not e["air"] and e["before"] and all(links[j]["air"] for j in e["before"]):
            strip(np.stack((section[0]-19.2*a[0,3:6], section[0])))
        strip(section)
        if e["wall"]:
            sign=e["wall"]
            bank=np.abs(a[:,10:11])
            r,travel,base_length=profile
            edge=a[:,9:10]-bank*base_length
            shell=[]
            for h in [-1.12,1.42,5.27]:
                arc=[]
                for pct in np.linspace(.001,1,14):
                    dist=((travel+base_length)*bank+.71)*pct
                    bend=np.clip(dist/r,0,pi/2)
                    x=edge+(r-h)*np.sin(bend)
                    y=r-(r-h)*np.cos(bend)+np.maximum(0,dist-r*pi/2)
                    arc.append(origin+sign*x*right+y*up)
                shell+=arc[::-1] if h==1.42 else arc
            strip(np.stack(shell,axis=1))
    v,t = np.vstack(points),np.vstack(triangles)
    return BVHTree.FromPolygons(v.tolist(),t.tolist(),all_triangles=True,epsilon=.027)


class Setting:
    def __init__(self,key,models):
        self.key = key
        self.models = models
        self.rng = random.Random("WorldRace/"+key+"/26")
        self.deco = {}
        self.rejected = {}
        self.scene,raw = read(ASSETS/"Scenery"/(key+".scape"))
        self.land = Landscape(self.scene,raw)
        self.water = self.scene["water"]
        self.items = {}
        n=0
        for model,count in self.scene["table"].items():
            self.items[model]=raw[n:n+count*12].reshape(-1,4,3).astype(float)
            n+=count*12
        self.head,data = read(ASSETS/"roads"/(key+".road"))
        self.length = self.head["length"]
        self.links = self.head["links"]
        rows = data.reshape(-1,15).astype(float)
        self.roads = []
        n=0
        for e in self.links:
            self.roads.append(rows[n:n+e["count"]])
            n+=e["count"]
        assert n==len(rows)
        self.zone = envelope(self.links,self.roads,self.head["wall_profile"])
        samples=rows[:,:3]+rows[:,6:9]*1.37
        self.tree=KDTree(len(samples))
        for i,p in enumerate(samples): self.tree.insert(p,i)
        self.tree.balance()
        self.centres=samples
        self.foundations={}
        self.radius_max=0.

    def anchors(self,name):
        return self.items.get(name,())

    def at(self,d,link=None):
        d%=self.length
        if link is None:
            link=min(self.head["path"],key=lambda k:max(0.,self.links[k]["begin"]-d,d-self.links[k]["end"]))
        e=self.links[link]
        q=self.roads[link]
        f=np.clip((d-e["begin"])/(e["end"]-e["begin"]),0.,1.)*(len(q)-1)
        i=min(len(q)-2,int(f))
        sample=q[i]+(q[i+1]-q[i])*(f-i)
        return sample[:3],heading(unit(sample[3:6]),unit(sample[6:9])),sample[9]

    def distance(self,p):
        return self.tree.find(p)[2]

    def floor(self,p):
        if not self.land.n:return -10000.
        return float(self.land.heights(np.array([[p[0],p[2]]]))[0])

    def safe(self,name,m):
        v,t,_,mode,_=self.models[name]
        world=v@m[:3]+m[3]
        lower,upper=world.min(axis=0),world.max(axis=0)
        centre=(lower+upper)*.5
        margin=[.09,.86,1.81,3.8,4.68,.09][mode]
        rad=np.linalg.norm(upper-lower)*.5+margin+.35
        # The furthest wall vertex is 36 m above its local knot.
        if self.distance(centre)>rad+46.:return True
        hits=self.tree.find_range(centre,rad+5.)
        if hits:
            for _,idx,_ in hits:
                p=self.centres[idx]
                if (p>lower-margin).all() and (p<upper+margin).all():
                    # Stop a road from running entirely inside a solid. Open
                    # structures over the road are checked by triangle below.
                    if ((upper-lower)[[0,2]]<19.).all():return False
        # Separate checks at the limits of a sway also protect the camera
        # when moving an assembly between sampled frames.
        probes=[ZERO]
        if mode in (1,2,3,4):
            probes.extend([UP*margin,-UP*margin, m[0]*.63, -m[0]*.63])
        polygons=t.tolist()
        for delta in probes:
            tree=BVHTree.FromPolygons((world+delta).tolist(),polygons,all_triangles=True,epsilon=.057)
            if tree.overlap(self.zone):return False
        return True

    def put(self,name,p,basis=0.,scale=1.,radius=0.):
        if np.isscalar(basis):basis=angle(basis)
        m=np.vstack((scale_basis(basis,scale),p)).astype('<f4')
        if not np.all(np.isfinite(m)) or np.linalg.det(m[:3])<=1.e-6:
            raise ValueError(f"{self.key}/{name} invalid transform {m}")
        if radius:
            i,j=math.floor(p[0]/48.),math.floor(p[2]/48.)
            span=math.ceil((self.radius_max+radius)/48.)
            for x in range(i-span,i+span+1):
                for z in range(j-span,j+span+1):
                    for q,r in self.foundations.get((x,z),()):
                        delta=p-q
                        if np.dot(delta,delta)<(radius+r)**2:return False
        if not self.safe(name,m):
            self.rejected[name]=self.rejected.get(name,0)+1
            return False
        self.deco.setdefault(name,[]).append(m)
        if radius:
            self.radius_max=max(self.radius_max,radius)
            self.foundations.setdefault((i,j),[]).append((p,radius))
        return True

    def attach(self,name,anchor,xyz=(0.,0.,0.),scale=1.,turn=0.):
        # Offsets are in the same Blender coordinates as the source model.
        x,y,z=xyz
        p=anchor[3]+np.array([x,z,-y])@anchor[:3]
        return self.put(name,p,angle(turn)@anchor[:3],scale)

    def plant(self,name,p,turn=0.,scale=1.,radius=0.,sink=.17,undersea=False):
        if not self.land.n:return False
        a=np.array([p[0],p[2]])
        bounds=(a-self.land.corner)/self.land.step
        if bounds.min()<1 or bounds.max()>self.land.n-2:return False
        top=self.floor(p)
        floor=float(self.land.heights(a[None,:],2)[0])
        if abs(floor-top)>max(1.16,radius*.365):return False
        if undersea:
            if max(top,floor)>self.water-3.1:return False
        elif self.key in ("om1","vj2","sc2","ic2","om2","sc1","ic1","vj1") and min(top,floor)<self.water-.16:return False
        at=np.array([p[0],min(floor,top)-sink,p[2]])
        return self.put(name,at,turn,scale,radius)

    def write(self,lib,suffix="",metadata=None):
        info={"course":self.key,"kit":lib,"models":{}}
        if metadata: info.update(metadata)
        blocks=[]
        for name,instances in sorted(self.deco.items()):
            points,faces,size,mode,shadow=self.models[name]
            info["models"][name]=[len(instances),size,mode,shadow]
            blocks.append(np.stack(instances).astype('<f4').tobytes())
        header=json.dumps(info,separators=(',',':'),sort_keys=True).encode()
        target=OUT/(self.key+suffix+".decor")
        target.write_bytes(b"WRD1"+struct.pack("<I",len(header))+header+b"".join(blocks))
        print("DETAIL",self.key, {k:len(v) for k,v in self.deco.items()}, "filtered",self.rejected,flush=True)
        return set(self.deco)
