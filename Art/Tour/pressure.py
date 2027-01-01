"""Measured mouths, in edge metres. The new courses can cross sea level
several times on the SAME road, and both sides of a fork can surface apart.
Leave the old WRG2 courses and their authored architecture alone.
"""
import numpy as np

# Preserve all grades, steering and flight calculations inside each world.
# The port and the raised gardens should have a dry approach like SC1.
DATUM={'u04':139.}


def shoreline(key,points):
    """Height of the harbour spans relative to the old sounding datum.
    Work on survey stations, before constructing the lips or splitting decks.
    Both paths therefore begin and end at exactly the same sea level.
    """
    from plan import smooth
    points[:,1]+=DATUM.get(key,0.)
    x=np.arange(len(points))
    if key=='u03':
        # Last ramp on the breakwater, after the whale and the reef wall.
        points[:,1]+=85.*smooth(1435.,1920.,x)*smooth(3640.,3120.,x)
    if key=='u05':
        points[:,1]+=22.*smooth(30.,286.,x)*smooth(747.,458.,x)
    if key=='u06':
        # Low floor in the spiral, a dry balcony over the locks, another
        # descent to the squid passage and the climb to the finish.
        points[:,1]+=163.*(1.-smooth(1570.,2310.,x)+smooth(3660.,4690.,x))
    if key=='u09':
        # The kraken stays deep. Roll onto the glass ceiling over the open
        # harbour on the way out, submerge at the far shoulder of the loop.
        points[:,1]+=62.+98.*(1.-smooth(133.,1188.,x)+smooth(5310.,6310.,x))
        points[:,1]+=105.*smooth(2640.,3160.,x)*smooth(4520.,3940.,x)
    if key=='u10':
        # The second ramp is on the surface. The two opposed roads meet
        # a long way below it after a sharp descent in the pressure shaft.
        points[:,1]+=141.*smooth(2900.,4080.,x)*smooth(6080.,4590.,x)
        # The outbound quay is above the return glass ceiling where
        # they cross. Retain the flat start grid on both sides of zero.
        points[:,1]+=60.*(1.-smooth(340.,1090.,x)+smooth(6960.,7700.,x))

# Each tuple covers consecutive physical links. A zero exit means the far
# end of that link. A second interval on the same road is a new dive.
# Append-only launch links have their own run through the pressure hull.
LOCKS={
    'u03':[(0,388.,4,238.),(4,444.,7,497.),(8,0.,8,0.),(14,0.,17,174.)],
    'u04':[(0,274.,8,362.),(9,0.,9,0.),(12,36.,12,1250.),(16,123.,16,924.),(17,0.,20,344.)],
    'u05':[(0,163.,0,589.),(0,701.,12,882.),(12,1074.,12,2334.),(18,0.,21,0.),(22,0.,28,0.)],
    'u06':[(0,257.,4,511.),(4,771.,7,454.),(7,854.,19,306.),(24,0.,27,0.)],
    'u09':[(0,448.,12,384.),(16,100.,21,178.),(27,0.,30,0.)],
    'u10':[(0,178.,16,452.),(20,101.,20,620.),(22,164.,22,0.),(23,164.,29,390.),
           (34,0.,37,0.)],
}

# Model, progress, lateral offset, scale and depth below the surface.
# The same stations also anchor the sightings in the route book.
SWIMMERS={
    'u04':('GreenTurtle',836.,62.,1.24,11.),
    'u05':('NightBells',2875.,-58.,2.28,18.),
    'u10':('MoonRay',3305.,28.,1.80,14.),
}

def spans(rb,g):
    key=rb.route.key
    level={7:-11.,12:-28.}[rb.route.style]
    profile=LOCKS[key]
    result=[]
    for e in g.links:
        ranges=[(x if a==e.id else 0.,y if b==e.id and y else e.length)
                for a,x,b,y in profile if a<=e.id<=b]
        if e.id in rb.extra_seals:ranges.append((0.,e.length))
        protected=np.zeros(e.count,bool)
        for x,y in ranges:
            assert 0<=x<y<=e.length,(key,e.id,x,y)
            for door in [x,y]:
                if door in (0.,e.length):continue
                i=abs(e.metric-door).argmin()
                assert min(e.side(d)[i,1] for d in (-1,1))>level+8 and not (e.wall or e.air),(key,e.id,door)
            result.append([e.id,round(x,4),round(y,4)])
            protected|=(e.metric>=x)&(e.metric<=y)
        # No open shoulder, including banked and inverted sections.
        bottom=np.minimum.reduce([e.xyz[:,1],e.side(-1)[:,1],e.side(1)[:,1]])
        assert not np.any((bottom<level+4.)&~protected),(key,e.id,'unsealed')
    starts={i for i,a,b in result if a==0.}
    ends={i for i,a,b in result if abs(g.links[i].length-b)<.001}
    for e in g.links:
        assert all((n.id in starts)==(e.id in ends) for n in e.after),(key,e.id,'unpaired joint')
    return dict(level=level,runs=result)

def bore(rb,e,i):
    # Cast sections seat exactly against their original 15.6 m gaskets.
    from plan import smooth
    x=e.metric[i]
    if rb.special.get(e.id)=='t':return 15.6+0.*x
    radius=17.8+.28*np.sin((e.start+x*e.ratio)*.015)
    for cap,n in ((x,e.before),(e.length-x,e.after)):
        if any(rb.special.get(t.id)=='t' for t in n):
            radius=15.6+(radius-15.6)*smooth(2.,46.,cap)
        if any(t.air for t in n):radius+=1.75*smooth(38.,0.,cap)
    return radius

def clamps(scene):
    """Fit full steel sleeves to doors. Plain cast ribs have to clear other
    roads in the same room, upper wall cameras and both ballistic corridors.
    """
    from plan import norm, unit
    g,rb=scene.g,scene.rb
    for link,a,b in spans(rb,g)['runs']:
        e=g.links[link]
        if e.air or e.wall or rb.special.get(link)=='t':continue
        stations=[t for t in [a,b] if min(t,e.length-t)>.001]
        # An exterior collar at a whole 96m falls exactly on the panel joint.
        # Avoid overlapping the classic dive hoops on the next connector.
        lo,hi=e.start+(a+49.)*e.ratio,e.start+(b-49.)*e.ratio
        slots=np.arange(np.ceil(lo/96.)*96.,hi,96.)
        samples=[(station,True) for station in stations]
        samples+=[((v-e.start)/e.ratio,False) for v in slots]
        for station,door in samples:
            u=station/e.length*(e.count-1)
            i=int(u)
            t=u-i
            f=unit(e.forward[i]*(1.-t)+e.forward[i+1]*t)
            up=unit(e.up[i]*(1.-t)+e.up[i+1]*t)
            p=e.xyz[i]*(1.-t)+e.xyz[i+1]*t+up*1.35
            radius=bore(rb,e,i)*(1.-t)+bore(rb,e,i+1)*t
            near=scene.keep-p
            z=near@f
            ring=norm(near-z[:,None]*f)
            if np.any((abs(z)<10.)&(ring>4.8)&(ring<radius+17.)):
                assert not door,(scene.key,link,station,'obstructed mouth')
                continue
            if not door:
                if any(norm(pt-p)<38. for pt in scene.bands):continue
                if any(min(norm(p-other.xyz))<radius+18. for other in g.links if other.id!=link):continue
            scene.prop('Pressure',p,radius/15.6,f,up)
            if door:
                scene.prop('SealClamp',p,radius/15.6,f,up)
                scene.bands.append(p)
