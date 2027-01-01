"""Spatial joints for the volcanic rock. Run with Python and NumPy.

The CC0 material is 2D. Its flowing embers can shade a crack, but the
crack itself has to cross the boundaries between walls, ledges and ground.
Store distance to the joint in a periodic volume in metres. Only the chosen
resolution is read into GPU memory. Z increases along the forward file axis.
"""
from pathlib import Path
from struct import pack
from itertools import product
import numpy as np

def volume(resolution):
    # Reuse the same sites at every resolution so changing the texture
    # setting affects only the fine edge, not the shape of the columns.
    grid=6
    centers=np.random.default_rng(81459).random((grid,grid,grid,3),dtype=np.float32)
    centers=centers*.82+.09
    p=((np.arange(resolution,dtype=np.float32)+.5)/resolution)
    z,y,x=np.ix_(p,p,p)
    n=resolution*grid
    out=np.empty((n,n,n),np.uint8)
    for k,j,i in product(range(grid),repeat=3):
        first=np.full((resolution,)*3,9.,np.float32)
        second=first.copy()
        for dz,dy,dx in product(range(-1,2),repeat=3):
            tx,ty,tz=centers[(k+dz)%grid,(j+dy)%grid,(i+dx)%grid]
            d=(x-(tx+dx))**2+(y-(ty+dy))**2+(z-(tz+dz))**2
            np.minimum(second,np.maximum(first,d),out=second)
            np.minimum(first,d,out=first)
        edge=np.sqrt(second)-np.sqrt(first)
        a,b,c=(v*resolution for v in (k,j,i))
        out[a:a+resolution,b:b+resolution,c:c+resolution]=np.rint(np.minimum(edge*454.,255.)).astype('u1')
    # Compare homologous cell boundaries. There are fewer joint edges
    # immediately around a cell centre. The gap of two distance fields
    # changes by at most twice the step size, plus quantisation.
    for axis in range(3):
        gradient=np.abs(out.astype('i2')-np.roll(out,1,axis))
        internal=gradient.take(range(resolution,n,resolution),axis)
        assert .85 < np.mean(gradient.take(0,axis))/internal.mean() < 1.15
        assert np.max(gradient)<=np.ceil(2.*454./resolution)
    return out

if __name__=="__main__":
    path=Path(__file__).resolve().parents[2]/"Game/assets/data/om2-joints.vap"
    fields=[volume(n) for n in (16,24,32)]
    with path.open('wb') as f:
        f.write(b'WRJ1')
        for a in fields:
            f.write(pack("<I",len(a)))
            f.write(a.tobytes())
            print("Fissures",a.shape,"min",a.min(),"max",a.max())
