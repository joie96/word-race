"""Audit the understorey at the trunk crossings visible from the racing line.

A leaf can naturally brush a branch at the edge of a crown. For the
specific pairs recorded in understory.json, check the leafy part above
the planting line against the solid wood below the first fork. Compare
every leaf LOD with every bark LOD, using the final model transforms.
Run in Blender after rock_garden.py. Does not change the scenery.
"""
from pathlib import Path
from functools import lru_cache
import sys,json
import numpy as np
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from rock_garden import Setting,library,original


# Keep natural touching crown tips, but isolate solid bark below the fork.
# Compare the actual bent wood, not the broad bounding box of the crown.
EXPOSED={"Strangler":18.8,"Kapok":11.7,"RainTree":11.7,"Canopy":11.7,"Fir":16.4,"FigArch":25.4,"RootArch":14.,"Palm":14.2}
@lru_cache(None)
def solid(tag,level):
    lib=library()
    label=tag+("_Form"+str(level) if level else "")
    if label not in lib.shapes:return None
    v,f=lib.geometry(label)
    uv=lib.table(lib.shapes[label]["attributes"]["TEXCOORD_0"])[f[:,0],0]
    f=f[(uv>=13)&(uv<14)&(np.min(v[f,1],axis=1)<EXPOSED[tag])]
    mask=v[np.unique(f)]
    return mask.min(0),mask.max(0),BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True)


@lru_cache(None)
def blades(tag,level):
    label=tag+("_Form"+str(level) if level else "")
    lib=library()
    v,f=lib.geometry(label)
    uv=lib.table(lib.shapes[label]["attributes"]["TEXCOORD_0"])[f[:,0],0]
    f=f[(uv<0.) & (v[f,1].max(1)>.326*v[:,1].max())]
    assert len(f)>0
    used,order=np.unique(f,return_inverse=True)
    return v[used],order.reshape(-1,3)


def compare(stage,name,i,host,k):
    plant=original(stage,name,stage.items[name][i])
    frame=stage.items[host][k]
    inv=np.linalg.inv(frame[:3])
    checked=0
    for level in range(4):
        v,f=blades(name,level)
        local=v@(plant[:3]@inv)+(plant[3]-frame[3])@inv
        low,high=local.min(0),local.max(0)
        tree=None
        for other in range(4):
            a,b,wood=solid(host,other)
            checked+=1
            if (low>b).any() or (high<a).any():continue
            if tree is None:tree=BVHTree.FromPolygons(local.tolist(),f.tolist(),all_triangles=True)
            assert not tree.overlap(wood),(stage.key,name,i,level,host,k,other)
    return checked


def main():
    assert sys.argv[-1]=="--strict","Read-only check. Pass --strict."
    jobs=json.loads((HERE/"understory.json").read_text(encoding="utf-8"))
    count=0
    for key,rows in jobs.items():
        s=Setting(key,{})
        pairs=set()
        assert len({(n,i) for n,i,_ in rows})==len(rows)
        for name,i,targets in rows:
            assert name in ("Bush","Palm") and targets
            for host,j in targets:
                assert host in EXPOSED
                pair=name,i,host,j
                assert pair not in pairs
                pairs.add(pair)
                count+=compare(s,*pair)
        print(key,len(rows),"plants,",len(pairs),"clear trunk pairs",flush=True)
    print("Validated",count,"leaf and wood detail combinations",flush=True)


if __name__=="__main__":main()
