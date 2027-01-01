"""Verify the shipped shoreline at each of the two terrain samples.
A hand-off or a shortcut is just as important as the main racing line.
"""
from pathlib import Path
import math
import numpy as np
from sky_lanes import parse,ASSETS
from springs import PLAN


def grid(key):
    path=ASSETS/'Scenery'/(key+'.scape')
    info,raw=parse(path)
    n=info['size']
    with path.open('rb') as f:
        f.seek(-4*n*n,2)
        field=np.fromfile(f,'<f4').reshape(n,n)
    def points(x,z,stride):
        ix=(np.asarray(x)-info['origin'][0])/(stride*info['step'])
        iz=(np.asarray(z)-info['origin'][1])/(stride*info['step'])
        a,b=np.floor(ix).astype(int)*stride,np.floor(iz).astype(int)*stride
        assert np.all((a>=0)&(a+stride<n)&(b>=0)&(b+stride<n))
        u,v=ix%1.,iz%1.
        h=field[b,a].astype(float)
        j=field[b,a+stride]
        k=field[b+stride,a]
        m=field[b+stride,a+stride]
        return h+(j-h)*u+(k-h)*v+(h+m-k-j)*np.maximum(0.,u+v-1.)
    groups={}
    head=0
    for name,count in info['table'].items():
        groups[name]=raw[head:head+count*12].reshape(-1,4,3)
        head+=count*12
    return info,groups,points


def check(key):
    info,groups,points=grid(key)
    _,rows=parse(ASSETS/'roads'/(key+'.road'))
    v=rows.reshape(-1,15)
    if key in PLAN:
        x,h,z,fx,fz,w,d,bound,*_=info['spring']
        assert h-info['water']>14.,(key,'global tide reaches basin',h,info['water'])
        t=np.linspace(0.,math.tau,8193)
        u=w*np.cos(t)*bound
        r=d*np.sin(t)*bound
        level=[]
        areas=[]
        for stride in [1,2]:
            bank=points(x+fx*r-fz*u,z+fz*r+fx*u,stride)-h
            level.append(round(float(np.min(bank)),2))
            assert np.min(bank)>.2,(key,'pool edge above soil',stride,min(bank))
            a,b=np.meshgrid(np.arange(-w*bound,w*bound),np.arange(-d*bound,d*bound))
            exposed=(points(x+fx*b-fz*a,z+fz*b+fx*a,stride)<h)&((a/w)**2+(b/d)**2<bound**2)
            areas.append(int(exposed.sum()))
        assert abs(areas[0]/areas[1]-1)<.06,(key,areas)
        samples=np.vstack([v[:,:3]+np.cross(v[:,3:6],v[:,6:9])*v[:,9:10]*f+v[:,6:9]*y for f in [-1,0,1] for y in [0,6]])
        reach=(((samples[:,0]-x)*fx+(samples[:,2]-z)*fz)/d)**2+(((samples[:,2]-z)*fx-(samples[:,0]-x)*fz)/w)**2
        clearance=min(samples[reach<bound**2,1])-h
        assert clearance>9.,(key,'water under road',clearance)
        print(key,'water area',areas,'m^2. LOD shore reserve',level,'m. Road clearance',round(float(clearance),2),'m.',flush=True)
    tested=0
    if key.startswith('s'):
        shafts=groups.get('Lotus',np.empty((0,4,3)))
        for name,base,span in [('SunGate',-14.,23.),('Abydos',-17.77,16.78),('SunCourt',-85.,35.)]:
            for right,up,along,p in groups.get(name,[]):
                for sign in (-1,1):
                    tested+=1
                    q=p+sign*span*right+base*up
                    for stride in [1,2]:
                        floor=points(q[0],q[2],stride)
                        if floor>q[1]-.02:continue
                        ix=np.argmin(np.linalg.norm(shafts[:,3,::2]-q[::2],axis=1))
                        a=shafts[ix]
                        assert np.linalg.norm((a[3]-q)[::2])<.01 and a[3,1]<floor+.01 and a[3,1]+a[1,1]*23.82>q[1]+.51,(key,name,q,floor,a)
    return tested


if __name__=='__main__':
    count=sum(check(k) for k in dict.fromkeys(['s03','s04','s05','s07','s09','s10',*PLAN]))
    print(count,'temple piers and',len(PLAN),'lakes. All terrain LODs checked.')
