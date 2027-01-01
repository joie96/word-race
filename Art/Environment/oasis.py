"""Cross-section tests on desert gardens and exposed palm trunks.

Run in background Blender after exporting Specimens, Worlds and Collection.
Surround the desert rosettes with envelopes for both terrain samplings,
all detail levels, the transition sweep and a bound on wind. Adjacent
palm crowns may touch. In both rain forests check the exposed shafts
of the palms against one another, preserving natural crown groups.
"""
import sys
from pathlib import Path
from functools import lru_cache

import numpy as np
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from rock_garden import Setting,placements,silhouette,wind_box,library
from verge import geometry,PADDING

DESERT=("ed1","ed2")
PALM="Palm"
AGAVE="NileAgave"
QUIVER="QuiverTree"
TRUNK="shaft"
DZ=.25

def sections(levels,axis,twist):
    # The norm is convex. The largest distance to the vertical axis
    # is bounded by the most distant vertex, including wind padding.
    low=[]
    high=[]
    radius=[]
    for v,f in levels:
        pts=v@axis
        lo=pts[f,1].min(1)
        hi=pts[f,1].max(1)
        rr=np.sqrt(np.sum(pts[:,::2]**2,1))[f].max(1)
        low.append(lo)
        high.append(hi)
        radius.append(rr)
    a=np.concatenate(low)-twist[1]
    b=np.concatenate(high)+twist[1]
    rad=np.concatenate(radius)+np.linalg.norm(twist[::2])
    edges=np.arange(np.floor(a.min()/DZ),np.ceil(b.max()/DZ)+1.)*DZ
    radii=np.array([rad[(b>=lo)&(a<=hi)].max(initial=0.) for lo,hi in zip(edges,edges[1:])])
    return np.vstack((edges[:-1],edges[1:],radii))

@lru_cache(None)
def upright(name):
    _,gust,levels=silhouette(name,"Worlds" if name==PALM else "Sunbird")
    return sections(levels,np.eye(3),gust)

@lru_cache(None)
def shaft():
    # Bound each horizontal slab of the curved stem separately. The
    # centre moves with the lean and the top has more sway than the foot.
    points=[]
    for i in range(4):
        label=PALM+("_Form"+str(i) if i else "")
        v,f=library().geometry(label)
        uv=library().table(library().shapes[label]["attributes"]["TEXCOORD_0"])[f[:,0],0]
        trunk=(uv>=13)&(uv<14)&(v[f,1].min(1)<14.2)
        assert trunk.any() and v[f[trunk],1].min()<0.
        points.append(v[f[trunk]])
    cloud=np.vstack(points).astype(float)
    start=cloud[:,:,1].min(1)
    end=cloud[:,:,1].max(1)
    edges=np.arange(np.floor(start.min()/DZ),np.ceil(end.max()/DZ)+1.)*DZ
    columns=[]
    for lo,hi in zip(edges,edges[1:]):
        v=cloud[(start<=hi)&(end>=lo)].reshape(-1,3)
        xy=v[:,::2]
        center=.5*(xy.min(0)+xy.max(0))
        motion=np.clip((v[:,1]/17.-.08)/.87,0.,1.)
        sway=wind_box(PALM)[0]*motion**2*(3.-2.*motion)
        r=(np.linalg.norm(xy-center,axis=1)+sway).max()
        columns.append((lo,hi,r,*center))
    return np.array(columns).T

def touch(a,b):
    # The profiles already contain both terrain sampling heights.
    lo,hi,r,x,z=a
    low,high,r2,x2,z2=b
    i,j=np.nonzero((lo[:,None]<=high)&(hi[:,None]>=low))
    if not len(i):return np.inf
    return (np.hypot(x[i]-x2[j],z[i]-z2[j])-r[i]-r2[j]).min()

def wide(p,origin):
    if len(p)==3:return p[2].max()
    return (p[2]+np.linalg.norm(p[3:].T-origin,axis=1)).max()

def profile(s,n,m):
    scale=np.linalg.norm(m[1])
    assert np.ptp(np.linalg.norm(m[:3],axis=1))<2.e-5
    floor=top=m[3,1]
    if n==TRUNK:
        assert np.allclose(m[1],[0.,scale,0.])
        section=shaft()*scale
        section[3:]=(shaft()[3:].T@m[::2,::2]+m[3,::2]).T
    elif n==QUIVER:
        section=sections(geometry(n),m[:3],PADDING@np.abs(m[:3]))
    else:
        assert np.allclose(m[1],[0.,scale,0.])
        section=upright(n)*scale
    if n in (TRUNK,PALM):
        roots=[min(top,s.land.heights(m[None,3,::2],step)[0]-min(1.48,scale)) for step in (1,2)]
        floor,top=sorted(roots)
    section[0]+=floor
    section[1]+=top
    return section

def gap(a,b,d):
    lo,hi,r=a
    low,high,r2=b
    reach=np.where((lo[:,None]<=high)&(hi[:,None]>=low),r[:,None]+r2,0.)
    return d-reach.max()

def batch(s,tag,poses):
    layers=[profile(s,tag,m) for m in poses]
    xy=poses[:,3,::2]
    reach=np.array([wide(p,base) for p,base in zip(layers,xy)])
    return xy,reach,layers

def conflicts(group,other=None):
    points,rad,pro=group
    xy,r,poses=other if other is not None else group
    for i,base in enumerate(points):
        dist=np.linalg.norm(xy-base,axis=1)
        close=np.flatnonzero(dist<rad[i]+r+.006)
        for j in close:
            if other is None and j<=i:continue
            space=touch(pro[i],poses[j]) if len(pro[i])==5 else gap(pro[i],poses[j],dist[j])
            if space<.005:yield i,int(j),float(space)


def roots(s,plants):
    # Previous authored beds have different offsets. Inspect the actual
    # roots and above-ground parts of all four stem meshes and all three
    # rosettes at both sampling rates instead of enforcing one offset.
    from rock_garden import models
    lows=[]
    for level,(v,t) in enumerate(models(AGAVE,"Sunbird")):
        for i,m in enumerate(plants):
            points=v@m[:3]+m[3]
            for step in (1,2):
                clearance=points[:,1]-s.land.heights(points[:,::2],step)
                assert clearance.min()<-.01,(s.key,i,level,step,"dry roots",clearance.min())
                assert clearance.max()>.18,(s.key,i,level,step,"buried",clearance.max())
                lows.append(-clearance.min())
    return len(lows)

def review(s):
    palm=s.anchors(PALM)
    trunks=batch(s,TRUNK,palm)
    cases=len(palm)*(len(palm)-1)//2
    checks=[("shaft against shaft",list(conflicts(trunks)))]
    if s.key in DESERT:
        plants=placements(s.key)[1][AGAVE]
        beds=batch(s,AGAVE,plants)
        quiver=placements(s.key,"-collection")[1][QUIVER]
        cases+=len(plants)*(len(plants)-1)//2+len(plants)*(len(palm)+len(quiver))
        checks.extend((
            ("two rosettes",list(conflicts(beds))),
            ("rosette against quiver tree",list(conflicts(beds,batch(s,QUIVER,quiver)))),
            ("rosette against palm",list(conflicts(beds,batch(s,PALM,palm))))))
        xy=plants[:,3,::2]
        low,high=np.sort([s.land.heights(xy,step) for step in (1,2)],axis=0)
        assert (plants[:,3,1]<low).all(),(s.key,"loose plant")
        print(s.key,roots(s,plants),"rosette and stem contacts",flush=True)
        from rock_garden import Panels
        walls=Panels(s,"FallenGate LotusBud Sundial TempleFrame Daybreak Electrum".split())
        for i,m in enumerate(plants):
            structure=walls.first(AGAVE,"Sunbird",m)
            assert not structure,(s.key,i,structure)
        assert np.max(high-low)<=1.161,(s.key,"rough terrain")
    for title,fail in checks:
        assert not fail,(s.key,title,len(fail),fail[:3])
    print(s.key,len(palm),"palms,",cases,"placement pairs checked",flush=True)
    return cases

if __name__=="__main__":
    assert sys.argv[-1]=="--strict","Read-only check. Pass --strict."
    count=sum(review(Setting(key,{})) for key in (*DESERT,"vj1","vj2"))
    print("Validated",count,"pairs on four courses",flush=True)
