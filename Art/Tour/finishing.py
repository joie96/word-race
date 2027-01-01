"""Dress a completed tour survey. World units in metres, Y up, local -Z forward.

The art pass runs after layout, with a separate random stream. It must not move
a sign, alter a route or change the positions of encounters. Hard clearances for
the resulting meshes are checked by clearance_tour.py in Blender.
"""
from functools import lru_cache
import json
import random
import struct
from math import sin, cos, pi, tau
import numpy as np
from plan import HERE, UP, unit, norm

DIRECTIONS={}
for line in (HERE/'districts.txt').read_text(encoding='utf8').splitlines():
    if not line or line.startswith('#'):continue
    key,*places,colour=line.split()
    assert len(places)==4 and key not in DIRECTIONS
    DIRECTIONS[key]=places,colour


def yaw(a):
    return np.array([[cos(a),0.,sin(a)],[0.,1.,0.],[-sin(a),0.,cos(a)]])


def basis(f,u=UP):
    a=unit(np.cross(f,u))
    return np.stack((a,unit(u),unit(np.cross(a,u))))


def flat(f):
    return unit(f*[1.,0.,1.])


def pose(p,a,scale=1.):
    return np.vstack((a*np.asarray(scale).reshape(-1,1),p))


def offset(m,xyz,scale=1.,angle=0.):
    return pose(m[3]+np.asarray(xyz)@m[:3],yaw(angle)@m[:3],scale)


# Local poses of the CC0 pipework, shared across all industrial themes.
BYPASS=[('BypassFrame',0.,0.,0.,1.),('Feeder',-1.84,0.,.86,.73),('Feeder',-.63,0.,.86,.73),
        ('Header',-1.23,2.52,.86,.63),('BentFeed',.67,-.95,.87,.69),
        ('CheckValve',-1.84,-.63,1.02,.92),('CageLight',1.77,.25,.52,.73)]
PUMPS=[('CoolingRack',0.,0.,0.,1.)]+[('CoolantDrum',x,0.,1.22,.91) for x in (-1.53,0.,1.53)]


@lru_cache(maxsize=1)
def roof_gardens():
    """Recover the working rooftop sockets from the classic sea arches.
    The existing coral colonies have been fitted to the actual CC0 meshes,
    including clearance for aerials and the upper deck of the Archive.
    Express the bases in the local space of each building. No absolute
    race positions, random guesses about roof heights or independent yaw.
    """
    folder=HERE.parents[1]/'Game/assets/Scenery'
    def read(path,table):
        raw=path.read_bytes()
        off=8+struct.unpack_from('<I',raw,4)[0]
        groups=json.loads(raw[8:off])[table]
        result={}
        for name,value in groups.items():
            n=value if table=='table' else value[0]
            if name in ('Archive','Exchange','Tangles','ChimneySponge'):
                result[name]=np.frombuffer(raw,offset=off,dtype='<f4',count=12*n).reshape(n,4,3).astype(float)
            off+=48*n
        return result
    plants=read(folder/'Detail/sc2.decor','models')
    sites={}
    for tag,hosts in read(folder/'sc2.scape','table').items():
        if tag not in ('Archive','Exchange'):continue
        samples=sites[tag]=[]
        for m in hosts:
            inv=np.linalg.inv(m[:3])
            bed=[]
            for kind in ('Tangles','ChimneySponge'):
                plants_here=plants[kind]
                local=(plants_here[:,3]-m[3])@inv
                for a,p in zip(plants_here,local):
                    if abs(p[0])<12.52 and abs(p[2])<10.63 and 73.<p[1]<80.2:
                        bed.append((kind,pose(p,a[:3]@inv)))
            if len(bed)==3:samples.append(bed)
        assert samples,tag
    return sites


class Dressing:
    def __init__(self,s):
        self.s=s
        self.r=random.Random(s.route.seed+928347)
        self.family=s.family
        self.id=s.id
        self.number=s.route.number
        self.plan,self.palette=DIRECTIONS[s.key]
        self.parts=[s.items,*s.extra]
        self.reserved=list(s.bands)+[s.g.first.xyz[0]]
        if self.family=='c':
            # A larger hall can replace the thin light frames within it.
            gates=[m[3] for m in self.anchors('Gantry')]
            self.reserved=[p for p in self.reserved if not any(norm(p-a)<.1 for a in gates)]
        self.yards=[]
        self.length=s.g.length
        self.widths=np.concatenate([e.width[::3] for e in s.g.links])
        self.widths=np.r_[self.widths,np.full(len(s.keep)-len(self.widths),12.)]
        self.margin=np.maximum(15.,self.widths+4.)
        self.regions=[]
        self.aisles=[]
        self.plates=[]
        # Check alternate roads and extended wall lanes in plan, including
        # lower ones. A footing must never split the roadway below it.
        self.x=s.keep[:,0]
        self.z=s.keep[:,2]

    def anchors(self,name):
        return [v.reshape(4,3) for group in self.parts for v in group.get(name,())]

    def store(self,name,m):
        s=self.s
        if ('Collection',name) in s.properties:rows=s.extra[1]
        elif (s.kit,name) in s.properties or ('Tour',name) in s.properties:rows=s.extra[0]
        else:
            assert name in s.mesh.shapes or name=='Ferns',(s.key,name)
            rows=s.items
        rows.setdefault(name,[]).append(m.ravel() if rows is s.items else m)
        return m

    def add(self,name,p,a,scale=1.):
        return self.store(name,pose(p,a,scale))

    def fit(self,name,m,xyz=(0.,0.,0.),scale=1.,angle=0.):
        return self.store(name,offset(m,xyz,scale,angle))

    def machine(self,m,parts=BYPASS):
        for name,x,h,z,scale in parts:self.fit(name,m,(x,h,z),scale)

    def room(self,p,r=0.,block=True):
        if self.s.special_dive:
            x,z,width=self.s.occupied[0]
            if (p[0]-x)**2+(p[2]-z)**2<(r+width)**2:return False
        if np.any((self.x-p[0])**2+(self.z-p[2])**2<(self.margin+r)**2):return False
        if block:
            for x,z,w in self.yards:
                if (p[0]-x)**2+(p[2]-z)**2<(.88*r+w)**2:return False
        return True

    def vacant(self,p,r):
        return not any((p[0]-x)**2+(p[2]-z)**2<(r+w*.78)**2 for x,z,w in self.s.occupied)

    def reserve(self,p,r):
        self.yards.append((p[0],p[2],r))

    def window(self,d):
        # The opening must fit the first view even on the longer courses.
        return min(3,int(max(0.,d/self.length+.058)*4.))

    def theme(self,d):
        return self.plan[self.window(d)]

    def build(self):
        self.crossings()
        self.signatures()
        self.blocks()
        self.verge()
        self.fittings()
        from works import assemble
        assemble(self)
        assert len(self.regions)==4,(self.s.key,self.regions)

    # A bridge can be in a banked corner. A long hall needs a straighter
    # centre line. Check each swept deck within its footprint, not just
    # the distance from the local sample to the track centre.
    def span(self,d,name,depth,halfwidth,lift=0.,scale=1.,height=1.,length=1.,seek=190):
        s=self.s
        for dx in [0]+[k*j for k in range(13,seek,13) for j in (1,-1)]:
            v=(d+dx)%self.length
            if min(v,self.length-v)<max(68.,depth+35.):continue
            e,i=s.point(v)
            if e.air or e.wall or e.ramp[i]>.01 or min(e.rails[i])<.98 or e.up[i,1]<.87:continue
            if s.rb.special.get(e.id) in ('q','upper','below','b','B') or s.covered(e,i,int(depth+9)):continue
            k=max(3,round((depth+6.)*(e.count-1)/e.length))
            if i<k or i+k>=e.count or e.rails[i-k:i+k+1].min()<.98 or e.ramp[i-k:i+k+1].max()>.01:continue
            p=e.xyz[i]
            if any(norm(b-p)<depth+32. for b in self.reserved):continue
            raw=basis(e.forward[i],e.up[i])
            local=(e.xyz[i-k:i+k+1]-p)@raw.T
            if abs(local[:,0]).max()>1.33 or abs(local[:,1]).max()>.78:continue
            if (e.up[i-k:i+k+1]@e.up[i]).min()<.993:continue
            turns=(s.keep-p)@raw.T
            envelope=(abs(turns[:,2])<depth+12.)&(abs(turns[:,0])<halfwidth+16.)
            if np.any(envelope&((abs(turns[:,0])>4.)|(abs(turns[:,1])>3.))):continue
            m=self.add(name,p+raw[1]*lift,raw,(max(1.,(e.width[i]+1.)/10.84)*scale,height,length))
            self.reserved.append(p)
            self.aisles.append((name,round(v)))
            return m
        return None

    def crossings(self):
        # The visual rhythm follows the destination in the next sector.
        spec={
            'turbines':('Portico',18,37),'airport':('Portico',15,35,0.,1.,1.,.80),
            'harbour':('Portico',14,34,0.,1.,.95,.72),
            'terminal':('SkyDock',12,77,1.1,1.04,1.12,1.05),
            'relay':('SkyDock',11,76,1.,1.02,1.08),'orbit':('PrismGate',15,25,0.,1.08,1.13),
            'reactor':('PrismGate',15,25,0.,1.08,1.13),
            'lift':('CableGate',23,20,0.,1.06,1.05),'observatory':('CableGate',23,18,0.,1.05),
            'mill':('CableGate',23,18,0.,1.04,1.01),
            'palace':('SunGate',10,38,0.,1.05,1.06),
            'avenue':('RoyalVault' if self.id==8 else 'CrimsonSpan',8,23,0.,1.08,1.1),
            'statues':('Abydos',11,26,0.,1.1,1.08),'pylons':('SunCourt',14,64,0.,1.1,1.12),
            'orchard':('ShalePort',11,26,0.,1.08,1.04),'vines':('FigArch',17,44,0.,1.14,1.07),
            'canopy':('ShalePort',11,26,0.,1.08,1.04),'roots':('FigArch',17,46,0.,1.14,1.04),
            'testbay':('LabHall',24,19,0.,1.11,1.05),'conductors':('LabHall',23,20,0.,1.10,1.11,.94),
            'kiln':('Refinery',10,21,12.,1.08,1.05),'foundry':('Adit',9,20,0.,1.1,1.07),
            'vents':('QuarryPortal',7,25,0.,1.06,1.04),'quarry':('QuarryPortal',7,25,0.,1.06,1.09),
            'rapids':('Sluice',12,35,0.,1.12,1.14),'ravine':('Trestle',7,28,0.,1.05,1.02),
            'lanterns':('SkyYoke',12,27,0.,1.02),
        }
        for j,theme in enumerate(self.plan):
            if theme not in spec:continue
            d=177.+self.length*.233*j
            if j:d+=self.r.uniform(-87,95)
            m=self.span(d,*spec[theme])
            if m is None:continue
            if theme=='turbines':
                for side in (-1,1):
                    q=offset(m,(side*37.,4.,-.5),1.22)
                    self.store('Vent',q)
                    self.store('Blades',q)
            if theme in ('quarry','vents','rapids'):
                self.fit('Skull',m,(0.,13.97,2.77),.74)
            if theme=='terminal' and self.id==2:
                self.fit('SolarBays',m)
            if theme in ('lift','mill'):
                # Sparse crossings of the electric haul line.
                self.span(d+115.,'RavinePipe',6,63,29.,1.,1.,1.,seek=100)
        if self.family=='c':
            # Small gantries are spaced along straights. Remove the ones
            # already inside or just against a covered laboratory bay.
            s=self.s
            halls=self.anchors('LabHall')
            if halls:
                for k,group in [('Gantry',s.items),('TimingArch',s.extra[0])]:
                    keep=[v for v in group.get(k,()) if all(norm(v.reshape(4,3)[3]-m[3])>30. for m in halls)]
                    if keep:group[k]=keep
            for e in s.g.links:
                if e.action!='ramp':continue
                j=e.count-2
                if s.covered(e,j) or min(e.rails[j])<.92 or e.width[j]<7.:continue
                # Model origin is the crown of the beam. The uprights are
                # plumb even at the 27 degree launch lip. A road frame
                # here would sink the entire crossbar into the ramp.
                a=basis(flat(e.forward[j]))
                p=e.xyz[j]+UP*17.6
                close=(s.keep-p)@a.T
                # A truss foot under a takeoff needs real clearance all
                # the way down. Avoid another branch alongside or below.
                outer=(abs(close[:,0])>4.)|(close[:,1]<-36.)
                if np.any(outer&(abs(close[:,0])<37.)&(abs(close[:,2])<20.)):continue
                self.add('TestLaunch',p,a,(max(1.05,e.width[j]/10.),1.,1.))

    # A row returns centres facing oncoming traffic at a sequence of places
    # chosen in the driving frame. It can turn with a bend, unlike a straight
    # array, and it stops before other roads, flight paths and wall rides.
    def row(self,d,side,count,pitch,distance,radius,clear=True,air=False):
        for j in range(count):
            v=(d+(j-(count-1)*.5)*pitch)%self.length
            q,f,e,i=self.s.roadside(v,side*distance)
            if (e.air or e.wall or e.up[i,1]<.82 or e.ramp[i]>.03 or self.s.covered(e,i,10)) and not air:continue
            if not self.room(q,radius) or (clear and not self.vacant(q,.76*radius)):continue
            self.reserve(q,radius)
            outward=unit(np.cross(f,UP))*side
            a=basis(unit(outward+f*.42))
            yield j,q,f,a

    def blocks(self):
        for n,theme in enumerate(self.plan):
            # Align the first location with the first open stretch. The
            # others follow the three signature sights, with room in front.
            d=208. if n==0 else self.s.heroes[n-1][1]+91.
            if n==1:d=max(d,self.length*.29)
            if n==2:d=max(d,self.length*.523)
            if n==3:d=min(d,self.length*.88)
            if n==0 and self.family=='u':
                # The last few seconds of the sea crossing need a long view.
                d=137.
            side=(-1)**(n+self.number)
            self.regions.append((theme,round(d%self.length)))
            if self.family=='w':self.sky(theme,d,side)
            elif self.family=='o':self.spaceport(theme,d,side)
            elif self.family=='u':self.colony(theme,d,side)
            elif self.family=='s':self.temple(theme,d,side)
            elif self.family=='e':self.glacier(theme,d,side)
            elif self.family=='j':self.botany(theme,d,side)
            elif self.family=='v':self.mountains(theme,d,side)
            else:self.lab(theme,d,side)

    def sky(self,theme,d,side):
        if theme=='turbines':
            for j,q,f,a in self.row(d,side,5,39.,46.,16.,False):
                a=basis(unit(.98*a[2]*-1.+.52*f))
                m=self.add('Vent',q+UP*(3.+j*3.86),a,.88+j*.024)
                self.store('Blades',m)
                self.fit('Needle',m,(0.,-37.,0.),(.64,.46,.64))
        if theme=='airport':
            for j,q,f,a in self.row(d,side,3,68.,63.,30.):
                self.add('Control' if j==1 else 'Harbour',q-UP*3.,a,.87)
            for j,q,f,a in self.row(d,-side,3,41.,31.,10.,False):
                m=self.add('Heliport',q-UP*(3.+j*2.),basis(f),.68)
                self.fit('Shuttle' if j==1 else 'SkySurvey',m,(0.,4.7,0.),.72)
        if theme in ('harbour','sails'):
            for j,q,f,a in self.row(d,side,4,50.,52.,21.):
                self.add('Marina' if theme=='harbour' else 'Dockside',q-UP*(2.+j),a,.70)
                self.add('YellowCab',q+UP*(23.+j*5.),basis(-f),1.06)
            for j,q,f,a in self.row(d+89.,-side,2,117.,101.,43.):
                self.add('WindFerry',q+UP*(35.-j*43.),basis(f),1.13)
        if theme=='terraces':
            for j,q,f,a in self.row(d,-side,4,54.,46.,21.):
                self.add('Needle',q+UP*(7.-j*3.),a,1.04)
                self.add('FireKite',q+UP*77.,basis(-f),1.)
        # The foreground beds are mounted on their own flying islands.
        for j,q,f,a in self.row(d+18.,side if theme=='terraces' else -side,5,36.,35.,14.,False):
            if theme not in ('terraces','sails') and j%2==0:continue
            self.island(q-UP*(4.4+j%3*2.),a,.86+.084*(j%3),j)

    def island(self,p,a,size,j):
        m=self.add('GardenIsland',p,a,size)
        # Sugar maples and a continuous heliconia border are already
        # mounted to its animated sockets by Specimens in the renderer.
        if j%2:self.fit('YellowCab',m,(8.,5.3,-4.),.48,1.93)

    def spaceport(self,theme,d,side):
        if theme in ('garden','orbit','terminal'):
            for sign in (-1,1):
                for j,q,f,a in self.row(d+31.*sign,sign,9 if theme=='garden' else 5,22.,28.,10.,False):
                    self.flowerbed(q,f,a,j,theme=='garden')
        if theme in ('relay','reactor','terminal'):
            for j,q,f,a in self.row(d,side,4,31.,34.,12.,False):
                m=self.add('Repeater',q+UP*(10.+6.*sin(j)),a,1.1)
                if j%2==0:self.fit('Scout',m,(0.,8.21,0.),1.82)
                if j==3:self.fit('Repeater',m,(0.,-15.,0.),.72)
            for j,q,f,a in self.row(d+75.,-side,3,74.,68.,30.):
                if theme=='reactor':self.add('Collector',q+UP*(-16.+j*6.),a,.78)
                elif j%2==1:self.add('Dome',q+UP*8.,a,1.05)
                else:self.add('Dish',q-UP*4.,a,.97)
        if theme=='orbit':
            for j,q,f,a in self.row(d+145.,side,3,87.,87.,36.):
                self.add('Halo',q+UP*27.,basis(f),.82)
        if theme=='garden':
            for j,q,f,a in self.row(d+57.,side,3,55.,62.,22.,False):
                m=self.add('Planter',q-UP*24.,basis(f),1.89)
                self.fit('Bush',m,(0.,3.,1.),1.42,.78*j)
                self.fit('HighKapok' if j==1 else 'HighAlbizia',m,(1.,.1,0.),.455,1.76*j)

    def flowerbed(self,q,f,a,j,lush):
        r=self.r
        up=unit(UP+.089*a[2])
        size=r.uniform(.87,1.15)
        m=self.add('Planter',q-UP*size*r.uniform(9.4,15.3),basis(f+.25*a[2],up),size)
        self.fit('Bush',m,(0.,1.4,0.),1.62,1.95*j)
        flower=('Starvine','Orchid','Trumpet','OrchidSpray','Trumpet')[(j+self.number)%5]
        self.fit(flower,m,(1.,.68,.7),r.uniform(.82,1.04) if lush else .79,1.99*j)
        self.fit('SolarLily' if j%3==0 else 'CometLily',m,(-3.27,.64,-.71),.72,2.31*j)

    def fittings(self):
        # The socket transforms below refer to the Blender models, not
        # hand-picked world coordinates from the classic tracks.
        s=self.s
        k=self.family
        if k=='w':
            for src,dst in [('Control','Stormwatch'),('Vent','Nacelle'),('Portico','PortalIntake')]:
                for m in self.anchors(src):self.fit(dst,m)
            for i,m in enumerate(self.anchors('Harbour')):
                if i%4==3:continue
                self.fit('ArrivalDeck',m,(0.,3.84,13.))
                if i%2:self.fit('YellowCab',m,(0.,8.62,29.),1.11,pi*.22)
            for i,m in enumerate(self.anchors('Needle')):
                if i%4!=2:self.fit('SunTerrace',m,(0.,4.73,0.))
            existing=[m[3] for m in self.anchors('RingHotel')]
            for j,m in enumerate(self.anchors('Skimmer')):
                if j%3==1 and all(norm(m[3]-p)>26. for p in existing):self.fit('RingHotel',m)
            for m in self.anchors('Marina'):
                for sign in (-1,1):
                    self.fit('Sunshade',m,(sign*19.42,16.22,7.))
                    self.fit('Sunshade',m,(sign*21.37,16.22,-7.33),.71)
            for j,m in enumerate(self.anchors('Portico')):
                if j==0:self.fit('GantryLift',m,(0.,11.62,5.),(1.04,.52,.81))
                for sign in (-1,1):
                    self.machine(offset(m,(sign*14.77,3.98,7.1),.86,sign*pi*.5))
        elif k=='o':
            for src,dst in [('Wheel','DockingPods'),('Halo','HabitationRing'),('Dome','PearlHull'),
                            ('LockRing','IrisPetals'),('SkyDock','HarbourLock'),('Dish','Wideband'),
                            ('Collector','MagnetCage')]:
                for m in self.anchors(src):self.fit(dst,m)
            for j,m in enumerate(self.anchors('Planter')):
                self.fit('PetalBasket',m)
                t=.43+j*2.39
                self.fit(['LaceLeaf','PrayerPlant','SpearFern'][j%3],m,
                         (5.43*cos(t),1.76,-5.43*sin(t)),1.28,t-pi*.5)
        elif k=='j':self.jungle_fittings()
        elif k=='v':self.mountain_fittings()
        elif k=='u':self.tide_fittings()
        elif k=='s':self.desert_fittings()
        elif k=='e':self.ice_fittings()
        else:self.core_fittings()
        self.galleries()

    def galleries(self):
        s=self.s
        for owner,lo,hi,mode in s.tubes:
            if mode not in (2,7,12,13):continue
            e=s.g.links[owner]
            stride=(e.count-1)/e.length
            for j,d in enumerate(np.arange(13.,(hi-lo)/stride-6.,27. if mode==2 else 36.)):
                i=round(lo+d*stride)
                for side in (-1,1):
                    m=pose(e.xyz[i],basis(e.forward[i],e.up[i]))
                    if mode==2:width=15.27
                    elif mode==7:width=15.34
                    else:width=(21.6 if mode==12 else 14.8)*cos(pi/8.)-.11
                    if mode!=7 and (j+side)%3==0:
                        self.machine(offset(m,(side*width,1.51,0.),.78,side*pi*.5))
                    else:self.fit('CageLight',m,(side*width,2.38,0.),1.18,side*pi*.5)

    def verge(self):
        # Dress the optional roads as well. The same side may be used for
        # a short stretch of verge, then leave several seconds of open sky.
        s=self.s
        k=self.family
        r=self.r
        for e in s.g.links:
            if e.air or e.wall or s.rb.special.get(e.id)=='q':continue
            length=e.length
            spacing={'w':119.,'o':99.,'u':111.,'j':55.,'e':86.,'s':112.,'v':85.,'c':104.}[k]
            lead=21.+r.uniform(0.,spacing*.37)
            side=(-1)**(e.id+self.number)
            for n,x in enumerate(np.arange(lead,length-19.,spacing)):
                i=round(x*(e.count-1)/length)
                if min(e.rails[i])<.98 or e.ramp[i]>.01 or s.covered(e,i,8) or e.up[i,1]<.77:continue
                p=e.xyz[i]
                f=flat(e.forward[i])
                turn=(e.forward[min(i+28,e.count-1)]-e.forward[max(i-7,0)])@e.right[i]
                if abs(turn)>.29:side=-1 if turn>0 else 1
                elif r.random()<.54:side=-side
                theme=self.theme(e.start+x/length*(e.end-e.start))
                for sign in (side,-side):
                    outward=unit(np.cross(f,UP))*sign
                    limit={'w':15.,'o':11.,'s':9.,'j':9.,'u':14.,'v':10.,'e':10.,'c':10.}[k]
                    q=p+outward*(limit+r.uniform(16.1,22.))
                    if not self.room(q,limit) or not self.vacant(q,limit*.7):continue
                    a=basis(unit(outward+.53*f))
                    if k=='o':
                        if theme=='garden' or (n%3==0 and self.number%2):
                            self.flowerbed(q,f,a,n,False)
                        elif n%3==1:self.add('Repeater',q+UP*r.uniform(-3.,14.),a,.91)
                        else:
                            m=self.add('TrackingBase',q-UP*9.,a,.87)
                            self.fit('Scout',m,(0.,5.3,0.),1.9)
                    elif k=='w':
                        if theme=='sails' or n%3==1:self.add('Shuttle',q+UP*r.uniform(2.,24.),basis(f*sign),.74)
                        elif n%3==0:self.island(q-UP*r.uniform(6.,17.),a,.86,n)
                        else:self.add('YellowCab',q+UP*r.uniform(2.,17.),basis(-f),1.12)
                    else:self.slope(k,theme,p,q,f,a,n)
                    self.reserve(q,limit)
                    break

    @staticmethod
    @lru_cache(maxsize=24)
    def roof(mesh,key):
        """Barycentric coordinates of the upper skin. All shelves stand upright."""
        v,f=mesh.geometry(key)
        tri=v[f].astype(float)
        a,b,c=tri.transpose(1,0,2)
        u=b-a
        w=c-a
        det=u[:,0]*w[:,2]-w[:,0]*u[:,2]
        useful=(abs(det)>1.e-9)&(tri[:,:,1].max(axis=1)>.32)
        return a[useful],u[useful],w[useful],1./det[useful]

    def ledge(self,q,top,radius,depth,a,name):
        """Ground the base on both terrain LODs, then plant on the actual
        triangles of the rock. A scaled copy of a summit is not a flat disk.
        """
        s=self.s
        floor=s.floor(q)
        y=min(floor-4.,top-12.)
        p=q.copy()
        p[1]=y
        m=pose(p,a,(radius,top-y,depth))
        s.rock.attach([m],s.mesh.geometry(name)[0])
        self.store(name,m)
        A,U,V,W=self.roof(s.mesh,name)

        def spot(x=0.,z=0.):
            dx=x-A[:,0]
            dz=z-A[:,2]
            u=(dx*V[:,2]-dz*V[:,0])*W
            v=(dz*U[:,0]-dx*U[:,2])*W
            mask=(u>=0.)&(v>=0.)&(u+v<=1.00001)
            if not np.any(mask):
                if x or z:return spot(x*.46,z*.46) if x*x+z*z>.001 else spot()
                return m[3]+m[1]*.846
            h=np.max(A[mask,1]+U[mask,1]*u[mask]+V[mask,1]*v[mask])
            hit=m[3]+np.array([x,h,z])@m[:3]
            hit[1]=max(s.floor(hit),hit[1])
            return hit
        return spot

    def shelf(self,q,f,k,style,n,level=None):
        """An exposed formation near the deck, with localized groundcover."""
        s=self.s
        r=self.r
        if level is None:level=q[1]-r.uniform(4.5,11.)
        height=level-s.floor(q)
        if height>142. or height<-15.:return
        if k=='u' and (level>s.fluid-29. or height>90.):return
        if k in ('v','e','j') and level<s.fluid+2.:return
        kind=r.choice({
            'u':['Basalt','Ridge','Crag'],'e':['Shelf','Crust','Iceberg'],'s':['Plateau','Stack','Tor'],
            'j':['Crag','Stack','Ridge'],'v':['Ridge','Crag','Stack'],'c':['Butte','Stack','Butte']}[k])
        a=basis(f)
        wide=r.uniform(5.5,8.)
        deep=r.uniform(7.,10.4)
        if k=='s':
            # The close-up Tor replacement is a cluster of narrow spires.
            # A planted ledge needs a continuous cap and a load-bearing foot,
            # especially where the oasis is fifty metres below the ramp.
            if kind=='Tor':kind='Plateau' if n%2 else 'Stack'
            radius=min(10.2,max(0.,height)*.178)
            wide=max(wide,radius)
            deep=max(deep,radius)
        hit=self.ledge(q,level,wide,deep,a,kind)
        def plant(name,x,z,scale,stem=.36,spin=None):
            p=hit(x,z)
            if k=='u' and p[1]>s.fluid-27.:return
            return self.add(name,p-UP*stem*scale,yaw(tau*r.random() if spin is None else spin)@a,scale)
        if k=='u':
            growing=style in ('shoal','shelf','ruins')
            if growing:
                plant('FanCoral' if n%2 else 'Reef',-.05,.08,r.uniform(.79,1.18),.94,.37 if n%2 else -.86)
                plant('Tangles',.03,-.33,.7,.95)
            else:
                plant('ChimneySponge',.08,.04,r.uniform(.99,1.5),1.01)
                plant('Reef',-.14,.22,.71,.54)
            plant('Conch',.29,-.09,1.25,.134)
            if n%3==1:plant('ReefPlinth',-.06,.04,.65,.79)
        elif k=='e':
            if style=='floes' or n%4==0:
                plant('Serac',0.,.03,r.uniform(.61,.86),.91)
                plant('Moraine',-.15,.37,.79,1.08)
            else:
                plant('AlpineFir',0.,0.,r.uniform(.71,1.21),1.01)
                plant('Spruce',-.23,.22,r.uniform(.72,1.41),.75)
                plant('Winterberry',.27,-.11,r.uniform(.79,1.07),.74)
        elif k=='s':
            plant('Sandstone',.09,.14,1.37,1.13)
            plant('NileAgave',-.19,-.24,.92,.35)
            if style=='oasis' or n%3==1:
                plant('Palm' if style=='oasis' else 'QuiverTree',-.1,.03,r.uniform(.91,1.24),.83)
            else:plant('FallenGate',.04,-.31,.84,.69)
        elif k=='j':
            plant('WetBank',0.,0.,.83,.85)
            if style in ('blossom','falls'):
                plant(('Bromeliad','FlameLily','Orchid','ShellGinger')[n%4],-.07,.01,.95,.89)
            elif style in ('orchard','canopy'):
                plant('TreeFern' if n%3 else 'Banana',.12,-.14,.91,.83)
            else:plant('Sisal' if n%2 else 'Palm',.11,.03,.87,.64)
            plant('ShellGinger' if n%3==1 else 'FlameGinger',.01,.31,1.27,.65)
            plant(r.choice(['LaceLeaf','PrayerPlant','SpearFern','RoundLeaf']),-.21,-.19,1.92,.48)
            if n%2:plant('MossStone',-.36,.13,1.37,.64)
            if n%3==0:plant('SplitLeaf',.1,-.38,1.16,.83)
        elif self.id==5:
            plant('RedMaple' if n%3==1 else 'StonePine',0.,.1,r.uniform(.83,1.09),.66)
            plant('CloudShrub',-.07,.22,1.34,.72)
            plant('SilverReeds' if n%2 else 'CurledFern',-.32,-.13,1.18,.66)
            plant('CapeGold' if n%3 else 'LaceLeaf',.19,-.23,1.11,.39)
        elif self.id==10:
            plant('BasaltOrgan',.05,.05,.68,1.25)
            plant('SlagPool',-.1,-.06,.59,.65)
            plant('Scree',-.1,.25,3.8,.33)
        else:
            plant('Boulder',-.06,.11,4.52,.38)
            plant('Scree',-.13,-.31,5.,.28)
            if style=='cliffs':plant('ShaleSteps',.0,.07,.63,2.)

    def slope(self,k,theme,p,q,f,a,n):
        s=self.s
        if k=='c' and theme!='cliffs' and n%2==0:
            self.add('PilotStack',q-UP*self.r.uniform(16.,30.),a,1.05)
        elif k=='u' and q[1]>s.fluid-22.:
            q[1]=s.fluid
            if n%3!=1:self.add('Buoy',q,a,1.27)
        elif k=='v' and n%3==1:
            self.add('Retort',q-UP*4.8,a,.91)
        elif k=='s' and n%3==2:
            q[1]=min(q[1]-4.,s.floor(q)+6.)
            self.add('Lotus',q,a,1.19)
        else:self.shelf(q,f,k,theme,n)

    # A quiet surface, illuminated marine terminal, then patches of reef
    # growing on elevated rock and the roofs of the drowned city. The only
    # wildlife is the single encounter already selected by the base survey.
    def colony(self,theme,d,side):
        s=self.s
        sea=s.fluid
        if d<165.:
            first=s.g.first
            p=first.xyz[0]
            f=flat(first.forward[0])
            wet=p[1]<sea
            length=80. if wet else 58.
            q=p+f*(12. if self.number==4 else -7.)
            m=self.add('Transit' if wet else 'LockHouse',q,basis(f),
                       (max(1.02,(first.width[0]+1.7)/10.86),1.05,{4:.82,6:.86}.get(self.number,1.)))
            for sign in (-1,1):
                self.fit('WetLock' if wet else 'DryLock',m,(0.,0.,sign*length),1.,pi if sign>0 else 0.)
            if not wet:
                for j,q,f,a in self.row(186.,-side,4,43.,41.,16.,True,True):
                    q[1]=sea
                    self.add('Lifeboat' if j==2 else 'Buoy',q,basis(f),1.38 if j==2 else 1.65)
                for j,q,f,a in self.row(255.,side,3,111.,112.,53.,True,True):
                    q[1]=sea
                    m=self.add('Derrick' if j%2==0 else 'SeaFort',q,a,.92)
                    if j%2==0:self.fit('RigRadio',m)
                d=.29*self.length
        if theme in ('marina','locks','ruins','vault','rig'):
            for j,q,f,a in self.row(d,side,4,66.,56.,26.,True,True):
                if q[1]>sea-55.:continue
                q[1]=min(q[1]-38.+j*6.,sea-92.)
                if theme in ('ruins','marina','locks'):
                    self.add('Archive' if j%2 else 'Exchange',q,a,.87)
                else:self.add('Inlet',q,a,.83)
            # One large piloted craft at depth makes the scale legible.
            if not self.anchors('Nautilus'):
                for j,q,f,a in self.row(d+129.,-side,3,69.,61.,21.,True,True):
                    q[1]=min(q[1]+24.,sea-29.)
                    if q[1]<s.floor(q)+21.:continue
                    self.add('Nautilus',q,basis(-f),1.34)
                    break
        for sign in (-1,1):
            n=7 if theme in ('shoal','shelf','chimneys') else 4
            for j,q,f,a in self.row(d-23.*sign,sign,n,27.,31.,12.,False):
                self.shelf(q,f,'u',theme,j,q[1]-5.4-5.8*sin(j*.91+sign))

    def tide_fittings(self):
        for m in self.anchors('Inlet'):self.fit('IntakeSpine',m)
        for tag,groups in roof_gardens().items():
            for j,m in enumerate(self.anchors(tag)):
                for name,local in groups[(self.number+j)%len(groups)]:
                    a=pose(local[3]@m[:3]+m[3],local[:3]@m[:3])
                    if a[3,1]+17.*norm(a[1])<self.s.fluid-1.6:
                        self.store(name,a)

    def temple(self,theme,d,side):
        s=self.s
        for sign in (-1,1):
            if theme=='oasis':
                for j,q,f,a in self.row(d+18.*sign,sign,6,26.,29.,10.,False):
                    self.shelf(q,f,'s',theme,j,q[1]-6.-4.7*sin(j*1.25+sign))
                for j,q,f,a in self.row(d+113.,sign,3,60.,53.,17.):
                    q[1]=s.floor(q)-1.4
                    self.add('Guardian' if j==1 else 'Lotus',q,a,1.3)
                continue
            if theme=='statues':
                for j,q,f,a in self.row(d,sign,4,41.,38.,16.,False):
                    q[1]=s.floor(q)-1.3
                    self.add('Guardian' if j%2==1 else 'Jackal',q,a,.96)
            if theme in ('avenue','pylons','palace'):
                for j,q,f,a in self.row(d,sign,9,13.,21.5,5.,False):
                    if any(norm(q-m[:3])<17. for m in self.reserved):continue
                    # Vertical faces, oriented along the local tangent instead
                    # of cutting through the inside of a bend.
                    q[1]=min(s.floor(q)+35.,q[1]-2.9+1.6*sin(.76*j))
                    if j%4==1 or (j%2 and theme=='avenue'):
                        name='Obelisk' if theme=='avenue' and j%4==1 else 'Lotus'
                        q[1]=min(q[1],s.floor(q)+8.)
                        self.add(name,q,basis(f),.88 if name=='Obelisk' else 1.17)
                    else:self.add('Rampart',q,basis(f*sign),1.23)
            if theme=='palace':
                for j,q,f,a in self.row(d+44.,sign,4,53.,53.,24.):
                    q[1]=min(s.floor(q)+22.,q[1]-5.)
                    self.add('Hypostyle',q,a,1.24)
            if theme=='pylons':
                for j,q,f,a in self.row(d,sign,3,71.,71.,18.):
                    q[1]=min(s.floor(q)+12.,q[1]-15.)
                    self.add('Heliostat',q,a,.45+.09*j)

    def desert_fittings(self):
        r=self.r
        for m in self.anchors('SunGate'):
            self.fit('Daybreak' if self.id==8 else 'NightBeetle',m,(0.,18.55,5.73))
            if self.id==11:self.fit('RoyalSilk',m)
        for m in self.anchors('Lotus'):
            if r.random()<.77:self.fit('LotusBud',m,(0.,23.71,0.))
        fitted={tuple(m[3]) for m in self.anchors('Electrum')}
        for m in self.anchors('Obelisk'):
            if tuple(m[3]) not in fitted:self.fit('Electrum',m)
        for j,m in enumerate(self.anchors('Rampart')):
            if j%3!=2:self.fit('Sundial',m)
        for m in self.anchors('Hypostyle'):
            if r.random()<.68:self.fit('RedFan',m,(0.,34.13,0.),1.32)
        for m in self.anchors('SunCourt'):self.fit('SunSilk',m)

    def truss(self,p,a,width):
        h=p[1]-self.s.floor(p)+5.
        if h<2.:return
        count=max(1,int(np.ceil(h/max(27.,width*34.))))
        for j in range(count):
            self.add('Truss',p-UP*(h*j/count),a,(width,h/(25.*count),width))

    def piers(self):
        """A tower on an upper terrace can be seen from several levels.
        Continue the existing foot to the *local* ravine floor. Avoid
        stretching the whole casting, pipes and beacons included.
        """
        if self.s.fly:return
        # Model-space foot centre and collar radius, not the height
        # or width of the assembly (the crane hangs off its right arm).
        for name,x,y,radius in (
                ('PilotStack',0.,-68.,4.7),('Retort',0.,-138.,4.5),
                ('Geofarm',0.,-50.,11.9),('LabIntake',0.,-102.,10.1),
                ('QuarryCrane',37.,-113.,3.4),('GearBlock',0.,-38.,11.)):
            for m in self.anchors(name):
                p=m[3]+x*m[0]+y*m[1]
                r=radius*norm(m[0])
                floor=self.s.floor(p)
                if p[1]<floor-1.6:continue
                # The base remains planted where the terrain is sampled
                # at a larger step. Leave other decks below unobstructed.
                base=floor-6.-.55*r
                top=p+UP*2.35
                lane=self.s.keep
                close=(self.x-p[0])**2+(self.z-p[2])**2<(self.margin+r+1.)**2
                if np.any(close&(lane[:,1]>base-17.)&(lane[:,1]<top[1]+11.)):
                    raise ValueError((self.s.key,name,'pier over a road',p))
                if name=='GearBlock':
                    self.truss(top,unit(m[:3]),r/5.)
                else:
                    self.add('Column',top,yaw(0.),(r/2.93,top[1]-base,r/2.93))

    def glacier(self,theme,d,side):
        s=self.s
        if theme in ('observatory','mill'):
            for j,q,f,a in self.row(d,side,4,63.,54.,28.):
                q[1]=max(s.floor(q)+14.,q[1]-9.+8.*sin(j))
                if (theme=='observatory')==(j%2==0):
                    q[1]+=11.
                    self.add('Dome',q,a,.83)
                    self.truss(q-UP*18.,a,1.61)
                else:self.add('Mill',q,a,.91)
        if theme in ('lift','floes') or (theme=='observatory' and self.id==13):
            self.cableway(d+60.)
        for sign in (-1,1):
            for j,q,f,a in self.row(d+sign*34.,sign,5,28.,31.,12.,False):
                self.shelf(q,f,'e',theme,j,q[1]-5.1-7.*sin(j*1.35+sign))

    def cableway(self,d):
        # The suspended cabin runs on a 232 m span at runtime. Check the
        # endpoints, highest intersecting course and the full travel envelope.
        s=self.s
        for distance in [d,d+98.,d-84.,d+218.,d-189.]:
            p,f,e,i=s.roadside(distance,0.)
            if s.covered(e,i) or e.air:continue
            u=np.cross(f,UP)
            for theta in (.27,-.63,.88,-.14):
                axis=f*sin(theta)+u*cos(theta)
                a=basis(axis)
                towers=[p+axis*y for y in (-116.,116.)]
                if not all(self.room(x,11.) for x in towers):continue
                region=(s.keep-p)@a.T
                cross=s.keep[(abs(region[:,2])<144.)&(abs(region[:,0])<36.)]
                ground=max(s.floor(p+axis*t) for t in np.linspace(-116,116,29))
                h=max(cross[:,1].max()+36.,ground+24.)
                if h>p[1]+116.:continue
                q=p.copy()
                q[1]=h
                self.add('Cableway',q,a)
                for side in (-1,1):
                    end=q+axis*(116.*side)+UP*10.
                    self.add('CableSaddle',end,a)
                    self.truss(end-UP*8.,a,1.03)
                    self.add('Lift',q+a[0]*(7.84*side),basis(axis*side),.681)
                    self.reserve(end,10.)
                return

    def ice_fittings(self):
        for parent,part in [('Dome','DomeBase'),('Mill','MillVent'),('Petro','Compressor'),
                            ('CableGate','WinchPair')]:
            for m in self.anchors(parent):self.fit(part,m)
        for m in self.anchors('Auger'):
            drive=self.fit('DriveHouse',m,(0.,0.,20.38))
            a=basis(-m[2])
            p=drive[3]-m[1]*6.37
            if self.room(p,5.,False):self.truss(p,a,.91*norm(m[0]))
        for m in self.anchors('Escort'):self.fit('LifterJets',m)

    def botany(self,theme,d,side):
        s=self.s
        r=self.r
        if theme in ('orchard','canopy'):
            # Elevated work platforms with a continuous row of root baskets.
            for j,q,f,a in self.row(d,side,4,52.,44.,21.,True):
                if j%2:self.add('CanopyTower',q-UP*22.,a,.86)
                else:self.add('Geofarm',q-UP*23.,a,.68)
        if theme=='falls':
            for j,q,f,a in self.row(d,side,3,68.,61.,29.,True):
                q[1]=max(s.floor(q)-2.,q[1]-43.)
                self.add('Stack',q-a[2]*8.-UP*52.,(basis(f)),(27.,101.,26.))
                self.add('Cataract',q,a,1.08)
        for sign in (-1,1):
            # Soil modules have their +X axis away from the track. The
            # roots and their support therefore share the bank's own frame.
            for j,q,f,a in self.row(d+sign*38.,sign,8,18.,23.4,6.,False):
                if abs(q[1]-s.floor(q))>85.:continue
                # Loam reaches 5.7 m into the verge but up to 21 m behind
                # the planter. Test that asymmetric footprint also against
                # the other side of a fork and any lower wall lanes.
                axis=basis(f*sign)
                local=(s.keep-q)@axis.T
                across=np.maximum(0.,abs(local[:,0]-7.6)-13.5)
                along=np.maximum(0.,abs(local[:,2])-11.7)
                if np.any(across*across+along*along<(self.widths+1.6)**2):continue
                q[1]-=r.uniform(1.7,3.8)
                m=self.add('Loam',q,axis,(1.,1.,.80))
                self.fit(('WingRoot','LoopRoot','ForkRoot')[(j+self.number)%3],m)
                self.fit('Sisal' if j%3==1 else 'Calathea',m,(1.,-.66,2.4),.83,r.random()*tau)
                self.fit('MossStone',m,(2.21,-.39,-1.47),1.31,r.random()*tau)
                self.fit('PrayerPlant' if j%2 else 'SpearFern',m,(-.63,-.44,-2.),1.56,r.random()*tau)
                plant={'blossom':['FlameLily','ShellGinger','OrchidSpray','FlameGinger'],
                       'canopy':['TreeFern','Acacia','SplitLeaf','Sisal'],
                       'orchard':['Banana','TreeFern','FlameLily','Sisal'],
                       'vines':['Palm','Starvine','Bromeliad','FlameGinger'],
                       'roots':['TreeFern','SplitLeaf','ShellGinger','Sisal'],
                       'falls':['Bromeliad','TreeFern','RockLily','OrchidSpray']}[theme][j%4]
                # The flower faces are on +Z. One side uses a reversed
                # planter so both rows can present oblique front views.
                angle=(0. if sign>0 else pi)+sign*.54+r.uniform(-.36,.36)
                if plant=='OrchidSpray':
                    plant='Orchid' if sign>0 else 'Starvine'
                    angle+=.18
                self.fit(plant,m,(2.3,-.48,-.4),1.11,angle)
                if j%4==0:self.fit('HighAlbizia',m,(7.3,-3.6,.77),.74,j*.78)
            if theme in ('vines','roots','falls'):
                for j,q,f,a in self.row(d-76.,sign,3,69.,53.,29.):
                    self.add('Strangler',q-UP*17.,a,.93)
                    self.add('Raincrown',q-UP*17.,a,.93)
            if theme in ('canopy','orchard'):
                for j,q,f,a in self.row(d+148.,sign,3,21.,26.,9.,False):
                    m=self.add('Planter',q-UP*r.uniform(4.44,6.),basis(f),1.23)
                    self.fit('GrowBed',m)
                    self.fit('FlameGinger' if j%2 else 'FlameLily',m,(0.,2.52,0.),.91,j*1.83)
                    self.fit('LaceLeaf',m,(3.,1.98,-.4),1.04,-.3)

    def jungle_fittings(self):
        for parent,part in [('FigArch','FigGarden'),('CanopyTower','RainCollector'),
                            ('ShalePort','PodGate')]:
            for m in self.anchors(parent):self.fit(part,m)
        for m in self.anchors('Strangler'):
            for j in range(3):
                t=(j+self.number*.18)*tau/3.
                a=offset(m,(0.,24.+7.*j,0.),1.,t)
                self.fit('Liana',a,(0.,1.,9.2),1.36)
                self.fit('RockLily',a,(0.,-3.,8.37),1.09)
                self.fit('BracketFungus',a,(0.,-5.,8.72),.93)

    def mountains(self,theme,d,side):
        s=self.s
        if theme in ('lanterns','ravine','rapids'):
            for j in range(4 if theme=='lanterns' else 2):
                m=self.span(d-117.+66.*j,'Lampion',4,22,14.4,1.08,1.02,1.,seek=54)
                if m is not None:self.store('Post',m)
        if theme in ('lanterns','rapids'):
            for j,q,f,a in self.row(d,side,4,36.,43.,17.):
                self.add('Retort',q-UP*3.,a,1.18)
            if theme=='rapids':
                for j,q,f,a in self.row(d+63.,-side,3,69.,59.,27.):
                    q[1]-=42.
                    self.add('Stack',q-a[2]*7.-UP*52.,basis(f),(25.,105.,24.))
                    self.add('Cataract',q,a,.92)
        if theme in ('quarry','foundry','kiln','vents'):
            for j,q,f,a in self.row(d,side,5,39.,39.,17.,False):
                self.add('Retort',q-UP*(18. if j%2 else 4.),a,1.18)
            for j,q,f,a in self.row(d-13.,-side,3,87.,87.,36.):
                if theme in ('kiln','foundry'):
                    self.add('Radiator',q-UP*20.,a,(.34,.42,.34))
                else:self.add('QuarryCrane',q+UP*7.,basis(f),.68)
        for sign in (-1,1):
            for j,q,f,a in self.row(d+32.*sign,sign,6,25.,30.,11.,False):
                self.shelf(q,f,'v',theme,j,q[1]-5.8-4.1*sin(j*1.14+sign))

    def mountain_fittings(self):
        for parent,part in [('Adit','AditWinch'),('Refinery','FurnaceSeal'),
                            ('Lampion','LanternLine'),('QuarryPortal','HaulPortal')]:
            for m in self.anchors(parent):self.fit(part,m)
        for j,m in enumerate(self.anchors('Adit')):
            self.fit('GantryLift',m,(0.,20.53,0.),(1.04,1.08,1.))
            for side in (-1,1):
                self.machine(offset(m,(side*13.85,9.3,.24),.83,side*pi*.5))

    def lab(self,theme,d,side):
        for sign in (-1,1):
            if theme in ('intake','testbay','conductors'):
                for j,q,f,a in self.row(d+27.*sign,sign,5,32.,35.,14.,False):
                    if theme!='conductors' and j%2:
                        self.add('LabIntake',q-UP*3.6,a,.90)
                    else:
                        m=self.add('PilotStack',q-UP*(13.+9.*sin(j*.8)),a,.87)
                        self.fit('CageLight',m,(0.,18.,5.1),1.96)
                for j,q,f,a in self.row(d+64.,sign,3,73.,78.,29.,True):
                    m=self.add('Exchanger',q-UP*9.,a,1.07)
                    self.fit('CoolerFins',m)
            if theme=='cliffs' or sign!=side:
                for j,q,f,a in self.row(d-34.*sign,sign,5,33.,35.,16.,False):
                    q[1]=self.s.floor(q)-3.
                    self.add('ShaleSteps',q,a,(.95,1.12+.47*sin(j+sign),.84))

    def core_fittings(self):
        for m in self.anchors('Vault'):
            for side in range(4):
                wall=offset(m,(0.,0.,0.),1.,side*pi*.5)
                for name,points in [
                     ('Inductor',[(-25.,-6.),(22.,14.),(7.,-45.)]),
                     ('ElbowManifold',[(-49.,-16.),(-10.,10.),(1.,-12.),(43.,-20.),(40.,27.)]),
                     ('HeatExchanger',[(-31.,23.),(23.,-17.),(-24.,-39.),(15.,44.)])]:
                    for x,y in points:self.fit(name,wall,(x,y,60.87),1.14 if name=='Inductor' else 1.)
        for m in self.anchors('LabIntake'):self.fit('VortexCap',m,(0.,7.82,0.))
        for m in self.anchors('TestLaunch'):self.fit('JumpClamps',m)
        # Keep the gantry itself visible. One timing light each side in
        # place of another uninterrupted run of full illuminated arches.
        for j,m in enumerate(self.anchors('Gantry')):
            if j%3!=1:continue
            local=(self.s.keep-m[3])@m[:3].T
            # Next to a fork the light box may fit even where the wider
            # racing clock would extend into the other shoulder.
            near=(abs(local[:,2])<16.)&(abs(local[:,1])<17.)&(abs(local[:,0])<29.)
            if not np.any(near&(abs(local[:,0])>4.)):self.fit('TimingArch',m)
        for m in self.anchors('LabHall'):
            for side in (-1,1):
                front=unit(np.array([-side,-.539,0.]))
                up=unit(np.array([-.539*side,1.,0.]))
                normal=np.stack([np.cross(up,front),up,front])@m[:3]
                for z in (-16.,0.,16.):
                    q=m[3]+np.array([11.83*side,4.407,z])@m[:3]
                    if z:self.machine(pose(q,normal,.77))
                    else:self.add('CageLight',q,normal,1.38)
        for j,m in enumerate(self.anchors('Exchanger')):
            if j%2==1:continue
            for sign in (-1,1):
                face=offset(m,(0.,0.,0.),1.,pi*.25*sign)
                self.machine(offset(face,(0.,6.,19.37),1.29),PUMPS)

    def signatures(self):
        # A few authored silhouettes are more useful than repeating an
        # attraction at every bend. One early, one at the middle landmark
        # and a last one on the return. Skip any screened or crowded plot.
        s=self.s
        k=self.family
        name,extent,y={
            'w':('FlightLounge',15.,-2.),'o':('Orrery',22.,11.),
            'e':('LiftHouse',15.,1.),'s':('SolarFalcon',22.,10.),
            'j':('SeedVault',14.,-4.),'u':('Bathyscope',13.,4.),
            'v':('Firebox',13.,-2.),'c':('InductionTower',8.,-6.)
        }[k]
        peaks=[211.+(self.number*17)%47,self.length*.34,self.length*.576,self.length*.853]
        if k=='u' and self.id==7:
            # There is no moving animal on the surface. The two sides of
            # the dive have navigational markers at different distances.
            for j in range(3):
                for side in ((-1)**(j+self.number+1),(-1)**(j+self.number)):
                    q,f,e,i=s.roadside(177.+78.*j,side*(36.+7.*j))
                    q[1]=s.fluid
                    if not self.room(q,13.) or not self.vacant(q,11.):continue
                    self.add('TidalFork',q,basis(f),1.03+.13*(j%2))
                    self.reserve(q,12.)
                    break
            peaks[0]=min(.23*self.length,734.)
        for j,target in enumerate(peaks):
            scale=[1.11,1.26,.91,1.15][j]
            radius=extent*scale
            for index in range(26):
                v=target+(index//2)*(-1)**(index//2)*26.
                side=(-1)**(j+index+self.number)
                dist=radius+22.+9.*(j%2)+4.*(index//8)
                q,f,e,i=s.roadside(v,side*dist)
                if e.air or e.wall or s.covered(e,i,19) or e.up[i,1]<.81:continue
                if not self.room(q,radius) or not self.vacant(q,radius):continue
                if any(norm(b-q)<radius+24. for b in self.reserved):continue
                q[1]+=y*scale
                if s.key=='u04':
                    # The bay's laboratory sits midway up the shallow shelf.
                    # Place it under the surface even along the raised viaduct.
                    q[1]=min(q[1],s.fluid-29.)
                if not s.fly:
                    ground=s.floor(q)
                    if ground>q[1]-3.2 or q[1]-ground>scale*114.:continue
                if k=='u' and q[1]>s.fluid-21.:continue
                a=basis(unit(np.cross(f,UP)*side+f*.79))
                anchor=self.add(name,q,a,scale)
                self.reserve(q,radius)
                self.plates.append((name,round(v%self.length)))
                if k=='j':
                    self.fit('Bush',anchor,(0.,.04,-.83),1.56)
                    self.fit('TreeFern',anchor,(.37,-.34,-2.),.81,.49)
                    for n in range(6):
                        t=tau*n/6.
                        flower=['FlameLily','ShellGinger','FlameGinger','SplitLeaf','PrayerPlant','Bromeliad'][n]
                        self.fit(flower,anchor,(6.8*cos(t),.13,6.8*sin(t)),.95,t)
                break
        assert self.plates,(s.key,'no safe signature plot')
