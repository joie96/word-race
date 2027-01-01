"""Foundations, aerial cableways and receiving platforms.

All placements use the same metre coordinate frame as the racing graph.
"""
import math
import numpy as np
from roads import UP, norm, unit

def supports(s):
    def truss(q,f,width,minimum=4.):
        end=q[1]-s.floor(q)+5.5
        if end<minimum:return
        # Keeping an upper limit on the height of each section preserves
        # the small railings as a tower climbs the full height of a valley.
        pieces=max(1,math.ceil(end/max(28.,width*32.)))
        for j in range(pieces):
            s.add("Truss",q-UP*end*(j/pieces),(width,end/(25.*pieces),width),f)
    def base(q,f,scale):
        h=q[1]-s.floor(q)+6.
        if h>2.:s.add("Pedestal",q,(scale,h,scale),f)
    def pieces(kind):
        for m in s.items.get(kind,[]):
            yield m[-3:],-unit(m[6:9]),norm(m[3:6])
    if not s.fly:
        for name in ('Dome','Citadel','Arcology','Terminal','Research','Auger','Blade','Timber','GearBlock'):
            for q,f,scale in pieces(name):
                if name=='GearBlock':
                    truss(q-UP*scale*36.,f,1.8*scale)
                elif name=='Dome':
                    s.add('DomeBase',q,scale,f)
                    truss(q-UP*scale*24.,f,1.9*scale)
                elif name in ['Citadel','Arcology','Terminal']:
                    truss(q-UP*scale*89.,f,1.95*scale)
                elif name=='Research':
                    truss(q+UP*scale*2.,f,2.4*scale)
                elif name in ['Auger','Blade']:
                    p=q-f*(20.38 if name=='Auger' else 2.71)*scale
                    s.add("DriveHouse",p,scale,f)
                    truss(p-UP*scale*6.37,f,scale*.91)
                elif name=='Timber':
                    s.add("Logger",q,scale,f)
                    truss(q-UP*scale*3.1,f,scale*.82)
        for name,r in [('Sphinx',21.),('Guardian',14.2),('Temple',20.5),('Totem',11.8),('Idol',10.3)]:
            for q,f,scale in pieces(name):
                if q[1]-s.floor(q)>1.:base(q+UP*.7,f,r*scale)
    if s.id in [9,13]:
        # Place independent spans over the three largest cuts. Opposed
        # gondolas traverse adjacent haul ropes, leaving both saddles clear.
        anchors=s.items.pop("Lift",[])
        done=[]
        for m in anchors:
            q=m[-3:].copy()
            k=norm((s.positions-q)[:,::2]).argmin()
            vec=s.positions[k]-q
            if norm(vec[::2])>151.:continue
            if any(norm((q-p)[::2])<158. for p in done): continue
            q+=vec*.32
            toward=unit(vec*[1.,0.,1.])
            for i in [0,.38,-.38,.71,-.71,1.,-1.,1.41,-1.41]:
                f=toward*math.cos(i)+np.cross(toward,UP)*math.sin(i)
                d=np.cross(f,UP)
                towers=[q+f*y for y in (-116.,116.)]
                if not all(s.clear(p,11.,check=False) for p in towers):continue
                dist=s.positions-q
                closest=s.positions[(np.abs(dist@f)<142.)&(np.abs(dist@d)<37.)]
                if not len(closest): continue
                floor=max(s.floor(q+f*y) for y in np.linspace(-116,116,29))
                highest=np.max(closest[:,1])
                h=max(highest+38.,floor+21.)
                if h>s.positions[k,1]+132.:continue
                q[1]=h
                done.append(q)
                s.add("Cableway",q,1.,f)
                for side in (-1,1):
                    p=q+f*(116.*side)+UP*10.
                    s.add("CableSaddle",p,1.,f)
                    truss(p-8.*UP,f,1.03)
                    s.add("Lift",q+d*7.84*side,.681,f*side)
                break
    if s.id in [6,14]:
        for link in s.g.links:
            if link.air<=0.:continue
            land=link.after[0]
            if any(norm(q-land.xyz[0])<27. for q,f,scale in pieces('HoverDeck')):continue
            s.on(land,0.,"SkyRaft",scale=(min(1.09,land.width[0]/10.34),.94,.76))
        if s.id==14:
            for p in [[115,20,-528],[-49,19,-550],[-8,10,-654],[-147,73,-870],[-766,128,494],[142,-8,-373]]:
                position=s.landmark("Geofarm",p,20.,1.03)
                if position is not None:truss(position-46.*UP, np.array([0.,0.,-1.]),2.05)
