"""Structures for the space circuits, their orbital gardens and asteroid fields.

The ice observatory is a separate Blender mesh builder (observatory.py).
This placement code runs in the offline landscape baker without Blender.
"""
from math import sin, cos, tau
import random

import numpy as np
from roads import UP, unit, norm


def station(scene):
    satellite=scene.id==2
    rr=random.Random(9386+scene.id)
    # Tiny hovering ships mark the first wall and the greenhouse approach.
    scouts=[(-68.4,9.12,-479.3)] if satellite else [
        (110.8,9.2,-166.),(-210.8,1.7,-317.6),(-223.8,1.7,-266.),(-298.7,-6.8,112.2)]
    for p in scouts:
        scene.structure("Scout",p)
    if satellite:
        road,entry,exit=(2,1443,1586)
        gates=[(2,1344),(5,2471),(5,3061)]
        bridges=[(2,740),(2,831),(2,1642),(5,2934),(5,2996)]
    else:
        road,entry,exit=(0,375,545)
        gates=[(0,611),(0,641),(0,677),(0,699),(5,2381),(5,2398),(5,2415)]
        bridges=[(0,207),(3,1652),(4,1913),(5,2513),(5,2549)]
    # Floating team displays. Aim them along the incoming line of sight,
    # including on the two independently timed branches of the orbit.
    if satellite:
        spots=[(1,430,1.3,14.,1.16),(2,571,10.75,14.4,.946),(2,569,-4.5,15.51,.94),
               (2,1068,-20.3,4.,1.14),(2,953,-32.,21.97,1.25),(4,1951,7.38,11.67,.88),
               (4,1951,-8.6,11.81,.88),(4,1890,2.88,15.8,1.1),(5,3380,22.,11.1,1.21),
               (5,2495,-61.,6.,1.44)]
    else:
        spots=[(5,2695,-23.53,21.38,1.26),(3,1748,-23.97,16.18,1.28),
               (5,2851,-1.31,13.,1.19),(0,902,29.82,1.,1.24),
               (5,2325,-22.49,26.58,1.18),(0,800,47.45,23.99,1.41),(5,2708,36.68,8.68,1.23)]
    beacons={}
    for ix,s,side,high,size in spots:
        e=scene.g.links[ix]
        i=round((s-e.start)/(e.end-e.start)*(e.count-1))
        p=e.xyz[i]+e.right[i]*side+e.up[i]*high
        scene.add("Repeater",p,size,p-e.xyz[max(0,i-34)],e.up[i])
        if satellite and s in (430,569,571,1890,1951):
            # One hovering transmitter centred over the two screens. Put
            # its ion stack in the gap between the opposing brackets.
            beacons.setdefault(570 if s in (569,571) else s,[]).append(p)
    for points in beacons.values():
        paired=len(points)==2
        scene.add("Scout",np.mean(points,axis=0)+UP*(8.06 if paired else 8.19),
                  3.37 if paired else 2.339)
    for ix,s in gates:
        link=scene.g.links[ix]
        scene.on(link,(s-link.start)/link.ratio,'LockRing',(0,1.9,0),1.19)
    for ix,s in bridges:
        link=scene.g.links[ix]
        scene.on(link,(s-link.start)/link.ratio,'SkyDock',(0,.8,0),1.11)
    if satellite:
        scene.structure('Wheel',[-596.,31.,-51.],1.14,0.,64.)
        scene.structure('Wheel',[-596.,105.,-51.],1.11)
        scene.structure('Wheel',[283.,-55.,-147.],.77,0.,41.)
    else:
        # The transfer across the gap passes between two plasma columns.
        # The orange wheel sits over the split beside the far ramp.
        for point in ([28.1,28.4,301.7],[-55.5,-.8,69.6],[-691.6,81.7,60.6],
                      [-593.4,85.,-129.],[-702.7,22.4,-425.6]):
            scene.structure('Collector',point,1.,0.,42.)
            scene.structure('BeamColumn',point)
        scene.structure('Dynamo',[-93.4,1.3,206.6],1.,0.,43.)
        scene.structure('PowerBeam',[-93.4,1.3,206.6])
        scene.structure('Wheel',[-501.,-36.,-488.],1.27,0.,61.)
    e=scene.g.links[road]

    def row(s):
        return min(e.count-1,max(0,round((e.count-1)*(s-e.start)/(e.end-e.start))))

    a,b=e.xyz[row(entry)],e.xyz[row(exit)]
    forward=unit(b-a)
    up=unit(UP-np.dot(UP,forward)*forward)
    centre=(a+b)*.5+UP*1.76
    w=.85 if satellite else 1.
    scale=(w,w*.91,norm(b-a)/164.)
    for name in ('Biosphere','Meridian'):
        scene.add(name,centre,scale,forward,up)
    scene.occupied.append([centre[0],centre[2],81.*w])
    if satellite:
        scene.add('BotanicCollar',centre,scale,forward,up)
    else:
        for s in (entry,exit):
            scene.on(e,(s-e.start)/e.ratio,'PrismGate',scale=1.13)

    # Plants occupy the sides and ceiling of the curved drift-zero conservatory.
    for j in range(13):
        for side in (-1,1):
            t=(j+.26*side)/12.1
            index=row(entry+(exit-entry)*t)
            f=e.forward[index]
            d=e.right[index]*side
            u=e.up[index]
            spot=e.xyz[index]
            loc=spot+d*rr.uniform(23.,28.)-u*rr.uniform(13.,21.)
            axis=unit(u-d*rr.uniform(.05,.29))
            tilt=unit(f*rr.uniform(.38,.93)+d*rr.uniform(.12,.79))
            pick=('Starvine','Orchid','Trumpet','OrchidSpray','Starvine','Orchid','Starvine')[(j+(2 if side>0 else 0))%7]
            size=rr.uniform(.78,1.23)
            if (j==0 or j==12) and not satellite:
                # The entrance glazing remains visible through the foliage.
                loc+=d*5.12-u*5.07+f*(7.11 if j==0 else -6.94)
                size*=.866
            if pick in ('Starvine','Trumpet'):
                size=1.03+.19*cos(j*2.7+side)
                loc+=d*.93+u*(2.35 if 1<j<11 else .0)
                axis=unit(u-.172*d-f*.227*sin(.83*j))
            scene.add('Planter',loc,size,tilt,axis)
            scene.add(pick,loc,size,tilt,axis)
            scene.add('Bush',loc,rr.uniform(1.47,2.44),tilt,axis)
            if j in (0,12):continue
            if (j+side)%3==0:
                q=spot+d*(22.6 if satellite else 23.8)+u*rr.uniform(28.,33.4)
                axis=unit(-u*.756-d*.63-f*.217)
                tilt=unit(f+.176*d)
                scene.add('Planter',q,.89,tilt,axis)
                scene.add('Trumpet' if j%2 else 'Starvine',q,.84,tilt,axis)
            if not 1<j<11:continue
            q=spot+d*rr.uniform(33.,42.)-u*24.
            scene.add('Planter',q,1.84,f,u)
            scene.add('RainTree' if j%3 else 'Kapok',q,rr.uniform(.72,1.184),tilt,u)
            scene.add('Bush',q+u*5.,3.55,tilt,u)
        if j in (0,1,11,12):continue
        pos=spot-u*31.+d*rr.uniform(-8.,8.)
        scene.add('Planter',pos,2.16,f,up)
        scene.add('Bush',pos,2.97,f,up)
        if j%2 and satellite:
            scene.add('Orchid',pos,.931,f,up)

    # The loose end of a pitcher projects along the entrance frame.
    # Space the anchor several metres outside the rim in the first
    # greenhouse. The lip sits over the left shoulder of the approach.
    for j in (0,1):
        spot=row(entry+(17 if j else -11))
        v=e.up[spot]
        d=e.right[spot]*(-1 if not j else 1)
        f=e.forward[spot]
        q=e.xyz[spot]+d*(34.1 if not j else 19.8)+v*(14.8 if not j else 35.)
        if not satellite:q+=v*8.33+f*22.08
        axis=unit(-d*.841-v*.116-f*.38) if not j else unit(-v*.81-d*.42-f*.262)
        scene.add('Planter',q,.879,f,axis)
        scene.add('Starvine',q,.93,f,axis)


def belt(scene):
    rr=random.Random(8117+scene.id)
    if scene.id==4:
        hubs=[(-378,-25,-167,259,92,439),(246,7,213,122,89,156),(-76,14,-213,156,79,165),
              (332,28,-65,88,77,159),(-24,-35,176,99,75,137)]
    else:
        hubs=[(175,67,154,259,49,119),(261,-28,-156,114,57,195),(-89,-53,394,239,84,86),
              (-430,33,136,208,109,153),(-341,-28,-341,301,117,129)]
    reserved={'Biosphere':82.,'LockRing':26.,'SkyDock':31.,'Wheel':55.,'Collector':51.,'Dynamo':53.}

    def axis():
        return unit(np.array([rr.uniform(-1.,1.) for _ in range(3)]))

    def drift(p,r):
        if not scene.clear(p,r*1.36,p[1]-1.42*r,p[1]+1.42*r,check=False):return False
        for anchor,size in reserved.items():
            for m in scene.items.get(anchor,[]):
                if norm(m[-3:]-p)<size+1.6*r:return False
        up=axis()
        d=axis()
        if abs(np.dot(up,d))>.98:d=unit(np.cross(d,up))
        scene.add('Meteor'+str(rr.randrange(6)),p,(r*rr.uniform(.67,1.31),r*rr.uniform(.64,1.16),r),d,up)
        return True

    for hub in hubs:
        for k in range(63):
            r=rr.uniform(13.,39.) if k<25 else rr.uniform(3.9,14.)
            p=np.array(hub[:3])+axis()*np.array(hub[3:])*rr.uniform(.28,1.24)
            if not drift(p,r):continue
            if k%4==0:
                for _ in range(5):drift(p+axis()*r*rr.uniform(1.39,2.44),r*rr.uniform(.058,.26))
    for _ in range(195):
        a=rr.uniform(0.,tau)
        p=scene.center+np.array((cos(a),.31*sin(a*2.)+rr.uniform(-.064,.064),sin(a)))*rr.uniform(716.,1039.)
        drift(p,rr.uniform(2.,11.7))

    if scene.id==4:
        # Keep the launch tangent open. The plasma columns, the distant
        # blue planet and the rim of the wheel guide the eye to the exit.
        ramp=scene.g.links[1].xyz
        f=unit((ramp[-1]-ramp[0])*[1.,0.,1.])
        side=np.cross(f,UP)
        beam=[p[-3:][::2] for k in ('Collector','Dynamo') for p in scene.items[k]]

        def clear(m,meteor):
            p=m[-3:]
            extent=norm(m[:3]) if meteor else 25.
            if any(norm(p[::2]-base)<1.42*extent+11. for base in beam):return False
            t=p-ramp[0]
            x,y,z=t@side,t[1],t@f
            if -84.-extent<z<360. and -158.-extent<x<133.+extent and abs(y)<124.+extent:
                return meteor and extent<5.7
            if not meteor:return True
            if z>=334. and -.96*z<x<.215*z and abs(y)<155. and extent>7.:return False
            return extent<22. or np.sin(p[0]*2.2+p[2])>-.31

        for tag in list(scene.items):
            meteor=tag.startswith("Meteor")
            if not meteor and tag not in ("Dish","Terminal","Citadel","Dome","Halo","Orbiter"):continue
            kept=[m for m in scene.items[tag] if clear(m,meteor)]
            if kept:scene.items[tag]=kept
            else:del scene.items[tag]

    if scene.id==2:
        # Keep the first view of the receiver clear above the bend. Its
        # foot stands in the empty pocket between the loops of the S.
        bowl=np.array([222.,-30.,-175.])
        scene.items["Dish"]=[m for m in scene.items["Dish"]
                             if not (200.<m[-3]<275. and -354.<m[-1]<-142.)]
        scene.add("Dish",bowl,1.31,np.array([-.108,0.,.994]),UP)
        scene.add("TrackingBase",bowl)
        island=np.array([168.,-50.,-216.])
        scene.add("MeteorReef",island)
        # Clear free-floating debris from the asteroid itself. The wheel
        # and nearby observation decks remain outside the shaded shelf.
        def distance(p):
            return norm((p-island)/[95.,59.,146.])
        for tag in ("Halo","Dome"):
            scene.items[tag]=[m for m in scene.items[tag] if distance(m[-3:])>1.31]

        def outside(m):
            p=m[-3:]
            extent=max(norm(v) for v in m[:9].reshape((3,3)))
            if distance(p)<1.132+extent*.016:return False
            if norm(p-bowl-UP*38.)<36.+extent:return False
            if (219.<p[0]<391. and -338.<p[2]<-206. and p[1]>-6. and extent>8.):return False
            return True

        for tag in list(scene.items):
            if tag.startswith("Meteor") and tag!="MeteorReef":
                scene.items[tag]=[m for m in scene.items[tag] if outside(m)]
