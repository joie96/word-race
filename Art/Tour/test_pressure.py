"""Independent waterline and clearance audit. Run after hulls.py.
All lanes include the outer shoulder, inverted decks and both wall edges.
The analytical jump is also tested between the surveyed high/low profiles.
"""
import argparse
import numpy as np
from hulls import STEP, DEST, CHAMBERS, seeds, volume, mapping, tideline, pack
from plan import load, unit, norm
from pressure import LOCKS, spans, SWIMMERS
from ribbon import Ribbon

class Measure:
    def __init__(self,base,field,owners,seed,tide):
        self.base=base
        self.field=field
        self.owners=owners
        self.seed=seed
        self.low=1000.
        self.count=0
        self.stage=''
        self.wet=0
        self.air=0
        self.chart=tide[0]
        if self.chart:
            w,h,*_=self.chart
            self.tide=np.frombuffer(tide[1],dtype='u1').reshape((h,w,2))/255.

    def clip(self,q,label,level):
        pos=(q-self.base)/STEP
        u=np.rint(pos).astype(int)
        # A lower bound. If a probe sits within the closest grid sphere, it
        # certainly sits within the union of all swept spheres.
        s=self.seed[self.owners[tuple(u.T)]]
        clearance=s[:,3]-norm(q-s[:,:3])
        self.count+=len(pos)
        low=float(clearance.min())
        if self.low>low:self.low,self.stage=low,label
        assert low>1.65,(label,low,'outside safety margin')
        # Test bilinear filtering of quantized shader data against the actual
        # ocean wave displacement, including partially submerged flight paths.
        idx=(abs(q[:,1]-level)<1.17)
        if not idx.any():return
        self.wet+=int(idx.sum())
        assert self.chart
        w,h,x,z,step=self.chart
        qq=q[idx]
        grid=(qq[:,::2]-[x,z])/step-.5
        a,b=grid.T.astype(int)
        assert np.all((0<=a)&(a<w-1)&(0<=b)&(b<h-1)),label
        probe=np.zeros((len(a),2))
        for i,j in [(0,0),(0,1),(1,0),(1,1)]:
            k=(1.-abs(a+i-grid[:,0]))*(1.-abs(b+j-grid[:,1]))
            probe+=self.tide[b+j,a+i]*k[:,None]
        y=qq[:,1]-level
        edge=probe[:,0]*1780.-480.+y*(probe[:,1]*176.-88.+y)
        assert edge.max()<-15,(label,'water leaking inside tube',edge.max())

    def wet_run(self,e,a,b,level):
        i=(e.metric>=a)&(e.metric<=b)
        x=e.xyz[i]
        right=e.right[i]
        up=e.up[i]
        for lane in (-1.,-.51,0.,.51,1.):
            for height in (-.6,2.,5.8):
                q=x+right*(e.width[i]*lane)[:,None]+up*height
                self.clip(q,(e.id,lane,height),level)
        if not e.wall:return
        top=e.side(e.wall)[i]
        toe=x+right*(e.width[i]*e.wall)[:,None]
        for t in np.linspace(0.,1.,14):
            q=toe*(1.-t)+top*t
            for height in (-.6,3.,6.):
                self.clip(q-right*(height*e.wall),(e.id,'wall',t,height),level)

    def air_room(self,hi,lo,level):
        start=hi.xyz[0]
        f=unit((hi.xyz[-1]-start)*[1.,0.,1.])
        side=np.cross(f,[0.,1.,0.])
        width=max(hi.width.max(),lo.width.max())
        for power in np.linspace(0.,1.,41):
            target=lo.xyz[-1]*(1.-power)+hi.xyz[-1]*power-start
            span=f@target
            lift=abs(lo.air)*(1.-power)+abs(hi.air)*power
            v=np.linspace(0.,1.,int(span)+2)
            for margin,boost in [(.34,-2.36),(1.94,2.38)]:
                q=start+np.outer(v*span,f)
                q[:,1]+=v*(target[1]+margin)+4*v*(1.-v)*(lift+boost)
                for lane in [-1.,1.]:
                    self.clip(q+side*(lane*width)+[0.,3.1,0.],(hi.id,'jump',power,lane),level)
                self.air+=1

def panels(key,uv,angular,color,faces):
    # Both materials require a unique continuous chart. Check every
    # triangle touching a painted vertex, including its 6 m transition.
    skin=color[:,1:3]
    assert not np.any((skin[:,0]>0.) & (skin[:,1]>0.))
    painted=np.any(skin>0.,axis=1)
    actual=faces[painted[faces].any(axis=1)]
    assert len(actual)>0
    # The antialiasing footprint of the 48 m transverse straps is < 3 m.
    # Require either a complete strap or a fully clear merge at each station.
    index=np.rint(uv[:,0]/48.)
    band=np.abs(index*48.-uv[:,0])<4.
    dark=index[band & (color[:,3]<.999)]
    lit=index[band & (color[:,3]>.001)]
    mixed=np.intersect1d(lit,dark)
    assert not len(mixed), (key,'partial collars',48.*mixed)
    assert len(np.unique(lit))>=24, (key,'missing collars')
    # Every visible length of cable outside the narrow attachment zone
    # runs from hoop to hoop. Avoid short, detached strips on shared glass.
    station=uv[:,0]
    span=np.floor(station/48.)
    middle=np.abs(index*48.-station)>3.
    wired=np.unique(span[middle & (color[:,0]>.01)])
    broken=np.unique(span[middle & (color[:,0]<.99)])
    assert len(wired)>=15 and not len(np.intersect1d(wired,broken)), (key,'partial spars')
    assert not len(np.intersect1d(np.r_[wired,wired+1],dark)), (key,'unsecured spars')
    assert np.ptp(uv[actual,0],axis=1).max()<7., (key,'skewed course lines')
    assert np.ptp(angular[actual],axis=1).max()<.55, (key,'pivot in plate')
    assert np.min(uv[actual,1])>2., (key,'blocked door')
    for start,end,kind in CHAMBERS[key]:
        inside=(uv[:,0]>start+6.)&(uv[:,0]<end-6.)
        assert np.any(inside) and np.all(skin[inside,int(kind=='current')]==1.), (key,start,'hole')
        if key in SWIMMERS:
            centre=SWIMMERS[key][1]
            assert end<centre-65. or start>centre+65., (key,start,'obscured swimmer')
    return len(actual)


def topology(pos,uv,faces,doors):
    # Every edge must be paired. Boundary edges are permitted only on the
    # cut side of a dry portal, behind the opaque sleeve.
    pair=np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]).astype('int64')
    k=pair.min(axis=1)*len(pos)+pair.max(axis=1)
    ids,uses=np.unique(k,return_counts=True)
    boundary=ids[uses==1]
    assert bool(len(boundary))==bool(doors)
    if len(boundary):
        edge=np.column_stack([boundary//len(pos),boundary%len(pos)])
        assert uv[edge,1].max()<.01,uv[edge,1].max()
    assert np.all(uses<=2),np.unique(uses,return_counts=True)
    return int(np.sum(uses>2))

def check(route):
    rb=Ribbon(route)
    g=rb.build()
    plan=spans(rb,g)
    seed,slabs=seeds(rb,g,plan)
    base,field,owners=volume(seed)
    monitor=Measure(base,field,owners,seed,tideline(seed,plan['level'],slabs))
    wet_length=0
    links=set()
    for link,a,b in plan['runs']:
        e=g.links[link]
        links.add(link)
        if not e.air:monitor.wet_run(e,a,b,plan['level'])
        interval=np.maximum(0.,np.minimum(e.metric[1:],b)-np.maximum(e.metric[:-1],a))
        wet_length+=interval[e.xyz[:-1,1]<plan['level']].sum()
    for high,low in rb.air_pairs:
        if high in links:monitor.air_room(g.links[high],g.links[low],plan['level'])
    pos,n,uv,angular,color,faces=mapping(g,route.key,seed,slabs,base,field,owners)
    coated=panels(route.key,uv,angular,color,faces)
    flat=topology(pos,uv,faces,slabs)
    raw,header=pack(g,route.key,plan,slabs,base,field,owners,seed)
    assert raw==(DEST/(route.key+'.scape')).read_bytes(),route.key
    print(route.key,'wet',round(wet_length),'m /',monitor.count,'probes /',monitor.wet,
          'water /',monitor.air,'flights /',round(monitor.low,2),'m min',monitor.stage,
          '/',flat,'contact edges /',coated,'clad faces',flush=True)
    return np.array([wet_length,monitor.count,monitor.wet,monitor.air,len(slabs),flat]),monitor.low

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('courses',nargs='*')
    keys=args.parse_args().courses or LOCKS
    assert set(keys)<=set(LOCKS)
    rows=[check(r) for r in load() if r.key in keys]
    print('TOTAL',np.sum([r[0] for r in rows],axis=0).round().astype(int).tolist(),
          'min',round(min(r[1] for r in rows),2),'m')
