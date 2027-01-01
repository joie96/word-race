"""Canyon landforms and utility buildings around the two test jumps."""
import math
import random

import numpy as np


def sculpt(scene, ground, limit, macro, terrace):
    z,x = np.ogrid[:scene.dims,:scene.dims]
    x = x*scene.spacing+scene.corner[0]
    z = z*scene.spacing+scene.corner[1]
    # The gauge of the ravine varies between the two jumps. The last,
    # narrow rock cut is made through a plateau, with the rim still visible
    # right up to the strip of light along the left wall at the final pad.
    def weight(cx,cz,rx,rz):
        v=np.clip((1.1-np.hypot((x-cx)/rx,(z-cz)/rz))/.46,0.,1.)
        return v*v*(3.-2.*v)
    def bank(cx,cz,rx,rz,h):
        target=h+5.73*macro+2.63*terrace
        ground[:]+=weight(cx,cz,rx,rz)*np.maximum(0.,target-ground)
    def cut(cx,cz,rx,rz,h):
        target=h+5.6*macro+2.3*terrace
        ground[:]-=weight(cx,cz,rx,rz)*np.maximum(0.,ground-target)
    bank(-325,-288,324,169,21.)
    bank(-488,-204,191,126,21.)
    bank(-122,531,83,187,14.)
    bank(31,383,128,76,7.)
    bank(-517,237,62,293,8.)
    cut(-519,793,309,172,-58.)
    cut(-501,656,110,66,-61.)
    cut(-541,-43,159,140,-109.)
    cut(19,529,72,97,-108.)
    cut(-619,272,81,138,-69.)
    # Avoid a rock lip at the floor of a junction or at the extended apron.
    np.minimum(limit-1.6,ground,out=ground)


def equipment(s):
    # Measured from the ramp lip along the horizontal line of flight.
    # The first gap has two recovery arches. The shorter return has one,
    # after the two routes have already joined again.
    for edge,gates in [(2,[(-23.3,-.17,20.06),(128.9,.56,37.61),(186.8,-.25,35.52)]),
                       (9,[(.42,-.19,34.26),(174.4,-1.39,39.12)])]:
        flight=s.g.links[edge]
        head=flight.xyz[0]
        axis=(flight.xyz[-1]-head)*[1.,0.,1.]
        axis/=np.linalg.norm(axis)
        right=np.cross(axis,[0.,1.,0.])
        for j,(along,x,y) in enumerate(gates):
            pos=head+axis*along+right*x+[0.,y,0.]
            s.add("TestLaunch" if j==0 else "TestLanding",pos,1.,axis)
    # Axes of the two straight entrance buildings are parallel to the grid.
    # Place both against a common timing line to avoid a slightly skewed sill.
    for centre in (63.,-98.):
        s.on(s.g.first,0.,"LabHall",(0.,0.,centre))
    s.structure("Vault",[287.,71.,233.],(1.75,1.36,1.83),.264,141.)
    for x,y,z,r in [(22.65,.3,564.8,.996),(-349.,11.,-8.,1.15),(-331.,11.,-86.,1.15)]:
        s.structure("Exchanger",[x,y,z],r,0.,r*21.)
    s.structure("LabPressure",[-624.,-11.4,291.],(1.006,1.,1.304),.061,43.)
    s.structure("LabIntake",[-465.,-24.8,676.],1.164,.413,15.)
    s.structure("LabIntake",[-561.,-26.,673.],.89,-.21,17.)
    s.structure("LabIntake",[-457.,-19.,580.],1.03,-.44,15.)
    for p in [[-416,-100,-58],[-457,-108,-86],[-405,-106,-123],[-487,-105,-111]]:
        s.landmark("Petro",p,21.,1.34)


def rim(s):
    # Leave unobstructed views through the glass chicane toward the sunset.
    for name in ['Mesa','Plateau','Butte','Stack','Boulder','Tor','Scree']:
        if name not in s.items:continue
        keep=[]
        for m in s.items[name]:
            x,y,z=m[-3:]
            if x<-357. and z>601. and y+m[4]>-13.:continue
            if (x+624.)**2+((z-291.)*.80)**2<45.**2:continue
            if (x+465.)**2+(z-676.)**2<31.**2:continue
            if (x+550.)**2+(z-667.)**2<30.**2:continue
            if x>149. and 90.<z<360.:continue
            keep.append(m)
        s.items[name]=keep
    rng=random.Random(43792)
    for k,start,stop,step in [(0,370.,480.,22.),(3,10.,227.,33.),(8,28.,136.,27.),
                              (11,3.,488.,18.),(11,490.,589.,29.)]:
        e=s.g.links[k]
        for j,t in enumerate(np.arange(start,stop,step)):
            i=round((e.count-1)*t/e.length)
            f=e.forward[i]*[1.,0.,1.]
            f/=np.linalg.norm(f)
            side=np.cross(f,[0.,1.,0.])
            for sign in (-1,1):
                if k==3 and sign<0 or k==8 and sign<0: continue
                q=e.xyz[i]+sign*side*rng.uniform(29.,41.)
                r=rng.uniform(9.8,15.7)
                height=rng.uniform(17.,41.)+(21. if k==11 else 7.)
                y=q[1]+height
                q[1]=min(q[1]-31.,s.floor(q)-6.)
                angle=rng.uniform(-.31,.31)
                s.add(rng.choice(["Butte","Stack","Mesa"]),q,(r,y-q[1],1.21*r),
                      math.cos(angle)*f+math.sin(angle)*side)
                # Independent fragments lie at the base of each stratum.
                for _ in range(2):
                    q=e.xyz[i]+sign*side*rng.uniform(17.7,30.)+f*rng.uniform(-7.,6.)
                    rad=rng.uniform(2.5,7.6)
                    q[1]=s.floor(q)-rad*.4
                    s.add(rng.choice(["Tor","Boulder"]),q,(rad,rad*rng.uniform(.8,2.4),rad),f)
