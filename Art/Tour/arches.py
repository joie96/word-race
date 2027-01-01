"""Natural sandstone spans on Copper Canyon and Red Rock Run.
Use the CC0 opening as a fixed-size constraint. Move the terrain and retire
individual background props at the footing. Never bend a lane to meet it.
"""
import numpy as np
from springs import smooth

# Link, fraction of that road, facing, width, vertical, thickness, road height.
# The two roads retain their original profiles. A longer approach changes
# lap metres and can otherwise move a stone arch off its jump entirely.
SITES={
    'c02':(1,.55403,1.,10.5,15.,7.1,6.42),    # both jump parabolas
    'c07':(18,.44193,-1.,9.78,15.7,6.3,3.98), # mirrored branches
}


def formation(world):
    world.window=None
    if world.key not in SITES:return
    link,fraction,flip,sx,sy,sz,h=SITES[world.key]
    road=world.g.links[link]
    d=road.start+fraction*(road.end-road.start)
    i=round(fraction*(road.count-1))
    ahead=road.forward[i]*[flip,0.,flip]
    ahead/=np.linalg.norm(ahead)
    up=np.array([.0,1.,.0])
    right=np.cross(up,ahead)
    axes=np.asarray([right,up,ahead])
    size=np.array([sx,sy,sz])
    # The natural opening in the scan is centred 3 m to one side.
    base=road.xyz[i]-right*sx*3.-up*sy*h
    pose=np.vstack((axes*size[:,None],base))
    world.window=dict(pose=pose.ravel().tolist(),link=link,station=d)
    # A rock bench grows out of the side of the canyon. It remains at
    # least a full chassis and camera below the lower of the two lanes.
    x,z=np.meshgrid(np.arange(world.dims)*world.spacing+world.corner[0]-base[0],
                    np.arange(world.dims)*world.spacing+world.corner[1]-base[2])
    u=x*right[0]+z*right[2]
    v=x*ahead[0]+z*ahead[2]
    distance=np.hypot(np.maximum(0.,abs(u)-sx*13.4),np.maximum(0.,abs(v)-sz*4.74))
    lip=base[1]+sy*1.03+np.sin(.12*u+.141*v)*2.1+np.cos(.271*u+.121*v)*.88
    rock=lip-(distance*.31+1.31*np.maximum(distance-world.spacing*1.4,0.))
    # Refuse any rise under a different, lower section of the circuit.
    high=lip.max()+24.
    for e in world.g.links:
        close=e.xyz[::3]
        close=close[np.linalg.norm((close-base)[:,::2],axis=1)<340.]
        for p in close:
            if p[1]>high:continue
            i,j=np.rint((p[::2]-world.corner)/world.spacing).astype(int)
            area=(slice(j-16,j+17),slice(i-16,i+17))
            r=np.hypot(x[area]+base[0]-p[0],z[area]+base[2]-p[2])
            limit=p[1]-24.+np.maximum(0.,r-27.)**1.42*.38
            np.minimum(rock[area],limit,out=rock[area])
    raised=np.maximum(world.terrain,rock)
    world.terrain+=((raised-world.terrain)*(1.-smooth(56.,114.,distance)))


def clear_sill(world):
    # The neighbouring fuel works have a small auxiliary unit at the
    # jump site. Remove that one before placing its bolt-on details.
    if world.key!='c02':return
    frame=np.array(world.window['pose']).reshape(4,3)
    inv=np.linalg.inv(frame[:3])
    rows=world.items['Petro']
    keep=[]
    for index,m in enumerate(rows):
        x,y,z=(m.reshape(4,3)[3]-frame[3])@inv
        if abs(x)<14.4 and abs(z)<6.4 and -.1<y<11.:
            assert index>0,'keep the primary fuel works'
        else:keep.append(m)
    print(world.key,'retired',len(rows)-len(keep),'auxiliary tanks')
    world.items['Petro']=keep
