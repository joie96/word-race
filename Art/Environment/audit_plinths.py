"""Test the exposed perimeter of the four desert foundations.

The ground shader joins grid cells along x + z = 1. Along an edge the
difference between the sill and the ground is linear until the edge meets
a grid line or a diagonal, so test all of those crossings and both ends.
"""
from pathlib import Path
import sys
import numpy as np
from mesh_table import MeshTable, ASSETS
from moorings import PlacementFile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from grounding import Landscape


def paths(v,faces):
    edges=np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]])
    # Include the cap diagonals where the foot is closed, and the five
    # individual bottom rims of the steps in the colonnade.
    edges=v[edges]
    lower=edges[:,:,1].max(1)<-7.
    horizontal=np.abs(edges[:,0,1]-edges[:,1,1])<.001
    keep=np.round(edges[lower & horizontal],5)
    assert len(keep)
    left=keep[:,0,0]*3.+keep[:,0,2]
    right=keep[:,1,0]*3.+keep[:,1,2]
    keep[left>right]=keep[left>right,::-1]
    return np.unique(keep,axis=0).astype(float)


def test_edges(edges,poses,terrain,step):
    ends=np.einsum("abi,kij->kabj",edges,poses[:,:3])+poses[:,None,None,3]
    ends=ends.reshape(-1,2,3)
    start=ends[:,0]
    change=ends[:,1]-start
    grid=(ends[:,:,[0,2]]-terrain.corner)/(step*terrain.step)
    # Some outer silhouettes extend past the edge of the height field.
    # Require real contact over at least part of every footprint and test
    # every crossing of the terrain boundary too. Avoid counting the sky.
    inside=((grid>=0.) & (grid<=(terrain.n-1)/step)).all(2)
    assert inside.reshape(len(poses),-1).any(1).all()

    axes=[grid[:,:,0],grid[:,:,1],grid.sum(2)]
    checks=[ends.reshape(-1,3)]
    for coord in axes:
        a,b=coord.T
        low=np.floor(np.minimum(a,b)).astype(int)
        high=np.ceil(np.maximum(a,b)).astype(int)
        for k in range(1,int(np.max(high-low))):
            mask=low+k<high
            t=(low[mask]+k-a[mask])/(b[mask]-a[mask])
            checks.append(start[mask]+change[mask]*t[:,None])
    pts=np.vstack(checks)
    q=(pts[:,[0,2]]-terrain.corner)/terrain.step
    covered=((q>=-1.e-6)&(q<=terrain.n-1+1.e-6)).all(1)
    pts=pts[covered]
    gaps=pts[:,1]-terrain.heights(pts[:,[0,2]],step)
    return len(gaps),float(np.amax(gaps))


def check(library=MeshTable(),single=None):
    total=0
    for key in ("ed1","ed2"):
        layout=PlacementFile(ASSETS/"Scenery"/(key+".scape"))
        size=layout.meta['size']
        heights=np.frombuffer(layout.rest[-size*size*4:],dtype="<f4")
        terrain=Landscape(layout.meta,heights)
        for family in (single,) if single else ("Lotus","Obelisk","Hypostyle","Pyramid"):
            if family not in layout.poses:continue
            poses=layout.poses[family].astype(float)
            total+=len(poses)
            trials=0
            peak=-np.inf
            for suffix in (("","_Form1","_Form2","_Form3") if family=="Lotus" else ("",)):
                shape=family+suffix
                v,f=library.geometry(shape)
                if family=="Lotus":
                    assert abs(v[:,1].max()-23.82)<.028 and abs(v[:,1].min()+11.25)<.028
                edges=paths(v,f)
                for stride in (1,2):
                    count,gap=test_edges(edges,poses,terrain,stride)
                    trials+=count
                    peak=max(peak,gap)
                    assert gap<-.022,(key,shape,stride,gap)
            print(key,family,len(poses),"placements",trials,"edge samples, minimum cover %.3f m" % -peak,flush=True)
    if single is None:assert total==381


if __name__=="__main__":
    check()
