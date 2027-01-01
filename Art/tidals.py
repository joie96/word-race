"""Surface transfer stations, pressure hulls and the remains of the city."""
from worlds import (Model, v, O, X, Y, Z, rotate2, az, pi, tau, sin, cos, steel, white, black,
                    silver, bronze, gold, cyan, red, amber, led, pearl, window, lime, orange,
                    lightblue, teal, carbon, royal, canvas, cobalt, rock, foam, ash, sun)


def lock_house(warm):
    g=Model()
    main=orange if warm else lightblue
    outer=bronze if warm else steel
    top=24.1 if warm else 15.7
    span=58. if warm else 80.
    # Dry dock with a splayed roof and external maintenance gantries.
    g.block(-Z*6.,(44.6,span*2,4.),steel)
    g.block(Z*(top+1.),(42.,span*2,2.),outer)
    for k in (-1,1):
        across=X*k
        g.block(across*20.8+Z*(top*.5-1.6),(2.6,span*2,top+5.9),outer)
        g.beam(across*20.+Z*(top-6.)-Y*span,across*14.15+Z*top-Y*span,.47,steel)
        g.box(across*17.+Z*(top-3.),(across*3.-Z*3.),Y*span,(across+Z)*k*.4,main)
        g.box(across*16.7-Z*1.1,across*3.1+Z*4.2,Y*span,(Z*3.1-across*4.2)*(.18*k),outer)
        g.block(across*18.9+Z*1.3,(1.8,span*2,2.1),main)
        g.block(across*18.+Z*1.35,(.2,span*2,.45),amber if warm else red)
        g.block(across*11.7+Z*(top-.66),(1.,span*2,1.3),black)
        g.block(across*11.7+Z*(top-1.32),(.47,span*2,.07),amber if warm else cyan)
        for x in [16.,21.]:
            g.tube(across*x-Y*span+Z*(top+3.),across*x+Y*span+Z*(top+3.),1.27,silver,12)
        for i in range(-4,5):
            p=across*19.77+Y*i*span*.224
            g.block(p-Z*20.,(5.4,6.,39.),steel)
            for z in [3.,7.,13.,17.]:
                g.block(p-Z*z,(5.71,6.23,.54),silver if z<7 else orange)
        # Main viewing ports have rounded corners and a deep rubber gasket.
        spaces=4 if warm else 7
        pitch=2*span/spaces
        for i in range(spaces):
            y=(i+.5)*pitch-span
            p=Y*y+across*19.46+Z*(8.1 if warm else 5.62)
            height=4.37 if warm else 2.92
            for depth,cut,radius,m in [(0,1.27,0,main),(.29,1.01,.57,black),(.47,.99,.76,steel),(.53,.98,.89,foam if warm else window)]:
                w,h=pitch*.438-radius,height-radius
                pts=[(-w+cut,-h),(w-cut,-h),(w,-h+cut),(w,h-cut),(w-cut,h),(-w+cut,h),(-w,h-cut),(-w,-h+cut)]
                g.rings([[p+Y*x+Z*z-across*d for x,z in pts[::k]] for d in [depth+.193,depth-.193]],m)
            for j in [-1,0,1]:
                g.block(p+Y*j*pitch*.194-across*.8,(.1,.123,2*height-1.8),silver)
            g.block(p-across*.31-Z*(height+.35),(.55,pitch*.826,.28),amber if warm else cyan)
            for j in range(3):
                g.block(across*19.24+Y*y+Z*(top-8.37+j*.57),(.71,pitch*.834,.32),black)
            g.block(Y*y+Z*top,(12.71,pitch*.81,.82),steel)
            for b in (-1,1):
                g.block(across*6.2+Y*(y+b*pitch*.27)+Z*(top-.61),(1.6,2.5,.28),led)
    ribs=6 if warm else 10
    for j in range(ribs+1):
        y=j*2.*span/ribs-span
        edge=j in (0,ribs)
        roof=12.32 if edge else top-.6
        tint=pearl if edge else main
        g.block(Y*y+Z*roof,(37.,1.95,1.46),tint)
        if edge:
            g.block(Y*y+Z*((roof+top)*.5),(40.,2.,top-roof),steel)
            g.block(Y*y+Z*(roof+.25),(33.5,2.54,.48),white)
            g.block(Y*y+Z*(roof-.73),(19.,1.74,.35),led)
        for k in [-1,1]:
            x=17.87 if not edge else 16.8
            wall=Y*y+X*x*k
            g.block(wall+Z*roof*.5,(1.38,1.81,roof+4.81),tint)
            g.beam(wall+Z*(roof-5.3),wall-X*5.36*k+Z*roof,1.01,tint)
            g.block(wall-X*k*.7+Z*(roof*.5-1.),(.13,.25,roof-4.),amber if warm else led)
            g.beam(wall+Z*2.,wall-X*k*5.-Z*3.,.87,steel)
            g.block(Y*y+X*k*21.+Z*(top+3.1),(5.,1.55,3.8),steel)
    g.obj("LockHouse" if warm else "Transit")


def megastructures():
    # The thermocline reveals sunken offices, some tilted in the silt.
    for index,name in enumerate(["Archive","Exchange"]):
        g=Model()
        g.rounded(Z*(-55.),12.,10.4,129.,.61,carbon)
        g.rounded(Z*(-87.),16.1,12.41,117.,.6,steel)
        for k in [-1,1]:
            for l in [-1,1]:
                g.block(v(k*11.8,l*10.4,-61.),(1.21,.93,280.),silver)
                g.block(v(k*13.4,l*10.4,-87.),(.91,5.4,232.+8.*l),steel)
        for j in range(-14,18):
            h=j*4.24
            if h<29.:w,d=16.14,12.6
            else:w,d=12.2,10.55
            for k in (-1,1):
                gap=(h>53 and ((index+j)*k)%3==0)
                g.block(v(0,k*d,h),(w*2,.52,3.8),window if not gap else rock)
                g.block(v(k*w,0,h),(.55,d*2,3.8),window if not gap else black)
            g.block(Z*(h+1.94),(w*2+.91,d*2+.8,.53),steel)
            if j%5==2:g.block(Z*(h+1.98),(w*2+1.6,d*2+1.44,.65),pearl)
        g.rounded(Z*72.89,12.8,10.81,2.1,.81,steel)
        g.block(v(0.,2.,77.),(13.,6.5,5.),rock)
        if index:
            g.rounded(Z*81.6,6.,4.7,6.11,.26,steel)
            g.disc(Z*103.,Z,.41,34.,steel,9)
            g.ring(Z*87.3,4.14,.42,white,.7,12)
        else:
            for j in range(7):
                x=j*2.7-8.
                g.beam(v(x,-8.,75.),v(x-.44,-8.,81.+3.*sin(j*3.67)),.23,silver)
        g.obj(name)
    # Pair of belled air intakes, vent grilles, observation deck and torch.
    g=Model()
    g.lathe(O,[(-274,17.),(-51,16.),(-6,18.),(3,19.),(21,15.),(22,16.),(37.,16.),(42.,12.),(66.,11.),(71.,9.)],pearl,32)
    for h,r,w,m in [(1.,19.28,1.13,steel),(4.,19.26,.27,cyan),(14.,17.43,.34,steel),
                    (20.,16.8,1.22,orange),(25.,17.52,.53,silver),(29.,17.41,.63,teal),
                    (31.,17.21,.17,led),(37.,16.49,.63,steel),(49.,12.24,2.04,steel),
                    (56.,12.14,3.09,cobalt),(64.3,11.62,.26,cyan),(67.,11.,1.23,silver)]:
        g.ring(Z*h,r,.62,m,w*2.,32)
    for h in range(51,62,2):g.ring(Z*h,12.21,.63,black,.55,32)
    g.disc(Z*27.,Z,17.1,8.35,window,32)
    for j in range(24):
        d,t=rotate2(j*pi/12)
        g.beam(d*17.14+Z*23.,d*17.14+Z*31.,.17,silver)
        g.beam(d*18.81+Z*3.,d*15.46+Z*20.,.22,silver)
        g.box(d*17.32+Z*32.34,t*1.4,d*(-.41),Z*.184,cyan)
    g.lathe(O,[(70.,8.),(72.,8.),(76.,4.),(79.,4.),(81.,6.)],steel,24)
    g.ring(Z*80.,5.73,.71,amber,1.11,24)
    g.disc(Z*81.,Z,4.2,.37,sun,24)
    g.obj("Inlet")
    g=Model()
    for j in range(6):
        d=az(j*2.39)
        g.lathe(d*1.79,[(80.7,1.51),(85.,1.64),(93.+sin(j*4)*6.,.08)],sun,7)
    g.obj("Flare")
    g=Model()
    # Split casing and bolted clamps outside the transparent pressure hull.
    g.hoop(O,X,Z,15.72,.59,.63,orange,24)
    for k in [-1,1]:
        g.hoop(Y*k*.64,X,Z,15.71,.56,.11,bronze,24)
        g.hoop(Y*k*.754,X,Z,15.89,.31,.033,amber,24)
    for j in range(12):
        p=X*cos(j*pi/6)+Z*sin(j*pi/6)
        t=X*sin(j*pi/6)-Z*cos(j*pi/6)
        for k in (-1,1):
            g.box(p*15.6+Y*k*.84,t*.46,p*.36,Y*(-.19),steel)
            g.disc(p*15.57+Y*k*1.05,Y,.177,.14,silver,6)
    g.obj("Pressure")


def build():
    lock_house(True)
    lock_house(False)
    megastructures()
