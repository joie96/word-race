"""Location and size of the close-up scenery. No racing surface is edited.

Frames use Godot axes: right, up and back. All fitting tests (including
banks, the two paths around a fork and both landings) run before export.
"""
from math import cos,sin,pi,tau
import numpy as np
from setting import UP,heading,angle,unit,scale_basis
from habitat import Habitat


def module(s,p,basis,scale,parts):
    # These are assemblies. Never leave a valve floating if the cabinet
    # itself fails clearance, or put drums on a missing shelf.
    poses=[]
    for name,x,h,depth,factor in parts:
        pos=p+np.array((x,h,depth))@basis*scale
        a=scale_basis(basis,scale*np.array(factor))
        frame=np.vstack((a,pos)).astype("<f4")
        assert np.linalg.det(a)>1.e-6
        if not s.safe(name,frame):return False
        poses.append((name,frame))
    for name,frame in poses:s.deco.setdefault(name,[]).append(frame)
    return True


BYPASS=[("BypassFrame",0.,0.,0.,1.),
        ("Feeder",-1.84,0.,.86,.73),
        ("Feeder",-.63,0.,.86,.73),
        ("Header",-1.23,2.52,.86,.63),
        ("BentFeed",.67,-.95,.87,.69),
        ("CheckValve",-1.84,-.63,1.02,.92),
        ("CageLight",1.77,.25,.52,.73)]
RACK=[("CoolingRack",0.,0.,0.,1.)]+[("CoolantDrum",x,0.,1.22,.91) for x in (-1.53,0.,1.53)]


def fittings(s):
    # Offset from the ring stations so the film of warm illumination falls
    # into the gap between the long blue ceiling strips.
    for road,i,j,mode in s.scene["tubes"]:
        if mode not in (0,2,7,11,12,13,16):continue
        samples=s.roads[road]
        pitch=s.links[road]["length"]/(len(samples)-1)
        end=(j-i)*pitch
        for index,d in enumerate(np.arange(12.6,end-5.,24. if mode in (0,2) else 36.)):
            u=i+d/pitch
            first=int(u)
            row=samples[first]*(first+1-u)+samples[first+1]*(u-first)
            frame=heading(unit(row[3:6]),unit(row[6:9]))
            for side in (-1,1):
                basis=angle(side*pi*.5)@frame
                p=row[:3]
                if mode in (0,2):
                    pos=p+side*frame[0]*15.27+frame[1]*1.63
                    if index%4==(1 if side==1 else 3):
                        module(s,pos,basis,.813,BYPASS)
                    elif index%2==0:
                        s.put("CageLight",pos+.82*frame[1],basis,1.13)
                elif mode==7:
                    # Ice chambers have naturally uneven cuts. Only fit
                    # the light where it seats in the carved wall.
                    radius=15.6+.65*sin(first*.36+side*pi*3.5)+.6*sin(side*1.5*pi+first*.118)
                    pos=p+frame[0]*(radius*.971*side)+frame[1]*1.55
                    s.put("CageLight",pos,basis,1.21)
                else:
                    # Octagonal shelters, with a flat wall at cos(pi/8).
                    width=(21.6 if mode==12 else 14.8)*cos(pi/8.)
                    pos=p+frame[0]*side*(width-.11)+frame[1]*1.35
                    if (index+(1 if side==1 else 0))%3==0:
                        module(s,pos,basis,.80,BYPASS)
                    else:s.put("CageLight",pos+frame[1]*2.2,basis,.86)

    for k,m in enumerate(s.anchors("Adit")):
        m=m.copy()
        p=m[3]
        if k%3==1:
            s.attach("GantryLift",m,(0.,0.,20.53),(1.04,1.,1.08))
        for side in (-1,1):
            # Two-tile pylons, bolted through the steel band down the centre.
            a=angle(side*pi*.5)@m[:3]
            pos=p+np.array([side*13.85,9.3,.24])@m[:3]
            if ((k+int(side>0))%3)!=0: module(s,pos,a,.92,BYPASS)
            else:module(s,pos,a,.71,RACK)
    for k,m in enumerate(s.anchors("Portico")):
        if k==1 and s.key=="vc2":
            s.attach("GantryLift",m,(0.,-5.,11.62),(.985,.52,.81))
        for side in (-1,1):
            a=angle(side*pi*.5)@m[:3]
            pos=m[3]+np.array([side*14.77,3.98,7.1])@m[:3]
            module(s,pos,a,.86,BYPASS)
    # The sloping white walls of the starting laboratory.
    for m in s.anchors("LabHall"):
        for side in (-1,1):
            front=unit(np.array([-side,-.539,0.]))
            up=unit(np.array([-.539*side,1.,0.]))
            normal=np.stack([np.cross(up,front),up,front])@m[:3]
            for z in (-16.,0.,16.):
                q=m[3]+np.array([11.83*side,4.407,z])@m[:3]
                if z:module(s,q,normal,.77,BYPASS)
                else:s.put("CageLight",q,normal,1.38)
    for m in s.anchors("Exchanger"):
        for j in range(4):
            a=angle(.25*pi+j*pi*.5)
            module(s,m[3]+np.array([0.,6.,19.37])@a@m[:3],a@m[:3],1.29,RACK)


def orbital(s):
    from orbits import Port,SHARDS
    port=Port(s)
    reach={key:np.max(np.linalg.norm(s.models[key][0],axis=1)) for key in SHARDS}
    rng=s.rng
    for j,m in enumerate(s.anchors("Planter")):
        t=.43+j*2.39
        for k in range(1+(j%3==2)):
            x,y=5.43*cos(t),5.43*sin(t)
            s.attach(rng.choice(["LaceLeaf","PrayerPlant","SpearFern"]),m,(x,y,1.76),
                     rng.uniform(.87,1.32),t-.5*pi)
            t+=pi*.817
    # Shards and eroded pieces along the lower edge of the asteroid belt.
    # Stay well away from stations. The void beside the road remains open.
    for i in range(6):
        for m in s.anchors("Meteor"+str(i)):
            scale=np.linalg.norm(m[:3],axis=1)
            p=m[3]
            if s.distance(p)>157. or min(scale)<7.46 or rng.random()>.5:continue
            for j in range(rng.randint(1,3)):
                ray=unit(np.array([rng.uniform(-1.,1.),rng.uniform(-1.,.51),rng.uniform(-1.,1.)]))
                q=p+ray*(max(scale)+rng.uniform(6.,22.))
                if not 30.<s.distance(q)<140.:continue
                if any(np.linalg.norm(q-t[3])<34. for n in ("Planter","Dish","SkyDock","PrismGate","LockRing") for t in s.anchors(n)):continue
                a=m[:3]/scale[:,None]
                name=rng.choice(SHARDS)
                basis,size=angle(rng.random()*tau)@a,rng.uniform(.76,1.48)
                if port.clear(q,reach[name]*size):s.put(name,q,basis,size,11.)


def rainforest(s):
    rng=s.rng
    # Lush close-ups against the large, graphic, dark green crown shapes.
    for i,m in enumerate(s.anchors("Planter")):
        if i%2:continue
        theta=rng.random()*tau
        s.attach(rng.choice(["LaceLeaf","SpearFern","PrayerPlant"]),m,
                 (5.33*cos(theta),5.33*sin(theta),1.81),rng.uniform(.72,1.12),theta)
    trees=Habitat(s,"Kapok RainTree Strangler FigArch RootArch Buttress CanopyCut")
    for d in np.arange(19.,s.length,11.67):
        p,m,w=s.at(d)
        front=m[0]*rng.choice((-1,1))
        origin=p+UP*rng.uniform(-7.,14.)
        contact=trees.face(origin,front,38.)
        if contact is None:continue
        q,n,_=contact
        if s.distance(q)<w+3.46:continue
        a=trees.incline(n,rng.uniform(0.,tau),.71)
        name=rng.choice(["SpearFern","CurledFern","LaceLeaf","PrayerPlant"])
        s.put(name,q-.34*n,a,rng.uniform(.96,1.76),3.7)


def verge(s):
    rng=s.rng
    desert=s.key in ("ed1","ed2")
    ice=s.key in ("ic1","ic2")
    beach=s.key in ("sc1","sc2")
    garden=not (desert or ice or beach)
    env=Habitat(s,"Karst Basalt Crag Butte Stack Ridge Tor WildBridge CrownVault CanopyCut "
                  "Mesa Plateau Horn Col Cirque Massif Saddle Shelf Schist Iceberg Shiver Crust Island")
    step=8.14 if garden else (21.5 if ice else 14.)
    for q,n,kind,p,m,w,d in env.verge(step,2.3,52. if not beach else 74.):
        if n[1]<.53:continue
        distance=s.distance(q)
        if distance<11.63 or q[1]-p[1]>19. or q[1]-p[1]<(-71. if beach else -41.):continue
        if beach:
            if q[1]>s.water-10. or rng.random()>.38:continue
            name="Conch"
            scale=rng.uniform(1.47,2.82)
            sink=.37
        else:
            if q[1]<s.water-.15 and not desert:continue
            action=rng.random()
            if desert:
                if n[1]<.65 or distance<14. or action<.26:continue
                name="Sandstone" if action<.81 else "QuiverTree"
                if name=="QuiverTree" and (n[1]<.85 or kind!="terrain"):continue
                scale=rng.uniform(.61,1.43)
                sink=1.41 if name=="Sandstone" else .28
            elif ice:
                if n[1]<.8 or action<.24 or q[1]<s.water+4.:continue
                name="Spruce"
                scale=rng.uniform(.68,1.34)
                sink=.59
            else:
                scale=rng.uniform(.78,1.46)
                if action<.37:
                    name=rng.choice(["MossStone","MossBank"])
                    sink=.84
                elif action<.64:
                    name=rng.choice(["SpearFern","CurledFern","PrayerPlant","RoundLeaf","LaceLeaf"])
                    sink=.22
                else:
                    name=rng.choice(["CapeGold","CapeBud"])
                    scale*=1.43
                    sink=.084
        upright=name in ("Spruce","QuiverTree")
        a=env.incline(n,rng.random()*tau,.23 if upright else .74)
        if not env.supported(q,(.58 if upright else 1.15)*scale,1.43*scale):continue
        if not s.put(name,q-UP*sink*scale,a,scale,(3.83 if upright else 2.76)*scale):continue
        if name in ("CapeGold","CapeBud","Spruce"):
            for k in range(2 if not ice else 1):
                v=env.ledge(q+angle(rng.random()*tau)[0]*rng.uniform(1.44,2.46)*scale)
                r=scale*rng.uniform(.57,.84)
                if v and v[1][1]>.77 and abs(v[0][1]-q[1])<1.6:
                    s.put(name,v[0]-UP*sink*r,env.incline(v[1],rng.random()*tau,.44),r)
    if beach:
        structures=[]
        for group,r in [("Terminal",24.),("Citadel",17.),("Derrick",33.),("SeaFort",40.),
                        ("Research",23.),("Buoy",9.),("Inlet",26.),("Lifeboat",11.)]:
            for m in s.anchors(group):structures.append((m[3][[0,2]],r*np.linalg.norm(m[0])))
        for d in np.arange(11.,s.length,37.):
            p,a,w=s.at(d)
            if abs(p[1]-s.water)>38.:continue
            side=rng.choice((-1,1))
            q=p+unit(a[0]*[1.,0.,1.])*side*(w+rng.uniform(14.,42.))
            q[1]=s.water-.18
            hit=env.ledge(q)
            if not hit or hit[0][1]>s.water-11. or s.distance(q)<18.:continue
            if any(np.linalg.norm(q[[0,2]]-t)<r+4. for t,r in structures):continue
            s.put("Beacon",q,rng.random()*tau,rng.uniform(1.,1.54),21.)


def stage(s):
    s.rng.seed("Collection/"+s.key)
    fittings(s)
    if s.key in ("sp1","sp2"):orbital(s)
    if s.key in ("vj1","vj2"):rainforest(s)
    if s.key in ("ed1","ed2","ic1","ic2","sc1","sc2","om1","vj1","vj2"):verge(s)
