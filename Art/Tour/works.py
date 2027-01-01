"""Working assemblies on the tour. All sockets are relative to the parent
mesh in engine coordinates. The placement pass runs after the road, gallery,
vegetation and foundations, so a moving mechanism cannot displace them.
"""
from math import cos,sin,pi
import numpy as np
from plan import norm,unit,UP
from finishing import basis,offset,pose


def plot(d,target,radius,clearance=25.,depth=115.,preferred=1,air=False):
    """Choose one roadside plot. Skip walls, launch lanes and other roads.
    A candidate must keep the same amount of sky between it and the
    next crossing as between it and the main lane.
    """
    s=d.s
    for attempt in range(41):
        delta=((attempt+1)//2)*(-1)**attempt*22.
        v=(target+delta)%d.length
        if min(v,d.length-v)<110.:continue
        for sign in [preferred,-preferred]:
            q,f,e,i=s.roadside(v,sign*(radius+clearance+3.5*(attempt%4)))
            if e.air or e.wall or e.ramp[i]>.01 or e.up[i,1]<.81 or s.covered(e,i,23):continue
            if not d.room(q,radius) or not d.vacant(q,.76*radius):continue
            if not air and not (-5.<q[1]-s.floor(q)<depth):continue
            if any(norm(b-q)<radius+17. for b in d.reserved):continue
            d.reserve(q,radius)
            toward=unit(np.cross(f,UP)*sign+.97*f)
            return q,f,basis(toward),v
    return None


def gearbox(d,m):
    """Two 24-tooth cogwheels, half a tooth out of phase. Consecutive
    wheels in the rotor list always have opposite angular velocities."""
    d.store('Governor',m)
    for i,x in enumerate((-6.5,6.5)):
        t=i*pi/24.
        axis=np.array([[cos(t),sin(t),0.],[-sin(t),cos(t),0.],[0.,0.,1.]])
        d.store('Cogwheel',pose(m[3]+np.array([x,0.,2.34])@m[:3],axis@m[:3],.525))


def assemble(d):
    k=d.family
    s=d.s
    near=lambda m:min(np.sum((s.keep[::4]-m[3])**2,axis=1))
    tagged=lambda name:sorted(d.anchors(name),key=near)
    # A varied but reproducible target within the second half of a lap.
    u=(.34+.084*(d.number%6))*d.length
    side=(-1)**d.number
    if k=='w':
        # The air traffic building has its own shroud and rotating air
        # movers. The other terminal towers remain legible behind it.
        sample=plot(d,u,37.,39.,preferred=side,air=True)
        if sample:
            p,f,a,_=sample
            m=d.add('Astrodome',p-UP*10.,a,.788)
            for sign in (-1,1):
                q=offset(m,(sign*29.,.5,22.),.56,sign*-.8)
                for name in ['Vent','Blades','Nacelle']:d.store(name,q)
    elif k=='o':
        # Extend only selected actual generators, leaving open stretches
        # for the ring hotels and the orbital gardens.
        for name,beam in [('Dynamo','PowerBeam'),('Collector','BeamColumn')]:
            sites=[]
            for m in tagged(name):
                if not d.room(m[3],7.,False):continue
                if any(norm(m[3]-p)<365. for p in sites):continue
                d.fit(beam,m)
                sites.append(m[3])
                if len(sites)>=2:break
        for m in tagged('SkyDock')[:2]:
            # One inspection tender hanging off the outside of its berth.
            p=m[3]+np.array([51.,14.,21.])@m[:3]
            if d.room(p,24.):d.add('Shuttle',p,basis(m[2]),.94)
    elif k in ('u','e'):
        # The glass sphere exists in both the submarine city and the
        # glacier observatory. Place the service walk on its equator.
        used=[]
        for m in tagged('Dome'):
            if not d.room(m[3],23.*norm(m[0]),False):continue
            if any(norm(p-m[3])<175. for p in used):continue
            d.fit('PressureWalk',m)
            used.append(m[3])
            if len(used)>=5:break
        if k=='u':
            # Small boats only where the race really crosses the surface.
            # Do not fill the underwater sky with surface traffic.
            for j,m in enumerate(tagged('SeaFort')[:2]):
                p=m[3]+np.array([41.,0.,16.])@m[:3]
                p[1]=s.fluid
                if d.room(p,24.) and s.floor(p)<s.fluid-17.:
                    d.add('Lifeboat',p,basis(m[0]),.96)
        else:
            for m in tagged('GearBlock')[:6]:
                face=offset(m,(0.,1.43,15.02),.81)
                if d.room(face[3],13.*norm(m[0]),False):gearbox(d,face)
    elif k=='j':
        # The mature forest has timber yards, the new-growth basin
        # has glass nurseries. Neither machine can enter the race lanes.
        if s.id==14:
            for j in range(2):
                sample=plot(d,u+j*84.,28.,21.,depth=90.,preferred=side)
                if not sample:continue
                p,f,a,_=sample
                m=d.add('SawMotor',p+UP*10.4,a,.966)
                d.fit('Ripsaw',m)
                d.fit('RipHousing',m)
                # Cross-cut, perpendicular to the blade face. Roller pair
                # supports the beam below the bite of the saw.
                d.fit('Lumber',m,(5.83,-9.6,3.54),.77)
                d.fit('LogRollers',m,(5.83,-13.21,6.43),.77)
                d.fit('LogRollers',m,(5.83,-13.21,-8.51),.77)
        else:
            sample=plot(d,u,53.,49.,depth=78.,preferred=side)
            if sample:
                p,f,a,_=sample
                p[1]=s.floor(p)+19.
                m=d.add('Nursery',p,a,.39)
                for part in ('Condensation','GroveBelt','GardenLetters'):d.fit(part,m)
    elif k=='s':
        # A solar collector surrounded by the actual pylons and smaller
        # pharaohs, sitting in the dune rather than over the skyline.
        sample=plot(d,u,44.,44.,depth=50.,preferred=side)
        if sample:
            p,f,a,_=sample
            p[1]=s.floor(p)+3.6
            m=d.add('SunCore',p,a,.536)
            d.fit('SunPlasma',m)
            for sign in (-1,1):
                pillar=offset(m,(sign*56.,0.,35.))
                pillar[3,1]=s.floor(pillar[3])-1.3
                d.fit('Obelisk',pillar,scale=2.03)
                d.fit('Electrum',pillar,scale=2.03)
    elif k=='v':
        # The net and pendulum are in the same frame as the boom.
        for m in d.anchors('QuarryCrane'):
            if not d.room(m[3],8.*norm(m[1]),False): continue
            d.fit('QuarryNet',m)
        if s.id==5:
            sample=plot(d,u,31.,29.,depth=81.,preferred=side)
            if sample:
                p,f,a,_=sample
                p-=UP*2.
                m=d.add('QuarryCrane',p+UP*19.7,a,.637)
                d.fit('QuarryNet',m)
    elif k=='c':
        # The governor plugs straight into the side of two of the
        # existing pressure vessels with a smaller, bolted support.
        for m in tagged('LabPressure')[:3]:
            q=offset(m,(0.,1.21,31.61),.87)
            if d.room(q[3],14.8*norm(m[0]),False):gearbox(d,q)
