"""Generate original seamless material channels. Run once with Python/NumPy.
R,G: surface slopes with centre .5. B: inclusion / strata mask. A: patina.
No photographs or sampled art are used. Encoded as linear data in the game."""
from pathlib import Path
import numpy as np
from PIL import Image

OUT=Path(__file__).resolve().parents[1]/'Game/assets/data'
rng=np.random.default_rng(95236)
N=1536
y,x=np.mgrid[:N,:N].astype('f')/N
def field(nx,ny=None,u=x,v=y):
    ny=ny or nx
    dx=u*nx;dy=v*ny
    i=np.floor(dx).astype('i');j=np.floor(dy).astype('i')
    dx=(dx-i).astype('f'); dy=(dy-j).astype('f')
    dx*=dx*(3-2*dx);dy*=dy*(3-2*dy)
    w=rng.standard_normal([ny,nx]).astype('f')
    return ((1.-dx)*((1.-dy)*w[j%ny,i%nx]+dy*w[(j+1)%ny,i%nx])
            +dx*((1.-dy)*w[j%ny,(i+1)%nx]+dy*w[(j+1)%ny,(i+1)%nx]))

def fractal(first,n,falloff=.57,aspect=1.,u=x,v=y):
    return sum(field(first<<i,round((first<<i)*aspect),u,v)*falloff**i for i in range(n))

def edge(u,v,n):
    # Tileable distance to a fractured cell boundary.
    u=u*n;v=v*n
    a=np.floor(u).astype('i')
    b=np.floor(v).astype('i')
    offsets=rng.uniform(.09,.91,(n,n,2)).astype('f')
    d1=np.full_like(u,1000.)
    d2=d1.copy()
    for i in (-1,0,1):
        for j in (-1,0,1):
            o=offsets[(b+j)%n,(a+i)%n]
            r=(a+i+o[:,:,0]-u)**2+(b+j+o[:,:,1]-v)**2
            d2=np.minimum(d2,np.maximum(d1,r))
            d1=np.minimum(d1,r)
    return (np.sqrt(d2)-np.sqrt(d1)).astype('f')

def pack(name,height,tone,rough,slope):
    def deriv(axis):return (np.roll(height,1,axis)-np.roll(height,-1,axis))*slope
    a,b=deriv(1),deriv(0)
    den=np.sqrt(1+a*a+b*b)
    channels=np.dstack([.5+.5*a/den,.5+.5*b/den,tone,rough])
    Image.fromarray(np.uint8(np.clip(channels,0.,1.)*255+.5)).save(OUT/(name+'.png'))
    print(name,channels.std(axis=(0,1)).round(2),flush=True)

def raceway():
    grit=rng.standard_normal(x.shape).astype('f')
    swirl=fractal(4,6)
    smear=fractal(8,6,.63,.24)
    roller=field(428,15)
    abrasion=np.maximum(0.,field(725,29,u=x+field(2,3)*.008)-.86)
    pits=np.maximum(0.,grit-2.1)*np.maximum(0.,swirl+.17)
    hairs=np.zeros_like(x)
    for _ in range(510):
        cx,cy=rng.integers(0,N,2)
        r=int(rng.uniform(6,215))
        slope=rng.normal()*.21
        q=np.arange(r)
        strength=(np.sin(np.pi*q/r)**.6)*rng.uniform(.13,.82)
        hairs[(cy+q)%N,(cx+(slope*q).astype('i'))%N]=strength
    height=swirl*.38+roller*.06+grit*.045-pits*.25+smear*.21-abrasion*.16-hairs*.23
    pack('polymer',height,.65+.067*swirl-.06*abrasion-.3*hairs-.19*pits+grit*.014,
         .46+.057*grit+.18*smear+.055*roller+.15*abrasion,.55)

def rock():
    dx=fractal(4,7,.6)
    dy=fractal(4,7,.57)
    u=x+.032*dx;v=y+.029*dy
    vein=edge(u,v,6)
    crack=edge(x-.007*dy,y+.009*dx,22)
    mass=fractal(6,7,.69,1.37,u,v)
    strata=fractal(4,6,.66,9.,u,v)
    joint=np.exp(-vein*15.)+.38*np.exp(-crack*20.)
    strata=1.-abs(strata)
    tone=.52+.127*mass+.086*strata+.082*dy-.22*joint
    rough=.59+.19*dy+.08*strata-.08*mass+.13*joint
    pack('strata',mass*.59+strata*.23-.76*joint+dx*.75,tone,rough,1.22)
    fine=fractal(34,5,.79)
    stones=edge(x+dy*.0009,y-dx*.00145,115)
    dunes=np.sin(v*2*np.pi*30+dx*4.)
    pack('sediment',.37*fine+.42*np.sqrt(stones)+.21*dunes,.52+dx*.19+fine*.108+.05*dunes,.51+dy*.165+stones*.16,.75)
    flow=fractal(4,7,.52,1.75,u,v)
    cuts=np.exp(-edge(x+.013*dx,y+.014*dy,7)*17.)
    cracks=cuts+.57*np.exp(-crack*48.)
    pack('fracture',.23*flow+.21*mass-.29*cracks,.16+.79*cracks+.041*fine,
         .41+.17*mass+.136*dy,1.3)

if __name__=='__main__':
    raceway()
    rock()
