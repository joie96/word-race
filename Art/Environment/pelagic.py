"""An oceanographic harbour in two different lights.

Abyss Run has white intake stacks and cobalt compression hoops. Submerged
City picks up sunset light on the sloping roofs and sea-green service doors.
All rigging lives on existing docks and collars, including alternate paths.
"""
from atelier import *
import tidal_lift
from habitat import Habitat
from setting import UP,unit,heading,angle


def tensioner(g,p,a,b,main):
    """Bolted shoe with a split pin and a recessed hexagonal socket."""
    w,h=(.63,1.58) if main else (.48,1.197)
    col=gunmetal if main else cobalt

    def pad(d,r,l,bevel,finish):
        corners=[(-r+bevel,-l),(r-bevel,-l),(r,-l+bevel),(r,l-bevel),
                 (r-bevel,l),(-r+bevel,l),(-r,l-bevel),(-r,-l+bevel)]
        g.plaque(p,a,b,[(v,u) for u,v in corners],2.*d,finish)
    pad(1.11,w+.083,h,.173,ink)
    pad(1.23,w,h-.04,.189,col)
    r=.424 if main else .311
    for side in (-1,1):
        centre=p+a*(side*(h*.73))
        g.box(centre-Y*1.249,a*.107,b*(.62*w),Y*.052,brass if main else gunmetal)
        g.box(centre-Y*1.308,a*.063,b*(.42*w),Y*.03,amber_lamp if main else silver)
        hinge=p+b*side*(w-.027)
        g.box(hinge-Y*.136,a*(h*.43),b*.068,Y*1.067,silver if main else blue)
    # Radial profile of the rubber boot, brass washer and socket head.
    g.spin(p,a,b,[(1.203,r*1.07),(1.274,r*1.26),(1.397,r*1.22),(1.43,r*1.13)],ink,12)
    g.hoop(p-Y*1.415,a,b,r*.963,r*.19,.074,gold if main else silver,16)
    g.spin(p,a,b,[(1.387,r*.79),(1.553,r*.81),(1.622,r*.672)],brass if main else silver,6)
    g.button(p-Y*1.626,a,b,r*.427,.057,ink,6)
    g.box(p-Y*1.666,b*(r*.242),a*(r*.071),Y*.028,brass)


def dockyard():
    # Keep both the cool and warm versions on the fittings of the original
    # gates. The visible sets of four latches also frame the water plunge.
    for deep,name in [(True,"DryLock"),(False,"WetLock")]:
        g=Cast()
        body,glint=(blue,amber_lamp) if deep else (teal,cyan_lamp)
        for k in (-1,1):
            a=X*k
            q=a*16.62
            g.plaque(q,a,Z,[(-1.9,-1.62),(1.6,-2.),(2.69,.06),(2.69,9.23),
                     (1.7,11.86),(-.21,11.93),(-1.9,9.81)],2.61,gunmetal)
            g.plaque(q-Y*1.71,a,Z,[(-1.51,-.71),(.75,-.53),(2.11,1.21),
                     (2.11,8.34),(.89,10.49),(-.93,9.71),(-1.51,7.26)],1.26,body)
            g.cable([q+a*2.7+Z*1.14,q+a*4.3+Z*1.14,q+a*5.2+Z*2.78,
                     q+a*5.2+Z*9.41,q+a*3.86+Z*11.74,q+a*1.84+Z*11.74],.561,silver,10)
            for i in range(3):
                p=q+Z*(1.413+i*3.48)-Y*2.62
                g.button(p,X,Z,1.63,.65,ivory,16)
                g.button(p-Y*.379,X,Z,1.31,.45,ink,16)
                g.hoop(p-Y*.68,X,Z,1.01,.131,.076,glint,18)
                g.button(p-Y*.853,X,Z,.49,.42,silver,8)
            p=q+Z*12.59
            g.beam(p,a*12.14+Z*14.61,.91,body)
            g.beam(p-Y*1.17,a*12.14-Y*1.17+Z*14.61,.31,silver)
            g.block(a*6.37+Z*14.17,(12.79,4.,1.949),porcelain)
            for i in range(6):
                g.box(a*(1.31+i*1.77)-Y*2.1+Z*14.1,a*.672,Z*.501+a*.191,Y*.147,body)
            for i in range(5):
                g.block(a*(.41+i*2.19)+Z*12.81,(1.86,3.8,.29),glint)
        g.finish(name,1)

    g=Cast()
    # Split the outer cladding into removable segments. Two arcs of lit
    # beading follow the original orange pressure seal.
    for i in range(6):
        t=i*tau/6
        a=X*cos(t)+Z*sin(t)
        b=-X*sin(t)+Z*cos(t)
        p=a*16.16
        # A painted segmented rail, with a second, finer copper seal.
        g.arc(O,X,Z,16.,17.27,t-.347,t+.347,1.294,gunmetal,12)
        g.arc(O,X,Z,16.91,17.42,t-.312,t+.312,1.763,porcelain,12)
        g.arc(-Y*.859,X,Z,16.71,16.91,t-.309,t+.309,.124,ink,12)
        g.arc(-Y*.919,X,Z,16.75,16.835,t-.309,t+.309,.082,brass,12)
        for k in (-1,1):
            t1,t2=sorted([t+.048*k,t+.389*k])
            g.arc(-Y*.866,X,Z,15.34,15.94,t1,t2,.181,brass,8)
            g.arc(-Y*.978,X,Z,15.44,15.81,t1,t2,.136,ink,8)
            g.arc(-Y*1.044,X,Z,15.516,15.739,t1,t2,.112,cyan_lamp,8)
            t1,t2=sorted([t+.074*k,t+.191*k])
            g.arc(-Y*.677,X,Z,16.19,16.61,t1,t2,.117,ink,6)
            for j in range(7):
                angle=t1+.0128+.015*j
                arm=X*cos(angle)+Z*sin(angle)
                cross=-X*sin(angle)+Z*cos(angle)
                g.box(arm*16.403-Y*.741,arm*.169+cross*.041,cross*.063,Y*.069,silver)
            angle=t+k*.238
            arm=X*cos(angle)+Z*sin(angle)
            cross=-X*sin(angle)+Z*cos(angle)
            tensioner(g,arm*16.456,arm,cross,False)
        tensioner(g,p,a,b,True)
    g.finish("SealClamp",1)

    g=Cast()
    for i in range(6):
        t=i*tau/6
        a,b=rotate2(t)
        g.plaque(O,a,Z,[(11.61,33.),(18.61,34.33),(19.31,36.98),(13.51,49.12),
                 (10.91,51.61)],2.37,gunmetal)
        g.box(a*16.261+Z*41.51,a*.361+Z*.193,b*1.41,Z*4.41-a*2.097,porcelain)
        g.box(a*16.75+Z*41.61,a*.176,b*.421,Z*3.89-a*1.85,cyan_lamp)
        p=a*13.94+Z*55.83
        g.box(p,a*1.418,b*1.68,Z*8.01,porcelain)
        for j in range(6):
            g.box(p+a*1.46+Z*(2.14*j-5.67),a*.22,b*1.41,Z*.613,glass if j%3 else blue)
        g.cable([a*13.+Z*64.67,a*16.+Z*61.41,a*16.+Z*50.21,a*20.52+Z*37.31,
                 a*20.53+Z*20.14,a*23.64+Z*13.21,a*26.11-Z*2.16,a*23.73-Z*13.],.76,silver,9)
        for j in [15.,18.,32.87,36.61]:
            g.button(a*(22.97 if j<21 else 20.48)+Z*j,X,Y,1.179,.84,gunmetal,10)
        g.plaque(O,a,Z,[(15.51,1.71),(24.,1.71),(25.7,3.26),(24.,6.32),
                  (18.35,19.1),(15.71,18.43)],4.49,gunmetal)
        g.box(a*22.48+Z*12.01,a*.724+Z*.281,b*1.89,Z*5.31-a*2.21,amber)
        for j in range(3):
            g.arc(Z*(41.+1.81*j),X,Y,12.51,13.61,t-.461,t+.461,.741,
                  cyan_lamp if j==0 else silver,7)
    for z,r,h,m in [(31.23,18.,.38,cobalt),(37.38,20.,.71,silver),
                    (48.31,14.,.79,cobalt),(63.4,14.,.69,silver),(65.,13.14,.28,cyan_lamp),
                    (67.,12.91,.73,ivory),(73.,8.26,.41,cobalt),(76.,6.46,.46,amber)]:
        g.ring(Z*z,r,.554,m,h,24)
    g.finish("IntakeSpine",2)

    # Roof-mounted hydrophone arrays. Their radial baffles sit directly on
    # the elliptical glass of the existing sunken Research observatories.
    g=Cast()
    for i in range(6):
        a,b=rotate2(tau*i/6.)
        g.cable([a*14.94+Z*30.,a*13.98+Z*34.7,a*9.88+Z*38.9,
                 a*4.38+Z*40.8,a*1.91+Z*41.],.36,porcelain,8)
        p=Z*32.52+a*15.46
        g.button(p,b,Z,1.84,1.21,gunmetal,14)
        g.button(p+a*.74,b,Z,1.44,.371,teal,14)
        g.hoop(p+a*1.04,b,Z,1.18,.136,.11,cyan_lamp,14)
        g.button(p+a*1.11,b,Z,.73,.31,glass,12)
        for k in (-1,1):
            g.beam(p+b*1.44*k,p+b*k*3.51+Z*6.,.24,amber)
            g.ellipsoid(p+b*k*3.51+Z*6.,(.42,.42,.49),white_lamp,7,4)
        g.cable([a*16.+Z*27.3,a*19.14+Z*16.61,a*16.1+Z*11.4,a*11.48+Z*8.67],.68,gunmetal,10)
        g.box(a*18.31+Z*17.98,b*2.41,a*.69,Z*2.38,teal)
        g.disc(a*19.15+Z*17.98,a,1.81,.61,silver,16)
        g.disc(a*19.61+Z*17.98,a,1.11,.41,amber_lamp,12)
    g.button(Z*40.56,X,Y,4.81,1.91,silver,16)
    g.swept(Z*41.,Z*47.,3.,1.41,blue,16)
    g.ring(Z*46.51,1.77,.31,amber_lamp,.51,16)
    g.ellipsoid(Z*47.6,(1.41,1.41,1.87),glass)
    g.finish("ListeningPost",2)

    g=Cast()
    # A cargo pallet and short-braced radar mast on the corner of each
    # export platform. Corrugations pick up the evening light at sea level.
    for idx,(x,y,z,paint) in enumerate([(4.,-1.,24.15,amber),(-3.6,-12.,24.15,blue),
                                       (-11.81,-12.,24.15,teal),(-8.,-12.,27.45,scarlet)]):
        p=v(x,y,z)
        g.rounded(p,3.89,1.73,1.59,.281,paint)
        for j in range(9):g.block(p+v(-3.41+j*.85,-1.73,0.),(.291,.25,2.77),paint)
        for j in (-1,1):
            g.block(p+X*j*3.73,(.28,3.53,3.28),silver)
            g.block(p+Z*j*1.49,(7.61,3.62,.21),gunmetal)
    q=v(-5.57,3.81,35.04)
    g.swept(q,q+Z*3.61,2.71,1.,cobalt,16)
    g.disc(q+Z*6.,Z,.41,6.,silver,10)
    p=q+Z*10.
    g.disc(p,Y,1.36,6.,gunmetal,14)
    for k in (-1,1):
        a=X*k
        g.beam(q+Z*4.34,p+a*7.61,.34,silver)
        g.box(p+a*4.61,a*4.36,Y*.58,Z*1.43,teal)
        for i in range(5):
            g.box(p+a*(1.81+i*1.61)-Y*.66,a*.594,Y*.156,Z*.861,
                  cyan_lamp if i%2 else porcelain)
        g.disc(p+a*8.61+Z*1.72,Z,.21,1.91,scarlet,8)
    g.finish("RigRadio",2)


def tube_reef(tubes,level):
    """Continuous exterior, rounded lips and a shaded hollow interior."""
    g=Cast()
    g.skin={}
    g.grain_chart=True
    count=(36,22,14,8)[level]
    # Profile distance is the growth coordinate around the recurved lip.
    profile=[Vector(q) for q in (
        (-.61,.62,0.),(.21,.60,.29),(.731,.89,.49),(.91,.982,.573),
        (.982,.978,.616),(1.,.876,.656),(.978,.754,.687),
        (.92,.695,.733),(.741,.56,.831),(.65,.12,.934))]
    if level==2:profile=[profile[i] for i in [0,1,2,4,5,7,8,9]]
    if level==3:profile=[profile[i] for i in [0,1,3,5,7,9]]
    sections=list(garden_curve(profile,(3,2,1,1)[level]))
    for i,(p,a,h,w) in enumerate(tubes):
        start=len(g.vertices)
        rows=[]
        for k,(z,r,s) in enumerate(sections):
            center=p+a*(z*z*1.51)+Z*z*h
            row=[]
            for j in range(count):
                theta=tau*j/count
                tilt=.089*sin(theta+i*2.83)+.051*cos(3.*theta+i)
                curl=.053*cos(4.*theta+i*.678)+.031*sin(7.*theta+z*2.7)
                displacement=w*r*(1.+curl*.73)
                row.append(center+az(theta)*displacement+Z*tilt*(r+.3))
                g.skin[start+k*count+j]=(j/count,s,1.)
            rows.append(row)
        g.rings(rows,purple,caps=False)
        # Close only the recessed bottom of the cup. A fan keeps the
        # UV seam inside the dark cavity, never across its outer wall.
        idx=len(g.vertices)
        g.skin[idx]=(.5,1.)
        g.vertices.append(sum(rows[-1],O.copy())/count-Z*.22)
        for j in range(count):
            g.face([idx-count+j,idx-count+(j+1)%count,idx],purple)
    g.finish("ChimneySponge"+("_Form"+str(level) if level else ""),0,shadow=False,angle=1.42)


def rock_reef(reefs,level):
    """Interpolate the same reef silhouette at each resolution."""
    g=Cast()
    for source in reefs:
        count=(4,2,2,1)[level]
        rings=[]
        for row in source:
            ring=[]
            # Duplicate the first and last control outside the closed turn.
            if count==1:ring=row
            else:
                points=[row[-1],*row,row[0],row[1]]
                ring=list(garden_curve(points,count))[count:-count-1]
            assert len(ring)==11*count
            rings.append(ring)
        divisions=(4,3,1,1)[level]
        cols=[list(garden_curve(path,divisions)) for path in zip(*rings)]
        g.rings([list(line) for line in zip(*cols)],basalt)
    g.finish("ReefPlinth"+("_Form"+str(level) if level else ""),1,mode=5,angle=1.12)


def garden():
    rng=random.Random(816)
    # Plane of a fan coral. Fork direction, age and thickness are correlated.
    # The tips have more of the warm cream colour visible at a distance.
    g=Cast()

    def sprig(p,r,turn,size,level):
        a=X*sin(turn)+Z*cos(turn)
        q=p+(a+Y*rng.uniform(-.234,.234))*size
        end=r*.72 if level>1 else r*.46
        g.swept(p,q,r,end,rose if level>1 else bud,6)
        g.ellipsoid(q,(end*1.17,)*3,reef if level else cream,6,3)
        if level==0:return
        for sign in (-1,1):
            t=.794*turn+sign*rng.uniform(.31,.761)
            sprig(q,end,t,size*rng.uniform(.76,.893),level-1)

    for turn in [-.98,.03,1.14]:
        sprig(Z*.11,.667,turn,3.98,4)
    g.ellipsoid(-Z*.76,(2.43,1.73,2.1),grape,9,5)
    g.finish("FanCoral",1,mode=1,shadow=False)

    tubes=[]
    for i in range(13):
        a,b=rotate2(i*2.39)
        p=a*sqrt(i)*1.21-Z*.89
        tubes.append((p,a,rng.uniform(3.1,7.23),rng.uniform(.867,1.31)))
    for level in range(4):tube_reef(tubes,level)

    g=Cast()
    for j in range(17):
        a,b=rotate2(j*2.39)
        p=a*sqrt(j)*1.1-Z*.76
        h=rng.uniform(7.21,17.4)
        width=rng.uniform(.46,1.21)
        rows=[]
        for i in range(13):
            f=i/12
            w=width*(.04+sin(pi*f)**.57)
            q=p+Z*h*f+a*(3.*f*f+sin(8.*f+.62*j)*f*1.7)
            rows.append([q-b*w,q+a*.432*w,q+b*w])
        g.sheet(rows,lambda i,k:celadon if i>9 else (kelp if j%2 else jade))
    g.finish("Tangles",1,mode=1,shadow=False)

    # Coral heads grow upwards out of the flat sandy floor. Rare stony
    # platforms near the glass also carry the younger soft growth.
    reefs=[]
    for j in range(7):
        a,b=rotate2(j*2.39)
        p=a*sqrt(j)*4.41
        h=rng.uniform(8.68,16.3)*(.98-.061*j)
        w=rng.uniform(3.49,6.21)
        rim=[az((i+rng.uniform(-.179,.179))*tau/11)*rng.uniform(.82,1.28) for i in range(11)]
        rows=[]
        for z,r in [(-14.,1.4),(.19*h,1.23),(.39*h,.71),(.68*h,.686),(.91*h,.85),(h,.69)]:
            rows.append([p+a*z*.166+u*w*r+Z*(z+u.x*.63+u.y*.21+rng.uniform(-.36,.36)) for u in rim])
        reefs.append(rows)
    for level in range(4):rock_reef(reefs,level)


def model():
    dockyard()
    garden()
    tidal_lift.model()


def place(s):
    tidal_lift.place(s)
    deep=s.key=="sc2"
    for m in s.anchors("LockHouse" if deep else "Transit"):
        for side in (-1,1):
            s.attach("DryLock" if deep else "WetLock",m,(0.,side*(58. if deep else 80.),0.),
                     turn=pi if side>0 else 0.)
    for system,part in (("Pressure","SealClamp"),("Inlet","IntakeSpine"),
                        ("Research","ListeningPost"),("Derrick","RigRadio")):
        for i,m in enumerate(s.anchors(system)):
            if part=="SealClamp" and i%3==1:continue
            s.attach(part,m)
    rng=s.rng
    env=Habitat(s,"Basalt Ridge Island")
    # Keep branches and reef tops submerged. Vary size predominantly
    # by depth and local exposure, not a regular distance along the route.
    for q,n,kind,p,m,w,d in env.verge(6.43,5.,83.):
        if q[1]>s.water-26. or q[1]<p[1]-137. or n[1]<.28:continue
        r=rng.uniform(.87,1.53)
        a=env.incline(n,rng.uniform(0.,tau),.47)
        if rng.random()<.37:
            s.put("ReefPlinth",q-UP*1.3,a,r,7.87*r)
        else:
            name=rng.choice(("Tangles","FanCoral","FanCoral","ChimneySponge"))
            s.put(name,q-UP*.39,a,r,3.8*r)

    # Sunken roofs and sloping window fronts of the old financial district.
    for group in ("Archive","Exchange"):
        for m in s.anchors(group):
            for i in range(3):
                x,y=rng.uniform(-7.,7.),rng.choice((-7.,6.))
                h=74.36 if i else (86. if group=="Exchange" else 74.4)
                if m[3,1]+h*np.linalg.norm(m[1])>s.water-12.:continue
                s.attach(rng.choice(("Tangles","ChimneySponge")),m,(x,y,h),rng.uniform(.62,1.14),rng.random()*tau)
