"""Conservative triangle tests for plants moving next to the driving corridor."""
import numpy as np
from mathutils.kdtree import KDTree
from clearance import driving_zone


# Separating planes for each section of a plant. Each plane encloses
# all triangle vertices in all LODs, at the extremes of the shader motion.
def axes():
    raw=np.array([(a,b,c) for a in range(3) for b in range(-2,3) for c in range(-2,3)
                  if (a,b,c)>(0,0,0) and max(a,abs(b),abs(c)) and
                  not (a%2==b%2==c%2==0)],float)
    raw/=np.linalg.norm(raw,axis=1)[:,None]
    return np.vstack([np.eye(3),raw[(np.abs(raw).max(1)<.999)]]).T

DIR=axes()


def foliage_motion(lib,name,k,level):
    """Sweep both ends of the mesh transition, then add wind in blocked().

    A triangle has six support points during the blend. The engine lerps
    the positions before its wind function. The convex hull of these six
    corners includes every intermediate fold. Simulate the renderer's
    byte colour stream, which has lower precision than the source GLB.
    """
    label=name+("_Form"+str(k) if k else "")
    if k==3:return level
    v,f=level[:2]
    attrs=lib.shapes[label]["attributes"]
    delta=np.zeros_like(v,dtype=float)
    if name in ("Bush","Palm"):
        leaf=lib.table(attrs["TEXCOORD_0"])[:,0]<0.
        anim=lib.table(attrs["TEXCOORD_1"])[leaf,1]
        assert (np.floor(4.*anim)==k).all(),label
        delta[leaf,1]=2.*np.mod(4.*anim,1.)-1.
    elif "COLOR_0" in attrs:
        stream=attrs["COLOR_0"]
        acc=lib.arrays[stream]
        data=lib.table(stream).astype(float)
        if acc["componentType"]==5123:
            assert acc["normalized"]
            data/=65535.
        else:assert acc["componentType"]==5126
        leaf=data[:,3]<.99
        assert leaf.any() and (np.floor(data[leaf,3]*4.)==k).all(),label
        delta[leaf]=(np.round(data[leaf,:3]*255.)-128.)*(1.4/127.)
    else:return level
    return np.vstack([v,v+delta]),np.hstack([f,f+len(v)])


class Road:
    """Index the whole route, including intersections and alternate branches."""
    def __init__(self,s):
        v,t=driving_zone(s.head,np.vstack(s.roads))[:2]
        self.faces=v[np.array(t)]
        centre=self.faces.mean(1)
        self.reach=np.linalg.norm(self.faces-centre[:,None,:],axis=-1).max()
        self.index=KDTree(len(t))
        for i,p in enumerate(centre):self.index.insert(p,i)
        self.index.balance()

    def candidates(self,p,r):
        ids=[i for _,i,_ in self.index.find_range(p,r+self.reach+.15)]
        v=self.faces[ids]
        v=v[((v.min(1)<=p+r)&(v.max(1)>=p-r)).all(1)]
        dt=v@DIR
        return np.stack((dt.min(1),dt.max(1)),axis=1)


def blocked(world,level,offset,sway):
    verts,tri=level[:2]
    q=verts@offset[:3]+offset[3]
    side=np.abs(offset[:3]@DIR)
    bound=sway@side+.017
    lo=q.min(0)-bound[:3]
    hi=q.max(0)+bound[:3]
    near=np.nonzero(((world[:,0,:3]<=hi)&(world[:,1,:3]>=lo)).all(1))[0]
    if not len(near):return None
    first=q[tri]
    low=first.min(1)-bound[:3]
    high=first.max(1)+bound[:3]
    for i in near:
        a,b=world[i]
        rows=np.nonzero(((a[:3]<=high)&(b[:3]>=low)).all(1))[0]
        if not len(rows):continue
        support=first[rows]@DIR
        diff=np.minimum(support.max(1)+bound-a,b+bound-support.min(1))
        if (diff.min(1)>0.).any():return i
    return None
