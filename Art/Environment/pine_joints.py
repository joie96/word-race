"""Identify the unsupported cut ends in the CC0 conifers and branching coral.

To regenerate the coordinate list use an unmodified trunk export from
specimens.mjs --unjoined. --strict checks the joined runtime geometry.
"""
from pathlib import Path
import numpy as np
import sys,json

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE))
from audit_footings import portions,clusters
from audit_specimens import stream

CONFIG=HERE/"pine_joints.json"
TREES=("pruned-garden-pine","juniper-shrub")


def ends(points,faces):
    parts=list(portions(points,faces))
    group=clusters(parts)
    roots=set(group[i] for i,p in enumerate(parts) if p[2][1]<0.)
    assert roots
    body=[p for p,g in zip(parts,group) if g in roots]
    links=[]
    for g in sorted(set(group)-roots):
        v=np.unique(np.vstack([p[0] for p,i in zip(parts,group) if i==g]),axis=0)
        best=None
        for _,coll,lo,hi in body:
            span=np.maximum(v.min(0)-hi,lo-v.max(0))
            if span.max()>min(2.,best[0] if best else 2.):continue
            for point in v:
                q,n,j,d=coll.find_nearest(point)
                if d is None:continue
                if best is None or d<best[0]:best=d,np.asarray(q),point
        assert best is not None
        dist,a,b=best
        assert dist<1.46
        # The local diameter follows the second principal axis of the twig.
        extent=np.linalg.svd(v-v.mean(0),compute_uv=False)/np.sqrt(len(v))
        radius=float(np.clip(extent[1]*.825,.037,.112))
        links.append(np.round(np.hstack((a,b,radius)),6).tolist())
    return links


def antlers(points,faces):
    """Expand from each rooted staghorn. A new calcified link may
    support a smaller joint closer to its tip in the next iteration.
    """
    from mathutils.bvhtree import BVHTree
    parts=list(portions(points,faces))
    group=clusters(parts)
    roots=set(group[i] for i,p in enumerate(parts) if p[2][1]<0.)
    assert roots
    owner={tuple(v):i for q,i in zip(parts,group) for v in q[0]}
    ids=np.asarray([owner.get(tuple(p),-1) for p in points])
    assert ids.min()>=0
    links=[]
    faces=np.asarray(faces)
    while not set(group)<=roots:
        low=np.isin(ids,list(roots))
        stem=BVHTree.FromPolygons(points.tolist(),faces[low[faces[:,0]]].tolist(),all_triangles=True)
        choices=[]
        for i in np.flatnonzero(~low):
            q,n,j,d=stem.find_nearest(points[i])
            if d is not None:choices.append((d,i,np.asarray(q)))
        d,i,base=min(choices,key=lambda a:a[0])
        assert d<.83
        tip=points[i]
        links.append(np.round(np.hstack((base,tip,min(.178,.104+.17*d),i)),6).tolist())
        roots.add(ids[i])
    return links


def main():
    joints={}
    for name in TREES:
        layers=stream(name+"-trunk")[1]
        joints[name]=[ends(v,t) for v,t in layers]
        print(name,"unsupported ends",list(map(len,joints[name])),flush=True)
    joints["staghorn-coral"]=[antlers(v,t) for v,t in stream("staghorn-coral-body")[1]]
    print("staghorn-coral","unsupported ends",list(map(len,joints["staghorn-coral"])))
    if "--design" in sys.argv:
        assert sum(len(s) for s in joints["staghorn-coral"])==5
        assert sum(len(s) for s in joints["pruned-garden-pine"])==39
        CONFIG.write_text(json.dumps(joints,separators=(',',':')).replace('],[','],\n[')+'\n',encoding="utf-8",newline="\n")
    else:
        assert not any(layer for tree in joints.values() for layer in tree)


if __name__=="__main__":
    main()
