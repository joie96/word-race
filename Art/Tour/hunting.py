"""Jungle jumps. Reserve and shape a foothold outside both landing lines."""
import math
import numpy as np

# Air link, bank, body scale, facing angle, snout offset, bite height above
# the guide rings. Each animal stands on the terrain, even at terrain LOD2.
HUNTS={
    'j03':(11,-1,10.6,.16,12.,3.7),
    'j09':(15,-1,12.5,.12,15.,1.4),
    'j10':(24, 1,11.8,.12,15.,5.3),
}
UP=np.array([0.,1.,0.])


def prepare(scene):
    if scene.key not in HUNTS:return {}
    index,side,scale,angle,lead,high=HUNTS[scene.key]
    road=scene.g.links[index]
    assert road.air>0.
    k=int(len(road.xyz)*.505)
    point=road.xyz[k]
    front=road.xyz[k+1]-road.xyz[k-1]
    front[1]=0.
    front/=np.linalg.norm(front)
    sideway=np.cross(UP,front)*side
    facing=-sideway*math.cos(angle)-front*math.sin(angle)
    # 6.96 is the swept reach with the jaw fully extended. Tuck both
    # feet just into the ground so the claw tips never float above it.
    base=point+sideway*17.6+front*lead+UP*(high-4.02*scale)-facing*(6.96*scale)
    across=np.cross(UP,facing)
    x,z=np.meshgrid(*[np.arange(scene.dims)*scene.spacing+origin for origin in scene.corner])
    x-=base[0]
    z-=base[2]
    length=x*facing[0]+z*facing[2]
    width=x*across[0]+z*across[2]
    ridge=np.maximum(abs(length-.43*scale)-1.76*scale,abs(width)-1.78*scale)
    blend=np.clip((ridge-2.)/(2.2*scale),0.,1.)
    blend=blend**2*(3.-2.*blend)
    soil=base[1]+.78+.12*np.sin(.22*x+.12*z)+.08*np.cos(.24*z)
    scene.terrain=soil+(scene.terrain-soil)*blend
    # Reject a change in routing if the new road approaches the sculpture.
    q=scene.positions-base
    err=abs(q@across)
    cross=np.minimum.reduce([
        np.maximum.reduce((err-half*scale,abs(q@facing-mid*scale)-length*scale,
                        abs(q[:,1]-2.9*scale)-3.1*scale))
        for half,mid,length in [(2.6,-4.1,2.1),(1.92,.81,3.01),(.95,5.14,1.93)]])
    assert cross.min()>12.,(scene.key,round(cross.min(),2))
    print(scene.key,'bank',base.round(2),'axis',front.round(3),'margin',round(cross.min(),1))
    return dict(base=base.tolist(),scale=scale,facing=facing.tolist(),air=index)


def reserved(hunt,q,r):
    # Keep tall plants out of the entire swept volume.
    direction=np.asarray(hunt['facing'])
    offset=q-np.asarray(hunt['base'])
    long=offset@direction
    width=offset@np.cross(UP,direction)
    size=hunt['scale']
    return -6.2*size-r<long<4.2*size+r and abs(width)<size*1.72+r
