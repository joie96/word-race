"""Measure contact across the four desert flower meshes during the breeze."""
from pathlib import Path
import math
import sys
import numpy as np
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from rock_garden import detail

def islands(v,t):
    _,index=np.unique(v,axis=0,return_inverse=True)
    index=index.ravel()[t]
    group=np.arange(index.max()+1)
    while True:
        tags=group[index]
        np.minimum.at(group,index,tags.min(1)[:,None])
        group=group[group]
        if (group[index]==tags).all():break
    return [np.flatnonzero(tags[:,0]==i) for i in np.unique(tags)]

def graph(v,t,regions):
    meshes=[]
    for region in regions:
        ix,order=np.unique(t[region],return_inverse=True)
        a=v[ix]
        meshes.append((a.min(0),a.max(0),BVHTree.FromPolygons(a.tolist(),order.reshape(-1,3).tolist(),all_triangles=True)))
    pairs=[]
    for i,(l1,h1,tree) in enumerate(meshes):
        for j,(l2,h2,other) in enumerate(meshes[:i]):
            if (l1>h2).any() or (l2>h1).any():continue
            if tree.overlap(other):pairs.append((i,j))
    return pairs

def check(level,runs):
    kit=detail("Sunbird")
    label="NileAgave"+("_Form"+str(level) if level else "")
    v,t=kit.geometry(label)
    uv=kit.table(kit.shapes[label]["attributes"]["TEXCOORD_0"])[t[:,0],0]
    chart=kit.table(kit.shapes[label]["attributes"]["TEXCOORD_1"])
    assert np.isfinite(chart).all() and chart.min()>=-.0001 and chart.max()<=1.0001
    parts=islands(v,t)
    kinds=np.array([int(uv[rows[0]]) for rows in parts])
    assert np.sum(kinds==33)==6 and np.sum(kinds==44)==6
    roots=[i for i,region in enumerate(parts) if v[t[region],1].min()<0.]
    for turn in range(runs):
        moved=v.copy()
        if turn:
            angle=6.938*(turn-1)
            amp=np.clip((v[:,1]-.04)/(4.1-.04),0.,1.)
            amp=.171*amp**2*(3.-2.*amp)
            moved[:,0]+=amp*(np.sin(angle+.283*v[:,1])+.41*np.sin(2.71*angle+v[:,2]*.61))
            moved[:,2]+=amp*.57*math.cos(angle*.793)
        pairs=graph(moved,t,parts)
        found=set(roots)
        while True:
            past=len(found)
            for i,j in pairs:
                if i in found or j in found:found.update((i,j))
            if len(found)==past:break
        loose=set(range(len(parts)))-found
        cross=[(i,j) for i,j in pairs if kinds[i] in (33,44) and kinds[j] in (33,44)]
        assert not loose and not cross,(label,turn,sorted(loose),cross)
    print(label,len(roots),"roots",len(parts),"joins and organs",runs,"wind states",flush=True)
    return runs*len(parts)
if __name__=="__main__":
    assert sys.argv[-1]=="--strict","Read-only check. Pass --strict."
    print("Validated",sum(check(level,27) for level in range(4)),"raceme pieces in motion",flush=True)
