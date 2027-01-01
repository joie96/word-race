"""Route dressing on both floors of the foundry and the suspended loads."""
import math
import random

import numpy as np


def assemble(s):
    first=s.g.first
    for name in ("Projector","ScanBeam"):
        s.structure(name,[0.,-5.8,291.],1.,math.pi)
    s.structure("Condenser",[304.,.0,-370.])
    s.structure("Radiator",[117.,.0,-367.])
    s.structure("SkyDragon",[-72.,12.19,-337.],1.,math.pi)
    s.on(first,0.,"Smelter")
    for d in (-81.,-57.,-33.,-9.,15.):
        s.on(first,0.,"KilnArc",(0.,0.,d))
    s.on(first,0.,"Skull",(0.,10.4,35.6),.954)
    # The first net hangs beside the high flight. Check the full pendulum
    # arc at its lowest point, allowing space for the outermost roll.
    for p,yaw in [([-17.4,34.4,39.],0.),([.95,39.2,159.],math.pi)]:
        s.structure("QuarryCrane",p,1.,yaw)
        s.structure("QuarryNet",p,1.,yaw)
    for x,z in [(-347.,326.),(-443.,353.)]:
        e=s.g.links[20]
        i=np.argmin(np.sum((e.xyz[:,::2]-[x,z])**2,axis=1))
        s.add("Skull",e.xyz[i]+10.16*e.up[i],.873,e.forward[i],e.up[i])
    for link,metre in [(10,4.95),(33,0.),(37,1.52)]:
        # Leave room for the high approach from both launch pads.
        s.on(s.g.links[link],metre,"QuarryPortal",scale=(1.07,1.31,1.) if link==33 else 1.)
    # Bulkheads and service galleries are measured along the actual branch,
    # including the common landing after the last two aerial routes.
    for ix,a,b,style in [(1,.0,62.,12),(33,1.,103.,11),(37,3.,46.,11),
                         (20,265.,365.,13),(5,30.,61.,14),(6,3.,39.,14),
                         (29,6.,78.,11),(23,19.,54.,13),(15,532.,588.,13),
                         (10,6.,59.,11)]:
        s.tunnel(s.g.links[ix],a,b,style)


def fit_sleeves(graph,tubes,collars):
    """Align the four iron hoops with the actual mouths, after dressing.

    Masking of props still uses the entire cave entrances. Only a shorter
    section around the tip of the central pier carries the metal lining.
    The two ramps rise at different rates, so use their own local frames.
    """
    for row in tubes:
        e,first,last,mode=row
        if mode!=14:continue
        assert e in (5,6)
        road=graph.links[e]
        for j,z in enumerate([155.,180.]):
            k=int(np.abs(road.xyz[:,2]-z).argmin())
            row[j+1]=k
            center=road.xyz[k]+1.35*road.up[k]
            collars[2*j+e-5]=np.r_[road.right[k],road.up[k],-road.forward[k],center]


def border(s):
    for name in ['Torii','Butte','Vulcan','Tor','Stack','Karst','Basalt','Scree','Column',
                 'Crag','Boulder','LightMast','Emitter','LeftGuide','RightGuide']:
        if name not in s.items:continue
        keep=[]
        for a in s.items[name]:
            x,y,z=a[-3:]
            if name in ['LightMast','Emitter','LeftGuide','RightGuide']:
                if (-97.<x<19. and -345.<z<116.) or (x>382. and -369.<z<-302.): continue
            elif (-98.<x<187. and 383.<z<645. or 211.<x<406. and 413.<z<551.): continue
            elif (-70.<x<52. and -288.<z<122.) or (-97.<x<90. and 124.<z<352.): continue
            elif 367.<x<525. and -294.<z<38.:continue
            elif -108.<x< -32. and -372.<z< -280.:continue
            elif 59.<x<344. and -411.<z< -329.:continue
            if name in ['Vulcan','Torii']:continue
            keep.append(a)
        if keep:s.items[name]=keep
        else:del s.items[name]
    rng=random.Random(27412)
    # A thin, verdant rock cut around the first ramp opens out just ahead
    # of the net. Avoid burying the mast, pivot or suspended quarry stone.
    for x,z in [(-58.,-98.),(41.,-95.),(-46.,-66.),(39.,-51.),(-42.,-32.),
                (-37.,6.),(37.,5.),(50.,43.),(-43.,52.),(-43.,96.),(36.,94.),
                (-28.,121.),(33.,131.),(-110.,-268.),(-116.,-302.),(-29.,-307.),
                (-114.,-339.),(-22.,-258.),(4.,-242.),(-99.,-224.),(-9.,-214.)]:
        r=rng.uniform(13.,21.)
        low=min(-69.,s.floor([x,0.,z])-13.)
        top=rng.uniform(27.,69.) if z<-126. else rng.uniform(46.,89.)
        s.structure(rng.choice(['Crag','Stack','Basalt']),[x,low,z],(r,top-low,r*1.52),rng.uniform(-.72,.72))
    # Wet ridges, scree and mountain pines, mostly on the upwind flanks.
    for e in s.g.links:
        if e.air or e.id in [0,5,6,7,21,22,28,30,31,34]:continue
        for j in range(10,e.count,16):
            p=e.xyz[j]
            if abs(p[0])<64. and -300.<p[2]<138.:continue
            for sign in (-1,1):
                q=p+e.right[j]*sign*rng.uniform(27.,81.)
                y=s.floor(q)
                if y < -26. or not s.clear(q,5.,y,y+29.,check=False):continue
                q[1]=y-1.6
                if rng.random()<.54:
                    s.structure('Fir',q,rng.uniform(.52,1.21),rng.uniform(-math.pi,math.pi))
