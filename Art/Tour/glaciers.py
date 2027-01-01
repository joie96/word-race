"""Hand placed meltwater, measured in metres on the individual road link.

Each frozen pool has a crown, two or three shallow lobes and smaller splashes.
A signed field is packed with the road. Tyres and pavement sample the same
distances. There is no second mesh, material seam or world-space overlap test.
"""
from base64 import b64encode
import zlib

import numpy as np


# Keep the short training lines on the normal route. The longer cold cuts
# at the same fork offer a different line and a bigger commitment.
BANDS = {
    'e01': {7:(610,758)},
    'e02': {0:(281,499)},
    'e03': {0:(764,1006), 11:(144,378)},
    'e04': {2:(247,565), 13:(264,509)},
    'e05': {14:(192,364), 16:(144,404)},
    'e06': {4:(135,353), 6:(152,546), 13:(135,321)},
    'e07': {9:(171,414), 23:(151,440)},
    'e10': {4:(146,362), 12:(141,380), 19:(143,361)}
}


# Local longitudinal centre, full length, centre across the deck, half
# breadth and signed skew. The last three use fractions of the half width.
POOLS = {
    # Two spills on the outside, then a smaller one on the driving line.
    ('e03',0):[(34,43,-.41,.32,.13),(97,59,-.19,.44,-.16),
               (161,39,.33,.32,.11),(205,36,.50,.22,-.16)],
    # Two quicker entries on the sheltered, inside return.
    ('e03',11):[(39,55,.15,.48,-.13),(96,40,.35,.34,.19),
                (157,62,.13,.43,-.16),(202,27,-.09,.24,.11)],
    # Outpost Zero. Catch either line on the long acceleration out of
    # the rail tunnel. The exit of the second cliff stays dry.
    ('e04',2):[(47,63,-.13,.46,.19),(121,59,.37,.37,-.14),
               (185,55,-.24,.5,-.17),(256,69,-.38,.42,.19),(292,22,-.29,.21,-.12)],
    ('e04',13):[(38,55,-.28,.39,-.27),(106,62,-.28,.41,.35),
                 (171,42,.35,.36,.19),(211,40,.46,.31,-.17)],
    # On Twin Summit the east route runs under a dripping ceiling.
    ('e06',4):[(42,59,.23,.49,.18),(99,32,.39,.33,-.25),
               (149,46,-.36,.40,-.22),(195,23,-.37,.30,.11)],
    ('e06',6):[(49,68,.24,.46,-.19),(118,51,.34,.39,.13),
               (178,53,.12,.52,-.30),(249,63,-.35,.42,-.19),
               (322,57,-.19,.54,.23),(367,27,.21,.33,-.2)],
    ('e06',13):[(36,50,.39,.37,-.24),(88,44,.16,.50,-.31),
                (144,55,.07,.45,.25)],
    # Elevated gutters drain to the same side of each turn in Borealis Bay.
    ('e07',9):[(41,54,-.22,.47,.19),(93,40,-.32,.48,-.17),
               (148,56,.19,.50,.24),(208,44,.25,.47,-.28)],
    ('e07',23):[(50,71,-.34,.47,-.27),(121,50,-.24,.50,.19),
                (189,69,.19,.57,.17),(254,45,.26,.45,-.29)],
    # The last cold sector is the narrow shortcut, not the take-off.
    ('e10',4):[(43,55,.27,.51,-.22),(107,57,-.03,.54,-.34),
               (169,61,-.3,.51,.31)],
    ('e10',12):[(42,62,-.32,.52,-.24),(111,64,-.10,.51,.28),
                (170,44,-.16,.41,.14),(210,35,-.32,.42,-.18)],
    ('e10',19):[(45,66,.21,.55,-.24),(114,61,-.21,.53,-.22),
                (174,52,-.36,.47,.2)],
}

# At a few low spots the pools on both shoulders join over the crown.
# Local station, half length, skew across the deck, bow at the shoulders.
# Keep the longer crossings on the final mountain and optional lines.
CROSSINGS = {
    ('e06',4):  (149, 10.6,  3.2,  2.4),
    ('e06',6):  (249, 12.4, -4.1, -3.2),
    ('e07',9):  (203, 12.0, -3.6,  3.5),
    ('e07',23): ( 50, 13.2,  4.5, -2.6),
    ('e10',4):  (107, 14.6,  3.9, -4.2),
    ('e10',12): ( 42, 13.8, -4.3,  2.7),
    ('e10',19): ( 45, 16.4,  4.8,  3.5),
}

# Crossfall ridges normally leave a line above the standing water. Stations are
# relative to the cold area. These are survey controls for the ground,
# not a route the game or its steering assistance follows.
RIDGES = {
    ('e03',0):[(0,4.4),(83,5.3),(184,-3.9),(242,-2.4)],
    ('e03',11):[(0,-4.9),(70,-5.7),(124,-4.9),(173,-5.8),(234,-4.)],
    ('e04',2):[(0,-5.5),(96,-4.8),(204,5.3),(297,3.8)],
    ('e04',13):[(0,3.9),(76,4.4),(178,-4.4),(245,-3.4)],
    ('e06',4):[(0,-4.6),(59,-5.5),(164,5.8),(218,4.7)],
    ('e06',6):[(0,-3.9),(78,-5.2),(155,-4.3),(268,5.35),(328,5.6),(394,4.)],
    ('e06',13):[(0,-3.5),(85,-5.9),(142,-6.2),(186,-4.6)],
    ('e07',9):[(0,4.8),(50,5.1),(162,-5.7),(243,-4.2)],
    ('e07',23):[(0,3.7),(105,4.9),(202,-4.7),(289,-4.1)],
    ('e10',4):[(0,-4.8),(63,-5.3),(170,5.4),(216,4.9)],
    ('e10',12):[(0,3.8),(70,5.34),(131,5.9),(208,4.8),(239,4.76)],
    ('e10',19):[(0,-4.4),(34,-4.7),(137,4.42),(182,4.8),(218,3.46)],
}


def ridge(key,idx,y):
    points=RIDGES.get((key,idx),[(0,4.5),(151,4.5)])
    crown=np.full_like(y,points[0][1],dtype=float)
    for (a,x0),(b,x1) in zip(points,points[1:]):
        t=np.clip((y-a)/(b-a),0.,1.)
        crown+=(x1-x0)*t*t*(3.-2.*t)
    return crown


WIDTH = 256
SPAN = 25.6              # 10 cm between samples across the road
RATE = 6                 # samples per longitudinal metre
GUARD = 32               # padding between links on the GPU


def terrain(rng, x, y, interval):
    """Cubic value noise from the route seed. No repetition within a pool."""
    x = (x+SPAN*.5)/interval
    y = y/interval
    i,j=x.astype(int),y.astype(int)
    a,b=x-i,y-j
    a*=a*(3.-2.*a)
    b*=b*(3.-2.*b)
    z=rng.uniform(-1.,1.,(int(j.max()+2),int(i.max()+2)))
    return ((1.-b)*((1.-a)*z[j,i]+a*z[j,i+1])
           +b*((1.-a)*z[j+1,i]+a*z[j+1,i+1]))


def field(route, link, window, pads):
    key,idx=route.key,link.id
    a,b=window
    length=b-a
    rng=np.random.default_rng(route.seed+7919*idx)
    # Distances refer to texel centres, not the corner of each cell.
    x=((np.arange(WIDTH)+.5)/WIDTH-.5)*SPAN
    y=(np.arange(length*RATE)[:,None]+.5)/RATE
    w=np.interp(y+a,np.linspace(0,link.length,len(link.width)),link.width)
    def bend():
        return sum(amplitude*terrain(rng,x,y,size) for amplitude,size in
                   [(1.19,7.1),(.62,2.42),(.27,.98),(.128,.41),(.049,.22)])
    side=x+bend()
    along=y+1.54*bend()
    depth=np.full((length*RATE,WIDTH),-8.)
    def lobe(seed, ds, off, radius, drift):
        # The edge distance is expressed in metres at the shoulder.
        q=(along-seed)/ds
        r=(side-off-drift*q)/radius
        return radius*(1.-np.hypot(q,r))
    fallback=[(length*t,length*.39,lane,.46,.15) for t,lane in [(.25,.22),(.74,-.31)]]
    pools=POOLS.get((key,idx),fallback)
    for centre,extent,lane,radius,skew in pools:
        local_w=float(np.interp(a+centre,np.linspace(0,link.length,len(link.width)),link.width))
        half=extent*.5
        off=lane*local_w
        size=radius*local_w
        slide=skew*local_w
        part=lobe(centre,half,off,size,slide)
        drift=1 if rng.integers(2) else -1
        for t in [-.58,.04,.58]:
            drift=-drift
            dx=off+t*slide+size*drift*rng.uniform(.49,.81)
            dy=centre+t*half
            arm=lobe(dy,half*rng.uniform(.21,.47),dx,size*rng.uniform(.32,.54),slide*.36)
            # Round the inner cusp where two pools feed into one another.
            part=np.maximum(part,arm)+np.maximum(.0,.44-np.abs(part-arm))**2/1.76
        for t in [-.89,.84]:
            # A small detached puddle near one end rather than a hard
            # outline all the way around the main spill.
            delta=rng.uniform(.88,1.27)*size*drift
            dx=off+slide*t+delta
            part=np.maximum(part,lobe(centre+t*half,half*.115,dx,size*.16,0.))
            drift=-drift
        depth=np.maximum(depth,part)

    # Keep a rolling crown of dry pavement. Its width meanders with
    # drainage. An occasional pool can fork round it. Never snap to a
    # longitudinal line, to a material joint or to an edge of the road.
    crest=ridge(key,idx,y)
    slope=np.abs(x-crest)
    erosion=.28*terrain(rng,x,y,10.6)+.19*terrain(rng,x,y,2.38)
    ground=slope-2.21-erosion-np.clip(.31*(side-x),-.34,.34)
    crossing=CROSSINGS.get((key,idx))
    if crossing:
        # Keep a little more dry pavement on the exit while the loaded
        # tyres are still sliding. Feather it into the next bank.
        recovery=(y-crossing[0]-49.)/75.
        ground-=.42*np.maximum(0.,1.-recovery**2)**2
    depth=np.minimum(depth,ground)
    margin=w-1.42-np.abs(x)-.54*(side-x)
    depth=np.minimum(depth,margin)
    if crossing:
        # A winding tongue of meltwater, continuous to both rails. Vary
        # the two banks independently and merge it into the original lobes.
        centre,half,skew,bow=crossing
        u=side/w
        middle=centre+skew*u+bow*u*u+1.5*np.sin(4.1*u+idx)
        radius=half+1.8*np.sin(5.2*u-idx)+.68*(side-x)
        wash=radius-np.abs(along-middle)
        depth=np.maximum(depth,wash)+np.maximum(0.,.86-np.abs(depth-wash))**2/3.44
    # Keep a heat halo around every boost pad, even in a flooded trough.
    for s,lane,i in pads:
        if i!=idx or not a-13<s<b+13:continue
        d=np.hypot((x-lane+.19*(side-x))/4.85,(y+a-s+.32*(along-y))/10.)
        depth=np.minimum(depth,(d-1.)*4.)
    assert depth[:2*RATE].max()<-.15 and depth[-2*RATE:].max()<-.15,(key,idx,'edge')
    assert np.all(w<SPAN*.5-1.)
    # One unit of field value spans two metres through the shoreline.
    # Physics interpolates to a tyre-sized contact, the surface to a
    # sharper, cracked and translucent rim.
    return np.rint(np.clip(depth*.5+.5,0.,1.)*255.).astype('uint8')


def bake(rb,g):
    key=rb.route.key
    records=[]
    blank=np.zeros((GUARD,WIDTH),np.uint8)
    tiles=[blank]
    row=GUARD
    for i,window in BANDS[key].items():
        road=g.links[i]
        a,b=window
        assert not road.wall and not road.air and a>=125 and b-a>=135
        assert road.length-b>=(210 if road.action=='ramp' else 120)
        assert not any(j==i and u<b+45 and v>a-45 for j,(k,u,v) in rb.tricks.items())
        data=field(rb.route,road,window,g.pads)
        records.append([i,a,b,row])
        tiles.extend([data,blank])
        row+=len(data)+GUARD
    assert row<=8192 and records
    raw=np.vstack(tiles).tobytes()
    return dict(width=WIDTH,span=SPAN,rate=RATE,height=row,links=records,
                deflate=b64encode(zlib.compress(raw,9)).decode('ascii'))
