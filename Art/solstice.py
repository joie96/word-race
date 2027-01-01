"""Architecture of the first launch canal in Sphinx Sands.

Module axes are along the flight tangent, with zero at the take-off lip.
The flight paths are deliberately open. The middle deck is borne on the
polished piers over the lower, unroofed recovery lane.
"""
from worlds import *
from necropolis import cartouche, sun_disk


def processional():
    # 54 m sunlit retaining walls with a chamfer below each painted sign.
    # Model the left side, turn through 180 degrees for the opposite bank.
    for index,name in enumerate(("SolarWall","SolarWallGold","SolarWallBlue")):
        g=Model()
        g.rings([[v(x,y,z) for x,y in [(-18.,-27.),(0.,-27.),(0.,27.),(-18.,27.)]]
                 for z in (-126.,-35.,-12.)],ochre)
        g.rings([[v(x,y,z) for x,y in [(-18.,-26.97),(a,-26.97),(a,26.97),(-18.,26.97)]]
                 for z,a in [(-12.,0.),(-9.8,-.52),(8.4,-9.41),(13.36,-10.28),(48.,-10.69)]],sand)
        g.block((-14.,0.,48.24),(9.,54.,.81),ochre)
        for h,o,w,m in [(48.78,1.05,.51,cobalt),(49.13,1.42,.39,gold),
                         (49.67,1.81,.76,sand),(50.27,2.52,.51,marble)]:
            g.block((-14.,0.,h),(9.+o,54.,w),m)
        # Light slots and a row of recessed bronze palmettes.
        g.block((-10.05,0.,45.1),(1.72,53.35,4.47),ochre)
        g.block((-9.19,0.,45.2),(.56,53.2,3.54),cobalt)
        for j in range(23):
            p=v(-8.81,-24.97+j*2.27,45.21)
            for s in (-1,1):
                g.beam(p-Z*1.41,p+v(.0,s*.83,1.37),.18,gold,X,.163)
        g.block((-8.963,0.,43.12),(.45,53.31,.27),gold)
        g.block((-8.911,0.,42.81),(.35,53.21,.211),amber)
        g.block((-10.1,0.,26.17),(1.27,51.58,14.18),ochre)
        g.rounded(v(-9.47,0,26.17),.51,25.39,6.21,.37,bronze)
        g.block((-8.88,0.,26.17),(.21,49.94,11.02),gold)
        g.plate([v(-8.744,y,26.17+z) for y,z in
                 [(-24.6,-5.),(24.6,-5.),(24.6,5.),(-24.6,5.)]],holo)
        for s in (-1,1):
            t=25.9*s
            g.beam(v(.04,t,-10.),v(-10.1,t,12.68),.85,sand,Y,.79)
            g.beam(v(.42,t,-10.),v(-9.55,t,12.68),.41,gold,Y,.94)
        # The lower band is visible from both lower approaches and in flight.
        if index:
            m=cyan if index==2 else amber
            g.block((.01,0,-21.34),(.4,53.998,18.43),steel)
            g.block((.239,0,-21.34),(.18,53.86,17.74),teal if index==2 else bronze)
            for s in (-1,1):
                h=-21.34+s*8.74
                g.block((.296,0,h),(.45,53.94,.39),gold)
                g.block((.49,0,h-s*.38),(.26,53.94,.37),m)
            # Relief lettering stands proud of the optical glass.
            for j in range(9):
                p=v(.373,(j-4)*5.94,-21.34)
                if j%2==0:
                    cartouche(g,p,Y,2.12,m)
                else:
                    g.disc(p+X*.28+Z*3.86,X,1.54,.36,m,18)
                    for s in (-1,1):
                        for t in (0.,-1.08,-2.16):
                            g.beam(p+v(.23,0,t+1.11),p+v(.23,2.2*s,t+2.42),.235,m,X)
                    g.beam(p+v(.23,0,-.96),p+v(.23,0,-6.14),.256,m,X)
                    for k in range(2):
                        a=p+v(.23,-2.,-3.1-1.43*k)
                        g.beam(a,a+Y*4.,.218,m,X)
        else:
            for j in (-1,0,1):
                a=v(.54,j*17.84,-20.)
                g.block(a-X*.21,(1.12,12.11,18.23),sand)
                cartouche(g,a+X*.37,Y,2.35,bronze)
        g.obj(name)
    g=Model()
    g.taper(X*-7.,[(-121.,12.61,12.37),(-23.,12.,12.36),(-4.,11.1,11.43),(16.,6.8,9.71),
                     (17.,6.6,9.05),(48.1,6.52,8.48)],ochre)
    g.block((-7.,0.,48.91),(16.81,19.65,2.91),sand)
    g.block((-7.,0.,50.29),(17.36,20.18,.54),gold)
    g.taper(X*-7.,[(50.52,8.58,9.98),(60.41,.2,.26)],sand)
    g.taper(X*-7.,[(58.38,1.99,2.32),(60.7,.07,.07)],gold)
    g.block((-.21,0.,32.46),(.88,11.78,32.31),sand)
    for s in (-1,1):
        g.block((.37,s*4.68,32.46),(.52,1.43,31.7),cobalt)
        for t in range(9):
            g.block((.66,s*4.68,18.62+3.46*t),(.18,1.67,.59),gold)
    cartouche(g,v(.24,0.,32.61),Y,3.97)
    g.beam(v(5.4,0.,-22.),v(.14,0.,14.67),2.6,cobalt,Y,.81)
    g.beam(v(6.26,0.,-22.),v(1.,0.,14.67),.36,gold,Y,.18)
    g.obj("SolarSpur")


def transfer():
    g=Model()
    # Stationary polished pistons reach past the upper deck. Piston rings
    # are bright enough to read as silhouettes when the lane is in shade.
    for s in (-1,1):
        p=v(s*18.72,0.,0.)
        g.rounded(p-Z*71.,5.42,11.38,29.52,1.66,ochre)
        for t in (0.,16.8):
            a=p+Y*t
            if t:
                g.rounded(a-Z*69.37,5.25,8.35,27.83,1.61,sand)
            g.lathe(a,[(-45.,4.51),(-41.22,4.52),(-39.6,3.54),(-22.37,3.54),
                       (-20.54,3.21),(-16.15,3.12),(-15.27,3.72),(5.,3.72)],silver,16)
            for h in (-39.21,-21.61,-15.86,-9.41,4.07):
                g.lathe(a,[(h-.85,3.57),(h-.57,4.08),(h+.74,4.08),(h+.94,3.5)],steel,16)
                g.ring(a+Z*(h+.17),4.12,.14,gold,.34,16)
                g.ring(a+Z*(h-.26),4.12,.18,cyan if h>-21 else amber,.11,16)
            for j in range(8):
                out=az(j*tau/8.)
                g.tube(a+out*3.47-Z*38.,a+out*3.47-Z*23.,.138,bronze,6)
            g.taper(a,[(4.,4.28,4.28),(7.,5.2,5.2),(8.44,5.2,5.2),(14.,.24,.24)],sand)
            g.block(a+Z*8.46,(10.65,10.65,.43),gold)
        g.rounded(p+v(0.,8.4,-12.49),3.72,13.71,2.52,1.32,steel)
        g.block(p+v(0.,8.4,.74),(6.1,17.4,3.16),bronze)
        g.rounded(p+v(-s*2.2,-4.71,-.24),1.37,1.18,7.77,.62,gold)
        g.block(p+v(-s*2.2,-5.93,-.24),(1.6,.38,12.58),cyan)
        # Exposed cylinders and service conduit on the outside.
        for j in range(4):
            q=p+v(1.71*s,4.4+j*2.61,-21.74)
            g.tube(q-Z*13.4,q+Z*21.,.64,cobalt if j%2 else silver,12)
        g.block((s*13.36,8.4,-13.6),(4.67,22.,1.61),steel)
    for t in (0.,16.8):
        g.rounded(v(0.,t,-14.5),16.7,2.56,.84,.71,steel)
        g.block((0.,t,-15.33),(30.,3.16,.65),gold)
        g.block((0.,t,-15.72),(27.,.71,.31),cyan)
    g.obj("LockBridge")
    # Channel bed and coping stones below the runway.
    g=Model()
    g.block((0.,0.,-72.),(89.,78.5,17.5),ochre)
    for s in (-1,1):
        g.block((s*29.,0.,-58.88),(27.36,78.5,11.81),sand)
        g.block((s*15.1,0.,-58.88),(1.57,78.5,12.61),bronze)
        g.block((s*15.,0.,-52.34),(.57,78.5,.51),amber)
        for j in range(-4,5):
            g.block((s*24.,j*8.71,-52.64),(12.47,6.27,1.03),ochre)
            g.block((s*24.,j*8.71,-52.07),(10.47,3.74,.19),marble)
    g.obj("SolarBed")
    g=Model()
    # The channel narrows for the second parabola, ending at the two
    # separate pier heads in front of the pyramid.
    g.block((-9.,0.,-59.),(18.,71.,102.),ochre)
    g.taper(v(-9.,0.,0.),[(-10.,9.,35.5),(16.,7.14,35.5),(23.,7.14,35.5)],sand)
    g.block((-9.,0.,23.4),(15.,71.,1.57),marble)
    for h in (7.5,16.3):
        g.block((-1.16,0.,h),(1.73,71.,1.4),bronze)
        g.block((-.26,0.,h),(.67,71.,.37),gold)
    for j in (-1,1):
        p=v(.03,j*30.61,0.)
        g.taper(p,[(-97.,4.,5.37),(-19.,4.,4.19),(36.,3.47,4.19)],sand)
        g.block(p+Z*36.,(7.84,9.56,1.62),ochre)
        g.block(p+Z*37.18,(8.74,9.81,1.1),gold)
        g.taper(p,[(37.74,4.4,4.82),(47.47,0.06,0.06)],sand)
        g.block(p+X*3.46,(.9,5.24,39.),cobalt)
        for h in (-12.,.43,12.86):
            cartouche(g,p+v(3.96,0,h),Y,1.74)
    g.obj("SolarQuay")


def iris():
    # Orbit around the light well. The pillars leave both exits clear.
    g=Model()
    g.lathe(O,[(-25.,65.),(-23.,69.),(-20.,69.)],black,48)
    g.lathe(O,[(19.7,69.),(22.,71.),(23.,68.)],steel,48)
    for k in range(48):
        a,b=rotate2(k*tau/48)
        s=1 if a.y>.0 else -1
        if abs(a.y)>.418:
            g.box(a*67.,a*2.7,b*4.68,Z*21.,cobalt)
            g.box(a*64.5,a*.81,b*4.33,Z*9.31,steel)
            g.box(a*63.68+Z*10.,a*.52,b*4.37,Z*2.31,black)
            # Directional blue reliefs inside the rotunda.
            for j in (-1,1):
                u=Z*1.72*j
                for d in (-1,1):
                    p=a*63.08+b*(d*2.02)+Z*10.
                    g.beam(p+b*1.63*s,p-b*1.72*s+u,.46,cyan,a,.27)
            for h in (-14.,15.):
                g.box(a*65.04+Z*h,a*2.27,b*4.51,Z*1.31,gold)
                g.box(a*62.72+Z*(h-.81),a*.23,b*4.28,Z*.124,amber)
            p=a*63.
            g.box(p,a*.34,b*.18,Z*9.26,bronze)
        if k%2==0:
            g.box(a*44.+Z*19.31,a*23.32,b*1.06,Z*1.16,bronze)
            g.box(a*42.+Z*18.12,a*17.82,b*.31,Z*.131,cyan)
            if abs(a.y)>.43:
                q=a*60.87
                g.taper(q,[(3.2,.04,.04),(9.1,2.4,2.4),(19.,2.74,2.74)],ochre)
                g.taper(q,[(3.06,.04,.04),(6.1,1.4,1.4)],gold)
                g.block(q+Z*10.24,(5.14,5.14,.91),gold)
    for h in (-18.7,18.86):
        g.ring(Z*h,59.,.94,bronze,.93,64)
        g.ring(Z*h,59.95,.28,cyan,.48,64)
        g.ring(Z*h,31.,1.54,cobalt,1.54,64)
        g.ring(Z*h,32.51,.35,gold,1.,64)
    g.lathe(O,[(-24.,23.62),(-9.,23.41),(-7.,21.92),(-5.09,21.92),(-4.37,18.41)],bronze,48)
    g.lathe(O,[(15.66,17.92),(16.,22.79),(19.21,22.79),(20.22,26.81)],cobalt,48)
    for z,r in [(-8.68,22.67),(-5.14,21.96),(-4.61,18.82),(15.71,21.87),(18.66,22.61)]:
        g.ring(Z*z,r,.42,cyan,.29,48)
        g.ring(Z*(z+.39),r,.54,gold,.19,48)
    for k in range(32):
        a,b=rotate2(k*tau/32)
        p=a*21.88
        g.box(p-Z*2.56,a*.67,b*1.53,Z*2.69,gold)
        g.box(p-Z*2.21+a*.61,a*.13,b*1.24,Z*1.41,cyan)
        g.box(p+Z*14.37,a*.67,b*1.52,Z*1.63,steel)
    # Reversed direction at the fork is local -X. Trim the gate like
    # a stone collar; hanging points pick out the far portal in the dark.
    for sign in (-1,1):
        a=X*sign*67.
        for s in (-1,1):
            t=a+Y*s*28.27
            g.rounded(t,10.38,4.27,19.41,2.,sand)
            g.rounded(t+Y*s*4.76-sign*X*6.,7.14,3.98,20.72,1.67,sand)
            g.rounded(t+Y*s*4.01,9.42,3.98,20.72,1.9,ochre)
            for h in (-14.,13.4):
                g.rounded(t+Z*h,10.92,4.97,1.63,.98,cobalt)
                g.rounded(t+Z*(h+.62),11.,5.09,.49,.96,gold)
            g.beam(a+Y*s*25.+Z*5.2,a+Y*s*19.7+Z*15.3,1.71,sand,X,9.41)
            g.beam(a+Y*s*24.+Z*5.2,a+Y*s*18.7+Z*15.3,.81,bronze,X,9.71)
            g.beam(a+Y*s*23.71+Z*5.2,a+Y*s*18.26+Z*15.3,.31,cyan,X,9.81)
        g.rounded(a+Z*18.86,10.14,31.12,3.89,.81,marble)
        g.rounded(a+Z*14.96,9.74,22.72,.83,.68,gold)
        g.block(a+Z*14.11,(16.1,38.2,.26),cobalt)
        for t in (-6.2,0.,6.2):g.block(a+v(t,0.,13.82),(.61,34.8,.51),cyan)
    g.obj("SunCore")
    g=Model()
    g.rings([[az(i*tau/64.)*r+Z*h for i in range(64)] for h,r in
             [(-5.1,18.76),(-3.9,18.79),(4.1,18.23),(16.4,18.89)]],cyan,False)
    g.obj("SunPlasma")


def portal():
    # Datum is the elevation of the first jump. Both decks clear this
    # shell. The road rounding the far corner exits through the right side.
    g=Model()
    for s in (-1,1):
        # The descending exit behind the left wing cuts across its corner.
        width=44. if s<0 else 76.
        p=v(s*(15.24+width*.5),29.3,0.)
        g.block(p-Z*46.,(width,58.6,117.),ochre)
        g.block(p+Z*18.21,(width,58.6,13.),sand)
        g.block((s*14.68,29.41,-15.),(3.24,58.8,53.),bronze)
        # Recessed architrave, widening at the front. Cobalt and gilded inlay.
        for j in range(9):
            h=j*2.67-10.83
            g.block((s*16.41,-.68,h),(6.37,3.83,2.68),gold if j%2==0 else cobalt)
        g.block((s*16.41,-2.61,-12.1),(8.88,1.11,4.7),bronze)
        g.block((s*19.86,-2.27,1.62),(.56,1.48,24.26),sand)
        for t in (5.,19.46,33.92,48.38):
            g.block((s*13.21,t,-.63),(1.6,3.79,22.39),steel)
            g.block((s*12.33,t,-.33),(.34,.71,17.41),gold)
            g.block((s*12.22,t,3.74),(.22,.31,7.92),amber)
        for z in (-8.,5.):
            g.block((s*12.81,30.,z),(.34,57.,.49),cobalt)
            g.block((s*12.57,30.,z),(.24,57.,.18),amber)
        # Inlaid desert emblems and the smaller flanking pyramidia.
        for j in (0,1,2):
            t=4.23+1.67*j
            q=v(s*(30.61+j*9.91),-1.11,-7.)
            g.plate([q+X*t,q+Z*(t*1.5),q-X*t],gold if j!=1 else bronze)
            g.beam(q+X*t,q+Z*(t*1.5),.22,orange,Y)
            g.beam(q-X*t,q+Z*(t*1.5),.22,orange,Y)
        p=X*s*67.-Y*2.88
        g.taper(p,[(-103.,8.21,7.7),(27.,7.53,7.7),(42.,7.16,7.4)],sand)
        g.block(p+Z*43.,(16.,16.,3.),gold)
        g.taper(p,[(44.6,7.46,7.61),(57.,.1,.1)],marble)
        g.block(p+v(0.,-7.9,12.41),(9.,.71,48.11),cobalt)
        for j in range(3):cartouche(g,p+v(0.,-8.43,-3.+j*15.3),X,2.07)
    g.block((0.,30.,17.54),(34.,60.,15.),ochre)
    g.block((0.,28.,10.17),(26.42,57.,1.46),black)
    for j in range(9):
        g.block((0.,1.65+j*6.53,9.37),(25.91,2.48,.42),cobalt if j%2 else bronze)
        g.block((0.,1.67+j*6.53,9.09),(23.43,.68,.22),amber)
    # Tall front face under the rim of the solar chamber.
    g.block((10.,5.,29.02),(163.61,10.,11.),sand)
    g.block((0.,1.,14.35),(31.,5.11,4.7),cobalt)
    g.block((0.,-.23,16.76),(41.,3.12,.74),gold)
    g.block((0.,-4.73,31.89),(74.,14.61,26.),sand)
    for s in (-1,1):
        g.block((s*24.,-12.31,30.),(2.84,1.18,26.),ochre)
        cartouche(g,v(s*24.,-13.11,30.),X,1.61)
    sun_disk(g,v(0.,-13.28,39.12),3.91)
    # Triads in enamel give the portal a silhouette through both arches.
    for j in range(3):
        for k in range(j+1):
            p=v((2*k-j)*3.26,-12.24,32.27-5.22*j)
            g.plate([p-X*3.1,p+X*3.1,p+Z*5.36],amber)
            for a,b in [(-X*3.1,X*3.1),(X*3.1,Z*5.36),(Z*5.36,-X*3.1)]:
                g.beam(p+a,p+b,.23,gold,Y)
    g.obj("HorizonGate")

    g=Model()
    # North face. This broad pylon also conceals the service void above
    # the lower tunnel without obstructing the crossing at height 59.
    g.block((0.,-.51,38.52),(121.,16.12,17.64),sand)
    g.taper(v(0.,-3.1,0.),[(45.12,77.,11.38),(65.11,69.,10.72),(82.,63.,10.1)],sand)
    for z in (44.61,64.68,79.48):
        w=75.3-(z-44.61)*.57
        g.block((0.,-14.18,z),(w*2.,3.86,.94),ochre)
        g.block((0.,-14.94,z+.87),(w*2.-.54,2.38,.71),gold)
    for s in (-1,1):
        for j in range(5):
            p=v(s*(12.67+j*8.01),-14.21,55.22)
            cartouche(g,p,X,2.16,ochre)
        g.block(v(s*43.2,-13.7,71.74),(4.97,1.12,15.),sand)
    # Pyramidal crown, built as successively inset courses. The chamber
    # spans the inner court, based on a 45 degree diagonal truss.
    for j in range(10):
        w=67.-j*6.04
        z=80.72+3.99*j
        p=v(j*1.1,61.,0.)
        g.taper(p,[(z,w,w),(z+4.06,w-5.73,w-5.73)],ochre if j in (0,7) else sand)
        if j in (1,7,9):
            g.block(p+Z*(z+.21),(w*2.+1.81,w*2.+1.42,.62),gold)
    g.taper(v(11.,61.,0.),[(120.38,7.66,7.8),(127.32,.08,.08)],gold)
    g.block((54.,68.,81.06),(127.,127.,4.67),ochre)
    g.block((82.,68.,84.46),(68.,125.,2.71),gold)
    g.block((0.,-8.1,81.98),(129.,12.51,2.44),sand)
    g.obj("Pyramidion")


def build():
    processional()
    transfer()
    portal()
    iris()
