"""Seamless packed field for eroded sedimentary rock.

Red and green store the projected surface gradient, blue stores mineral
variation, alpha stores the sky fraction visible above the local fault.
The short horizon rays wrap at the field boundaries. All dimensions below
are sample lengths on a 34 m square, independent of track dimensions.
"""
from pathlib import Path
import numpy as np
from PIL import Image

OUT=Path(__file__).resolve().parents[1]/'Game/assets/data'
N=2048
rand=np.random.default_rng(763814)
v,u=np.mgrid[:N,:N].astype('f')/N


def noise(nx,ny,x=u,y=v):
    a=x*nx
    b=y*ny
    i,j=np.floor(a).astype('i'),np.floor(b).astype('i')
    a=(a-i).astype('f')
    b=(b-j).astype('f')
    a*=a*(3.-2.*a)
    b*=b*(3.-2.*b)
    data=rand.standard_normal((ny,nx),dtype='f')
    return ((1.-a)*((1.-b)*data[j%ny,i%nx]+b*data[(j+1)%ny,i%nx])
            +a*((1.-b)*data[j%ny,(i+1)%nx]+b*data[(j+1)%ny,(i+1)%nx]))


def strata(width,height,x,y,irregular=.66):
    """Fragments along sediment beds: a major fracture can break two beds."""
    a=x*width
    b=y*height
    i=np.floor(a).astype('i')
    j=np.floor(b).astype('i')
    centers=rand.uniform(.07,.93,(3,height,width)).astype('f')
    nearest,other=np.full_like(x,40.),np.full_like(x,40.)
    lift=np.zeros_like(x)
    for di in (-1,0,1):
        for dj in (-1,0,1):
            col=(i+di)%width
            row=(j+dj)%height
            dx=a-(i+di+centers[0,row,col]).astype('f')
            dy=b-(j+dj+centers[1,row,col]).astype('f')
            r=dx*dx+dy*dy
            # The vertical pressure flattens one set of faces.
            dist=np.sqrt(r*irregular+(1.-irregular)*np.maximum(dx*dx,dy*dy))
            near=dist<nearest
            lift=np.where(near,centers[2,row,col],lift)
            other=np.minimum(other,np.maximum(nearest,dist))
            nearest=np.minimum(nearest,dist)
    rim=other-nearest
    return rim,lift


def relief():
    broad=noise(5,7)
    tilt=noise(3,5)+noise(6,11)*.4
    dx=dy=0.
    for j in range(7):
        dx=dx+(.53**j)*noise(5<<j,6<<j)
        dy=dy+(.57**j)*noise(4<<j,5<<j)
    s=u+.0058*dx+.027*broad
    t=v+.018*tilt+.0055*dy
    rift,cock= strata(8,15,s,t,.43)
    joint=np.exp(-rift*13.)
    broken=1.-np.exp(-rift*4.8)
    block=(cock-.5)*broken
    grit=noise(708,649)
    lip,flint=strata(33,94,s+dy*.0021,t+.0027*dx-.0016*block,.31)
    lam=noise(8,52,s,t)+.58*noise(17,123,s,t)+.39*noise(33,192,s,t)
    sediment=(lam+.52*dy+.3*dx)
    mineral=np.tanh(.53*sediment)
    secondary=np.exp(-lip*13.)
    # Cemented beds stand proud of the softer material. Fracture depth
    # and spacing vary with hardness, preventing regular horizontal bands.
    relief=17.7*block-6.2*joint+9.85*mineral+6.6*broad
    relief+=(1.2*flint-.6)*(1.-secondary)*(4.-1.7*mineral)
    relief-=secondary*(1.9+.9*mineral)
    relief+=2.16*noise(23,39,s,t)+1.4*noise(52,119,s,t)+.61*noise(179,237,s,t)
    crystals=.81*noise(215,409,s,t)+.59*noise(419,630)+.33*grit
    relief+=.266*crystals
    tone=.52+.134*block+.134*mineral+.057*crystals-.112*joint-.059*secondary+.044*noise(3,6)
    return relief,tone


def horizon(z):
    occ=np.zeros_like(z)
    for i,j in [(1,0),(0,1),(-1,0),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)]:
        peak=np.zeros_like(z)
        for k in (3,6,11,18,31,53,91,157):
            rise=np.roll(z,(k*i,k*j),(0,1))-z
            peak=np.maximum(peak,(rise-.78)/(k*np.hypot(float(i),float(j))))
        occ+=peak/np.sqrt(1.+peak*peak)
    return np.clip(1.-occ*(1.6/8.),0.,1.)


def bake():
    z,tone=relief()
    ao=horizon(z)
    def derivative(axis):
        return sum((np.roll(z,d,axis)-np.roll(z,-d,axis))*(k/d)
                   for d,k in [(1,.213),(2,.143),(5,.088)])
    x,y=derivative(1),derivative(0)
    den=np.sqrt(.88+x*x+y*y)
    b=np.dstack((.5+.5*x/den,.5+.5*y/den,tone,ao))
    assert np.isfinite(b).all()
    print("Bedding",b.shape,b.mean((0,1)).round(3),b.std((0,1)).round(3),flush=True)
    Image.fromarray(np.uint8(np.clip(b,0.,1.)*255.+.5)).save(OUT/'bedding.png')


if __name__=="__main__":
    bake()
