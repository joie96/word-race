"""Hand-authored scenery & bridge kits for the three circuits. Run with Blender.
Input cross sections come exclusively from Game/race/course.gd, via sample_route.
"""
import json
import random
import sys
import math
from math import sin, cos, pi, tau
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector, Matrix

BASE = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE))
from build import Geometry, RIGHT as X, FORWARD as Y, UP as Z, material

class Kit(Geometry):
    def beam(self, a, b, size, slot, ref=Z, depth=None):
        axis = (b-a)*0.5
        v = axis.cross(ref)
        if v.length < .00001:
            v = axis.cross(X)
        v.normalize()
        self.box((a+b)*.5, v*size, axis.cross(v).normalized()*(depth or size), axis, slot)

    def spin(self, p, a, b, profile, slot, count=24, caps=True, phase=0):
        c = a.cross(b).normalized()
        rings = [[p+c*h+(a*cos(i*tau/count+phase)+b*sin(i*tau/count+phase))*r
                  for i in range(count)] for h,r in profile]
        self.rings(rings, slot, caps)

    def disc(self, p, axis, r, h, slot, count=24):
        a = axis.cross(Z if abs(axis.dot(Z))<.94 else X).normalized()
        b = axis.cross(a)
        self.spin(p,a,b,[(-h/2, r), (h/2,r)],slot,count)

    def hoop(self, p, a, b, r, w, deep, slot, n=40):
        self.spin(p,a,b,[(-deep,r-w),(-deep,r+w),(deep,r+w),(deep,r-w),(-deep,r-w)],slot,n,False)

    def done(self, name):
        if self.faces:
            return self.finish(name,mats)

def palette(id):
    return [
        material('Running surface',(.27,.44,.60),.23,.29),              # 0
        material('Petrol ceramic',(.028,.048,.083),.46,.32),
        material('Titanium trim',(.43,.58,.71),.61,.26),
        material('Bone white',(.74,.82,.86),.31,.33),
        material('Electric blue',(.013,.083,.46),.28,.25),
        material('Cadmium',(.99,.53,.012),.21,.36),
        material('Cyan plasma',(.005,.51,1.0),emission=3),
        material('Accent light',((1,.53,.009) if id==2 else (.69,.90,1)),emission=2.7),
        material('Flight red',(1,.023,.04),emission=4.2),
        material('Phosphor',(.015,.87,.35),emission=2.8),
        material('Rose',(1,.014,.28),emission=1.8),
        material('Observation deck',(.015,.14,.245),.6,.19),
        material('Struts',(.105,.157,.21),.47,.5),
        material('Smoke glass',(.024,.046,.066),.42,.12),
        material('Habitat skin',(.004,.43,.146),.39,.31,.22),
        material('Foliage',(.061,.48,.032),.15,.42),
        material('Orchid',(.81,.021,.5),.17,.35,.32),
        material('Core orange',(1,.19,.021),.16,.33,.32),
        material('Ice',(.035,.38,.77),.43,.2,.3),
        material('Basalt',(.112,.074,.052),.1,.79),
        material('Mars',(.33,.128,.052),.09,.75),
        material('Glass track',(.5,.8,1),.2,.26),
        material('Carbon composite',(.024,.03,.046),.54,.4),
        material('Pollen',(1.,.354,.006),.26,.45,1.3),
        material('Velvet',(.29,.006,.134),.18,.36),
        material('Leaf edge',(.34,.67,.023),.14,.42),
        material('Deck plating',(.085,.18,.27),.71,.31),
        material('Volcanic dust',(.277,.147,.093),.12,.87)]

def unpack(sample):
    center, a, c = [Vector(sample[i:i+3]) for i in (1,4,7)]
    return center, a, c.cross(a), c, sample[0], sample[10] if len(sample)>10 else 0

def pose(d):
    return frames[round(d*ratio)%len(frames)]

def clearance(p, r):
    return all((f[0].xy-p.xy).length > r+21 for f in avoidance)

def road(data, branch=False):
    first = data[0][-1] if branch else 0
    count = len(data)-1 if branch else len(data)
    path = list(map(unpack,data))
    for start in range(0,count,110):
        deck, trim = Kit(), Kit()
        uv = []
        prefix = ('Spur' if branch else 'Bridge') + str(start)
        for i in range(start,min(start+110,count)+1):
            p,a,b,c,w,wall = path[i%len(path)]
            d = (first+i)/ratio
            left = -w-8.5*wall
            base = len(deck.vertices)
            def on(x):
                angle = max(0,-x-7.5)/8
                if angle<=0 or not wall:
                    return p+a*x, a, c
                loc = p+a*(x*(1-wall)+wall*(-7.5-8*sin(angle)))+c*wall*8*(1-cos(angle))
                across = (a*(1-wall+wall*cos(angle))-c*wall*sin(angle)).normalized()
                return loc,across,across.cross(b)
            slots=[]
            def corner(point,slot,u):
                deck.vertices.append(point)
                uv.append((u,1-d/16))
                slots.append(slot)
            # Radiused shoulders, inset LED strips and steel kerbs on the outer edge.
            for side,x in [(-1,left),(1,w)]:
                q,r,n = on(x)
                inside = not branch if side<0 else branch
                hidden = key==2 and inside and (1729 <= d <= 1811 or 2042 <= d <= 2122)
                if branch:
                    q -= n*.075
                profile=[(0,0,1),(.025,.16,2),(.07,.34,1),(.11,.44,7),
                         (.145,.66,1),(.17,.74,2),(.30,.8,4),(.77,.8,2),
                         (.86,.66,1),(.86,-.38,4),(.54,-.74,1),(-.48,-1.03,1)]
                if side<0:
                    for j in range(len(profile)-1,-1,-1):
                        u,v,_ = profile[j]
                        slot=profile[j-1][2] if j else 0
                        corner(q+r*u*side+n*(min(0,v) if hidden else v),slot,0)
                    if key==2:
                        for j in range(1,13):
                            xx = left+(-7.5-left)*j/12
                            corner(on(xx)[0]-c*(.075 if branch else 0),0,(xx+w)/(2*w))
                else:
                    for u,v,slot in profile:
                        corner(q+r*u*side+n*(min(0,v) if hidden else v),slot,1)
                flight = any(lo < d < hi for lo,hi in gaps)
                if not flight and not hidden and i%3==0:
                    trim.box(q+r*side*.44+n*.3,r*.4,b*.09,n*.48,1)
                    trim.box(q+r*side*.41+n*.81,r*.42,b*.085,n*.035,2)
                    if i%12==0:
                        trim.box(q+r*side*.34+n*.91,r*.24,b*.1,n*.065,8 if key==1 else 6)
                if not flight and i%12==0 and key==1:
                    trim.beam(q-c*.52,q+b*11.9-c*2.7,.15,2)
                if i%10==0 and key==2:
                    trim.box(q+r*side*.75-n*.65,r*.45,b*.29,n*.43,5)
            if key==2:
                # Bend the underside as well. A straight chord would cut
                # straight through the driveable surface of the wall ride.
                for j in range(12,0,-1):
                    xx = left+(-7.5-left)*j/12
                    orig,across,up=on(xx)
                    corner(orig-up*(1.105 if branch else 1.03),1,0)
            if i==start or any(lo<d-1<hi for lo,hi in gaps): continue
            glass = key==1 and (d<354 or 489<d<825 or 1020<d<1382 or d>2010)
            stride=len(slots)
            for k,slot in enumerate(slots):
                v0,v1 = base+k,base+(k+1)%stride
                deck.face((v0-stride,v1-stride,v1,v0),21 if slot==0 and glass else slot)
            if i%6==0:
                trim.box(p-c*1.04,a*(w+.55),b*.24,c*.18,1)
                if key==1:
                    trim.beam(p-c*1.13-a*w,p-c*1.13+a*w+b*12,.18,2)
                    trim.beam(p-c*1.13+a*w,p-c*1.13-a*w+b*12,.18,2)
                    for side in (-1,1):
                        trim.box(p+a*side*w*.91-c*1.3,a*.35,b*6.4,c*.35,4)
        obj = deck.done(prefix)
        if obj:
            layer = obj.data.uv_layers.new(name='Deck')
            for loop in obj.data.loops:
                layer.data[loop.index].uv=uv[loop.vertex_index]
        trim.done('Fasteners'+prefix)

def gantry(d=0):
    p,a,b,c,w,_=pose(d)
    m=Kit()
    for side in (-1,1):
        q = p+a*side*(w+1.6)
        for sign in (-1,1):
            m.beam(q+b*sign*1.65-c*2,q+b*sign*1.65+c*10,.46,2)
            m.beam(q+b*sign*1.65+c*5,q-a*side*4+b*sign*1.65+c*10,.34,3)
            m.box(q+b*sign*1.65+c*4.8-a*side*.495,a*.04,b*.27,c*4.4,6)
        for i in range(6):
            m.beam(q+b*1.7+c*(2*i-2),q-b*1.7+c*(2*i),.2,1)
        m.box(q+c*9.8,a*1.24,b*2.18,c*1.8,4)
    m.box(p+c*10.15,a*(w+1.2),b*1.5,c*1.34,1)
    for h in (8.85,11.44):
        m.box(p+c*h,a*(w+1.32),b*1.55,c*.097,6)
    for i in range(-10,10):
        for j in range(2):
            m.box(p+a*(i+.5)+b*(j-.5)+c*.033,a*.5,b*.5,c*.018,3 if (i+j)%2 else 1)
            if abs(i+.5)>6:
                m.box(p+a*(i+.5)-b*1.55+c*(9.6+j),a*.5,b*.065,c*.5,3 if (i+j)%2 else 4)
    m.done('Grid')

def tube(start,end,radius=14,theme='cloud'):
    # Segmented pressure bulkheads. Each straight panel follows the two frames.
    n=12 if theme=='cloud' else 24
    for part in range(start,end,96):
        m=Kit()
        for d in range(part,min(part+96,end),4):
            p,a,b,c,w,_ = pose(d)
            q,u,v,t,_,_ = pose(d+4)
            def sector(j, r, far=False):
                angle=(j+.5)*tau/n
                return (q if far else p)+((u if far else a)*cos(angle)+(t if far else c)*sin(angle))*r
            for j in range(n):
                base = len(m.vertices)
                m.vertices.extend([sector(j,radius),sector(j+1,radius),sector(j+1,radius,True),sector(j,radius,True)])
                # The two skins have real separation. Coincident faces would
                # merge unpredictably in the smaller automatic mesh LODs.
                s = (1 if j%3==0 else 12) if theme=='cloud' else (14 if theme=='garden' else (18 if j%3 else 4))
                m.face([base,base+1,base+2,base+3],s)
                outer=radius+.24
                m.vertices.extend([sector(j,outer),sector(j+1,outer),sector(j+1,outer,True),sector(j,outer,True)])
                m.face([base+7,base+6,base+5,base+4],1 if theme=='cloud' else s)
                if d==start: m.face([base+4,base+5,base+1,base],2)
                if d==end-4: m.face([base+2,base+6,base+7,base+3],2)
                if j%2==1:
                    m.beam(sector(j,radius-.16),sector(j,radius-.16,True),.22,1,b)
                if j%4==0:
                    for offset,mat in ((.42,26),(.595,2)):
                        m.beam(sector(j,radius-offset),sector(j,radius-offset,True),.15 if mat==26 else .046,mat,b)
                if j in (0,n//2-2) or (theme!='cloud' and j%5==1):
                    m.beam(sector(j,radius-.45),sector(j,radius-.45,True),.11,9 if theme=='garden' else 6,b)
            if (d-start)%16==0:
                m.hoop(p,a,c,radius,.82,.47,1,n)
                m.hoop(p-b*.51,a,c,radius-.32,.18,.07,6 if theme=='cloud' else 7,n)
                m.hoop(p+b*.5,a,c,radius+.65,.32,.11,2,n)
        m.done('PressureHull'+str(part))

def tower(m,p,r,h):
    p.z=0
    n=rng.choice([6,8,12])
    m.spin(p,X,Y,[(-480,r*.32),(h-80,r*.55),(h-46,r*.41),(h-35,r*.64),(h-21,r*.74)],12,n)
    for i in range(n):
        rad=X*cos(i*tau/n)+Y*sin(i*tau/n)
        q=p+Z*(h-68)+rad*r*.45
        m.beam(q-Z*220-rad*r*.05,q+Z*28,1.1,3)
        m.beam(q-Z*12+rad*.9,q+Z*16+rad*1.2,.35,6)
        if i%2==0:
            socket=p+rad*r*.58+Z*(h-54)
            tangent=rad.cross(Z)
            m.box(socket,tangent*r*.12,rad*1.3,Z*12,1)
            m.box(socket+rad*1.38,tangent*r*.084,rad*.1,Z*10.4,18)
            for step in range(4):
                m.box(socket+rad*1.5+Z*(step*4.8-7),tangent*r*.091,rad*.12,Z*.24,6)
            m.beam(p+rad*r*.53+Z*(h-66),p+rad*r*.75+Z*(h-24),.62,2)
    m.spin(p,X,Y,[(h-85,r*.59),(h-81,r*.61),(h-80,r*.55)],2,n,False)
    m.spin(p,X,Y,[(h-80,r*.57),(h-78,r*.56)],5,n,False)
    m.spin(p,X,Y,[(h-35,r*.66),(h-28,r*.83),(h-26,r*.8)],1,n,False)
    for level in range(5):
        alt=h-109-level*13
        m.spin(p,X,Y,[(alt,r*(.56-.009*level)),(alt+2,r*(.56-.009*level))],11,n,False)
    m.spin(p,X,Y,[(h-26,r*.75),(h-16,r*1.06),(h-13,r),(h-11,r*.93),(h+7,r*.93),(h+9,r),(h+12,r*.74)],3,n)
    for k in range(5):
        h0=h-11+3.45*k
        m.spin(p,X,Y,[(h0,r*.95),(h0+2.35,r*.95)],11,n,False)
        if k%4==0:
            m.spin(p,X,Y,[(h0+2.1,r*.957),(h0+2.5,r*.957)],6,n,False)
    for i in range(n):
        v=X*cos(i*tau/n)+Y*sin(i*tau/n)
        m.box(p+v*r*.953+Z*(h-3),v*.64,v.cross(Z)*.83,Z*9.5,1)
        m.box(p+v*(r*.953+.7)+Z*(h-4),v*.095,v.cross(Z)*.45,Z*7.5,2)
    m.spin(p,X,Y,[(h+8.8,r*1.02),(h+10,r*1.018),(h+11,r*.8)],4,n,False)
    m.spin(p,X,Y,[(h+11,r*.7),(h+15,r*.58),(h+r*1.5,.75)],2,n)
    m.disc(p+Z*(h+r*1.5+5),Z,.28,12,1,6)
    m.disc(p+Z*(h+r*1.5+11),Z,.54,1.6,8,8)

def turbine(m,p,a,b,c,r):
    m.spin(p,a,c,[(-r*1.9,r*.58),(-r*.4,r),(0,r),(.12*r,r*.96),(.22*r,r*.88)],3,32,False)
    m.hoop(p+b*r*1.5,a,c,r*.7,r*.14,.55,4)
    m.hoop(p-b*r*.21,a,c,r*.91,r*.026,.16,6)
    m.disc(p+b*.3,b,r*.9,.2,1)
    m.disc(p-b*.66,b,r*.25,1.65,2)
    m.hoop(p-b*r*.169,a,c,r*.82,.115,.115,2,48)
    # Separate origin for each intake so Godot can rotate the entire fan.
    rotor=Kit()
    rotor.disc(Vector(),Y,r*.24,1.1,1,32)
    rotor.disc(-Y*.68,Y,r*.17,.32,2,32)
    rotor.disc(-Y*.862,Y,r*.13,.09,6,32)
    for i in range(18):
        ray=X*cos(i*tau/18)+Z*sin(i*tau/18)
        edge=ray.cross(Y)
        rotor.box(ray*(r*.54),ray*r*.325+edge*.72,(edge+Y*.52).normalized()*r*.087,Y*.099,12 if i%2 else 2)
        rotor.box(ray*(r*.82)+edge*.6,ray*r*.035,edge*r*.086,Y*.117,5 if i%3==0 else 3)
    obj=rotor.finish('TurbineRotor',mats,bevel=.024)
    obj.location=p-b*1.17
    obj.rotation_euler=Matrix((a,b,c)).transposed().to_euler()

def cloud_city():
    for sector in range(0,2206,235):
        m=Kit()
        for d in range(sector,sector+235,40):
            p,a,b,c,_,_=pose(d)
            # Never flatten the stored cross-section (also used by the tunnels).
            a=a.copy()
            a.z=0
            a.normalize()
            for sign in (-1,1):
                for reach in (rng.uniform(52,106),rng.uniform(200,460)):
                    q=p+a*sign*reach
                    r=rng.uniform(14,32) if reach<130 else rng.uniform(27,65)
                    if clearance(q,r*1.1):
                        tower(m,q,r,p.z+rng.uniform(-92,112))
        m.done('Aerie'+str(sector))
    # Floating transfer stations and exposed intake fans at the glass straights.
    for d in [0,212,340,520,835,1060,1369,1594,1772,2032]:
        p,a,b,c,w,_=pose(d)
        m=Kit()
        for side in (-1,1):
            foot=p+a*side*15
            m.box(foot+c*3,a*1.75,b*3.2,c*10,3)
            m.box(foot+c*3-a*side*1.81,a*.1,b*2.5,c*7,4)
            for i in range(6):
                m.box(foot+c*(i*1.55-2)-a*side*1.96,a*.12,b*1.45,c*.13,6)
            m.box(foot+a*side*12-c*7,a*14,b*3.3,c*2,4)
            turbine(m,p+a*side*26+c*3,a,b,c,8.5)
            m.beam(foot+c*12,foot-a*side*5+c*15,1.2,2)
        m.box(p+c*15,a*13,b*3.2,c*1.3,1)
        m.box(p+c*13.5,a*10,b*1.6,c*.2,7)
        m.done('Skyport'+str(d))
    tube(340,534,16)
    tube(840,1060,16)
    tube(1616,1996,15)
    for start,end in [(2110,2350),(524,793)]:
        m=Kit()
        for d in range(start,end,16):
            p,a,b,c,w,_=pose(d)
            for side in (-1,1):
                m.beam(p+a*side*12-c*2,p+a*side*14+c*9,.29,1)
                m.box(p+a*side*14+c*9,a*1.2,b*8.15,c*.66,4)
                m.box(p+a*side*13+c*8.7,a*.08,b*7.9,c*.17,6)
            m.box(p+c*10,a*15,b*.18,c*.16,2)
        m.done('Lattice'+str(start))
    # Shuttle monorails and rings of docking lights deep under the glass.
    for level in range(3):
        m=Kit()
        for i in range(88):
            theta=i*tau/88
            ray=X*cos(theta)+Y*sin(theta)
            tangent=Z.cross(ray)
            radius=235+level*111
            q=Vector((-314,33,-91-26*level))+ray*radius
            half=tangent*(radius*.0365)
            m.box(q,ray*4.6,half,Z*.92,12)
            for side in (-1,1):
                m.box(q+ray*side*3.18+Z*1.03,ray*.34,half,Z*.16,6 if level!=1 else 5)
            if i%4==0:
                m.disc(q-Z*75,Z,3.8,150,26,10)
                m.box(q+Z*2,ray*6,half*.16,Z*.98,3)
                m.box(q+Z*3,ray*3.87,half*.15,Z*.16,7)
        m.done('ShuttleLine'+str(level))

def habitat(m,p,r):
    m.spin(p,X,Y,[(-r*.92,r*.29),(-r*.72,r*.71),(-r*.22,r),(.12*r,r),(.29*r,r*.91),(.5*r,.73*r),(.62*r,.48*r),(.68*r,.22*r)],14,28)
    for h,size in [(-.72,.72),(-.34,.961),(-.21,1),(.1,1),(.48,.76),(.595,.55)]:
        m.hoop(p+Z*r*h,X,Y,r*size,1.35,1.6,1,28)
        m.hoop(p+Z*(r*h-1.6),X,Y,r*size,.99,.38,7 if h<0 else 9,28)
    for i in range(14):
        ray=X*cos(i*pi/7)+Y*sin(i*pi/7)
        for h,h2,s,s2 in ((-.72,-.2,.72,1.04),(-.2,.1,1.04,1.04),(.1,.48,1.04,.78),(.48,.69,.78,.26)):
            m.beam(p+Z*r*h+ray*r*s,p+Z*r*h2+ray*r*s2,1.15,1)
    m.disc(p-Z*r*.98,Z,r*.31,r*.33,12)
    m.disc(p-Z*r*1.155,Z,r*.26,1,6)
    m.disc(p+Z*r*.77,Z,r*.27,r*.17,2)
    m.disc(p+Z*r*.93,Z,.6,r*.28,1)
    m.disc(p+Z*r*1.07,Z,1.24,2.1,8)

def plant(m,base,up,r):
    a=up.cross(X if abs(up.x)<.7 else Y).normalized()
    b=up.cross(a)
    tip=base+up*r
    m.beam(base,tip,.14,15)
    m.hoop(base+up*.08,a,b,r*.17,.17,.135,2,18)
    m.hoop(base+up*.24,a,b,r*.152,.035,.038,9,18)
    for j in range(9):
        angle=j*tau/9
        ray=a*cos(angle)+b*sin(angle)
        normal=ray.cross(up)
        for axis,center,slot,w in [(ray,tip,16,.163),(ray-up*.3,base+up*r*rng.uniform(.22,.62),15,.121)]:
            for step in range(6):
                t=step/5
                rad=sin(pi*t)**.68
                mid=center+r*(axis*t*(.53 if slot==16 else .44)+up*(.17*t*t-.07*rad)+normal*.067*t*t)
                k=len(m.vertices)
                for col in (-1,-.38,0,.38,1):
                    m.vertices.append(mid+normal*(rad*w+.006)*r*col+up*(abs(col)*rad*.074*r))
                if not step: continue
                for col in range(4):
                    row=k+col
                    m.face((row-5,row-4,row+1,row),slot if step>1 or slot==15 else 24)
                    m.face((row,row+1,row-4,row-5),slot if col in (0,3) else (24 if slot==16 else 25))
        for part in range(2):
            point=tip+up*r*.101+ray*(.06+.044*part)*r+normal*part*.022*r
            m.disc(point,up,.033*r,.048*r,23,6)
    m.spin(tip,a,b,[(-r*.11,.07*r),(-r*.025,r*.146),(.036*r,r*.154),(.10*r,r*.077)],7,18)

def space():
    for sector in range(0,3500,350):
        m=Kit()
        for d in range(sector,sector+350,70):
            p,a,b,c,w,_=pose(d)
            side = rng.choice([-1,1])
            r = rng.uniform(27,76)
            q=p+a*side*rng.uniform(107,270)+Z*rng.uniform(-94,114)
            if clearance(q,r*1.25):
                if rng.random()<.39:
                    habitat(m,q,r)
                else:
                    # Solar arrays & relay hubs.
                    x=a.normalized()
                    y=c
                    normal=x.cross(y)
                    m.disc(q,normal,9,36,2)
                    for k in (-1,1):
                        m.disc(q+normal*k*18,normal,7,2,7)
                        m.beam(q,q+x*r*k*1.8,.85,2)
                        for j in range(5):
                            mid=q+x*k*(12+r*.31*j)
                            m.box(mid,x*r*.147,y*r*.49,normal*.55,4)
                            for u in (-1,0,1):
                                m.box(mid+x*u*r*.143,x*.25,y*r*.49,normal*.63,2)
                            for row in range(-4,5):
                                m.box(mid+y*r*.12*row,x*r*.15,y*.14,normal*.62,6 if row%4==0 else 1)
        m.done('Orbital'+str(sector))
    # A varied field of actual rock silhouettes, lit and triplanar-shaded in game.
    for sector in range(0,3500,350):
        rocks=bmesh.new()
        for i in range(75):
            p,a,b,c,w,_=pose(sector+rng.uniform(0,350))
            q=p+a*rng.choice([-1,1])*rng.uniform(48,270)+Z*rng.uniform(-192,192)
            r=rng.uniform(2,10) if i<62 else rng.uniform(13,49)
            if not clearance(q,r*1.25): continue
            vertices=bmesh.ops.create_icosphere(rocks,subdivisions=2 if r<10 else 3,radius=r)['verts']
            stretch=rng.uniform(.45,1.15)
            for v in vertices:
                v.co.z*=stretch
                v.co=q+v.co*rng.uniform(.84,1.12)
        mesh=bpy.data.meshes.new('Rock')
        rocks.to_mesh(mesh)
        rocks.free()
        mesh.materials.append(mats[19 if sector%3 else 20])
        obj=bpy.data.objects.new('Asteroid'+str(sector),mesh)
        bpy.context.collection.objects.link(obj)
    tube(-128,144,14,'portal')
    tube(794,958,15,'portal')
    tube(1540,1740,22,'garden')
    tube(2804,2972,15,'portal')
    for section in (1540,1640):
        m=Kit()
        for d in range(section,section+100,5):
            p,a,b,c,w,_=pose(d)
            for sign in (-1,1):
                plant(m,p+a*sign*16-c*2,(c-a*sign*.12).normalized(),rng.uniform(4.5,9))
                plant(m,p+c*19+a*sign*rng.uniform(2,11),-c,rng.uniform(3.2,6))
            m.box(p-c*2.7,a*22,b*3,c*.32,15)
        m.done('Orchids'+str(section))
    for d in (1240,1480,2204,2292,3090):
        m=Kit()
        for j in range(3):
            p,a,b,c,w,_=pose(d+j*16)
            m.hoop(p,a,c,17,1.3,1.92,1)
            m.hoop(p-b*1.99,a,c,17,.21,.07,6 if j!=1 else 7)
            for side in (-1,1):
                m.box(p+a*side*17,a*1.9,b*2.2,c*2.3,5)
        m.done('Accelerator'+str(d))

def desert():
    # Additional structures only. Keep the artist's original Challenge scene.
    for sector in range(0,3150,350):
        m=Kit()
        for d in range(sector,sector+350,32):
            if (550<d<878 or 2120<d<2425 or d>3070 or d<122): continue
            p,a,b,c,w,_ = pose(d)
            sign=1 if (d//32)%2 else -1
            q=p+a*sign*(w+1.6)
            m.disc(q+Z*3.1,Z,.14,11,1,8)
            m.disc(q+Z*1.2,Z,.31,3,2,8)
            m.beam(q+Z*8.6,q+Z*9.4-a*sign*2,.18,2)
            m.box(q+Z*9.4-a*sign*3,a*1.5,b*.43,Z*.19,1)
            m.box(q+Z*9.2-a*sign*3,a*1.37,b*.4,Z*.08,7)
            for side in (-1,1):
                m.beam(p+a*side*8-Z*8,p+a*side*10-Z*1,.46,12)
                if d%3==0:
                    m.box(p+a*side*(w+1)-Z*.64,a*.52,b*6.4,Z*.43,1)
                    m.box(p+a*side*(w+1.53)-Z*.64,a*.04,b*5.7,Z*.062,6)
        m.done('Lamps'+str(sector))
    for idx,d in enumerate([130,350,930,1050,1640,2020,2424,2950]):
        m=Kit()
        p,a,b,c,w,_=pose(d)
        for k in range(16):
            q=p+a*rng.choice([-1,1])*rng.uniform(63,147)+b*rng.uniform(-100,100)
            if not clearance(q,22): continue
            q.z=-76
            h=rng.uniform(28,92)
            m.spin(q,X,Y,[(0,10),(h-8,8),(h,5),(h+1,4)],12,12)
            for j in range(3):
                m.disc(q+Z*(h-9-j*3),Z,8.5,.9,1,12)
                m.disc(q+Z*(h-9.5-j*3),Z,8.39,.32,17,12)
            m.disc(q+Z*(h+6),Z,.29,14,2)
            m.disc(q+Z*(h+13),Z,.48,1.5,8)
        m.done('SteamWorks'+str(idx))
    # A distant caldera with a service railway running below each jump.
    for part in range(8):
        m=Kit()
        for i in range(20):
            theta=(part*20+i)*tau/160
            ray=X*cos(theta)+Y*sin(theta)
            center=Vector((-265,-190,-85))+ray*rng.uniform(990,1250)
            r=rng.uniform(122,229)
            top=rng.uniform(111,275)+35*cos(theta*12)
            m.spin(center,X,Y,[(0,r),(.41*top,r*.83),(.78*top,r*.47),(.87*top,r*.5),(top,r*.29)],19,9)
        m.done('Buttes'+str(part))
    for base in (608,2212):
        m=Kit()
        for d in range(base-54,base+224,12):
            p,a,b,c,w,_=pose(d)
            p=p.copy()
            p.z=-62
            a=Vector((a.x,a.y,0)).normalized()
            b=Z.cross(a)
            m.box(p,a*6,b*7,Z*.52,12)
            m.box(p-Z*8,a*1.52,b*1.1,Z*8,1)
            for side in (-1,1):
                m.box(p+a*5.6*side+Z*.73,a*.23,b*7,Z*.22,7)
                m.box(p+a*3.1*side+Z*.36,a*.46,b*7,Z*.51,1)
                m.beam(p-Z*4,p+a*side*6-Z*.62,.35,2)
                q=p+a*19*side-Z*8
                m.disc(q,b,1.83,14,9 if side==1 else 12,12)
                m.disc(q,b,2.1,.71,17,12)
        m.done('Freight'+str(base))
    # Service platforms, bracing, guardrails and obstruction lights on the
    # four existing checker towers. Keep their placement from Challenge.blend.
    for ix,direction in ((326,-1),(349,-1),(1114,1),(1138,1)):
        m=Kit()
        p,a,b,c,w,_=frames[ix]
        center=p+a*direction*54
        for deck in (-4,16):
            q=center+Z*deck
            rad=20 if deck<0 else 16
            m.hoop(q,X,Y,rad,1.3,.24,1,48)
            for h in (.33,1.14,1.72):
                m.hoop(q+Z*h,X,Y,rad+1.18,.063,.071,2 if h<1.6 else 5,48)
            for i in range(48):
                ray=X*cos(i*tau/48)+Y*sin(i*tau/48)
                m.beam(q+ray*(rad+1.2),q+Z*1.8+ray*(rad+1.2),.069,2)
                if i%4==0:
                    m.disc(q+ray*(rad+1.17)+Z*1.96,Z,.203,.32,8,8)
                if i%3==0:
                    m.beam(q+ray*(rad+1.18),q-Z*3.26+ray*(rad-2.2),.194,12)
        for i in range(16):
            ray=X*cos(i*tau/16)+Y*sin(i*tau/16)
            for offset in (-.68,.68):
                q=center+Z.cross(ray)*offset
                m.disc(q+ray*19.86-Z*48,Z,.34,90,12 if offset<0 else 2,8)
                m.beam(q+ray*19.86-Z*3,q+ray*15.3+Z*2,.24,2)
                m.disc(q+ray*15.3+Z*9,Z,.27,14,2,8)
        m.done('CoolingDeck'+str(ix))
    # Irregular rubble and ridges on the dry lake bed; prevent the valley
    # from reading as a flat colour when viewed over the two jump crests.
    for sector in range(0,3150,350):
        m=Kit()
        for i in range(85):
            p,a,b,c,w,_=pose(sector+rng.uniform(0,350))
            q=p+a*rng.uniform(-142,142)+b*rng.uniform(-28,28)
            q.z=-77
            r=rng.uniform(1.7,11) if i<62 else rng.uniform(12,39)
            h=rng.uniform(.28,.65)*r
            levels=[]
            for fraction,size in ((0,1),(.41,.89),(.81,.59),(1,.29)):
                levels.append([q+Z*h*fraction+r*size*(X*cos(t*tau/8)+Y*sin(t*tau/8))*rng.uniform(.72,1.1) for t in range(8)])
            m.rings(levels,rng.choice([19,20,27]))
        m.done('Talus'+str(sector))

def build(id):
    global frames, ratio, key, mats, rng, gaps, avoidance
    bpy.ops.wm.read_factory_settings(use_empty=True)
    key=id
    rng=random.Random(9217+key)
    mats=palette(id)
    source=['route','cloud','satellite'][key]
    data=json.loads((BASE/'Tracks'/(source+'.json')).read_text())
    if not id:
        frames=list(map(unpack,data))
        avoidance=frames[::6]
        ratio=len(frames)/3173.0168
        desert()
    else:
        frames=list(map(unpack,data['main']))
        avoidance=frames[::6]+list(map(unpack,data['alt'][::6]))
        ratio=len(frames)/data['length']
        gaps=data['gaps']
        road(data['main'])
        if data['alt']: road(data['alt'],True)
        gantry()
        if id==1: cloud_city()
        else: space()
    name=['BasinWorks','NimbusRise','Satellite'][id]
    bpy.context.scene.unit_settings.system='METRIC'
    output=BASE.parent/'Game/assets/Tracks'/(name+'.glb')
    source=BASE/'Tracks'/(name+'.blend')
    if source.exists() and '--replace' not in sys.argv:
        raise FileExistsError(source)
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
    result=bpy.ops.export_scene.gltf(filepath=str(output),export_format='GLB',export_apply=False,export_yup=True,use_visible=True,export_cameras=False,export_lights=False)
    assert 'FINISHED' in result
    print(name,len(bpy.context.scene.objects),output.stat().st_size)

if __name__=='__main__':
    for id in range(3):
        build(id)
