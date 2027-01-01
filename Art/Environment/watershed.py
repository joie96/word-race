"""Bake per-course drainage, exposure and geological survey data.

Run python -B Art/Environment/watershed.py [course keys] after authoring
the scenery. This is measured in world metres from WRS2, independent of
camera, aspect ratio, graphics setting or individual drawing batches.
The track, rock vertices, placements and collision paths are untouched.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import sys
import zlib

import numpy as np
from numpy import float32 as F

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'Art' / 'Tour'))
from plan import calendar, load, STYLES

LAND = ROOT / 'Game' / 'assets' / 'Scenery'
FINE = 2
FORMAT = '<4sHHIf'
MAGIC = b'WRH2'


def active():
    names = {**dict(enumerate(STYLES)), **{r.uid:r.key for r in load()}}
    return sorted(names[k] for cup in calendar() for k in cup)


def terrain(key):
    data = (LAND / (key+'.scape')).read_bytes()
    signature,n = struct.unpack_from('<4sI',data)
    assert signature == b'WRS2'
    h=json.loads(data[8:8+n])
    width=h['size']
    if not width:return None
    h_raw=data[-4*width*width:]
    return np.frombuffer(h_raw,'<f4').reshape(width,width),h['step'],zlib.crc32(h_raw)


def smear(a, count=1):
    for _ in range(count):
        for axis in (0,1):
            b=np.swapaxes(a,axis,0)
            a=np.swapaxes((np.vstack((b[0:1],b[:-1]))+2*b+np.vstack((b[1:],b[-1:])))*F(.25),axis,0)
    return a


def sat(v):
    x=np.clip(v,0.,1.)
    return (3.-2.*x)*x*x


def interpolate(a,x,y):
    # No wrap to the opposite side of the valley.
    xx=np.clip(x,0.,a.shape[1]-1.001)
    yy=np.clip(y,0.,a.shape[0]-1.001)
    i=xx.astype(np.int32)
    j=yy.astype(np.int32)
    dx=xx-i.astype(F)
    dy=yy-j.astype(F)
    lo=a[j,i]*(1.-dx)+a[j,i+1]*dx
    hi=a[j+1,i]*(1.-dx)+a[j+1,i+1]*dx
    return lo*(1.-dy)+hi*dy


def grade(v):
    v=v-np.mean(v)
    return (v/np.maximum(np.std(v), F(.0001))).astype(F)


def noise(rng,x,y,metres):
    angle=rng.uniform(-np.pi,np.pi)
    c,s=F(np.cos(angle)/metres),F(np.sin(angle)/metres)
    a=x*c+y*s
    b=y*c-x*s
    a-=np.floor(a.min())
    b-=np.floor(b.min())
    knots=rng.standard_normal((int(b.max())+3,int(a.max())+3),dtype=F)
    return interpolate(knots,sat(a%1)+a//1,sat(b%1)+b//1)


def flux(z,step,precipitation):
    # Split the available flow among the two best downhill neighbours.
    # Diagonals have their actual distance. The partial deposition each
    # step prevents saturated streaks down the walls of deep canyons.
    indices=np.arange(z.size,dtype=np.int32).reshape(z.shape)
    first,second=np.zeros_like(z),np.zeros_like(z)
    p,q=indices.copy(),indices.copy()
    for dx,dy in ((0,1),(1,1),(1,0),(1,-1),(0,-1),(-1,-1),(-1,0),(-1,1)):
        j=np.roll(indices,(dx,dy),axis=(1,0))
        slope=(z-z.ravel()[j])/F(np.hypot(dx,dy)*step)
        if dx:slope[:,0 if dx>0 else -1]=0.
        if dy:slope[0 if dy>0 else -1,:]=0.
        win=slope>first
        adapt=(slope>second)&(~win)
        q=np.where(win,p,np.where(adapt,j,q))
        p=np.where(win,j,p)
        second=np.where(win,first,np.maximum(second,slope))
        first=np.maximum(first,slope)
    share=first**3/(first**3+second**3+1.e-8)
    carry=.78+.176*sat(first*3.)
    a=(carry*share).ravel()
    b=(carry*(1.-share)*(second>0)).ravel()
    p=p.ravel()
    q=q.ravel()
    mass=precipitation.ravel()
    total=mass.copy()
    for _ in range(34):
        mass=(np.bincount(p,mass*a,minlength=z.size)+np.bincount(q,mass*b,minlength=z.size)).astype(F)
        total+=mass
    return total.reshape(z.shape)


def survey(key,heights,span):
    # Irregularities below the control-grid spacing affect the material
    # only, never the positions where cars or rocks meet the terrain.
    seed=int.from_bytes(hashlib.sha256(('WRH1/'+key).encode()).digest()[:8],'little')
    rng=np.random.default_rng(seed)
    n=(len(heights)-1)*FINE+1
    step=F(span/FINE)
    y,x=np.indices((n,n),dtype=F)
    top=interpolate(heights,x/FINE,y/FINE)
    x*=step
    y*=step
    u=x+noise(rng,x,y,172.)*33.+noise(rng,x,y,49.)*9.
    v=y+noise(rng,x,y,194.)*37.+noise(rng,x,y,71.)*12.
    plates=noise(rng,u,v,123.)
    banks=noise(rng,u,v,58.)
    beds=noise(rng,u,v,24.)
    faults=noise(rng,u,v,12.)
    sand=noise(rng,x,y,7.3)
    broad=smear(top,3)
    micro=top*.63+broad*.37+1.23*beds+.57*faults+.28*sand
    dy,dx=np.gradient(broad,step)
    slope=np.sqrt(dx*dx+dy*dy)
    curvature=grade(smear(broad,11)-broad)
    flow=np.log1p(flux(micro,step,.45+.86*sat(.5+.32*banks+.18*plates)))
    drainage=.645*grade(smear(flow,1))+.29*grade(flow)+.25*curvature
    angle=rng.uniform(0.,2.*np.pi)
    c,s=F(np.cos(angle)),F(np.sin(angle))
    aspect=(dx*c+dy*s)/np.sqrt(slope*slope+.06)
    lee=interpolate(broad,x/step+c*7.4,y/step+s*7.4)-broad
    lee/=step*7.4
    exposed=.64*aspect-.41*grade(lee)+.19*plates+.25*beds-.22*curvature+.12*faults
    # Two distinct scales, not a tiled recipe. Bedding follows height and
    # continues across the crests. Talus breaks up at changes in grade.
    seam=top*.038+u*rng.uniform(-.009,.009)+v*rng.uniform(-.008,.008)+plates*.31+banks*.16
    ore=noise(rng,u*.57+v*.31,seam.astype(F)*94.,61.)
    strata=plates*.50+banks*.33+ore*.68+beds*.21+sand*.072
    ledges=grade(np.log1p(slope))*.46-curvature*.22+beds*.36+faults*.32+sand*.25+.16*banks
    signals=(drainage,exposed,strata,ledges)
    packed=np.stack([sat(.5+.226*grade(a)) for a in signals],axis=-1)
    assert np.isfinite(packed).all() and (packed.std((0,1))>.146).all()
    return np.rint(packed*255.).astype('u1')


def shelter(heights, stride=4):
    """Underside of the landscape for conservative software visibility.

    The game splits quads along (+x) to (+z). Both terrain tiers use the
    same diagonal and the coarse diagonal follows actual triangle edges.
    A piecewise linear gap reaches its maximum at one of the source vertices.
    Lower all four corners by this excess as well as a sub-metre safety pad.
    """
    assert stride%2==0 and (len(heights)-1)%stride==0
    corners=heights[::stride,::stride]
    a,b=corners[:-1,:-1],corners[:-1,1:]
    c,d=corners[1:,:-1],corners[1:,1:]
    loss=np.zeros_like(a)
    for dz in range(stride+1):
        for dx in range(stride+1):
            u,v=F(dx/stride),F(dz/stride)
            pred=a*(1-u-v)+b*u+c*v if dx+dz<=stride else b*(1-v)+c*(1-u)+d*(u+v-1)
            raw=heights[dz::stride,dx::stride][:a.shape[0],:a.shape[1]]
            np.maximum(loss,pred-raw,out=loss)
    recess=np.zeros_like(corners)
    for y in range(2):
        for x in range(2):
            q=recess[y:y+len(a),x:x+len(a)]
            np.maximum(q,loss,out=q)
    proxy=corners-recess-.83
    assert np.isfinite(proxy).all()
    return proxy.astype('<f4')


def bake(key,check_only):
    parcel=terrain(key)
    if parcel is None:return
    heights,span,check=parcel
    name=LAND/'Survey'/(key+'.wth')
    n=(len(heights)-1)*FINE+1
    header=struct.pack(FORMAT,MAGIC,n,FINE,check,span)
    solid=shelter(heights).tobytes()
    if not check_only:
        chart=survey(key,heights,span)
        payload=header+chart.tobytes()+solid
        if not name.exists() or name.read_bytes()!=payload:name.write_bytes(payload)
    packet=name.read_bytes()
    assert packet.startswith(header) and len(packet)==len(header)+n*n*4+len(solid), key
    assert packet[-len(solid):]==solid,key+' occlusion geometry does not match the terrain'
    data=np.frombuffer(packet,dtype=np.uint8,offset=len(header),count=n*n*4).reshape(n,n,4)
    assert (data.std((0,1))>36.).all(),key
    print(key,n,round(span/FINE,2),'m',data.reshape(-1,4).mean(axis=0).round(1),flush=True)
    return hashlib.sha256(packet).hexdigest()


if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--check',action='store_true')
    args.add_argument('courses',nargs='*')
    opts=args.parse_args()
    if not opts.check:(LAND/'Survey').mkdir(exist_ok=True)
    keys=opts.courses or active()
    results=[x for key in keys if (x:=bake(key,opts.check))]
    assert len(set(results))==len(results)
    print(f'{len(keys)} courses, {len(results)} unique terrain surveys, {len(keys)-len(results)} airborne')
