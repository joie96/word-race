"""Shape the actual lake beds and shorelines prior to the prop survey.
The rim runs outside the useful water but inside a raised sand or snow bank.
The renderer samples the same triangles that place the palms and quay walls.
"""
from math import sin, cos, pi
import numpy as np

# name -> station, offset across road, half-width, half-length, bearing change,
# highest water level, landward spur. The fork at Obelisk Alley
# wraps around the inlet. The remaining pools stand below the three jumps.
PLAN={
    # Three polar courses open onto frozen bays on the approach to ice.
    'e03':(3272.,7.,132.,171.,.1,10.,2.74),
    'e05':(3150.,-13.,162.,142.,-.51,6.,5.18),
    'e06':(4070.,-21.,242.,156.,-.96,16.,1.02),
    's03':(1078.,56.,123.,160.,.23,-4.,.71),
    's05':(3606.,-20.,122.,143.,-.42,-52.,2.16),
    's04':(707.,-9.,91.,188.,.18,-9.,4.11),
    's07':(4969.,23.,156.,102.,.76,-4.,5.42),
}
LIP=1.28


def smooth(a,b,x):
    r=np.clip((x-a)/(b-a),0.,1.)
    return r*r*(3.-2.*r)


def chart(s,x,z):
    px,h,pz,fx,fz,w,d,*_=s.spring
    u=((z-pz)*fx-(x-px)*fz)/w
    v=((x-px)*fx+(z-pz)*fz)/d
    return u,v


def carve(s,terrain):
    if s.key not in PLAN:
        s.spring=None
        return terrain
    metre,offset,w,d,twist,level,seed=PLAN[s.key]
    p,f,_,_=s.roadside(metre,offset)
    fx=f[0]*cos(twist)-f[2]*sin(twist)
    fz=f[0]*sin(twist)+f[2]*cos(twist)
    s.spring=[float(x) for x in (p[0],level,p[2],fx,fz,w,d,LIP,metre)]
    # Include the failed-jump approach and both directions of the fork.
    # This leaves at least 18 m under the lowest road inside the rim.
    points=np.vstack([e.xyz for e in s.g.links])
    u,v=chart(s,points[:,0],points[:,2])
    nearby=np.hypot(u,v)<1.76
    low=points[nearby,1].min()
    level=round(float(min(level,low-18.2)),2)
    s.spring[1]=level
    i,j=np.meshgrid(np.arange(s.dims)*s.spacing+s.corner[0],np.arange(s.dims)*s.spacing+s.corner[1])
    u,v=chart(s,i,j)
    r=np.hypot(u,v)
    theta=np.arctan2(v,u)
    # A scalloped windward shelf, a deeper channel and one shaded cove.
    outline=.902+.081*np.sin(3.*theta+seed)+.057*np.cos(5.*theta-1.6*seed)+.028*np.sin(9.*theta)
    lateral=r-outline
    shelf=np.clip((terrain-level)*.12,-2.1,2.4)
    floor=level-10.4+3.1*np.sin(3.43*v+seed)+shelf
    crest=level+8.8+1.6*np.cos(8.*u+seed)+shelf
    shape=floor+(crest-floor)*smooth(-.36,.196,lateral)
    shape+=1.17*np.sin(.136*i+.37*seed)*np.cos(.081*j)
    if s.key=='s03':
        islet=np.hypot((u-.48)*w/23.,(v-.095-.04*np.sin(9.*u))*d/36.)
        shape=np.maximum(shape,level+6.6-10.4*islet**1.63+.59*np.cos(17.*u))
    # Keep the entire lower-detail edge on emerged soil. A circular patch
    # instead of a rectangle also protects diagonal corners on a hillside.
    shore=level+6.6+.81*np.sin(14.*theta+seed)
    shape=np.maximum(shape,shore-82.*np.maximum(0.,1.16-r))
    mix=smooth(1.48,1.81,r)
    deck=shape+(terrain-shape)*mix
    # A hard vertical lift near a crossing is costlier than a shallow beach.
    # This bound has no influence on the terrain beyond this particular cove.
    cap=np.full_like(deck,1e4)
    for x,y,z in points[nearby][::3]:
        ix,iz=np.rint(([x,z]-s.corner)/s.spacing).astype(int)
        area=(slice(iz-5,iz+6),slice(ix-5,ix+6))
        dist=np.hypot(i[area]-x,j[area]-z)
        np.minimum(cap[area],y-12.4+.68*np.maximum(0.,dist-19.),out=cap[area])
    return np.where(r<1.81,np.minimum(deck,cap),terrain)


def garden(s):
    if not s.spring or s.family!="s":return
    # Groups follow the real waterline. Existing temple columns and plant
    # ledges are kept. Keep the centre of each pool and the approach clear.
    rng=np.random.default_rng(s.route.seed+12217)
    x,level,z,fx,fz,w,d,*_=s.spring
    placed=[]
    for i in range(34):
        a=i*2.399963+PLAN[s.key][-1]
        if cos(3*a+.9)<-.62:continue
        for distance in np.arange(.825,1.22,.037):
            u,v=cos(a)*distance*w,sin(a)*distance*d
            p=np.array([x+fx*v-fz*u,.0,z+fz*v+fx*u])
            h=s.floor(p)
            if h<level+1.29:continue
            if h>level+6.62:break
            if np.min(np.linalg.norm((s.keep-p)[:,::2],axis=1))<32.:break
            if not s.space(p,6.1,check=True):break
            if any(np.linalg.norm((q-p)[::2])<11. for q in placed):break
            p[1]=h-1.41
            placed.append(p)
            az=a+1.73
            s.prop('Palm',p,rng.uniform(.91,1.51),np.array([cos(az),0.,sin(az)]))
            break
    if s.key=='s03':
        for w0,d0,scale,tree in [(3.,5.,1.23,'Palm'),(-5.,-4.,.96,'Palm'),(1.,-11.,1.17,'NileAgave'),(9.,-5.,1.16,'Sandstone')]:
            u,v=.48*w+w0,.061*d+d0
            p=np.array([x+fx*v-fz*u,.0,z+fz*v+fx*u])
            p[1]=lower(s,p)-.75
            assert p[1]>level-.3 and np.min(np.linalg.norm((s.keep-p)[:,::2],axis=1))>32.,p
            s.prop(tree,p,scale,np.array([cos(w0),0.,sin(w0)]))
    assert len(placed)>=5,(s.key,len(placed))
    print(s.key,'spring at',round(s.spring[-1]),'level',level,'palms',len(placed))


def flooded(s,p):
    if not s.spring:return False
    u,v=chart(s,p[0],p[2])
    return u*u+v*v<LIP*LIP and s.floor(p)<s.spring[1]+1.0


def footings(s):
    """Continue both temple piers down to the actual valley floor. A
    segment of the arch is banked with the deck, the shafts are vertical.
    Their decorated caps overlap the lowest inclined ring of the gateway.
    """
    if s.family!='s':return
    for name,base,span,wide in [('SunGate',-14.,23.,1.61),('Abydos',-17.77,16.78,1.02),('SunCourt',-85.,35.,2.)]:
        for m in s.items.get(name,[]):
            right,up,along,p=m.reshape(4,3)
            for sign in (-1,1):
                q=p+sign*span*right+base*up
                radius=wide*3.59
                rise=radius*np.linalg.norm(up[::2])/up[1]+.82
                top=q[1]+rise
                f=np.array([along[0],0.,along[2]])
                f/=np.linalg.norm(f)
                # Largest spacing at LOD 1 is twice the survey grid.
                # Sink the shaft far enough for both terrain triangulations.
                ground=lower(s,q)
                if q[1]<ground-.67:continue
                h=max(8.,top-ground+1.4)
                seat=q.copy()
                seat[1]=top-h
                candidates=s.keep[s.keep[:,1]<top+12.]
                if len(candidates):
                    gap=np.min(np.linalg.norm((candidates-seat)[:,::2],axis=1))
                    assert gap>radius+14.,(s.key,name,'pier',gap)
                s.prop('Lotus',seat,(wide,h/23.82,wide),f)


def lower(s,q):
    # The palm and pier centre on the coarse surface is the interpolation
    # of the three active samples on the same side of the diagonal.
    t=(q[::2]-s.corner)/(2.*s.spacing)
    x,z=np.floor(t).astype(int)*2
    u,v=t-np.floor(t)
    a,b=s.terrain[z,x:x+3:2]
    c,d=s.terrain[z+2,x:x+3:2]
    return min(s.floor(q),a+(b-a)*u+(c-a)*v+(a+d-b-c)*max(0.,u+v-1.))
