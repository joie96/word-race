"""Districts around the two courses in the upper atmosphere.

The horizontal and inverted sections share the same longitudinal references.
Local distances are in metres from the start of the named road, so the four
open stations follow every phase of the twist in Nimbus Rise.
"""
import math
import numpy as np
from random import Random

UP=np.array([0.,1.,0.])

def build(scene):
    links=scene.g.links
    r=Random(945+scene.id)
    def park(e,s):
        # The gardens sit on the roof slab, with a different scale and
        # orientation for each shrub. They are never planted on the track.
        span=.70 if e==3 else .83
        p=scene.on(links[e],s,"Marina",(0.,0.,0.),(1.13,1.,span))
        road=links[e]
        j=round(s*(road.count-1)/road.length)
        right=road.right[j];up=road.up[j];tangent=road.forward[j]
        for x in (-19,-14,-7,0,7,14,19):
            for y in (-10.,-3.,5.,12.):
                base=16.43 if abs(x)==19 or y==12 else 17.93
                q=p+(x+r.uniform(-.9,.9))*1.13*right+(y+r.uniform(-1.,1.))*span*tangent+up*base
                a=r.uniform(0.,6.28)
                d=right*math.cos(a)+tangent*math.sin(a)
                scene.add("Bush",q,r.uniform(.81,1.31),d,up)
                if (y==5. and x%2==0) or (y<0. and abs(x)==19):
                    scene.add("Canopy" if abs(x)==19 else "Palm",q,r.uniform(.29,.55),-d,up)
        scene.occupied.append([p[0],p[2],31.])
    def tower(e,s,side,model,x,height,scale=1.):
        p=scene.on(links[e],s,model,(x*side,height,0.),scale,True)
        scene.occupied.append([p[0],p[2],20.*scale])
    def engine(e,s,x=20.67,y=5.1,scale=.539):
        for side in (-1,1):
            for name in ("Vent","Blades"):
                scene.on(links[e],s,name,(side*x,y,0.),scale)
    def rotor(e,s,x,y,scale):
        for name in ("Vent","Blades"):
            scene.on(links[e],s,name,(x,y,0.),scale)
    if scene.id==1:
        scene.tunnel(links[0],7.,57.,0)
        # High cloud volumes span several graph edges and are built
        # independently of the deck by Game/world/stratus.gd.
        scene.tunnel(links[4],146.,449.,10)
        scene.tunnel(links[4],558.,631.,0)
        for k,d in enumerate([250.,330.,419.,507.]):
            scene.on(links[0],d,"Portico",scale=(1.03,1.,1.07 if k else 1.17))
        scene.on(links[0],1164.,"Control")
        scene.on(links[4],62.,"Portico",scale=(1.,1.,1.43))
        for s in (186.,781.,1043.):
            engine(0,s)
        engine(0,1331.,20.3,-4.4,.51)
        engine(3,4.,20.3,-3.6,.51)
        rotor(0,72.,0.,17.03,.423)
        rotor(4,530.,0.,17.02,.424)
        for side in (-1,1):
            tower(4,23.,side,"Dockside",37.,-1.,1.)
        scene.on(links[4],23.,"Concourse",(0.,-1.,0.),1.,True)
        scene.structure("Heliport",[-472.,55.,176.],1.,0.,19.5)
        for p,k,sz,theta in [
            ([-405.,62.,151.],"Aerostat",1.,-2.22),
            ([-437.,31.,363.],"Aerostat",.94,-.8),
            ([-381.,71.,341.],"Needle",.83,-1.15),
            ([-305.,154.,170.],"Aerostat",1.24,-1.97),
            ([-294.,30.,354.],"Skimmer",.84,-.32),
            ([-268.,133.,216.],"Harbour",1.18,-1.28),
            ([-242.,85.,173.],"Aerostat",1.31,-2.36),
            ([-393.,16.,93.],"Skimmer",1.41,-1.96),
            ([-343.,141.,128.],"Needle",1.17,-2.16),
            ([-361.,91.,386.],"Harbour",1.29,-1.13)]:
            scene.structure(k,p,sz,theta+math.pi,sz*21.85)
        for d,side,x,y,sz,name in [
            (99.,1,56.,26.,1.16,"Harbour"),(161.,-1,74.,10.,1.21,"Needle"),
            (249.,1,52.,14.,.91,"Skimmer"),(388.,-1,65.,-39.,1.32,"Terminal"),
            (542.,-1,48.,12.,1.28,"Needle"),(624.,1,70.,44.,.91,"Harbour"),
            (762.,1,60.,33.,1.13,"Skimmer"),(960.,-1,101.,84.,1.21,"Citadel"),
            (1120.,1,105.,11.,1.21,"Harbour"),(1216.,-1,68.,7.,1.17,"Needle"),
            (1275.,1,97.,-28.,1.51,"Harbour"),(1321.,-1,74.,14.,.91,"Skimmer")]:
            tower(0,d,side,name,x,y,sz)
        for e,s in [(0,180),(0,678),(0,1073),(4,127),(4,508)]:
            scene.on(links[e],s,"Shuttle",(48.,23.,0.),.91)
    else:
        scene.tunnel(links[0],7.,56.,0)
        scene.tunnel(links[6],124.,565.,10)
        scene.tunnel(links[9],337.,411.,0)
        rotor(0,64.,0.,17.2,.412)
        rotor(9,317.,0.,17.2,.412)
        engine(4,8.,20.6,-.6,.47)
        engine(10,9.,20.6,-1.7,.48)
        # Three lanes pass within a few metres of one another in this
        # part of the track. The fans face the outside of each bend.
        for s in (281.,327.,460.,504.):
            rotor(3,s,-21.,1.,.437)
        rotor(3,727.,-21.,-4.2,.446)
        rotor(3,1122.,21.,-4.2,.446)
        for s in [215.,575.]:
            scene.on(links[3],s,"Portico",scale=(1.,.91,.54))
        for e,s in [(3,629.),(12,86.),(13,86.),(9,121.),(9,217.)]:
            park(e,s)
        scene.structure("Astrodome",[-632.,-34.,596.],.992,0.,45.)
        for p,k,sz in [
            ([-264.,-10.,525.],"Harbour",1.58),([-212.,-56.,630.],"Needle",1.42),
            ([-29.,-27.,616.],"Skimmer",.97),([-82.,-27.,405.],"Needle",1.11),
            ([-467.,8.,732.],"Harbour",1.2),([-595.,-60.,477.],"Arcology",1.29),
            ([-744.,-49.,728.],"Terminal",1.47),([-850.,-23.,677.],"Needle",1.31),
            ([-936.,-57.,497.],"Skimmer",1.1),([-792.,-65.,486.],"Harbour",1.51)]:
            scene.landmark(k,p,22.*sz,sz)
        for e,s in [(0,116.),(3,214.),(3,1210.),(12,132.),(9,17.)]:
            scene.on(links[e],s,"Shuttle",(37.,19.,0.),.81)
    # A city a few hundred metres further down gives the clear lanes
    # scale without losing the open sight lines over the clouds.
    for i in range(-4,5):
        for j in range(-4,5):
            if i*i+j*j>20:continue
            base=scene.center+np.array([i*368.,-416.,j*368.])
            scene.structure("District"+str(r.choice((1,2,3))),base,1.,r.randint(0,3)*math.pi*.5)
