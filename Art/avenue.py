"""Surveyed monuments and two different starting halls in the desert."""
import numpy as np
from roads import UP,unit,norm

# Horizontal positions of the 15 stone reliefs. Those around the outside
# of the S curves are higher so they face the inverted track.
MASKS=[
    (10.,56.,.59,.81,0.), (66.,-4.,-.69,.72,0.),(-32.,-4.,.48,-.88,0.),
    (10.,-43.,-.71,.7,0.),(-65.,-76.,.88,.47,0.),(8.,-87.,-.81,-.59,0.),
    (-24.,-126.,.72,.69,0.),(-74.,-29.,.83,-.56,12.),
    (57.,-45.,-.71,.7,12.),(89.,-129.,-.91,.46,12.),(134.,-161.,-.8,.6,12.),
    (-189.,-59.,.73,.69,12.),(-244.,-25.,.92,-.42,12.),
    (158.,-27.,-.71,.7,12.),(211.,-59.,-.78,.61,12.)
]

def gates(s):
    first=s.g.links[0]
    dunes=s.id==8
    forward=np.array([-.5,0.,-.866025404]) if dunes else np.array([0.,0.,-1.])
    # Straight trusses run through the virtual timing line at d=0.
    entry=-108 if dunes else -120
    last=42 if dunes else 72
    for j in range(entry,last,12):
        s.add("RoyalVault" if dunes else "CrimsonSpan",first.xyz[0]+forward*(j+6),1.,forward)
    if not dunes:
        necropolis(s)
        for x,z,u,v,h in MASKS:
            outward=unit(np.array([u,0.,v]))
            anchor=np.array([x,h,z])-outward*7.61
            s.add("Pharaoh",anchor,1.,-outward)
            s.occupied.append([anchor[0],anchor[2],17.3])
        s.at(681.,"Abydos",scale=(.964,.86,.81),level=True)
        return
    for x,y,z,u,v,h in [(331,15.8,500,.881,-.49,1.22),(-476.5,36.73,-808.,-.981,-.18,.674)]:
        s.add("Jackal",np.array([x,y,z]),h,-unit(np.array([u,0.,v])))
        s.occupied.append([x,z,13.*h])
    canal(s)
    s.at(357.1,"SunCourt",offset=(.35,.04,0.),scale=(1.136,1.,1.),level=True)
    for s0,side in [(157.,-1.),(175.,-1.),(193.,-1.),(211.,-1.),(229.,-1.),
                    (248.,-1.),(267.,-1.),(286.,-1.),(305.,-1.),(324.,-1.),
                    (168.,1.),(187.,1.),(206.,1.),(225.,1.),(244.,1.),(263.,1.),(282.,1.),(301.,1.),(320.,1.)]:
        w=20.56 if side<0 else 31.
        s.at(s0,"SunWall",offset=(side*w,0.,0.),scale=(1.,1.02 if side<0 else 1.28,1.14),level=True)

def tidy(s):
    # Clear the sightlines between the two mirrored roads. Only the stone
    # faces and the drops of the overhead guide rail should frame each bend.
    def keep(name,p):
        x,y,z=p[-3:]
        if s.id==11:
            for link in (9,25):
                origin,f,r=run_frame(s,link)
                local=p[-3:]-origin
                t=local@f
                dx=local@r
                if link==25 and -72.<t<488. and abs(dx)<(143. if 97.<t<338. else 87.):return False
                if link==9:
                    if -78.<t<235. and abs(dx)<117. and name not in ("Rampart","Heliostat"):return False
                    if 77.<t<229. and abs(dx)<32. and name=="Rampart" and y<22.:return False
                    if 211.<t<538. and abs(dx)<92. and name not in ("Rampart","Heliostat"):return False
            if -204.<z<116. and -100.<x<105.:return False
            if 114.<z<338. and abs(x)<25.:return False
        else:
            axis=s.g.links[6].xyz
            f=unit((axis[-1]-axis[0])*[1.,0.,1.])
            v=p[-3:]-axis[0]
            t=v@f
            dx=v@np.cross(f,UP)
            if -67.<t<387. and abs(dx)<78.:return False
            if 382.<t<467. and -87.<dx<105. and y<61.:return False
            if (t-455.4)**2+(dx-43.4)**2<74.**2 and y>44.:return False
            local=np.array([x-264.,z-5.])
            d=local@np.array([-.5,-.866])
            if -116.<d<57. and abs(local@np.array([.866,-.5]))<26.:return False
            if -279.<z< -112. and 47.<x<217.:return False
        return True
    for name in ['Brace','Column','LightMast','SunGate','Guardian','Lotus','BillLeft','BillRight',
                 'Hypostyle','Obelisk','Palm','Truss','Butte','Plateau','Stack','Rampart','Boulder','Tor','Crag','Mesa']:
        if name not in s.items:continue
        group=[m for m in s.items[name] if keep(name,m)]
        if len(group):s.items[name]=group
        else:del s.items[name]


def canal(s):
    # All offsets use the same local datum as the two approach lanes.
    e=s.g.links[6]
    p=e.xyz[0]
    f=unit((e.xyz[-1]-p)*[1.,0.,1.])
    r=np.cross(f,UP)
    for k in (-1,1):
        for j,c in enumerate((-23.76,54.74,133.24,211.74)):
            kind=("SolarWall","SolarWall","SolarWallGold","SolarWallBlue")[j]
            s.add(kind,p+r*(k*37.7)+f*c,1.,-k*f)
            s.add('SolarSpur',p+r*(k*37.7)+f*(c+39.25),1.,-k*f)
        for t in (280.,351.):
            s.add("SolarQuay",p+r*(k*31.12)+f*t,1.,-k*f)
    for j in range(5):s.add("SolarBed",p+f*(28.53+j*78.5),1.,f)
    s.add("LockBridge",p+f*165.,1.,f)
    s.add("HorizonGate",p+f*391.2,1.,f)
    s.add("Pyramidion",p+f*391.2,1.,f)
    support=p+f*455.4+r*43.4+UP*58.87
    axis=unit(f*.966-r*.259)
    # The upper crossing is inverted all the way around the light well.
    s.add("SunCore",support,1.,axis,-UP)
    s.add("SunPlasma",support,1.,axis,-UP)
    for t in range(-48,435,35):
        q=p+f*t
        s.occupied.append([q[0],q[2],68. if t<340 else 91.])
    s.occupied.append([support[0],support[2],76.])


def run_frame(s,link):
    a=s.g.links[link].xyz
    f=unit((a[-1]-a[0])*[1.,0.,1.])
    return a[0],f,np.cross(f,UP)


def necropolis(s):
    # The upper deck passes directly over the four painted screens.
    p,f,r=run_frame(s,9)
    axis=s.g.links[13].xyz
    out=unit((axis[-1]-axis[0])*[1.,0.,1.])
    q=p+f*101.71+r*.06
    for name in ("GalleryScreen","GalleryTie"):
        s.add(name,q,1.,out)
    s.occupied.append([q[0],q[2],102.])
    p2,f2,r2=run_frame(s,25)
    q=p2+f2*230.43+r2*.28
    s.add("EyeVault",q,1.,f2)
    s.occupied.append([q[0],q[2],145.])

    def power(base,forward,right,nodes):
        points=[]
        for x,h,d in nodes:
            head=base+right*x+UP*h+forward*d
            s.add("SunMast",head,1.,forward)
            s.occupied.append([head[0],head[2],10.])
            points.append(head)
        for start,end in zip(points,points[1:]):
            dx=end-start
            count=max(1,int(round(norm(dx)/50.)))
            for index in range(count):
                q=start+dx*((index+.5)/count)
                up=unit(UP-unit(dx)*np.dot(unit(dx),UP))
                s.add("Conductors",q,(1.,1.,norm(dx)/count/49.81),dx,up)
    power(p,f,r,[(-42.,57.,-179.),(48.,48.,-45.),(-78.,61.,156.),(-101.,48.,389.),(133.,39.,532.)])
    power(p,f,r,[(119.,46.,-143.),(127.,54.,123.),(92.,39.,424.)])
    power(p2,f2,r2,[(-81.,43.,-86.),(74.,31.,6.),(122.,49.,187.),(155.,28.,353.),(51.,26.,462.)])


def dunes(s,terrain,limit,macro,rough):
    # Low, sweeping dunes on both straights. Keep the deeper ravine at
    # the loop entrance and preserve the original lane clearances.
    z,x=np.ogrid[:s.dims,:s.dims]
    x=x*s.spacing+s.corner[0]
    z=z*s.spacing+s.corner[1]
    for link,run in ((9,521.),(25,494.)):
        p,f,r=run_frame(s,link)
        a=(x-p[0])*r[0]+(z-p[2])*r[2]
        d=(x-p[0])*f[0]+(z-p[2])*f[2]
        m=np.hypot(a*.81,np.maximum(0.,np.maximum(-d,d-run)))
        fade=1.-np.clip((m-47.)/209.,0.,1.)
        bank=np.clip((abs(a)-68.)*.007,0.,1.)
        dune=np.sin(.032*a+.018*d+.89*macro)+.71*np.sin(.028*d-.04*a+1.26*macro)
        dune+=.32*np.sin(.062*a+.021*d+macro)
        y=-13.6+7.86*macro+(5.+16.63*bank)*dune+38.*bank+1.64*rough
        if link==25:y-=6.17*np.sin(.012*d)
        np.minimum(limit-1.,terrain+(y-terrain)*fade*fade*(3.-2.*fade),out=terrain)
