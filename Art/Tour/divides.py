"""Independent branch geometry. Common tangent, split apron and banking at both joins."""
import numpy as np
from plan import norm, unit, smooth, UP

def crossing(road,event):
    x,z=event.at,event.b
    p=road.p[x:z+1]
    q=np.linspace(0.,1.,len(p))
    span=z-x
    chord=(p[-1]-p[0])*[1,0,1]
    forward=unit(chord)
    side=unit(np.cross(chord,UP))
    # Chord-based Hermite curves keep the short branch from folding back
    # inside a tight radius. Express all deviations in the same frame.
    f=unit(road.f[[x,z]]*[1,0,1])
    v=q[:,None]
    line=p[0]+(p[-1]-p[0])*v
    base=line+v*(1-v)*((1-v)*(f[0]*span-chord)-v*(f[1]*span-chord))
    belly=(line-base)@side
    e=1 if np.sum(belly)>0 else -1
    event.side=e
    side=side*e
    belly*=e
    # Feet diverge rapidly enough to give a definite entry and exit.
    nose=min(.39,162./span)
    fade=smooth(0.,nose,q)*smooth(1.,1.-nose,q)
    rise=smooth(nose*.56,1.-nose*.56,q)
    axis=p[0,1]+(p[-1,1]-p[0,1])*rise
    wave=np.sin(2*np.pi*q)
    arch=np.sin(q*np.pi)**2
    # Opposite vertical choices for the aqueduct, the underpass, the
    # terraced cliff and the two-level crossover.
    breadth=np.clip(span*.139,57.,128.)
    split=event.split
    hi=lo=0.

    if split=='mirror':
        # The main lane turns its driving surface towards the shortcut.
        # Move the shoulders apart first. Roll only when the decks are
        # independent, and line up in XZ only after gaining headroom.
        assert span>=730
        end=np.minimum(q,1.-q)*span
        first=min(.17*span,144.)
        lift_at=min(.36*span,305.)
        rise=smooth(79.,lift_at,end)
        lobe=smooth(0.,first,end)*smooth(lift_at+17.,first-9.,end)
        bend=(road.route.uid%3-1)*23.*arch
        edge=base+np.outer(bend-lobe*44.,side)
        cut=base+np.outer(bend+lobe*19.,side)
        edge[:,1]=axis+rise*(35.+road.route.uid%5)
        cut[:,1]=axis-rise*7.
        return edge,cut,fade
    if split=='reed':
        main=.78*fade*(1.-.33*wave)
        short=.26*fade*(1.+.38*wave)
        hi=arch*14
    elif split=='shelf':
        main=.83*fade*(1.+.36*wave)
        short=.36*fade
        hi=arch*min(42,span*.061)
        lo=arch*-8
    elif split=='tide':
        main=.73*fade+.34*arch*np.sin(4*np.pi*q)
        short=.29*fade-.17*wave*fade
        hi=-arch*min(28,span*.043)
        lo=arch*16
    elif split=='bridge':
        main=.59*fade+.52*arch
        short=.28*fade
        lo=arch*min(58,span*.073)
        hi=arch*-6
    elif split=='gorge':
        main=.64*fade*(1.+.53*wave)
        short=.47*fade*(1.-.45*wave)
        hi=arch*33
        lo=-arch*min(43,span*.061)
    elif split=='weave':
        # The two roads actually cross. Separate them by a full bridge
        # height, including the shoulders. The merge has reversed lanes.
        main=.83*wave*fade
        short=.47*wave*fade
        hi=arch*min(47,span*.06)
        lo=arch*-23.
    elif split=='relay':
        main=fade*(.76-.43*wave+.19*np.sin(q*np.pi*5))
        short=fade*(.35+.17*wave)
        hi=33*wave*arch
        lo=-8*arch
    else:raise ValueError(split)
    # A sweeping centre line already puts the outside lane at a
    # disadvantage. Trim the deviations to avoid a dominant racing line.
    reach=np.clip(np.max(belly)/breadth,0.,1.)
    far=breadth*(1.-.18*reach)
    inside=breadth*(1.-.10*reach)
    edge=base-np.outer(main*far,side)
    cut=base+np.outer(short*inside,side)
    lift=smooth(.40,1.,fade)
    edge[:,1]=axis+hi*lift
    cut[:,1]=axis+lo*lift
    # Some forks bend against the mean heading. Leave the keeper route
    # on the longer path in either direction.
    a,b=[norm(np.diff(trace,axis=0)).sum() for trace in (edge,cut)]
    if a<b:
        edge,cut=cut,edge
        event.side*=-1
    return edge,cut,fade

def banked(road,e,path,fade,upper=False):
    f=unit(np.gradient(path,axis=0))
    k=(np.gradient(f,axis=0)*unit(np.cross(f,UP))).sum(axis=1)/np.maximum(.3,norm(np.gradient(path,axis=0)))
    k=np.convolve(k,np.hanning(55)/27.,'same')
    camber=smooth(.45,1.,fade)
    # Unwrap the local camber before blending. A preceding barrel roll
    # leaves the authored bank at ±2π, i.e. upright on the next split.
    entry=road.bank[e.at:e.b+1]
    normal=np.arctan2(np.sin(entry),np.cos(entry))
    # A branch should give the driver enough time to read its alternate
    # lane. Only a long crossing gets a noticeable camber.
    base=np.clip(np.arctan((15. if e.split=='weave' else 9.)*k),-.242,.242)
    roll=0.
    if e.split=='mirror':
        distance=np.arange(len(path))
        far=distance[::-1]
        run=min(212.,(len(path)-1)*.243)
        base*=smooth(105.+run,123.,np.minimum(distance,far))
        if upper:
            left=smooth(92.,92.+run,distance)
            right=smooth(92.,92.+run,far)
            # Some routes unwind, others complete the roll in the same
            # direction. Both exit upright with the common tangent.
            roll=np.pi*e.side*(left*right if road.route.uid%2 else left+1.-right)
    return entry+camber*(base-normal)+roll
