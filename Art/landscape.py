"""Bake terrain relief and place the kit from worlds.py along each racing route.

The .scape files contain a height field and packed instance transforms, never
original game models. Everything can be regenerated from Art/Layouts alone.
"""
from pathlib import Path
import math, json, struct, random
import numpy as np
from roads import Graph, KEYS, HERE, norm, unit, ease, UP
import highland

DEST=HERE.parent/'Game/assets/Scenery'
DEST.mkdir(parents=True,exist_ok=True)
FORWARD=np.array([0.,0.,-1.])
RIGHT=np.array([1.,0.,0.])
ZERO=np.zeros(3)
DUSK=0
CLOUD=(1,3)
SPACE=(2,4)
ALPINE=(5,10)
GREEN=(6,14)
OCEAN=(7,12)
SAND=(8,11)
FROST=(9,13)
# Surface, base depth, relief, dominant feature scale.
LAND=[(-62,-96,138,1.),(0,0,0,1),(0,0,0,1),(0,0,0,1),(0,0,0,1),
      (-88,-132,304,1.3),(-48,-81,177,1.18),(-11,-346,186,.81),
      (-63,-72,96,.86),(-33,-56,178,.93),(-54,-89,182,.83),
      (-208,-231,319,1.15),(-28,-259,174,.91),(-30,-67,246,1.31),(-40,-83,198,1.)]

def direction(yaw):
    return np.array([math.sin(yaw),0.,-math.cos(yaw)])

def rotate(dir,yaw):
    return dir*math.cos(yaw)+np.cross(dir,UP)*math.sin(yaw)

def terrain_noise(rng,dim,scale):
    s=np.linspace(0,scale,dim,endpoint=False)
    m=rng.normal(size=(scale+1,scale+1))
    i=s.astype(int)
    q=ease(0,1,s-i)
    for _ in range(2):
        m=(m[:,i]*(1.-q)+m[:,i+1]*q).T
    return m

class Scenery:
    def __init__(self,id):
        self.id=id
        self.key=KEYS[id]; self.g=Graph(self.key)
        self.r=random.Random(28675+id)
        self.rng=np.random.default_rng(5916+id)
        self.fluid,self.bottom,self.height,self.scale=LAND[id]
        self.items={}
        self.tubes=[]
        self.markers=[]
        self.positions=np.vstack([e.xyz[::3] for e in self.g.links])
        self.occupied=[]
        self.center=(self.positions.min(0)+self.positions.max(0))*.5
        self.fly=self.id in SPACE+CLOUD
        self.dims=385 if not self.fly else 0
        self.extent=np.max(np.ptp(self.positions,axis=0))+1570.
        self.spacing=self.extent/(self.dims-1) if self.dims else 1.
        self.corner=self.center[::2]-self.extent*.5
        self.terrain=self.landform() if self.dims else np.zeros((0,0))
        self.specials()
        if id in FROST:highland.equipment(self)
        self.bridge()
        self.sponsors()
        if self.id in SAND:
            import avenue
            avenue.gates(self)
            self.avenue()
        self.districts()
        self.backdrop()
        self.scatter()
        if self.id in OCEAN: self.offshore()
        self.woodland()
        self.outcrops()
        highland.spurs(self)
        highland.clear_chambers(self)
        if self.id in SAND:avenue.tidy(self)
        if id==DUSK:
            import ravine
            ravine.rim(self)
        from anchorage import supports
        supports(self)
        if id==5:
            import mist
            mist.border(self)
        if id==10:
            import quarry
            quarry.border(self)
        if id in GREEN:
            import nursery
            nursery.plant(self)
            import jungle
            jungle.border(self)
        if id in OCEAN:
            import deepwater
            deepwater.station(self)

    def landform(self):
        # Shape a broad highland mass, then cut the ravines to suit the lowest
        # of every overlapping ribbon, including wall approaches and landings.
        n=self.dims
        noise=lambda f:terrain_noise(self.rng,n,f)
        macro=noise(6)
        mass=noise(13)
        rock=noise(25)
        terrace=noise(55)
        grit=noise(121)
        amplitude=.22*macro+.19*mass+.105*rock+.032*terrace+.017*grit
        plan=np.minimum(.98,np.maximum(.055,.48+amplitude))
        elevation=self.bottom+self.height*plan
        if self.id in [0,5,6,10,14]:
            elevation-=np.sin(elevation*.29)*1.76
        if self.id in SAND:
            elevation+=6.*np.sin(np.arange(n)*.286+macro+mass*.7)
        limit=np.full((n,n),2000.)
        # Include the banked sides of the course. Airspace stays open.
        for e in self.g.links:
            for pts in [e.xyz,e.side(-1),e.side(1)]:
                for p in pts[::4]:
                    i,j=(p[::2]-self.corner)/self.spacing
                    width=15
                    a=int(i)-width;b=int(j)-width
                    w=2*width+1
                    h,z=np.ogrid[b:b+w,a:a+w]
                    d=np.sqrt((h-j)**2+(z-i)**2)*self.spacing
                    depth=17. if not e.air else 71.
                    cap=p[1]-depth+np.maximum(0.,d-11.)**1.35*.44
                    zone=limit[b:b+w,a:a+w]
                    np.minimum(cap,zone,out=zone)
        m=np.minimum(elevation,limit)
        valley=m.copy()
        for _ in range(2):
            valley=valley*.52+.12*sum(np.roll(valley,i,axis) for i in [-1,1] for axis in [0,1])
        result=np.minimum(limit-1.,valley+2.36*terrace+1.57*grit)
        highland.carve(self,result)
        if self.id==11:
            import avenue
            avenue.dunes(self,result,limit,macro,terrace)
        if self.id==6:
            # The impact bowl is deepest under the near rim. The eastern
            # flank climbs for a quarter kilometre before the outer ring.
            z,x=np.ogrid[:n,:n]
            x=x*self.spacing+self.corner[0]
            z=z*self.spacing+self.corner[1]
            a=x-398.
            b=z+268.
            d=np.hypot((a-.084*b)/221.,b/249.)
            floor=-234.+249.*np.power(d,1.14)
            floor+=8.7*terrace+11.82*rock+6.03*np.sin(.106*floor+.072*b+mass*6.41)
            skirt=1.-np.clip((d-.84)/.39,0.,1.)
            result=np.minimum(limit-1.,result+(floor-result)*skirt*skirt*(3.-2.*skirt))
        if self.id==DUSK:
            import ravine
            ravine.sculpt(self,result,limit,macro,terrace)
        if self.id in [5,10]:
            z,x=np.ogrid[:n,:n]
            x=x*self.spacing+self.corner[0]
            z=z*self.spacing+self.corner[1]
            def vent(cx,cz,rx,rz,floor):
                d=np.hypot((x-cx)/rx,(z-cz)/rz)
                np.minimum(result,floor+np.maximum(0.,d-.94)**1.37*86.,out=result)
            if self.id==5:
                vent(36.,-121.,72.,117.,-23.)
                vent(126.,142.,45.,89.,-22.)
                vent(222.,205.,91.,66.,-34.)
                vent(-672.,-315.,114.,65.,-39.)
                vent(-91.,-294.,93.,69.,-31.)
            else:
                vent(-4.,467.,82.,84.,-35.)
                vent(271.,493.,43.,47.,-38.)
        return result

    def floor(self,p):
        if self.fly:return -211.
        i,j=(np.array(p)[::2]-self.corner)/self.spacing
        x=max(0,min(self.dims-2,int(i)));z=max(0,min(self.dims-2,int(j)))
        u=i-x;v=j-z
        return float(np.clip(np.dot(np.array([1-v,v]),self.terrain[z:z+2,x:x+2].dot(np.array([1-u,u]))),-290. if self.id==6 else self.bottom-50.,self.bottom+self.height))
    def add(self,name,p,scale=1.,forward=FORWARD,up=UP):
        right=unit(np.cross(forward,up))
        f=unit(np.cross(up,right))
        if norm(right)<.9:return
        x,y,z=scale if isinstance(scale,(tuple,list,np.ndarray)) else [scale]*3
        self.items.setdefault(name,[]).append(np.r_[right*x,unit(up)*y,-f*z,p])

    def clear(self,p,r,y0=-1e4,y1=1e4,remember=False,check=True):
        diff=self.positions-p
        mask=(self.positions[:,1]<y1+12.)&(self.positions[:,1]>y0-12.)
        if np.any((diff[:,0]**2+diff[:,2]**2<(19.+r)**2)&mask):return False
        if check:
            for x,z,w in self.occupied:
                if (p[0]-x)**2+(p[2]-z)**2<(.88*r+w)**2:return False
        if remember:self.occupied.append([float(p[0]),float(p[2]),float(r)])
        return True

    def on(self,e,s,kind,offset=(0,0,0),scale=1.,level=False):
        i=round(np.clip(s/e.length,0.,1.)*(e.count-1))
        m=UP if level else e.up[i]
        p=e.xyz[i]+offset[0]*e.right[i]+offset[1]*m+offset[2]*e.forward[i]
        self.add(kind,p,scale,e.forward[i],m)
        return p

    def at(self,d,kind,offset=(0,0,0),scale=1.,level=False):
        e=next((x for x in self.g.path if x.start<=d<x.end),self.g.first)
        return self.on(e,(d-e.start)/e.ratio,kind,offset,scale,level)

    def structure(self,key,p,scale=1.,yaw=0.,reserve=0.):
        p=np.array(p,dtype=float)
        self.add(key,p,scale,direction(yaw))
        if reserve:self.occupied.append([p[0],p[2],reserve])

    def tunnel(self,e,start,end,mode):
        if e.air or e.wall:return
        x=max(0,int(start/e.length*(e.count-1)))
        y=min(e.count-1,int(end/e.length*(e.count-1)))
        if y-x<10:return
        self.tubes.append([e.id,x,y,mode])

    def section(self,d1,d2,mode):
        for e in self.g.path:
            if e.start>=d2 or e.end<=d1 or e.air or e.wall:continue
            self.tunnel(e,max(0.,(d1-e.start)/e.ratio),min((d2-e.start)/e.ratio,e.length-(42 if e.action=="ramp" else 0)),mode)

    def landmark(self,key,anchor,radius,scale=1.,yaw=None,sink=0.,align=True):
        # Allow a few metres of clearance around the newly rounded footprint.
        original=np.array(anchor,dtype=float)
        for t in range(49):
            p=original+direction(t*2.39996)*math.sqrt(t)*radius*.27
            if self.clear(p,radius,remember=True):
                if align and not self.fly:
                    p[1]=max(p[1],self.floor(p)-sink)
                vec=direction(yaw) if yaw is not None else unit(self.positions[norm((p-self.positions)[:,::2]).argmin()]-p)*[1.,0.,1.]
                self.add(key,p,scale,-vec)
                return p
        return None

    def specials(self):
        # Appearance groups: 0 metal, 1 glazing, 2 blue starlight, 3 garden,
        # 4 grotto, 5 aqua, 6 sandstone, 7 ice, 8 segmented jungle tube.
        i=self.id;layers=self.g.links
        self.at(0.,"StartArch")
        def tube(e,x,y,mode):
            road=layers[e]
            bound=road.length-(37 if road.action=='ramp' else 5)
            self.tunnel(road,x,min(y,bound),mode)
        def side(e,s,sign,which,r=16.,height=0.,scale=1.,yaw=None):
            edge=layers[e]
            j=round(min(.99,s/edge.length)*(edge.count-1))
            p=edge.xyz[j]+edge.right[j]*sign*(r+21)+UP*height
            return self.landmark(which,p,r,scale,yaw,4.,False)
        if i==DUSK:
            import ravine
            ravine.equipment(self)
        elif i in CLOUD:
            import airways
            airways.build(self)
        elif i==2:
            tube(0,11,220,15);tube(4,42,102,2);tube(5,792,939,2);tube(5,1352,1427,15)
            for p in [[-401,21,-406],[260,-50,-168],[-615,34,-23],[97,-32,349],[-351,11,308]]:
                self.landmark("Dish",p,23.,1.66)
            self.landmark("Halo",[123,26,267],50.,1.33)
            from spaceport import station
            station(self)
        elif i==4:
            tube(0,861,913,2);tube(5,329,506,2)
            from spaceport import station
            station(self)
            for d in [250,822,1671,2418,2812]:
                self.at(d,"Shuttle",(-64.,38.,0.),2.1)
        elif i==5:
            self.structure("Cataract",[349.5,-9,277],(1.025,1.28,1.),math.pi,28.)
            import mist
            mist.assemble(self)
            for e,l in [(34,25.),(34,95.),(37,52.),(37,91.),(37,151.)]:
                for name in ('Lampion','Cantilever' if e==34 and l>50. else 'Post'):
                    self.on(layers[e],l,name,(0.,15.4 if e==34 else 12.,0.),level=True)
            self.structure("Crucible",[-839.,-24.,-315.],(2.07,1.,1.),math.pi/2.)
            self.structure("Crucible",[-258.,-14.,-294.],(2.27,1.,1.),math.pi/2.)
        elif i==6:
            import jungle
            jungle.assemble(self)
        elif i==7:
            tube(0,116,507,5);tube(0,900,1042,5);tube(13,72,276,5);tube(6,0,66,5)
            tube(14,105,405,5);tube(19,5,266,5);tube(31,327,538,5)
            for p in [[550,-251,-38],[354,-144,115],[528,-136,140],[-660,48,176],[-500,67,48]]:
                self.landmark("Research",p,36.,1.63)
        elif i==8:
            tube(10,685,812,6);tube(10,888,1140,6)
            tube(26,683,778,6);tube(31,4,185,6);tube(35,37,113,6)
            for p in [[280,-9,41],[-271,-8,55]]:
                self.landmark("Guardian",p,17.,1.16)
            self.landmark("Sphinx",[-466,13,-749],49.,1.18)
            for d in [1224,2438,3019,4125]:
                e=next((x for x in self.g.path if x.start<=d<x.end),None)
                if e and not e.wall and not e.air:self.at(d,"SunGate")
        elif i==9:
            # A branching snow shelter covers both the conventional road and the ramp.
            tube(12,104,261,7);tube(13,61,194,7);tube(14,273,504,7)
            self.structure("Auger",[363.,29.,-272.],1.38,-1.827,30.)
            self.landmark("Auger",[91,33,259],30.,1.38)
            self.landmark("Lift",[-351,64,-536],18.,1.46)
        elif i==10:
            self.structure("Furnace",[0.,0.,467.])
            self.structure("LavaJet",[-4.,-21.,467.],1.,0.,16.)
            for j in range(8):
                self.structure("Adit",[64.+j*12.5,.13,467.],1.,math.pi/2.)
                self.structure("Refinery",[0.,12.,525.+j*12.5])
            self.structure("Cataract",[271,0,500],(1.19,1.44,.86),math.pi,28.)
            self.structure("Cataract",[371,14,444],(.91,.86,1.14),.69,23.)
            import quarry
            quarry.assemble(self)
            tube(2,183,224,4);tube(20,25,207,4)
            self.structure("Bore",[0.,0.,0.],1.,math.pi)
            self.add("Vision",np.array([0.,14.1,291.]),1.06,-FORWARD,np.array([0.,.951,-.309]))
            self.structure("Sepulchre",[444.,0.,0.])
            self.structure("Crucible",[444.,0.,0.])
            self.structure("Colossus",[446.,.5,-173.],1.08)
            for h in [130.,162.]:
                self.structure("Throat",[0.,-48.,h],1.,math.pi)
                self.structure("Throat",[0.,-8.,h],1.,math.pi)
            self.structure("Throat",[452.,23.,21.],1.)
            # Hexagonal service gallery on the last landing.
            for j in (20,21,22):
                e=layers[j]
                for u in ([235.,319.] if j==20 else [68.,e.length-68.]):
                    self.on(e,u,"Throat",(0,1.3,0))
            for z in range(153,393,53):self.occupied.append([0.,z,52.])
            for z in range(-282,26,53):self.occupied.append([444.,z,49.])
            for d in [2480,3280]:self.at(d,"Torii")
        elif i==11:
            tube(0,709,811,6);tube(1,41,172,6);tube(1,404,496,6);tube(1,597,723,6)
            tube(2,45,239,6);tube(2,403,523,6)
            self.add("SphinxPass",np.array([164.,0.,951.]),1.,np.array([.8660254,0.,.5]))
            self.occupied.append([164.,951.,83.])
            for d in [811,1475,3811]:
                e=next((x for x in self.g.path if x.start<=d<x.end),None)
                if e and not e.wall and not e.air:self.at(d,"SunGate")
        elif i==12:
            tube(0,91,483,5);tube(1,0,75,5);tube(2,0,78,5);tube(2,211,808,5);tube(8,20,298,5)
            self.section(3621,3832,5)
            for p in [[-229,-2,-451],[370,6,153],[604,-192,-144]]:
                self.landmark("Citadel",p,29.,1.87)
        elif i==13:
            tube(26,117,302,7)
            tube(14,101,193,7)
            tube(34,334,610,7);tube(45,268,316,7)
            self.landmark("Auger",[-701,298,-384],31.,1.72)
            self.landmark("Auger",[7,37,-348],31.,1.71)
            # The grid is inside the purpose-built glass observatory.
            self.landmark("Dome",[-881,329,-200],51.,2.18)
        elif i==14:
            tube(17,136,283,8)
            import jungle
            jungle.assemble(self)

    def bridge(self):
        for e in self.g.links:
            if e.air or e.length<15:continue
            # Brackets below the deck, anchored piers, road furniture and
            # directional chevrons. Exclude the open throat of a junction.
            for j in range(8,e.count-5,16):
                p=e.xyz[j];a=e.right[j];up=e.up[j];f=e.forward[j];w=e.width[j]
                if np.any(e.clip[j]):
                    l,r=e.clip[j]
                    p=p+.5*(l-r)*a
                    w-=.5*(l+r)
                if not e.wall and min(e.rails[j])>.95:
                    # Do not place a transverse beam through a lower lane.
                    delta=self.positions-(p-up*4.)
                    danger=(np.abs(delta.dot(f))<5.)&(np.abs(delta.dot(a))<18.)&(delta.dot(up)<-1.6)&(delta.dot(up)>-11.)
                    # The jungle return runs diagonally underneath the
                    # viaduct. Let the two neighbouring piers span it.
                    if self.id==6 and e.id==24 and j==520:continue
                    if not danger.any():
                        self.add("Brace",p,(w/10.94,1.,1.),f,up)
                        if j%48==8 and up[1]>.93 and not self.fly:
                            low=self.floor(p)-3.
                            start=p-up*5.8
                            h=start[1]-low
                            if h>8. and h<254:
                                mask=(np.abs(delta.dot(f))<14.)&(np.abs(delta.dot(a))<17.)&(self.positions[:,1]<p[1]-12.)&(self.positions[:,1]>low)
                                if not np.any(mask):self.add('Column',start,(1.,h,1.))
                if e.wall or e.ramp[j]>.1 or min(e.rails[j])<.98:continue
                if any(a0==e.id and x-5<=j<=y+5 for a0,x,y,mode in self.tubes): continue
                if self.id==0 and j%32==8 and up[1]>.26:
                    if e.action=="ramp" and e.length-e.metric[j]<138.:continue
                    if e.id==0 and e.metric[j]<119. or e.id==11 and e.length-e.metric[j]<159.:continue
                    # Give the outer shoulders of both hairpins enough room for
                    # the long camera when the car is beside the guardrail.
                    size=(1.11,1.22,1.) if e.id==5 and j in (200,264) else (w/11.2,1.,1.)
                    self.add("Gantry",p,size,f,up)
                elif self.id not in GREEN+CLOUD+(0,) and j%80==8 and up[1]>.72:
                    if e.action=="fork" and e.length-e.metric[j]<18.:continue
                    if self.id==10 and e.id==10 and j==168:continue
                    if self.id==7 and e.id==9 and j==328:continue
                    for side in (-1,1):
                        sign=f*side
                        self.add("LightMast",p+a*side*(w+.55),1.,sign,up)
            # Direction arrows on the outside of each bend.
            lead=-999
            sign_at=0
            for j in range(12,e.count-10,5 if self.id in SAND+SPACE+GREEN else 8):
                p=e.xyz[j];a=e.right[j];f=e.forward[j];up=e.up[j]
                bend=(e.forward[min(e.count-1,j+15)]-e.forward[max(0,j-4)]).dot(a)
                if abs(bend)<(.154 if self.id in SPACE+GREEN else .235) or e.lift[j]!=0. or e.ramp[j]>.12 or min(e.rails[j])<.99:continue
                if self.id in SPACE and any(a0==e.id and x-5<=j<=y+5 for a0,x,y,mode in self.tubes):continue
                if self.id==DUSK and (e.id in (0,11) or abs(bend)<.302):continue
                side=-math.copysign(1.,bend)
                if self.id in GREEN:
                    # The jungle sightlines frame the bank, not a continuous
                    # wall of light. Lead a turn, repeat only on long bends.
                    if self.id==14 and e.id in (2,3,6,7):continue
                    if abs(bend)<.235:continue
                    if side!=sign_at or j-lead>=55:
                        lead=j
                        sign_at=side
                    if j-lead>10 and not (self.id==14 and e.id==8 and j<120):continue
                scale=.732
                forward=unit(f*.53+a*side)
                # Foot bolts sit directly on the rail, regardless of banking.
                edge=p+a*side*(e.width[j]-e.clip[j,int(side>0)]+.937)
                project=self.id in (0,1,2,3,4,5,6,8,9,10,11,13,14) or abs(bend)>.445
                if project:
                    # Each projector sits outside the guard. Match the angle
                    # of the panel to the local curvature and incoming car.
                    aim=unit(f*(.19 if self.id in SAND+SPACE+GREEN else .77)+a*side)
                    if self.id in SAND:scale=(.946,.83,.76)
                    if self.id in SPACE:scale=(1.14,.92,.93)
                    if self.id in GREEN:scale=(.973,.762,.87)
                    self.add("Emitter",edge,scale,aim,up)
                    self.add("RightGuide" if side<0 else "LeftGuide",edge,scale,aim,up)
                else:
                    p=edge+up*(4.19*scale+.68)-forward*.37*scale
                    if self.id in OCEAN:
                        p+=a*side*2.48
                    self.add("Arrow" if side<0 else "ArrowLeft",p,scale,forward,up)

    def avenue(self):
        def wall(edge,start,stop,sides=(-1.,1.),scale=1.):
            e=self.g.links[edge]
            t=start+4.
            while t<min(e.length-1.,stop):
                j=int((e.count-1)*t/e.length)
                w=e.width[j]
                u=e.up[j]
                a=e.right[j]
                f=e.forward[j]
                for sign in sides:
                    if e.rails[j,0 if sign<0 else 1]<.9 or sign*e.lift[j]>.02:continue
                    p=e.xyz[j]+a*sign*(w+4.82-.24*abs(u[1]))
                    self.add("Rampart",p,(1.,scale,1.047),f,u)
                t+=7.94
        def towers(edge,start,sign=1,number=6):
            e=self.g.links[edge]
            for i in range(number):
                j=round((start+i*42.)/e.length*(e.count-1))
                if j>=e.count:break
                p=e.xyz[j]+e.right[j]*sign*(e.width[j]+11.)
                self.add("Heliostat",p,1.,e.forward[j])
        for e in self.g.links:
            if e.air or e.wall or e.length<80:continue
            for j in range(22,e.count-10,23):
                if abs(e.up[j,1])<.98:continue
                if any(k==e.id and start<j<stop for k,start,stop,mode in self.tubes): continue
                side= -1 if ((j//23+e.id)%6<3) else 1
                p=e.xyz[j]+side*e.right[j]*np.float64(31.+4.*math.cos(j))
                if not self.clear(p,5.,p[1]-27.,p[1]+18.,remember=True):continue
                target=p[1]+13.
                p[1]=self.floor(p)-3.
                height=(target-p[1])/23.81
                if .42<height<2.8:self.add("Lotus",p,(1.31,height,1.31),e.forward[j])
        if self.id==11:
            wall(0,446.,648.,scale=1.36)
            wall(3,475.,704.,scale=.77)
            wall(6,10.,179.)
            wall(8,0.,134.,scale=1.48)
            for k,sign in [(16,1.),(17,-1.)]:
                wall(k,22.,249.,(sign,),1.46)
                wall(k,94.,183.,(-sign,),1.18)
            wall(18,38.,314.,scale=1.64)
            wall(20,0.,125.)
            towers(4,22.,-1.)
            towers(23,24.,-1.)
        else:
            wall(0,49.,116.,scale=.77)
            wall(10,99.,172.,scale=1.93)
            wall(26,270.,502.,scale=1.28)
            wall(35,0.,117.)
            towers(0,49.,-1.,2)

    def sponsors(self):
        # The inner end is bolted to a rail. Keep the wide screen on the
        # outside and avoid obscuring other routes, traffic signs or tubes.
        sign_centres=[]
        for e in self.g.links:
            if e.air or e.wall or e.length<70:continue
            anchors=[(k*e.length/round(e.length/305.),None) for k in range(1,round(e.length/305.))] if e.length>522 else []
            # A half ramp has no independent roadside 62 m back from
            # its lip. A board on that shoulder would span the other lane.
            if e.action=='ramp' and not (e.length<=170. and any(a.action=='fork' for a in e.before)):
                anchors.insert(0,(e.length-62.,None))
            if self.id==0 and e.id==0: anchors=[(348.,-1)]
            for s,side in anchors:
                for off in (0,-12.,12.,-27.,27.,-44.,44.):
                    j=round((s+off)*(e.count-1)/e.length)
                    if j<13 or j>e.count-14 or min(e.rails[j])<.997 or e.ramp[j]>.04:continue
                    p,u,f,a,w=e.xyz[j],e.up[j],e.forward[j],e.right[j],e.width[j]
                    if any(t[0]==e.id and t[1]-10<=j<=t[2]+10 for t in self.tubes): continue
                    if u[1]<.69 or min(abs(j%80-8),abs(j%80-88))<3:continue
                    curve=(e.forward[min(e.count-1,j+15)]-e.forward[max(0,j-5)]).dot(a)
                    if abs(curve)>.216:continue
                    b=side or (-math.copysign(1.,curve) if abs(curve)>.031 else (-1 if e.id%2 else 1))
                    loc=p+a*(w+.55)*b
                    normal=unit(f*.901+a*b*.434)
                    look=loc+u*6.86+np.cross(normal,u)*b*7.61
                    if any(norm(look-q)<138. for q in sign_centres):continue
                    if self.floor(look)>look[1]-1.:continue
                    sign_centres.append(look)
                    self.add("BillLeft" if b<0 else "BillRight",loc,1.,normal,u)
                    break

    def districts(self):
        i=self.id;r=self.r
        for e in self.g.links:
            if e.air:continue
            for j in range(12,e.count,26):
                t=e.metric[j]
                p=e.xyz[j]
                # Stable world-horizontal tangent next to loops.
                f=e.forward[j]*[1.,0.,1.]
                if norm(f)<.32:continue
                f=unit(f)
                d=np.cross(f,UP)
                for side in (-1,1):
                    q=p+d*side*r.uniform(47.,109.)
                    floor=self.floor(q)
                    turn=r.uniform(-math.pi,math.pi)
                    if i in CLOUD:
                        if r.random()<.71: continue
                        k=r.choice(['Skimmer','Needle','Skimmer','Harbour','Citadel'])
                        scale=r.uniform(.52,1.17)
                        if self.clear(q,25*scale,remember=True):
                            self.add(k,q+UP*r.uniform(-69.,57.),scale,direction(turn))
                    elif i in SPACE:
                        if r.random()<.53:continue
                        k=r.choice(['Dish','Terminal','Dome','Orbiter','Halo','Citadel'])
                        scale=r.uniform(.65,1.4)
                        if self.clear(q,scale*(42 if k in ['Halo','Orbiter'] else 23),remember=True):
                            self.add(k,q+UP*r.uniform(-55.,26.),scale,direction(turn))
                    elif i in SAND:
                        if self.clear(q,13,remember=True):
                            k=r.choice(['Obelisk','Obelisk','Lotus','Hypostyle' if i==11 else 'Lotus'])
                            if k=='Lotus' and len(self.items.get('Guardian',[]))<11:k='Guardian'
                            h=r.uniform(.72,1.37)
                            self.add(k,q+UP*(floor-q[1]-1.67),h,side*d)
                    elif i in GREEN:
                        continue
                    elif i==10:
                        if r.random()<.85: continue
                        if self.clear(q,25.,remember=True):self.add('Vulcan',q+UP*(floor-q[1]-4.),r.uniform(.64,1.35),side*d)
                    elif i in OCEAN:
                        if r.random()<.57:continue
                        k=r.choice(['Research','Citadel','Terminal'])
                        if self.clear(q,28.,remember=True):
                            y=floor-3. if k=='Research' else min(self.fluid-77.,p[1]+r.uniform(-72.,16.))
                            self.add(k,q+UP*(y-q[1]),r.uniform(.72,1.38),direction(turn))
                    elif i in FROST:
                        if r.random()<.79:continue
                        if self.clear(q,19.,remember=True):
                            k=r.choice(['Arcology','Petro','Lift','Dome'])
                            h=q[1] if k=='Arcology' else floor-1.23
                            if k=='Dome':h=max(h+33.,q[1]+24.)
                            self.add(k,q+UP*(h-q[1]),r.uniform(.48,1.09),direction(turn))
        for owner,x,y,mode in self.tubes:
            e=self.g.links[owner]
            if mode in [2,3,5,7]:
                for j in [x,y]:
                    if min(e.rails[j])>.7:
                        # The outer casing overhangs the low route in the
                        # Abyss Run. Slide the bulkhead into its bore.
                        z=0.
                        if self.id==7 and e.id==13 and j==45:
                            z=11.2 if j==x else -11.2
                        self.on(e,e.metric[j],'Iris',(0.,0.,z),scale=1.09)

    def backdrop(self):
        i=self.id; r=self.r
        horizon=np.max(np.ptp(self.positions,axis=0))*.5
        for j in range(126):
            q=self.center+direction(math.tau*j/126)*r.uniform(horizon+248.,horizon+906.)
            yaw=r.uniform(-math.pi,math.pi)
            h=r.uniform(117.,440.)
            w=r.uniform(70.,165.)
            if i in SPACE:
                if j%8==0:self.add("Orbiter",q+UP*r.uniform(-220.,310.),r.uniform(1.,1.86),direction(yaw))
                continue
            if i in CLOUD:
                if j%3==0:
                    self.add(r.choice(['Needle','Harbour','Skimmer','Skimmer','Terminal']),q+UP*r.uniform(-119.,74.),r.uniform(1.11,2.38),direction(yaw))
                continue
            q[1]=self.bottom-36.
            kind='Karst'
            if i==0:kind="Mesa";h*=.55
            elif i in FROST:
                kind=("Horn","Col","Massif","Saddle","Horn","Saddle","Col","Massif")[j%8]
                if j%7 in (0,1):kind="Iceberg"
                if kind=="Iceberg":h*=.66
                else:
                    # Exposed snow ridges mark the distant wall of the basin.
                    w*=2.38*(1.+.129*math.cos(j*2.041))
                    h=(h*.791+(161. if i==9 else 234.))*(.926+.136*math.sin(1.7*j))
                    q[1]-=72.
            elif i in SAND:
                h*=.59
                if j%5==0:self.add('Pyramid',q,r.uniform(1.2,3.1),direction(yaw))
            elif i in OCEAN:kind='Basalt';h*=.93 if i==12 else .84
            elif i==10:kind='Butte'
            self.add(kind,q,(w,h,r.uniform(.72,1.16)*w),direction(yaw))
        if i in SAND:
            for j in range(48):
                q=self.center+direction(j*2.39)*r.uniform(80.,horizon+168.)
                scale=r.uniform(.68,1.67)
                if not self.clear(q,98.*scale,remember=True):continue
                q[1]=self.floor(q)-11.
                self.add("Pyramid",q,scale,direction(r.uniform(0.,math.pi*.5)))
        if i in ALPINE:
            for j in range(39):
                q=self.center+direction(j*2.39)*r.uniform(80.,horizon+241.)
                scale=r.uniform(1.,3.7)
                if not self.clear(q,34.*scale,remember=True):continue
                q[1]=self.floor(q)-13.
                if i==10:self.add("Vulcan",q,scale,direction(j*.33))
                else:self.add("Karst",q,(scale*23,scale*89,scale*25),direction(j*.51))

    def scatter(self):
        i=self.id; r=self.r
        if i in CLOUD:return
        if i in SPACE:
            from spaceport import belt
            belt(self)
            return
        for e in self.g.links:
            for j in range(0,e.count,9 if i in GREEN else 13):
                if e.air<0: continue
                p=e.xyz[j]
                side=unit(e.right[j]*[1.,0.,1.])
                if norm(side)<.6:continue
                for m in (-1,1):
                    q=p+side*m*r.uniform(26.,135.)
                    radius=r.uniform(5.,29.)
                    yaw=direction(r.uniform(0.,6.28))
                    floor=self.floor(q)
                    q[1]=floor-radius*.6
                    if i in FROST:
                        h=radius*r.uniform(1.23,3.45)
                        name=r.choice(["Iceberg","Iceberg","Shiver","Shiver","Basalt"])
                    elif i in ALPINE+GREEN:
                        h=radius*r.uniform(1.89,5.74)
                        name=r.choice(['Karst','Butte','Karst','Basalt'])
                    else:
                        h=radius*r.uniform(.91,3.8)
                        name=r.choice(['Mesa','Butte','Boulder']) if i not in OCEAN else 'Basalt'
                    if self.clear(q,radius*1.27,q[1],q[1]+h):
                        self.add(name,q,(radius,h,radius*r.uniform(.62,1.04)),yaw)
                    if i in OCEAN and r.random()<.47:
                        # Keep the seed sequence for the remaining rocks and kelp.
                        # Survey craft now have their own checked sites in bake().
                        r.random();r.random()
                    if i in OCEAN and r.random()<.068 and self.clear(q,18.,check=False):
                        r.random();r.random()
                    if e.air: continue
                    count=4 if i in GREEN else 2 if i in OCEAN+FROST+ALPINE else 1
                    for k in range(count):
                        close=p+side*m*r.uniform(19.,76.)+e.forward[j]*r.uniform(-8.,8.)
                        y=self.floor(close)
                        close[1]=y-1.6
                        yaw=direction(r.uniform(-math.pi,math.pi))
                        if i in GREEN:
                            which=r.choice(['Palm','Bush','Bush','Canopy','Canopy','Palm'])
                            sz=r.uniform(.71,1.69)
                            if which=='Bush':sz*=1.87
                            radius=16.*sz if which=='Canopy' else 7.*sz
                        elif i in FROST:
                            which=r.choice(['Spires','Spires','Fir','Scree'])
                            sz=r.uniform(.47,1.08) if which=="Fir" else r.uniform(3.,12.)
                            radius=sz*(7. if which=="Fir" else 1.07)
                        elif i in ALPINE and r.random()>.43:
                            which='Canopy' if i==5 else 'Boulder'
                            sz=r.uniform(.26,.64) if i==5 else r.uniform(2.,11.)
                            radius=sz*(16. if i==5 else 1.)
                        elif i in SAND and r.random()<.35:
                            which='Palm'
                            sz=r.uniform(.5,.91);radius=8.*sz
                        elif i in OCEAN:
                            which='Reef'
                            sz=r.uniform(.61,1.31);radius=6.*sz
                        else:
                            which='Scree'
                            sz=r.uniform(3.,11.);radius=sz*1.12
                        if self.clear(close,radius,check=False):
                            self.add(which,close,sz,yaw)

    def outcrops(self):
        palette={'Mesa':'Plateau','Butte':'Stack','Shiver':'Crust','Iceberg':'Shelf',
                 'Karst':'Crag','Basalt':'Ridge','Boulder':'Tor'}
        # Vary silhouettes without altering the layout of neighbouring scenery.
        for shape,alt in palette.items():
            if shape not in self.items:continue
            same=[];extra=[]
            for j,m in enumerate(self.items[shape]):
                (extra if (j*5+self.id)%9<4 else same).append(m)
            if extra:self.items[alt]=extra
            if same:self.items[shape]=same
            else:self.items.pop(shape)

    def woodland(self):
        r=self.r
        if 'Canopy' in self.items:
            trees=self.items.pop('Canopy')
            for n,m in enumerate(trees):
                self.items.setdefault(['Kapok','Canopy','RainTree'][n%3],[]).append(m)
        if self.id not in GREEN+FROST+(5,):return
        for e in self.g.links:
            if e.air:continue
            for j in range(1,e.count,18):
                p=e.xyz[j]
                right=e.right[j]*[1.,0.,1.]
                if norm(right)<.63:continue
                for direction_sign in (-1,1):
                    if r.random()<.30:continue
                    dir=unit(right)*direction_sign
                    # A second stratum of trees close to the cliff on either
                    # side of the road. Plant on stable ground above the water.
                    q=p+dir*r.uniform(31.,84.)
                    ground=self.floor(q)
                    if ground<self.fluid-2. or ground>p[1]+50:continue
                    q[1]=ground-1.6
                    polar=self.id in FROST
                    if polar:
                        for k in range(4):
                            t=q+e.forward[j]*r.uniform(-17.,17.)+dir*r.uniform(-9.,9.)
                            t[1]=self.floor(t)-1.
                            h=r.uniform(.46,1.3)
                            if t[1]>self.fluid-2 and self.clear(t,8.*h,check=False):
                                self.add('Fir',t,(h,h*r.uniform(.76,1.31),h),direction(r.uniform(0,math.tau)))
                        continue
                    if self.clear(q,16.,check=False):
                        if self.id==5:
                            self.add(r.choice(['RainTree','Canopy','Kapok']),q,r.uniform(.36,1.19),direction(r.uniform(0,math.tau)))
                        elif r.random()<.68:
                            self.add(r.choice(['Palm','Kapok','RainTree']),q,r.uniform(1.,1.92),direction(r.uniform(0,math.tau)))
                    for k in range(3):
                        center=p+dir*r.uniform(18.,43.)+e.forward[j]*r.uniform(-14.,14.)
                        center[1]=self.floor(center)-.64
                        size=r.uniform(1.0,2.1)
                        if center[1]>self.fluid and self.clear(center,size*3.,check=False):
                            self.add("Bush",center,size,direction(r.uniform(0,math.tau)))

    def offshore(self):
        r=self.r
        h=self.fluid
        # The nearest platform is framed by the first dive gate. Use the
        # original shipping lane elevations as design guides.
        for e in self.g.links:
            if e.air:continue
            for j in range(13,e.count,25):
                p=e.xyz[j]
                if not h-6.<p[1]<h+94.: continue
                shore=e.right[j]*[1.,0.,1.]
                if norm(shore)<.52:continue
                for side in (-1,1):
                    d=unit(shore)*side
                    q=p+d*r.uniform(65.,148.)
                    q[1]=h
                    if r.random()<.41:
                        plant=r.choice(['Derrick','SeaFort','SeaFort' if self.id==12 else 'Derrick'])
                        scale=r.uniform(.76,1.7)
                        if self.clear(q,35.*scale,-10000,h+88*scale,remember=True):
                            self.add(plant,q,scale,direction(r.uniform(-math.pi,math.pi)))
                    q=p+d*r.uniform(23.,55.)
                    q[1]=h
                    if r.random()<.61 and self.clear(q,3.,h-8.,h+8.,check=False):
                        self.add("Buoy",q,r.uniform(.79,1.27),direction(r.uniform(-math.pi,math.pi)))
                    if r.random()<.21:
                        q=p+d*r.uniform(67.,136.)
                        q[1]=h+.2
                        if self.clear(q,15.,h-7.,h+8.,check=True):
                            self.add("Lifeboat",q,r.uniform(1.,1.4),unit(e.forward[j]*[1,0,1]))
        for j in range(29):
            ang=j*2.39
            q=self.center+direction(ang)*r.uniform(842.,1300.)
            q[1]=h
            if self.clear(q,46.,remember=True):
                if self.id==7 and j%2==0:
                    self.add('Derrick',q,1.43,direction(ang))
                else: self.add("SeaFort",q,r.uniform(1.0,2.4),direction(ang))
        # Do not place fish or plants in the direct view through a portal.
        # Sunlit surface and the deep ocean share a continuous mesh.

    def winter_forest(self):
        # Crowns can overhang the ice but the roots belong on soil with
        # room for the first whorl. Cull cliff faces and paired trunks.
        kept=[]
        nearby={}
        for tree in self.items.get('Fir',[]):
            p=tree[-3:]
            extent=norm(tree[:3])
            foot=self.floor(p)
            slopes=[abs(foot-self.floor(p+u*4.)) for u in (np.array((1.,0.,0.)),np.array((0.,0.,1.)),np.array((-1.,0.,0.)),np.array((0.,0.,-1.)))]
            if max(slopes)>4.47 or foot<self.fluid+.48:continue
            u,v=np.floor(p[::2]/7.).astype(int)
            if any(norm(p-q)<3.54*extent+1.5 for x in range(u-1,u+2) for y in range(v-1,v+2) for q in nearby.get((x,y),[])):continue
            nearby.setdefault((u,v),[]).append(p)
            kept.append(tree)
        if kept:self.items['Fir']=kept

    def bake(self):
        if self.id==10:
            from quarry import fit_sleeves
            fit_sleeves(self.g,self.tubes,self.items["Throat"])
        if self.id in FROST:self.winter_forest()
        if self.fly:
            from encounters import clear_flights
            clear_flights(self.key,self.items)
        if self.id in OCEAN:
            from encounters import dive_sites,survey_sites
            self.items["Nautilus"]=list(survey_sites(self.key))
            for name,pose in dive_sites(self.key):
                self.items[name]=[pose]
        info={key:len(rows) for key,rows in self.items.items()}
        head=dict(table=info,size=self.dims,step=self.spacing,origin=self.corner.tolist(),
                  water=self.fluid,tubes=self.tubes)
        header=json.dumps(head,separators=(',',':')).encode()
        geom=np.vstack([np.array(t) for t in self.items.values()])
        path=DEST/(self.key+'.scape')
        path.write_bytes(b'WRS2'+struct.pack('<I',len(header))+header+geom.astype('<f4').tobytes()+self.terrain.astype('<f4').tobytes())
        assert np.isfinite(geom).all() and np.isfinite(self.terrain).all()
        print(self.key,len(geom),'instances',len(info),'models',len(self.tubes),'tunnels',path.stat().st_size,flush=True)

if __name__=='__main__':
    import sys
    for i in range(len(KEYS)):
        if len(sys.argv)>1 and KEYS[i] not in sys.argv[1:]: continue
        Scenery(i).bake()
