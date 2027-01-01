"""Per-instance slopes. Limit the entire footprint against all road links.
The final eight percent of the radius ends under the lowest terrain sample
in the site's catchment, including the coarse two-cell interpolation.
"""
from math import sin,cos
import numpy as np


# Height of the main edifice and local lava temperature. Nearby deposits
# have eroded into cool scree with just a few secondary hot vents.
ACTIVE={'v03':(39.,.86,-1.23),'v05':(54.,.91,-1.33),'v07':(75.,1.,.24),'v10':(85.,1.16,-2.52)}


def survey(world,matrices):
    cone=matrices['Vulcan']
    assert world.key in ACTIVE
    linked=np.vstack([e.xyz for e in world.g.links])
    table=[]
    for i,(_,up,_,p) in enumerate(cone):
        size=np.linalg.norm(up)
        distance=np.min(np.linalg.norm((linked-p)[:,::2],axis=1))
        phase=3.76*i+world.route.number*.53
        if not i:
            crest,heat,twist=ACTIVE[world.key]
            radius=51.*size
            taper=.968
        else:
            crest=36.+12.*sin(phase)+8.*cos(phase*.5)
            heat=(.22+.34*abs(cos(phase)) if i%5==1 else .018)
            radius=(45.+7.*cos(phase))*size
            twist=phase
            taper=.816+.173*sin(phase)
        radius=min(radius,distance-31.)
        assert size>0 and radius>19.,(world.key,i,size,radius)
        px,pz=(p[::2]-world.corner)/world.spacing
        reach=radius/world.spacing+3.1
        x1,z1=np.floor([px-reach,pz-reach]).astype(int)
        x2,z2=np.ceil([px+reach,pz+reach]).astype(int)
        assert 0<=min(x1,z1) and max(x2,z2)<world.dims
        site=world.terrain[z1:z2+1,x1:x2+1]
        bedrock=min(p[1]-17.,np.min(site)-7.2)
        table.append([round(float(v),5) for v in (radius,crest*size,taper,twist,bedrock,heat)])
    return table

def tree_line(world,matrices):
    # The green channel is the same heat map used to open glowing fissures
    # in the material. Remove trees on the hot ground or at the lava lake
    # before baking shadows. Vegetation only affects the red channel.
    from surfaces import paint
    from springs import lower
    heat=np.frombuffer(paint(world,matrices),np.uint8).reshape(world.dims,world.dims,4)[:,:,1]
    def safe(m):
        p=m.reshape(4,3)[3]
        x,z=np.floor((p[::2]-world.corner)/world.spacing).astype(int)
        return lower(world,p)>-14. and np.max(heat[z-1:z+3,x-1:x+3])<=69
    before=after=0
    for group in [matrices,*world.extra]:
        for name in ('StonePine','RedMaple','Fir'):
            if name not in group:continue
            entries=group[name]
            kept=[a for a in entries if safe(a)]
            before+=len(entries)
            after+=len(kept)
            if not kept:del group[name]
            else:group[name]=np.asarray(kept) if group is matrices else kept
    print(world.key,after,'of',before,'trees on cool terrain')
