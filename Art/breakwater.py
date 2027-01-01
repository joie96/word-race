"""The double helix in Abyss Run is contained in an offshore pressure lock.

The centre of the hub is at sea datum + 11 metres. In Blender the ramp
arrives along -X. The shipyard and the open sea lie on opposite sides.
"""
from worlds import (Model, v, X, Y, Z, O, tau, sin, cos, black, steel, silver,
                    carbon, cyan, white, bronze, amber, led, red, cobalt,
                    window, orange, pearl, lightblue, canvas, teal, rock)


def azimuth(a):
    return X*sin(a)+Y*cos(a)


def spandrel(g,a,b,profile,metal,count):
    # Ordered radial cross section swept through a sector. Leave ends
    # closed, including the angled sea wall where the hull turns inland.
    loops=[]
    for i in range(count+1):
        ray=azimuth(a+(b-a)*i/count)
        loops.append([ray*r+Z*z for r,z in profile])
    g.rings(loops,metal)


def lettering(g):
    # Face-mounted individual channel letters, wrapping around the drum.
    outlines={
        'D':[[(0,0),(0,1),(.72,1),(1,.722),(1,.261),(.732,0),(0,0)]],
        'E':[[(1,0),(0,0),(0,1),(1,1)],[(0,.5),(.824,.5)]],
        'P':[[(0,0),(0,1),(.79,1),(1,.845),(1,.634),(.79,.487),(0,.487)]],
        'Z':[[(0,1),(1,1),(.0,0),(1,0)]],
        'O':[[(.225,0),(0,.219),(0,.771),(.225,1),(.775,1),(1,.771),(1,.219),(.775,.0),(.225,0)]],
        'N':[[(0,0),(0,1),(1,0),(1,1)]]}
    for i,letter in enumerate("ABYSS RUN"):
        if letter==' ':continue
        for line in outlines[letter]:
            def point(p):
                x=(i-4.)*6.+4.33*(p[0]-.5)+.72*(p[1]-.5)
                return azimuth(1.034-x/91.65)*91.62+Z*(35.43+p[1]*6.25)
            for a,b in zip(line,line[1:]):
                p,q=point(a),point(b)
                n=azimuth(1.034-(i-4.)*6./91.65)
                g.beam(p,q,.616,black,n,.509)
                g.beam(p+n*.449,q+n*.449,.467,red,n,.213)
                for t in (p,q):
                    g.disc(t+n*.492,n,.476,.346,red,8)


def base(g):
    # Flared caisson and anti-scour skirt at the intertidal zone.
    g.lathe(O,[(-368.,72.),(-45.,72.),(-19.,113.),(-13.,122.7),
               (-10.76,122.7),(-8.27,119.7),(-6.34,113.6),(-1.3,101.),
               (4.39,66.),(7.21,62.),(8.13,55.8)],rock,96)
    for z,r,w,d,mat in [(-9.,121.32,.341,.482,black),(-6.,113.42,.686,.41,steel),
                          (-2.,103.43,.661,.121,silver),(3.8,71.8,1.52,.38,steel),
                          (5.6,64.78,.681,.314,cyan),(7.13,62.66,.711,.317,black)]:
        g.ring(Z*z,r,w,mat,d,96)
    for i in range(64):
        n=azimuth(tau*i/64)
        g.beam(n*114.5-Z*6.2,n*66.34+Z*4.76,.352,steel)
        if i%2==0:
            g.box(n*113.6-Z*6.,n*1.07,n.cross(Z)*1.772,Z*.755,silver)
            g.box(n*113.6-Z*5.13,n*.31,n.cross(Z)*1.1,Z*.143,cyan)
    g.lathe(O,[(5.53,31.04),(11.09,31.06),(12.47,29.21),(43.58,29.21),
               (46.6,28.27),(71.63,28.27),(74.2,25.24)],white,80)
    for band in range(2):
        r=29.2-band*.928
        z=14.32+band*31.
        g.ring(Z*(z+4.16),r,.21,carbon,4.492,80)
        for j in range(8):
            g.ring(Z*(z+j*1.19),r+.54,.532,silver,.25,80)
        for j in range(20):
            n=azimuth(tau*j/20)
            p=n*(r+.871)+Z*(z+4.182)
            g.box(p,n*.35,n.cross(Z)*.67,Z*4.913,pearl)
            g.box(p+n*.337,n*.144,n.cross(Z)*.147,Z*3.661,steel)
    for z,r in [(10.45,31.),(23.9,29.3),(25.73,29.3),(41.98,29.37),
                (54.57,28.3),(56.21,28.36),(70.07,28.37),(72.66,27.85)]:
        g.ring(Z*z,r,.721,steel,.764,80)
        g.ring(Z*z,r+.671,.161,cyan,.116,80)
    for j in range(32):
        n=azimuth(tau*j/32)
        d=n.cross(Z)
        for z,r in [(33.83,29.319),(62.98,28.39)]:
            p=n*r+Z*z
            g.box(p,n*.117,d*2.08,Z*3.617,steel)
            g.box(p+n*.141,n*.081,d*1.898,Z*3.23,window)
            g.box(p+n*.207,n*.066,d*2.05,Z*.064,cobalt)
    # Radial members carry the spiral. There is a gap at the transfer
    # between floors. Neither the lift nor the lower pass is obstructed.
    for j in range(39):
        theta=.72-tau*j/19.73
        h=8.15+23.94*j/19.73-2.244*sin(tau*j/19.73)
        n=azimuth(theta)
        g.beam(n*27.+Z*h,n*55.+Z*h,.813,cobalt)
        g.beam(n*27.3+Z*(h-5.39),n*46.33+Z*h,.641,steel)
        g.box(n*49.+Z*(h-.831),n*4.86,n.cross(Z)*.289,Z*.077,led)
    g.ring(Z*74.81,24.49,2.31,carbon,1.17,64)
    g.lathe(O,[(73.71,23.),(76.4,22.58),(78.24,21.04),(78.66,15.09)],silver,64)
    for i in range(8):
        n=azimuth(tau*i/8)
        g.block(n*19.+Z*79.38,(4.1,4.1,2.47),steel)
        g.disc(n*19.+Z*80.79,Z,1.32,.459,black,20)
        g.disc(n*19.+Z*81.,Z,.41,.153,red,12)
    g.ellipsoid(Z*77.98,(16.04,16.04,7.63),lightblue,40,9)


def dock(g):
    # The outer galleries sit clear of both coils. The entrance spans
    # the low passage. The second launch is above their seaward end.
    for z,r,h in [(27.43,89.81,23.01),(55.21,78.77,5.73)]:
        g.ring(Z*(z+h*.5),(64.+r)*.5,(r-64.)*.5,steel,h*.5,96)
        for t in (z+.31,z+h-.343):
            g.ring(Z*t,r,1.725,cobalt,.863,96)
            g.ring(Z*t,r+1.853,.212,cyan,.334,96)
            g.ring(Z*t,64.12,1.213,silver,.791,96)
            g.ring(Z*t,62.872,.272,cyan,.142,96)
        for i in range(72):
            n=azimuth(tau*i/72)
            d=n.cross(Z)
            p=n*64.+Z*(z+h*.5)
            if h>12:
                g.box(p-n*.097,n*.261,d*2.311,Z*6.66,white if i%12 else orange)
                for side in (-1,1):
                    q=p-n*.393+d*side*1.018+Z*3.08
                    g.box(q,n*.153,d*.812,Z*2.263,cobalt)
                    g.box(q-n*.221,n*.121,d*.702,Z*1.956,window)
                g.box(p-n*.429-Z*3.416,n*.191,d*1.73,Z*1.17,steel)
            else:
                g.box(p-n*.128,n*.247,d*2.079,Z*.623,black)
            g.box(n*(r+2.041)+Z*(z+.287),n*.081,d*.432,Z*.439,steel)
            g.box(n*(r+2.041)+Z*(z+h-.285),n*.081,d*.432,Z*.439,steel)
            if i%3==0:
                g.box(n*(r+.18)+Z*(z+h*.5),n*.342,d*.377,Z*(h*.421),silver)
    # A segmented barrel around the lower level. The open panels let
    # daylight into the ascent on the seaward side of the helix.
    for i in range(12):
        t=tau*i/12
        if i not in (2,1):
            spandrel(g,t-.227,t+.227,[(69.,4.46),(74.,4.46),(70.7,27.54),(65.1,27.54)],pearl,9)
            spandrel(g,t-.227,t+.227,[(65.56,14.4),(66.76,14.4),(65.4,22.58),(63.9,22.58)],cobalt,9)
            spandrel(g,t-.222,t+.222,[(65.12,15.2),(66.22,15.2),(65.2,21.66),(63.82,21.66)],window,9)
        if i not in (0,1,2,11):
            n=azimuth(t)
            p=n*69.+Z*26.
            g.box(p,n*6.21,n.cross(Z)*3.29,Z*21.84,steel)
            g.box(p+Z*11.,n*6.486,n.cross(Z)*3.46,Z*1.98,bronze)
        # Angled outriggers. The ocean side entrance is between ribs.
        if i in (2,11):continue
        n=azimuth(t)
        d=n.cross(Z)
        p0=n*108.37-Z*8.
        p1=n*72.1+Z*66.1
        g.beam(p0,p1,5.34,white,d,4.27)
        g.beam(p0+d*4.29,p1+d*4.29,3.8,cobalt,d,.198)
        for k in (.081,.493,.848):
            p=p0.lerp(p1,k)
            g.box(p,n*6.61,d*4.491,Z*2.39,bronze)
            g.box(p+n*6.671,n*.142,d*2.416,Z*.218,amber)
        g.box(p1,n*5.1,d*4.34,Z*3.1,silver)
        g.box(p1+Z*3.32,n*4.06,d*3.66,Z*.39,cobalt)
        g.disc(p1+Z*4.31,Z,.581,1.8,red,12)
    # The low-level throat passes between two piers at the sides of
    # the incoming straight. Leave the two bays above it cantilevered.
    for x,y in [(62.1,22.81),(44.74,68.59)]:
        p=v(x,y,29.)
        g.rounded(p-Z*4.,5.23,4.14,29.39,1.396,silver)
        g.rounded(p-Z*26.97,6.17,5.3,4.82,1.818,carbon)
        g.rounded(p-Z*23.11,6.26,5.4,.369,1.89,bronze)
        g.rounded(p+Z*5.887,5.569,4.57,2.4,1.45,bronze)
        g.block(p+X*5.31-Z*8.15,(.241,4.433,14.33),cobalt)
        g.block(p+X*5.464-Z*8.15,(.197,.271,12.67),cyan)
    # Service trunks flank the approach. Pump housings, the three
    # ceramic conduit runs and their contrasting anti-slip collars are
    # visible from below, through the gap under the illuminated sign.
    for i in [0,2,4,6,8,10]:
        n=azimuth(tau*(i+.48)/12)
        d=n.cross(Z)
        for tube in (-2.4,.0,2.4):
            q=n*60.+d*tube
            g.tube(q-Z*1.73,q+Z*51.57,.79,steel if tube else bronze,12)
            for z in [4.1,11.67,22.,34.,46.]:
                g.disc(q+Z*z,Z,1.06,.699,silver,12)
                g.disc(q+Z*z,Z,1.102,.154,cobalt,12)
        for z in [7.4,28.17]:
            q=n*61.47+Z*z
            g.box(q,n*2.88,d*4.584,Z*2.18,cobalt)
            g.box(q-n*2.981,n*.162,d*4.148,Z*.24,cyan)
    # Curved lightbox. Its radius is greater than the lower wall.
    spandrel(g,.632,1.435,[(89.23,31.7),(90.91,31.7),(90.91,46.94),(89.23,46.94)],cobalt,18)
    spandrel(g,.653,1.414,[(90.73,32.62),(91.24,32.62),(91.24,46.13),(90.73,46.13)],pearl,18)
    lettering(g)
    # Inset drum shades the straight on approach. It finishes before
    # either ascending pass can meet its underside.
    spandrel(g,-.686,1.41,[(28.,25.423),(64.45,25.423),(64.45,31.51),(28.,31.51)],cobalt,32)
    for i in range(14):
        n=azimuth(-.66+i*.146)
        d=n.cross(Z)
        g.box(n*46.+Z*25.39,n*16.481,d*.93,Z*.248,steel)
        g.box(n*46.+Z*25.11,n*13.808,d*.289,Z*.144,led)
    for radius in (32.81,57.58):
        spandrel(g,-.679,1.4,[(radius,25.1),(radius+.542,25.1),(radius+.542,25.53),(radius,25.53)],cyan,38)
    # Roof over the later ascent, keep the front and jump exit open.
    spandrel(g,.532,5.12,[(63.2,58.74),(69.44,58.74),(72.64,83.17),(62.44,83.17)],pearl,68)
    spandrel(g,.559,5.09,[(61.22,62.82),(63.588,62.82),(63.88,73.64),(61.01,73.64)],window,68)
    for z in (60.864,75.03,82.58):
        spandrel(g,.519,5.135,[(60.81,z),(72.741,z),(72.741,z+1.742),(60.81,z+1.742)],cobalt,68)
        spandrel(g,.512,5.124,[(60.47,z+.62),(61.36,z+.62),(61.36,z+1.03),(60.47,z+1.03)],cyan,68)
    # Outer loading-bay lights and air intakes.
    for j in range(34):
        a=.57+j*.136
        n=azimuth(a)
        d=n.cross(Z)
        p=n*71.89+Z*70.
        g.box(p,n*.772,d*4.488,Z*4.11,steel)
        g.box(p+n*.825,n*.141,d*4.079,Z*3.1,cobalt)
        for h in [-1.77,.0,1.77]:
            g.box(p+n*1.141+Z*h,n*.454,d*3.884,Z*.255,silver)
        g.box(p+n*.97+Z*3.451,n*.164,d*1.564,Z*.079,cyan)
    # Canopy cantilevers and a crane in silhouette against the sky.
    for i in range(11):
        a=.578+i*.447
        n=azimuth(a)
        d=n.cross(Z)
        g.box(n*66.86+Z*82.93,n*7.39,d*1.72,Z*4.613,silver)
        g.beam(n*69.04+Z*89.17,n*23.1+Z*74.61,.829,steel,d,.978)
        g.beam(n*55.77+Z*83.84,n*23.1+Z*74.61,.449,cyan,d,.367)
        g.disc(n*71.06+Z*87.774,Z,.921,1.591,red,12)


def breakwall(g):
    # Breakwater on the port side of the lock. Ceramic panels, scuppers
    # and a dark strip of laminated pressure glass run all the way round.
    for i in range(21):
        a=1.768+.13*i
        b=a+.12985
        spandrel(g,a,b,[(144.,-98.),(170.,-98.),(170.,-10.7),(190.,78.),
                        (165.,78.),(147.,-10.7)],white,3)
        spandrel(g,a,b,[(154.,30.31),(161.,30.31),(159.,36.6),(155.,36.6)],bronze,3)
        spandrel(g,a,b,[(159.,53.9),(169.,53.9),(170.,69.71),(161.,69.71)],steel,3)
        for z,r in [(56.61,159.42),(63.75,160.942)]:
            spandrel(g,a,b,[(r,z),(r+2.,z),(r+2.7,z+3.36),(r+.61,z+3.36)],window,3)
        n=azimuth(a)
        d=n.cross(Z)
        g.beam(n*146.4-Z*12.,n*164.+Z*78.35,1.24,steel,d,.503)
        g.box(n*176.1+Z*79.109,n*12.18,d*2.841,Z*1.416,silver)
        g.box(n*166.56+Z*80.834,n*2.18,d*1.38,Z*.381,orange)
        g.disc(n*166.56+Z*81.68,Z,.461,1.3,red,8)


def build():
    g=Model()
    base(g)
    dock(g)
    g.obj("Caisson")
    g=Model()
    breakwall(g)
    g.obj("Breakwater")
