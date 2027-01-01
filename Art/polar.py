"""Cableway, lifting gear and foundations for highland installations."""
from worlds import *

def polar():
    # The origin sits at the lowest point of the two hauling cables.
    # Run time cabins follow this exact parabola in landscape.gd.
    g=Model()
    for side in (-1,1):
        for x,z,r,slot in ((0.,0.,.26,black),(.4,1.3,.118,steel),(-.4,1.3,.118,steel)):
            line=[v(7.84*side+x,y,10.*(y/116.)**2+z) for y in range(-116,117,4)]
            g.cable(line,r,slot,7)
        for j in range(-5,6):
            w=j*20.
            p=v(7.84*side,w,10.*(w/116.)**2)
            g.beam(p+v(-.54,0,1.3),p+v(.54,0,1.3),.12,silver)
            g.tube(p,p+Z*1.3,.11,steel)
    g.obj("Cableway")
    g=Model()
    g.taper(O,[(-10.,2.85,3.8),(-8.,3.92,4.87),(-6.,3.93,4.22),(-1.,1.41,2.4)],black)
    g.rounded(-Z*6.,4.18,4.6,.37,.57,orange)
    g.rounded(-Z*5.27,4.04,4.41,.148,.49,cyan)
    g.block((0,0,-1.62),(20.3,1.26,1.71),steel)
    for side in (-1,1):
        p=X*7.84*side
        g.beam(-Z*6.,p-Z*1.84,.49,silver)
        for y in (-2.41,0,2.41):
            g.disc(p+Y*y-Z*.71,X,.746,1.41,steel,16)
            g.disc(p+Y*y-Z*.71,X,.426,1.51,amber,12)
        for m in (-1,1):
            g.block(p+X*m*.72-Z*.76,(.14,6.99,1.46),silver)
        g.block(p+X*side*1.61+Z*1.26,(.24,2.2,5.86),orange)
        g.disc(p+X*side*1.61+Z*4.32,Z,.32,.71,red,9)
        for k in (-1,1):
            g.beam(p+Y*k*3.1-Z*.76,p+side*X*1.61+Z*2.7,.116,steel)
    g.obj("CableSaddle")
    # Stacked tower sections with longitudinal poles and diagonal tension rods.
    g=Model()
    for j in range(4):
        a,b=rotate2(j*pi/2.)
        for k in range(4):
            q=-Z*k*6.25
            p=q+3.36*a
            g.box(p,a*.32,b*3.92,Z*.257,silver)
            g.beam(p-b*3.41,p+b*3.41-Z*6.25,.134,steel)
            g.beam(p+b*3.41,p-b*3.41-Z*6.25,.127,steel)
        g.tube(3.43*(a+b),3.43*(a+b)-Z*25,.41,steel,10)
        g.box(a*3.68-Z*11.85,a*.29,b*.86,Z*1.8,orange)
    g.disc(-Z*12.5,Z,1.53,25,black,12)
    g.ring(-Z*11.85,4.84,.21,cyan,n=16)
    g.obj("Truss")
    g=Model()
    # Auger or saw bolted to a stationary cradle behind the rotating drive.
    g.rounded(O,5.84,2.23,6.14,1.16,steel)
    g.disc(O,Y,5.24,5.23,black,24)
    g.hoop(O,X,Z,4.15,.31,5.33,amber)
    g.hoop(-Y*2.51,X,Z,3.43,.23,.47,cyan)
    g.rounded(-Z*6.45,7.37,3.41,1.18,.63,orange)
    for m in (-1,1):
        g.beam(X*7.6*m-Z*6.,X*6.17*m+Z*5.,.53,silver)
        g.block((m*6.3,0,4.3),(1.72,2.07,5.4),black)
        g.block((m*6.3,0,7.3),(1.2,1.45,.64),red)
        g.block((m*6.3,0,3.5),(1.86,2.2,.23),amber)
        for i in range(-3,4):
            g.block((i*1.24,2.28*m,4.26),(.674,.37,2.23),silver)
    g.obj("DriveHouse")
    g=Model()
    # Colonnaded base below a glass geodesic dome.
    g.lathe(O,[(-27.,11.37),(-22.,9.2),(-21.,14.5),(-15.,16.8),(-9.,18.7),(-8.,17.2)],steel)
    g.lathe(-Z*14.,[(-2.87,16.58),(2.87,18.3)],window)
    for h,rad,m in ((-10.,18.6,white),(-11.,18.4,cyan),(-16.,17.3,silver),(-17.,17.,orange),(-22.,12.43,led)):
        g.ring(Z*h,rad,.33,m,n=40)
    for j in range(20):
        a=az(j*tau/20.)
        g.beam(a*18.6-Z*9.,a*16.-Z*19.,.22,silver)
        g.beam(a*16.-Z*19.,a*8.-Z*25.,.42,steel)
    g.obj("DomeBase")
    g=Model()
    for height,radius in ((-.09,1.),(-.31,.91),(-.72,.967),(-1.,1.11)):
        g.rounded(Z*height,radius,radius,.139,.11,ochre if height<-.5 else sand)
    for j in range(4):
        a,b=rotate2(j*pi*.5)
        g.box(a*.953-Z*.35,a*.017,b*.81,Z*.019,gold)
        for k in (-1,1):
            g.box(a*.96+b*.78*k-Z*.53,a*.041,b*.051,Z*.39,ochre)
    g.obj("Pedestal")
    g=Model()
    # Logging conveyors beneath full stacks of timber.
    g.block((0,0,-2.36),(13.,28.,1.58),black)
    for y in range(-12,13,3):
        g.disc(Y*y-Z*1.8,X,.49,12.,steel,10)
    for m in (-1,1):
        g.block((m*6.,0,-1.76),(1.,28.,1.79),orange)
        for j in range(-3,4):
            g.block((m*6.,j*4.,-1.6),(1.1,.19,1.96),amber)
            g.beam(v(0,j*4,-5.7),v(m*6,j*4,-2.6),.33,steel)
    g.rounded(-Z*4.12,3.52,10.6,1.88,.55,steel)
    g.obj("Logger")
    # Vectoring nacelles mounted below the leading edge of a raised landing.
    g=Model()
    g.rounded(v(0,6.6,-2.14),10.18,7.36,1.31,1.32,steel)
    g.rounded(v(0,6.55,-3.22),8.43,7.32,.82,1.,royal)
    g.rounded(v(0,6.6,-4.06),7.93,7.16,.19,1.14,cyan)
    g.rounded(v(0,6.6,-4.43),7.6,6.68,.22,.62,black)
    for k in (-1,0,1):
        p=v(k*4.85,-.77,-2.4)
        g.disc(p,Y,1.94,1.31,steel,28)
        g.disc(p-Y*.69,Y,1.66,.25,amethyst,24)
        g.disc(p-Y*.87,Y,1.23,.29,cyan,24)
        g.hoop(p-Y*.95,X,Z,1.48,.146,.24,rose)
        g.hoop(p-Y*1.08,X,Z,.78,.139,.11,led)
    for s in (-1,1):
        p=X*s*12.98+Y*6.-Z*1.46
        g.beam(p,p-X*s*6.-Z*1.5,1.57,cobalt)
        g.rounded(p,2.77,7.,1.72,.74,steel)
        g.rounded(p+Z*1.67,2.51,6.75,.28,.66,white)
        g.rounded(p-Z*1.49,2.77,6.64,.24,.46,cyan)
        for k in (-1,0,1):
            a=p+Y*4.41*k-Z*2.
            g.disc(a,Z,2.06,1.2,black)
            g.disc(a-Z*.64,Z,1.72,.21,amethyst,24)
            g.ring(a-Z*.83,1.63,.19,rose)
            g.disc(a-Z*.87,Z,1.27,.23,led)
        for k in range(7):
            g.block((s*6.4,1.96*k+.51,-4.68),(1.54,.488,.144),silver)
    g.obj("SkyRaft")
    g=Model()
    g.lathe(O,[(-50.,12.),(-9.,10.4),(-2.,8.18),(20.,7.11),(25.,14.58),(41.,15.4),(46.,8.56),(81.,2.7),(86.,1.3)],white)
    for j in range(9):g.ring(Z*(50+j*3.),8.7-.515*j,.52,steel)
    for j in range(6):g.ring(Z*(1.3*j),9.2-.19*j,.28,steel)
    for h in (23.,26.,28.4,41.,44.):g.ring(Z*h,15.77,.44,lime,n=32)
    for j in range(24):
        a,b=rotate2(j*tau/24.)
        g.beam(a*14.75+Z*26.,a*15.46+Z*42.,.203,black)
        g.box(a*15.08+Z*32.,a*.12,b*1.69,Z*2.7,led)
        g.box(a*15.34+Z*37.27,a*.13,b*1.7,Z*1.47,teal)
        if j%3==0:
            g.beam(a*9.86+Z*19.,a*17.97+Z*25.,.86,silver)
            g.beam(a*16.23+Z*42.,a*7.7+Z*47.,.47,steel)
    g.obj("Geofarm")
