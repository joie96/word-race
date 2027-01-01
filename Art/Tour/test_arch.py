"""Verify three imported arch levels, two terrain steps, both routes and
the entire NitroX range. WR_KIT points at the specimens.mjs working folder.
"""
import os
import json
from pathlib import Path
import numpy as np
from arches import SITES
from sky_lanes import parse,ASSETS
from test_springs import grid

def shape(home):
    path=Path(home)/'assemblies'/'red-sandstone-arch-stone.wrp'
    with path.open('rb') as f:
        assert f.read(4)==b'WRP1'
        meta=json.loads(f.read(int.from_bytes(f.read(4),'little')))
        first=0
        for lod in meta['lods']:
            count=lod['vertices']
            v=np.fromfile(f,'<f4',count*3).reshape(-1,3)
            f.seek((3+4+2+2+1)*4*count,1)
            t=np.fromfile(f,'<u4',lod['indices']).reshape(-1,3).astype(int)-first
            assert t.max()<count and t.min()>=0 and np.abs(v).max()<17
            first+=count
            yield v,t
        assert not f.read()


def deck(key):
    h,raw=parse(ASSETS/'roads'/(key+'.road'))
    a=0
    links={}
    for i,e in enumerate(h['links']):
        b=a+e['count']
        q=raw.reshape(-1,15)[a:b];a=b
        d=np.linspace(e['begin'],e['end'],len(q))
        links[i]=(q,d,e)
    return links


def corridors(key):
    links=deck(key)
    paths=[]
    for q,d,e in links.values():
        paths.append(np.column_stack((q[:,:3],q[:,9])))
    if key=='c02':
        # Independently vary range, lift, and landing offset. Include
        # both extreme take-off speeds and the low road under the jump.
        high,_,high_meta=links[1]
        low,_,low_meta=links[2]
        width=max(high[:,9].max(),low[:,9].max())
        start=high[0,:3]
        f=(high[-1,:3]-start)*[1.,0.,1.]
        f/=np.linalg.norm(f)
        for power in np.linspace(0.,1.,101):
            target=low[-1,:3]*(1.-power)+high[-1,:3]*power-start
            span=f@target
            lift=abs(low_meta['air'])*(1.-power)+abs(high_meta['air'])*power
            v=np.linspace(0.,1.,int(span)+2)
            for margin,boost in [(.34,-2.36),(1.94,2.38)]:
                q=start+np.outer(v*span,f)
                q[:,1]+=v*(target[1]+margin)+4*v*(1.-v)*(lift+boost)
                paths.append(np.column_stack((q,np.full(len(q),width))))
    return np.vstack(paths)


def measure(key,source):
    info,_,ground=grid(key)
    p=corridors(key)
    m=np.asarray(info['sandstone']['pose']).reshape(4,3)
    scale=np.linalg.norm(m[:3],axis=1)
    local=(p[:,:3]-m[3])@np.linalg.inv(m[:3])
    # Full half-width on both horizontal axes, plus 5 m at each side.
    # This includes the raised boom, wall signs, rolled cars and rings.
    span=np.column_stack((p[:,3]+5.,np.full(len(p),13.),p[:,3]+5.))/scale
    lo,hi=local-span,local+span
    hits=(np.all(hi>[-13.3,-.88,-4.75],axis=1)&np.all(lo<[13.4,15.3,4.75],axis=1))
    assert hits.sum()>30
    left=lo[hits].min(0)
    right=hi[hits].max(0)
    # This whole box must stay inside the opening. The triangle bounds
    # are conservative, so this also covers every interior flight arc.
    clear=[]
    foundation=[]
    for v,tri in source:
        a=v[tri].min(1)
        b=v[tri].max(1)
        delta=np.maximum(0.,np.maximum(a-right,left-b))*scale
        dist=np.linalg.norm(delta,axis=1)
        clear.append(dist.min())
        assert clear[-1]>.8,(key,'arch',clear,left,right)
        feet=v[v[:,1]<.5]@m[:3]+m[3]
        for step in (1,2):
            cover=ground(feet[:,0],feet[:,2],step)-feet[:,1]
            foundation.append(min(cover))
            assert foundation[-1]>.1,(key,'toe',step,min(cover))
    print(key,len(p),'samples,',hits.sum(),'inside approach, margin',np.round(clear,2),'m / terrain cover',round(min(foundation),2),'m')


if __name__=='__main__':
    levels=list(shape(os.environ['WR_KIT']))
    assert len(levels)==3
    for name in SITES:measure(name,levels)
