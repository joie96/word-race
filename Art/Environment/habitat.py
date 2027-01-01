"""Plant on both terrain levels and on real shelves of the imported cliffs.

Most exposed rock is instanced, with non-uniform scale. Trace down against
the source mesh in local space and carry normals back by the inverse transpose.
This avoids trees sticking part way out of the side of a smooth cliff as well
as forests floating in the air where the terrain dips under a rock arch.
"""
from functools import lru_cache
import math
import numpy as np
from mathutils.bvhtree import BVHTree
from setting import UP, unit, heading, angle
from mesh_table import MeshTable

CELLS=64.


class Library(MeshTable):
    @lru_cache(maxsize=24)
    def blossoms(self,name):
        """In the canopy models, slots 10 to 12 are folded leaves and flowers."""
        shape=self.shapes[name]
        uv=self.table(shape["attributes"]["TEXCOORD_0"])
        v,f=self.geometry(name)
        slots=uv[f[:,0],0]
        parts=f[(slots>=10.)&(slots<13.)]
        if len(parts):
            return BVHTree.FromPolygons(v.tolist(),parts.tolist(),all_triangles=True,epsilon=.012)
        return None

    @lru_cache(maxsize=24)
    def collider(self,name):
        v,f=self.geometry(name)
        return BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True)


@lru_cache(maxsize=1)
def library():
    return Library()


class Habitat:
    def __init__(self,s,names,reach=460.):
        self.cells={}
        self.s=s
        for name in names.split():
            group=s.anchors(name)
            if not len(group):continue
            base=library().box(name)
            for m in group:
                c=m[3]+base.mean(axis=0)@m[:3]
                extent=(base[1]-base[0])*.5@np.abs(m[:3])
                if s.distance(c)>np.linalg.norm(extent)+reach:continue
                q=c-extent
                end=c+extent
                transform=np.linalg.inv(m[:3])
                ray=unit(-UP@transform)
                for x in range(math.floor(q[0]/CELLS),math.floor(end[0]/CELLS)+1):
                    for z in range(math.floor(q[2]/CELLS),math.floor(end[2]/CELLS)+1):
                        self.cells.setdefault((x,z),[]).append((name,m,transform,q,end,ray))

    def ledge(self,p):
        """Return the uppermost contact including cliffs and the two
        heightfield resolutions. Use the lower ground to seat the root."""
        s=self.s
        uv=p[[0,2]]
        coords=(uv-s.land.corner)/s.land.step
        if coords.min()<1 or coords.max()>s.land.n-2:return None
        row=np.array([uv,uv+[1.6,0.],uv-[1.6,0.],uv+[0.,1.6],uv-[0.,1.6]])
        h=s.land.heights(row)
        far=s.land.heights(row[:1],2)[0]
        n=unit(np.array([h[2]-h[1],3.2,h[4]-h[3]]))
        point=np.array([p[0],min(far,h[0]),p[2]])
        kind="terrain"
        key=math.floor(p[0]/CELLS),math.floor(p[2]/CELLS)
        for name,m,inv,q,end,ray in self.cells.get(key,()):
            if (point[1]>end[1] or p[0]<q[0] or p[0]>end[0] or p[2]<q[2] or p[2]>end[2]):continue
            start=point.copy()
            start[1]=end[1]+4.
            co,normal,_,_=library().collider(name).ray_cast((start-m[3])@inv,ray)
            if co is None:continue
            contact=np.asarray(co)@m[:3]+m[3]
            if contact[1]>point[1]:
                point=contact
                n=unit(inv@np.asarray(normal))
                if n[1]<0:n=-n
                kind=name
        if kind=="terrain" and abs(far-h[0])>2.36:return None
        return point,n,kind

    def face(self,origin,direction,length):
        """First hit on a wall or tree along a horizontal placement ray.

        Query all bins crossed by the bounding rectangle. Distances must
        be compared in the world frame because each instance can stretch
        the test ray by a different factor.
        """
        p=origin+direction*length
        a,b=(np.minimum(origin,p)[[0,2]]//CELLS).astype(int)
        x,z=(np.maximum(origin,p)[[0,2]]//CELLS).astype(int)
        closest=None
        seen=set()
        for i in range(a,x+1):
            for j in range(b,z+1):
                for name,m,inv,lo,hi,_ in self.cells.get((i,j),()):
                    if id(m) in seen:continue
                    seen.add(id(m))
                    if origin[1]<lo[1] or origin[1]>hi[1]:continue
                    ray=unit(direction@inv)
                    co,normal,_,_=library().collider(name).ray_cast((origin-m[3])@inv,ray)
                    if co is None:continue
                    contact=np.asarray(co)@m[:3]+m[3]
                    dist=np.linalg.norm(contact-origin)
                    if dist>=length:continue
                    n=unit(inv@np.asarray(normal))
                    if np.dot(n,direction)>0:n=-n
                    length=dist
                    closest=contact,n,name
        return closest

    def mounted(self,name,pose,support):
        """Check contact on every pair of LODs. A thin branch can vanish
        before the object attached to it leaves the camera frustum."""
        shapes=library()
        key=tuple(np.floor(pose[3,[0,2]]/CELLS).astype(int))
        levels=("", "_Form1", "_Form2", "_Form3")
        v=self.s.models[name][0]@pose[:3]+pose[3]
        lower,upper=v.min(axis=0),v.max(axis=0)
        for part,frame,inv,lo,hi,_ in self.cells.get(key,()):
            if part not in support or (lower>hi).any() or (upper<lo).any():continue
            local=pose[:3]@inv
            base=(pose[3]-frame[3])@inv
            hosts=[shapes.collider(part+s) for s in reversed(levels) if part+s in shapes.shapes]
            for suffix in reversed(levels):
                if name+suffix not in self.s.models:continue
                vertices,triangles=self.s.models[name+suffix][:2]
                plant=BVHTree.FromPolygons((vertices@local+base).tolist(),triangles.tolist(),all_triangles=True)
                if not all(plant.overlap(host) for host in hosts):break
            else:
                return True
        return False

    def clean_bark(self,name,pose,support):
        """Keep growing shelf lips clear of the host tree's flowers.
        Check every visible tree and bracket LOD, including nearby trees
        whose canopies extend into the same cell as a narrow trunk.
        """
        shapes=library()
        key=tuple(np.floor(pose[3,[0,2]]/CELLS).astype(int))
        levels=("", "_Form1", "_Form2", "_Form3")
        v=self.s.models[name][0]@pose[:3]+pose[3]
        lower,upper=v.min(axis=0),v.max(axis=0)
        for part,frame,inv,lo,hi,_ in self.cells.get(key,()):
            if part not in support or (lower>hi).any() or (upper<lo).any():continue
            local=pose[:3]@inv
            base=(pose[3]-frame[3])@inv
            hosts=[shapes.blossoms(part+s) for s in levels if part+s in shapes.shapes]
            for suffix in levels:
                if name+suffix not in self.s.models:continue
                vertices,triangles=self.s.models[name+suffix][:2]
                plant=BVHTree.FromPolygons((vertices@local+base).tolist(),triangles.tolist(),all_triangles=True)
                if any(host and plant.overlap(host) for host in hosts):
                    return False
        return True

    def blocked(self,p,bottom,top,radius):
        """Check the exposed height of a vertical placement, including the
        safety rim. A tower base can be embedded in the hillside while its
        boilers, service gantry and chimney must stay in the open.
        """
        lo=p+[-radius,bottom,-radius]
        hi=p+[radius,top,radius]
        seen=set()
        corners=np.array([[x,y,z] for x in (lo[0],hi[0]) for y in (lo[1],hi[1])
                          for z in (lo[2],hi[2])])
        faces=((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3))
        for i in range(math.floor(lo[0]/CELLS),math.floor(hi[0]/CELLS)+1):
            for j in range(math.floor(lo[2]/CELLS),math.floor(hi[2]/CELLS)+1):
                for name,m,inv,q,end,ray in self.cells.get((i,j),()):
                    if id(m) in seen:continue
                    seen.add(id(m))
                    if (q>hi).any() or (end<lo).any():continue
                    if (q>lo).all() and (end<hi).all():return name
                    test=BVHTree.FromPolygons(((corners-m[3])@inv).tolist(),faces)
                    collider=library().collider(name)
                    if test.overlap(collider):return name
                    # A tall solid can contain the entire box. Check both
                    # vertical rays for a surface facing away at the exit.
                    middle=((hi+lo)*.5-m[3])@inv
                    for side in (-ray,ray):
                        _,n,_,_=collider.ray_cast(middle,side)
                        if n is None or np.dot(n,side)<=0.:break
                    else:return name
        return None

    def supported(self,p,radius,drop):
        """Check the footprint, not just its centre, at a break in a slope."""
        for i in range(6):
            edge=self.ledge(p+angle(math.tau*i/6.)[0]*radius)
            if edge is None or edge[0][1]<p[1]-drop:return False
        return True

    def verge(self,step=12,near=7.,far=59.,start=0,all_links=True):
        """Scatter on both verges. Include independent upper and lower paths."""
        s=self.s
        seen=set()
        rng=s.rng
        for k,link in enumerate(s.links):
            if k not in s.head["path"] and not all_links:continue
            n=max(1,math.ceil(link["length"]/step))
            for d in range(n):
                station=link["begin"]+(d+rng.random())*(link["end"]-link["begin"])/n
                if station<start:continue
                p,m,width=s.at(station,k)
                for side in (-1,1):
                    offset=rng.uniform(near,far)
                    right=unit(m[0]*np.array([1.,0.,1.]))
                    probe=p+right*(width+offset)*side
                    key=(round(probe[0]/3.),round(probe[2]/3.))
                    if key in seen:continue
                    seen.add(key)
                    result=self.ledge(probe)
                    if result is None:continue
                    q,normal,kind=result
                    yield q,normal,kind,p,m,width,station

    @staticmethod
    def incline(normal,spin,bend=.38):
        up=unit(UP*(1.-bend)+normal*bend)
        f=unit(np.cross(up,angle(spin)[0]))
        return heading(f,up)
