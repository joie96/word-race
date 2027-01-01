"""Topology and placement of the volcanic fields in the cooked tour."""
import numpy as np
from calderas import ACTIVE
from sky_lanes import parse,ASSETS
from test_springs import grid


def trees(key,groups):
    for name in ('Fir','RedMaple','StonePine'):
        yield from groups.get(name,[])
    for suffix in ('','-collection'):
        head,raw=parse(ASSETS/'Scenery'/'Detail'/(key+suffix+'.decor'))
        n=0
        for name,row in head['models'].items():
            first,n=n,n+12*row[0]
            if name in ('Fir','RedMaple','StonePine'):
                yield from raw[first:n].reshape(-1,4,3)


def check(key):
    info,groups,terrain=grid(key)
    _,rows=parse(ASSETS/'roads'/(key+'.road'))
    r=rows.reshape(-1,15)
    data=info['calderas']
    assert len(data)==len(groups['Vulcan'])
    # Every sample of the apron remains under the surface. Both rendering
    # steps and the full support circle, including the angular stretch.
    safety=[]
    depth=[]
    for i,(record,cone) in enumerate(zip(data,groups['Vulcan'])):
        radius,crest,taper,angle,floor,heat=record
        assert .5<taper<=1. and (heat>.7 if i==0 else heat<.56)
        x,y,z=cone[3]
        theta=np.linspace(0.,2.*np.pi,2049)
        dx,dz=radius*taper*np.sin(theta),radius*np.cos(theta)
        px=x+np.cos(angle)*dx+np.sin(angle)*dz
        pz=z+np.cos(angle)*dz-np.sin(angle)*dx
        for step in (1,2):
            lowest=np.min(terrain(px,pz,step))
            depth.append(lowest-floor)
            assert floor<lowest-6.9,(key,i,'rim',lowest,floor)
        # Entire overhang swept by both sides of the road, the wall
        # cameras, and the lava plume (max lateral throw under 87 m).
        extent=radius if i else max(radius,87.)
        safety.append(np.min(np.hypot(r[:,0]-x,r[:,2]-z)-extent-r[:,9]))
        assert safety[-1]>13.,(key,i,'road envelope',safety[-1])
    n=info['size']
    with (ASSETS/'Scenery'/(key+'.scape')).open('rb') as f:
        f.seek(-8*n*n,2)
        heat=np.fromfile(f,'u1',4*n*n).reshape(n,n,4)[:,:,1]
    forest=list(trees(key,groups))
    for pose in forest:
        x,_,z=pose[3]
        u,v=np.floor((pose[3,::2]-info['origin'])/info['step']).astype(int)
        assert np.max(heat[v-1:v+3,u-1:u+3])<=69 and min(terrain(x,z,s) for s in (1,2))>-14.
    print(key,len(data),'cones,',len(forest),'trees, rim cover',round(min(depth),2),'m, clearance',round(min(safety),2),'m')
    return len(data)


if __name__=='__main__':
    print(sum(check(k) for k in ACTIVE),'volcanic cones, both terrain steps verified')
