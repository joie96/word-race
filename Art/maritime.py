"""Engineering for the ocean courses, in metres above mean sea level."""
from worlds import (Model, v, O, X, Y, Z, rotate2, az, pi, tau, sin, cos, steel, white, black,
                    silver, bronze, gold, cyan, red, amber, led, pearl, window, lime, orange,
                    lightblue, teal, carbon, royal, canvas, cobalt)

def shipyard():
    # The upper deck remains recognizable even while diving below the platform.
    g=Model()
    for x in (-1,1):
        for y in (-1,1):
            p=v(x*17.6,y*11.3,0.)
            g.lathe(p,[(-345,3.8),(-44.,3.7),(-10,3.1),(8,2.38),(15,2.38),(19.8,4.62)],steel,16)
            for h in [-48,-18,-3,3,13]:
                g.ring(p+Z*h,2.9 if h>=-3 else 3.74,.34,orange,.66,16)
            g.ring(p+Z*14,2.65,.21,led,.19,16)
            g.beam(p-Z*7,v(-x*16.,y*11.3,19.),1.19,bronze)
            g.beam(p-Z*12,v(x*17.6,-y*11.,18.),.71,steel)
    for h,s,t,m in [(19.,26.,1.4,black),(20.3,25.,1.25,steel),(21.64,25.,.132,orange),
                    (22.17,23.5,.4,silver)]:
        g.rounded(Z*h,s,s*.658,t,3.4,m)
    for side in (-1,1):
        for i in range(-9,10):
            p=v(i*2.35,side*15.3,22.58)
            g.beam(p,p+Z*1.35,.105,silver)
        for h in [23.38,23.91]:
            g.beam(v(-21.22,15.3*side,h),v(21.22,15.3*side,h),.095,amber if h>23.5 else silver)
    g.rounded(v(-7.3,2.,26.5),12.,9.2,3.97,1.56,pearl)
    g.rounded(v(-7.3,2.,31.9),9.2,7.37,2.18,1.31,window)
    g.rounded(v(-7.3,2.,34.42),9.74,7.93,.44,1.4,white)
    for level in [23.43,24.02,29.3]:
        g.block(v(-7.3,-7.21,level),(20.,.22,.19),orange if level>24 else cobalt)
    for side in (-1,1):
        g.disc(v(-13,side*2+2.,39.2),Z,.25,11.,silver,10)
        g.disc(v(-13,side*2+2.,44.8),Z,.48,1.,red,10)
    for i in range(3):
        p=v(7.5+i*4.,6.,22.5)
        h=12+i*4
        g.disc(p+Z*h/2,Z,1.69,h,silver,16)
        g.disc(p+Z*(h-2),Z,1.77,3.,orange,16)
        g.disc(p+Z*(h+.2),Z,1.7,.45,black,16)
        for s in range(3):g.ring(p+Z*(s+1)*h/4,1.72,.1,steel,.24,16)
    p=v(13.,-6.,22.5)
    g.disc(p+Z*6.,Z,2.,12.,steel,16)
    g.disc(p+Z*11.,Z,2.1,1.2,orange,16)
    g.rounded(p+v(-1.6,0,13),4.4,2.3,1.58,.73,gold)
    g.block(p+v(-1.5,-2.3,13.3),(4.2,.11,1.47),window)
    # A triangulated crane jib with counterweight, catwalk and hook.
    a=p+Z*14.
    for sign in (-1,1):
        g.beam(a+Y*sign,a+v(27.,sign,17.),.44,orange)
        g.beam(a+Y*sign+Z*3.1,a+v(27.,sign,18.),.38,gold)
        for j in range(12):
            q=a+v(2.25*j,sign,17.*j/12)+(0 if not j%2 else 3.1-.175*j)*Z
            t=a+v(2.25*(j+1),sign,17.*(j+1)/12)+(0 if j%2 else 3.1-.175*(j+1))*Z
            g.beam(q,t,.19,gold)
    g.beam(a-Z*1.2,a+Z*10.,.5,steel)
    g.tube(a+Z*10.,a+v(27.,0.,18.),.064,steel,6)
    g.tube(a+v(27.,0.,18.),a+v(27.,0.,2.),.089,steel)
    g.block(a+v(27.,0.,2.),(1.,1.,1.58),orange)
    g.obj("Derrick")
    g=Model()
    # Flared breakwater island and a panoramic control room.
    g.lathe(O,[(-288,35.),(-65.,30.),(-12,33.),(-4.,31.),(4.,31.),(7.,24.),(37.,18.5),(48.,15.7)],pearl,48)
    g.lathe(O,[(15.,24.),(18.,26.2),(21.,26.8),(22.,25.)],steel,48)
    for h,r,w,m in [(1.,31.8,.47,steel),(4.,30.4,.61,orange),(8.,24.4,.46,cobalt),
                    (15.,24.,.29,cyan),(19.,26.54,.34,white),(21.,26.9,.26,cyan),
                    (25.,21.1,.71,orange),(30.,20.2,.53,silver),(39.,18.3,.28,cyan),
                    (48.,17.,.7,cobalt),(52.,13.,.32,white)]:
        g.ring(Z*h,r,w,m,w*1.66,48)
    g.lathe(O,[(21.,25.7),(27.,23.)],window,40)
    for j in range(20):
        d,t=rotate2(j*pi/10)
        g.beam(d*25.8+Z*21.,d*23.2+Z*27.8,.35,silver)
        g.beam(d*25.6+Z*6.,d*22.2+Z*15.,.8,steel)
        g.box(d*25.42+Z*7.26,d*.33,t*2.28,Z*.11,led)
    g.ellipsoid(Z*48.,(13.,13.,10.4),lightblue,28,12)
    for i in range(10):
        d=az(i*pi/5)
        g.hoop(Z*48.,d,Z,13.25,.25,.24,steel,32)
    g.disc(Z*73.,Z,.38,26.,silver,10)
    for i in range(6):g.disc(Z*(64+4*i),Z,.42,1.83,red if i==5 else orange,10)
    g.obj("SeaFort")
    g=Model()
    g.lathe(O,[(-4.,.95),(-1.,1.72),(.37,1.72),(.85,1.45),(3.1,.86)],orange,16)
    g.ring(Z*1.85,1.24,.19,white,.28,16)
    g.ring(Z*.45,1.72,.22,carbon,.16,16)
    for j in range(3):
        a=az(j*tau/3)
        g.tube(a*.67+Z*3.,a*.31+Z*6.,.123,steel,6)
    g.disc(Z*6.18,Z,.55,.72,red,12)
    g.obj('Buoy')
    # Fast supply patrol boat, wake crest and two independently tinted floats.
    g=Model()
    g.rings([[v(x*r,y,z) for x,y in [(-1.,-6.),(-1.,2.8),(-.67,5.6),(0,7.),(.67,5.6),(1.,2.8),(1.,-6.)][::-1]]
             for z,r in [(-1.2,1.14),(.52,2.25),(.94,2.35),(1.6,2.11)]],white)
    for sign in [-1,1]:
        g.disc(v(sign*2.1,-.5,.61),Y,.41,10.7,orange,10)
        g.beam(v(sign*2.37,2.46,.04),v(sign*5.,-11.,.19),.16,white)
        g.beam(v(sign*2.27,2.2,.058),v(sign*5.98,-12.,.11),.062,white)
    g.rounded(v(0,-.8,1.9),1.64,2.39,.71,.29,steel)
    g.rounded(v(0,-.98,2.78),1.44,2.11,.57,.34,window)
    g.rounded(v(0,-.98,3.44),1.62,2.22,.17,.42,silver)
    g.disc(v(0.,-2.,4.7),Z,.055,2.46,black,8)
    g.obj('Lifeboat')
