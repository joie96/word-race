"""Tour-specific close-up assemblies, authored in Blender's local +Z up frame.
One mesh per assembly. Material indices use the shared Atelier finishes,
including the same CC0 surfaces, bevel occlusion and light slots.
"""
import sys
from pathlib import Path
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'Environment'))
from atelier import *


def collar(g,p,a,b,radius,thick,colour,bulbs=12,bulb=cyan_lamp):
    """Bolted lip with a recessed locking ring around a circular opening."""
    n=a.cross(b).normalized()
    g.hoop(p,a,b,radius,thick,.24,colour,44)
    g.hoop(p+n*.115,a,b,radius-thick*1.03,.076,.17,gunmetal,44)
    for k in range(bulbs):
        t=tau*(k+.5)/bulbs
        e=a*cos(t)+b*sin(t)
        d=b*cos(t)-a*sin(t)
        q=p+e*radius+n*.246
        g.box(q,e*thick*.68,d*thick*.83,n*.071,ink)
        g.button(q+n*.087,a,b,thick*.45,.09,bulb if k%3==0 else silver,8)


def basket(g,p,r,h,panels,colour,light):
    """Glass lantern with a weather lip, upright ribs and interior lights."""
    g.lathe(p,[(0.,r*.9),(.25*h,r),(.78*h,r),(.90*h,r*.87)],glass,panels*2)
    for i in range(panels):
        a,b=rotate2(tau*i/panels)
        g.beam(p+a*(r*.917),p+a*(r*1.009)+Z*(.79*h),.107,colour)
        g.box(p+a*(r*.954)+Z*h*.83,b*(r*.47*sin(pi/panels)),a*.062,Z*.084,light)
    for z,big,slot in [(.084,.957,gunmetal),(.264,1.008,colour),(.784,1.01,colour),(.923,.903,light)]:
        g.ring(p+Z*h*z,r*big,.115,slot,.081,panels*2)


def flight_lounge():
    """A suspended skyport lounge. Lift jets under the promenade, twin
    swept tail fins, a cantilevered observation deck and a landing light."""
    g=Cast()
    g.lathe(O,[(-13.,2.8),(-12.2,3.8),(-9.8,4.4),(-7.3,4.4),(-5.3,7.36),
               (-2.44,11.3),(-1.6,12.42),(.18,12.42),(.83,11.3)],porcelain,48)
    for z,r,w,h,c in [(-12.8,3.2,.23,.17,teal),(-11.82,3.83,.23,.29,cyan_lamp),
                       (-9.1,4.51,.19,.52,gunmetal),(-5.74,7.09,.38,.19,amber),
                       (-2.41,11.69,.36,.33,blue),(-1.24,12.48,.21,.56,gunmetal),
                       (-1.07,12.68,.083,.086,cyan_lamp),(.23,12.45,.078,.147,amber)]:
        g.ring(Z*z,r,w,c,h,48)
    for i in range(10):
        a,b=rotate2(tau*i/10.)
        p=a*9.94-Z*3.48
        g.swept(p-Z*2.08,p+Z*.85,1.17,1.61,gunmetal)
        g.button(p-Z*2.08,X,Y,1.11,.36,teal)
        g.button(p-Z*2.34,X,Y,.86,.27,cyan_lamp)
        g.beam(p+a*.4,p-a*6.-Z*4.8,.24,silver)
        for j in range(2):
            q=a*(10.3+j*1.36)+Z*(1.48-j*.325)
            g.beam(q-b*2.38,q+b*2.38,.118,ivory)
    basket(g,Z*.71,8.27,5.6,26,silver,white_lamp)
    g.lathe(O,[(5.73,9.24),(6.13,9.24),(6.83,6.17),(7.22,5.44)],ivory,40)
    g.ring(Z*6.16,9.17,.089,teal,.165,44)
    basket(g,Z*7.23,4.95,2.52,18,gunmetal,cyan_lamp)
    g.button(Z*9.66,X,Y,5.16,.41,ivory)
    for side in (-1,1):
        p=X*side*6.8+Y*3.79
        g.plaque(p,Y,Z,[(-6.,1.),(-5.4,6.2),(4.5,17.4),(6.,17.9),(5.4,4.7),(1.,1.)],.91,blue)
        g.plaque(p+X*side*.48,Y,Z,[(-3.4,7.),(4.54,16.3),(4.94,15.1),(-1.,7.)],.12,ivory)
        g.button(p+Y*5.2+Z*17.64,X,Y,.53,.27,red_lamp)
        g.tube(p+Y*5.1+Z*10.,X*side*2.5+Z*6.,.24,silver)
    g.disc(Z*12.14,Z,.24,5.3,gunmetal)
    g.button(Z*14.77,X,Y,.51,.91,amber_lamp)
    g.finish('FlightLounge',2,angle=.91)

def bathyscope():
    """A fixed reef observatory. A domed viewport, hull ribs, bathymetry
    lights, ballast cylinders and an access hatch above a tapered foot."""
    g=Cast()
    g.lathe(O,[(-157.,3.52),(-9.,3.52),(-7.3,5.6),(-6.3,5.6),(-5.4,4.)],gunmetal,28)
    for i in range(8):
        a,b=rotate2(tau*i/8.)
        g.box(-Z*32.+a*3.58,a*.24,b*.51,Z*24.,marine)
        g.box(-Z*21.+a*3.87,a*.07,b*.14,Z*10.,cyan_lamp)
    for z in (-31.,-13.,-7.):g.ring(Z*z,3.8,.47,silver,.23,28)
    g.ellipsoid(O,(7.7,7.36,7.6),marine,40,22)
    for i in range(7):
        a,b=rotate2(i*pi/7.)
        g.hoop(O,a,Z,7.58,.22,.21,teal,36)
    # Plane (X,Z) faces -Y, toward the road.
    q=-Y*6.37
    g.spin(q,X,Z,[(-1.92,5.64),(-1.11,6.11),(-.83,6.11),(-.31,5.79),(.34,5.79),(.86,5.34)],ivory,44)
    g.spin(q,X,Z,[(.86,5.21),(1.2,5.21),(1.35,4.76),(1.38,4.41)],orange,44)
    collar(g,q-Y*1.48,X,Z,4.9,.37,brass,24,white_lamp)
    g.spin(q,X,Z,[(1.42,4.51),(1.95,4.26),(2.63,3.62),(3.06,2.7),(3.31,1.51),(3.44,.43)],glass,48)
    g.hoop(q-Y*1.79,X,Z,4.42,.09,.097,cyan_lamp,52)
    for side in (-1,1):
        a=X*side
        p=a*7.52+Y*1.41
        g.lathe(p,[(-6.24,1.21),(-5.98,1.63),(-5.3,2.05),(4.07,2.05),(5.07,1.76),(5.28,1.2)],amber,20)
        for h in (-4.2,-3.87,2.1,2.45):g.ring(p+Z*h,2.041,.124,gunmetal,.113,24)
        q=p+Z*5.4
        g.cable([q,q+Z*.91,q-a*1.24+Z*1.68,q-a*3.3+Z*1.69],.248,ink,10)
        g.beam(p-a*.74,p-Y*5.17+Z*.83,.52,gunmetal)
        q=p-Y*5.54+Z*.83
        g.button(q,X,Z,1.37,1.26,ivory)
        g.button(q-Y*.67,X,Z,1.18,.35,ink)
        g.button(q-Y*.93,X,Z,.96,.29,cyan_lamp)
    g.button(Z*7.1,X,Y,3.33,1.24,gunmetal)
    g.button(Z*7.85,X,Y,2.96,.41,amber)
    g.ring(Z*8.01,2.37,.11,amber_lamp,.19)
    g.tube(Y*1.51+Z*7.,Y*1.51+Z*12.7,.26,silver)
    g.button(Y*1.51+Z*12.7,X,Y,.44,1.01,red_lamp)
    g.finish('Bathyscope',2,angle=.91)


def tidal_fork():
    """A navigation landmark above the waterline. The arch is open so the
    open sea stays visible through the buoy. A slender service ladder sits aft."""
    g=Cast()
    g.lathe(O,[(-13.,2.8),(-4.3,2.8),(-2.,8.81),(.83,9.1),(2.31,8.52),(2.42,7.51)],ivory,36)
    for z,r,h,c in [(0.,9.1,.69,scarlet),(1.68,8.83,.24,gunmetal),(2.64,6.71,.41,teal),
                    (3.17,6.19,.25,gunmetal),(3.59,5.83,.16,amber_lamp)]:
        g.ring(Z*z,r,.52,c,h,36)
    g.disc(Z*3.5,Z,5.85,.61,ivory)
    for side in (-1,1):
        a=X*side
        anchor=Z*3.64+a*3.59
        g.taper(anchor,[(0.,1.62,2.61),(2.4,1.58,2.19),(5.8,1.22,1.6),(24.4,.62,.86)],marine)
        g.beam(anchor-Z*.08,anchor+Z*22.+a*2.52,.47,teal)
        g.beam(anchor+Z*2.,anchor+Z*22.+Y*1.81,.22,silver)
        for h in range(6,23,4):
            q=anchor+Z*h
            g.beam(q-a*1.16,q+a*2.12,.22,ivory)
            g.beam(q+a*1.94,q+a*1.94+Z*2.8,.166,amber_lamp)
    g.rounded(Z*27.71,5.34,2.55,.61,.8,ivory)
    g.button(Z*29.12,X,Y,3.6,1.41,teal)
    basket(g,Z*29.74,2.9,4.76,16,ivory,amber_lamp)
    g.lathe(O,[(34.,3.6),(34.66,3.26),(35.74,1.61),(36.11,.63)],scarlet,28)
    g.disc(Z*38.16,Z,.187,5.15,ivory)
    g.button(Z*41.,X,Y,.47,.97,red_lamp)
    for x in (-.68,.68):g.tube(v(x,2.,3.6),v(x,2.,27.),.108,amber)
    for i in range(24):g.beam(v(-.68,2.,4.+i*.99),v(.68,2.,4.+i*.99),.071,silver)
    g.finish('TidalFork',2,angle=.8)

def lift_house():
    """Snow-cut lift engine with a forward gantry, open sheaves, hydraulic
    tensioners and a snow cornice that carries the windswept roof profile."""
    g=Cast()
    g.taper(O,[(-157.,6.73,5.6),(-16.,6.73,5.6),(-5.41,8.17,6.1),(-1.,8.17,6.1)],gunmetal)
    for side in (-1,1):
        a=X*side
        g.beam(a*6.37-Y*5.36-Z*46.,a*6.37-Y*5.36-Z*12.,.82,silver)
        g.beam(a*6.84-Y*6.34-Z*12.,a*6.84-Y*6.34-Z*4.,.14,cyan_lamp)
        g.box(a*8.52-Z*2.,X*1.72,Y*5.38,Z*1.8,scarlet)
    g.rounded(-Z*.64,12.41,7.27,.87,1.12,cobalt)
    g.rounded(Z*.25,12.57,7.36,.28,1.22,snow)
    g.rounded(Z*1.33,9.78,5.41,1.11,1.,ivory)
    g.rounded(Z*4.43,9.38,4.91,2.1,1.64,glass)
    for j in range(-4,5):g.box(X*(j*1.9)-Y*4.98+Z*4.64,X*.121,Y*.161,Z*2.39,teal)
    g.plaque(O,X,Z,[(-11.,6.6),(-10.31,7.48),(-1.3,10.74),(2.63,10.74),(10.91,7.2),(11.,6.6)],13.,scarlet)
    g.plaque(O,X,Z,[(-11.74,7.4),(-10.31,8.31),(-1.3,11.38),(2.91,11.5),(11.69,7.5),(11.72,6.98),
                     (2.76,10.41),(-1.3,10.29),(-11.38,6.67)],14.12,snow)
    for side in (-1,1):
        a=X*side
        q=a*8.04-Y*6.31+Z*1.2
        g.button(q,X,Z,3.54,.71,ink)
        g.hoop(q-Y*.52,X,Z,3.44,.26,.28,amber,32)
        g.hoop(q-Y*.62,X,Z,2.89,.15,.18,silver,32)
        for i in range(10):
            spoke=X*cos(i*pi*.2)+Z*sin(i*pi*.2)
            g.beam(q-Y*.52,q-Y*.52+spoke*2.84,.184,gunmetal,ref=Y)
        g.button(q-Y*.62,X,Z,1.38,.67,cobalt)
        g.button(q-Y*.99,X,Z,.78,.28,white_lamp)
        g.beam(q+Z*3.47,q+Z*3.47+a*3.71,.145,ink)
        g.tube(q+a*3.,q+Z*3.91+a*3.,.31,silver)
        for k in range(8):
            b=q+Z*3.92+a*3.-Y*.33
            g.swept(b+X*(.5*k),b+X*(.5*k+.26)-Z*(.84+.32*cos(k)),.18,.013,frost,7)
    g.finish('LiftHouse',2,angle=.91)

def solar_falcon():
    """The solar disk is supported by a pair of articulated faience wings.
    Each gold feather has an inset blue enamel face and a stepped tip."""
    g=Cast()
    g.taper(O,[(-157.,3.12,3.54),(-9.,3.12,3.54),(-3.2,2.4,2.48),(.1,2.4,2.48)],sand)
    g.rounded(-Z*6.37,3.51,3.72,.61,.8,cobalt)
    for h in (-7.16,-5.7):g.rounded(Z*h,3.57,3.84,.174,.41,gold)
    for side in (-1,1):
        a=X*side
        g.plaque(O,a,Z,[(.2,-2.14),(5.37,-2.87),(13.5,.4),(21.72,6.14),
                         (19.57,5.86),(5.47,2.36),(.21,1.24)],1.26,brass)
        # Common leading spar carries the ten enamelled pivot pins.
        g.cable([a*(3.46+k*1.41)+Z*(1.46+4.41*(k/9.)**2)-Y*1.04
                 for k in range(10)],.285,gold,10)
        for k in range(10):
            t=k/9.
            p=a*(3.46+k*1.41)+Z*(1.46+4.41*t*t)
            spread=1.46+.76*t
            h=6.01-2.52*t*t
            center=p+a*spread*.5
            v=Z*(-h)+a*(-1.16+3.46*t)
            g.beam(p-Y*1.03,center+v*.082-Y*.77,.163,brass,ref=Y)
            wing=v.normalized()
            transverse=Y.cross(wing).normalized()
            g.plaque(center-Y*.78,transverse,wing,[(-.86,0.),(-.78,h*.83),(.0,h),(.78,h*.84),(.86,0.)],.42,gold)
            g.plaque(center-Y*1.02,transverse,wing,[(-.63,.18),(-.58,h*.77),(.0,h-.42),
                         (.58,h*.77),(.63,.18)],.095,[cobalt,turquoise,garnet,turquoise][k%4])
            g.beam(center-Y*1.13+wing*.44,center-Y*1.13+wing*h*.71,.055,gold,ref=Y)
            g.button(p+Z*.13-Y*1.28,X,Z,.49,.28,gold,10)
            g.button(p+Z*.13-Y*1.46,X,Z,.28,.14,teal,10)
    q=-Y*1.26
    g.button(q,X,Z,4.71,2.61,brass,48)
    g.button(q-Y*1.21,X,Z,4.22,.58,cobalt,48)
    g.hoop(q-Y*1.56,X,Z,4.08,.14,.12,gold,52)
    for j in range(24):
        t=tau*j/24.
        u=X*cos(t)+Z*sin(t)
        axis=-X*sin(t)+Z*cos(t)
        g.box(q-Y*1.51+u*3.59,u*.34,axis*.16,Y*.14,gold if j%3 else amber_lamp)
    g.button(q-Y*1.64,X,Z,3.01,.44,amber_lamp,40)
    g.spin(q,X,Z,[(1.94,2.83),(2.18,2.74),(2.76,1.94),(2.99,.92),(3.1,.24)],gold,40)
    g.finish('SolarFalcon',2,angle=.91)


def seed_vault():
    """A botanical terrace clamped into the rainforest. The open copper
    ribs echo a seed capsule. The actual plants use our foliage materials."""
    g=Cast()
    g.lathe(O,[(-116.,2.96),(-9.,2.96),(-6.,5.18),(-3.9,8.48),(-2.01,10.38),
               (-.13,10.71),(.37,9.97)],darkwood,36)
    g.button(Z*.29,X,Y,9.81,.32,pine)
    for z,r,h,c in [(-9.,3.18,.54,gunmetal),(-6.,5.34,.24,gold),(-3.92,8.62,.31,jade),
                    (-2.,10.51,.64,brass),(-1.43,10.68,.22,turquoise),(-.19,10.87,.13,gold)]:
        g.ring(Z*z,r,.251,c,h,36)
    for k in range(12):
        a,b=rotate2(tau*k/12.)
        pts=[a*x+Z*z for x,z in [(2.63,-11.2),(4.12,-6.8),(9.46,-3.47),(11.3,-1.34),
             (11.4,2.1),(10.43,6.21),(8.64,9.2),(5.98,12.05),(1.54,14.23)]]
        above=k not in (7,8,9,10,11)
        g.cable(pts if above else pts[:5],.271,brass,10)
        g.cable([p+a*.211 for p in (pts if above else pts[:5])],.086,celadon)
        q=a*11.37-Z*1.13
        g.button(q,b,Z,.91,1.2,ink)
        g.button(q+a*.63,b,Z,.65,.32,turquoise)
        g.button(q+a*.84,b,Z,.33,.13,lime_lamp)
        if above:
            g.button(pts[5],b,Z,.52,.73,gold)
            g.button(pts[5]+a*.42,b,Z,.33,.51,amber_lamp)
    g.button(Z*14.19,X,Y,2.23,.71,brass)
    g.ring(Z*14.57,1.83,.21,teal,.23,28)
    g.ellipsoid(Z*15.1,(1.47,1.47,1.72),pool,18,14)
    g.finish('SeedVault',2,angle=1.)

def orrery():
    """Freestanding radio array with three skewed orbits and paired moons."""
    g=Cast()
    g.ellipsoid(O,(5.2,5.2,5.2),cobalt,44,24)
    g.lathe(O,[(-14.65,1.34),(-12.72,2.52),(-8.66,2.52),(-6.07,4.48),(-5.32,4.34),
               (-4.2,3.8)],gunmetal,28)
    for z,r,c in [(-11.5,2.58,amber),(-10.7,2.57,white_lamp),(-9.8,2.61,amber),
                  (-6.22,4.57,porcelain),(-5.,4.46,cyan_lamp)]:
        g.ring(Z*z,r,.19,c,.22,32)
    for k in range(3):
        a,b=rotate2(.73*k+1.23)
        b=(b+Z*(.41+1.26*k)).normalized()
        n=a.cross(b).normalized()
        r=9.8+3.46*k
        g.hoop(O,a,b,r,.23,.47,porcelain,72)
        g.hoop(O,a,b,r+.287,.089,.22,[amber_lamp,cyan_lamp,pink_lamp][k],72)
        g.hoop(O,a,b,r-.64,.14,.33,cobalt,72)
        for j in range(12):
            t=tau*(j+.63*k)/12.
            axis=a*cos(t)+b*sin(t)
            d=a*sin(t)-b*cos(t)
            p=axis*r
            if j in (0,6):
                g.disc(p,axis,1.57,1.73,gunmetal,16)
                g.disc(p+axis*1.1,axis,1.22,1.47,[amber,teal,lavender][k],16)
                g.ellipsoid(p+axis*2.39,(1.59,)*3,[amber_lamp,cyan_lamp,pink_lamp][k],18,12)
            else:
                g.box(p-axis*.27,d*.54,n*.61,axis*.89,gunmetal)
                for side in (-1,1):
                    g.box(p-axis*.27+n*side*.634,d*.36,n*.083,axis*.58,amber)
    g.hoop(O,X,Z,5.18,.44,.44,ivory,48)
    g.hoop(O,X,Z,5.62,.11,.21,cyan_lamp,48)
    for j in range(6):
        a,b=rotate2(tau*j/6.)
        g.arc(O,a,Z,5.06,5.39,-1.13,1.03,.22,teal,18)
    g.button(-Y*5.1,X,Z,1.73,.62,ink)
    g.button(-Y*5.57,X,Z,1.41,.4,white_lamp)
    g.finish('Orrery',2,angle=.91)


def firebox():
    """A copper blast furnace with exterior feeds, an open fan and bright
    slats. A stone apron extends below ground even over the caldera."""
    g=Cast()
    g.lathe(O,[(-133.,6.87),(-15.27,6.87),(-11.,8.18),(-6.,8.18),(-4.3,7.23),
               (7.,7.23),(11.3,5.32),(14.,5.32)],gunmetal,36)
    for z,r,h,c in [(-12.,8.17,.71,ink),(-6.,8.12,.51,brass),(-4.7,7.83,.21,amber_lamp),
                    (7.,7.27,.41,brass),(8.2,6.93,.19,amber_lamp),
                    (12.31,5.47,.73,silver),(13.68,5.63,.37,ink)]:
        g.ring(Z*z,r,.34,c,h,36)
    g.button(Z*14.09,X,Y,5.4,.51,terracotta)
    g.button(Z*14.38,X,Y,4.68,.37,heat)
    for k in range(12):
        a,b=rotate2(k*tau/12.)
        g.beam(a*6.86+Z*14.96,a*5.86+Z*10.,.52,brass)
        g.box(a*6.99+Z*14.96,a*.58,b*.74,Z*.14,amber_lamp)
        g.box(a*7.26-Z*12.,a*.49,b*.79,Z*6.43,ink)
    for sign in (-1,1):
        a=X*sign
        for j in range(2):
            q=a*(7.42+j*1.75)-Y*(3.52-j*2.4)
            g.cable([q-Z*56.,q+Z*4.4,q+Z*7.67,q+Z*9.18-a*1.39,q+Z*9.8-a*4.68],.81,brass,16)
            for h in range(-27+j,8,7):
                g.button(q+Z*h,X,Y,1.18,.72,gunmetal,14)
                g.button(q+Z*h,X,Y,1.21,.2,amber_lamp,14)
        for j in range(5):
            q=a*5.21-Y*5.1+Z*(.92*j-1.11)
            g.box(q,a*1.66,Y*.34,Z*.24,heat)
            g.box(q+Z*.46,a*1.71,Y*.48,Z*.22,ink)
    q=-Y*7.53+Z*.49
    g.fan(q,X,Z,4.67,1.9,terracotta,amber_lamp,11)
    collar(g,q-Y*.74,X,Z,4.47,.37,silver,24,amber_lamp)
    g.finish('Firebox',2,angle=.91)


def induction_tower():
    """Two copper windings on a porcelain shaft, exposed capacitor bank and
    four insulated high-voltage terminals above a protective blast collar."""
    g=Cast()
    g.lathe(O,[(-140.,4.6),(-9.,4.6),(-6.,6.61),(-2.41,6.61),(-.74,5.24),(.64,5.24),
               (1.72,3.74),(3.8,3.74),(4.23,1.39),(18.1,1.39)],obsidian,32)
    for h,r,c in [(-7.,6.21,brass),(-5.72,6.87,silver),(-1.61,6.27,scarlet),
                  (.51,5.21,white_lamp),(3.74,3.83,cobalt),(4.08,3.67,cyan_lamp)]:
        g.ring(Z*h,r,.24,c,.27,44)
    g.disc(Z*11.,Z,1.64,13.4,cyan_lamp,32)
    for k in range(2):
        pts=[]
        for j in range(112):
            t=j/111.
            a=az(pi*k+tau*t*4.)
            pts.append(Z*(4.41+t*13.23)+a*(3.02+.47*sin(pi*t)))
        g.cable(pts,.31,brass,9)
    for j in range(4):
        a,b=rotate2(tau*(j+.5)/4.)
        q=a*4.68
        g.tube(q-Z*5.4,q+Z*18.1,.42,silver)
        for h in (1.16,4.26,16.3,17.1):
            g.button(q+Z*h,X,Y,.87,.52,ivory,16)
        g.cable([q+Z*17.1,q+Z*19.41,q-a*1.3+Z*20.8,Z*20.8],.277,scarlet,10)
        g.button(q+Z*19.71,X,Y,.756,.78,white_lamp,16)
        for k in range(5):
            g.box(a*6.6+b*(k-2)*.94-Z*4.,a*.61,b*.29,Z*1.21,gunmetal)
            g.box(a*7.26+b*(k-2)*.94-Z*3.86,a*.16,b*.131,Z*.79,cyan_lamp)
    g.button(Z*18.28,X,Y,4.22,1.49,cobalt,40)
    g.button(Z*19.17,X,Y,3.86,.51,silver,40)
    g.button(Z*19.6,X,Y,3.66,.47,cyan_lamp,40)
    g.ellipsoid(Z*21.,(2.69,2.69,2.47),glass,28,16)
    g.ring(Z*21.63,2.66,.16,pink_lamp,.2,36)
    g.finish('InductionTower',2,angle=1.09)


def pressure_walk():
    """Service catwalk, sealed windows and two hatches fitted to the
    existing 20.4 m glass sphere. In open water the guide lights define
    the diameter even when the lower half is behind the ridge."""
    g=Cast()
    for height in (-6.14,6.14):
        rim=20.04
        g.ring(Z*height,rim,.35,gunmetal,.44,64)
        g.ring(Z*(height+.17),rim+.23,.144,ivory,.13,64)
    g.ring(O,21.21,1.51,gunmetal,.61,64)
    g.ring(Z*.3,21.32,1.28,silver,.108,64)
    g.ring(-Z*.185,22.,.195,cobalt,.247,64)
    for h in (.84,1.53):g.ring(Z*h,22.17,.071,brass if h<1. else ivory,.104,64)
    for j in range(32):
        a,b=rotate2(tau*j/32.)
        q=a*22.17
        g.tube(q+Z*.13,q+Z*1.54,.088,gunmetal,7)
        g.beam(a*19.72-Z*3.86,q-Z*.214,.164,brass,ref=b)
        if j%2:continue
        g.box(q+a*.13,a*.148,b*1.77,Z*.25,ink)
        g.box(q+a*.29,a*.087,b*1.46,Z*.174,cyan_lamp if j%8 else amber_lamp)
        if j%4:continue
        line=[a*(20.31*cos(k*.102))+Z*(20.31*sin(k*.102)) for k in range(-9,10)]
        g.cable(line,.305,porcelain,9)
        for k in (-1,1):
            p=a*20.19+Z*k*6.14
            g.button(p,b,Z,.857,.62,cobalt,14)
            g.button(p+a*.32,b,Z,.615,.21,silver,14)
            g.button(p+a*.451,b,Z,.259,.157,white_lamp,10)
    for j in (-1,1):
        a=-j*Y
        q=a*20.39+Z*3.64
        g.button(q,X,Z,2.27,1.52,gunmetal,24)
        g.button(q+a*.93,X,Z,2.04,.47,amber,24)
        g.button(q+a*1.18,X,Z,1.71,.32,marine,24)
        g.hoop(q+a*1.37,X,Z,1.42,.09,.094,cyan_lamp,24)
        for i in range(10):
            t=tau*i/10.
            g.button(q+a*1.19+(X*cos(t)+Z*sin(t))*1.898,X,Z,.104,.206,ink,8)
    g.button(Z*20.31,X,Y,5.64,1.46,gunmetal,32)
    g.ring(Z*20.86,5.23,.412,teal,.68,32)
    g.button(Z*21.49,X,Y,4.27,.82,ivory,32)
    g.ring(Z*22.,3.65,.161,cyan_lamp,.181,32)
    basket(g,Z*21.87,2.42,3.54,10,gunmetal,cyan_lamp)
    g.button(Z*25.17,X,Y,2.58,.51,cobalt)
    g.ellipsoid(Z*25.49,(1.89,1.89,.83),glass,20,8)
    g.finish('PressureWalk',2,angle=.91)


def governor():
    """Oil sumps, inspection plugs and a double bearing supporting a
    matched pair of live cogwheels. Their axes point along local -Y."""
    g=Cast()
    g.plaque(O,X,Z,[(-15.,-7.),(-13.,-11.),(10.,-11.),(15.,-4.),
                   (15.,5.),(11.,9.),(-11.,9.),(-15.,5.)],2.42,ink)
    for x,r in ((-6.5,7.63),(6.5,7.63)):
        q=X*x-Y*1.31
        g.button(q,X,Z,r,.68,gunmetal,32)
        g.hoop(q-Y*.27,X,Z,r-.36,.39,.49,cobalt,40)
        g.hoop(q-Y*.58,X,Z,r-.74,.086,.19,cyan_lamp,40)
        g.tube(q+Y*1.36,q-Y*2.39,1.08,silver,16)
        g.button(q-Y*2.14,X,Z,1.83,.56,brass,16)
        g.button(q-Y*2.54,X,Z,1.37,.64,ivory,10)
        g.button(q-Y*2.92,X,Z,.7,.198,amber_lamp,8)
    for sign in (-1,1):
        a=X*sign
        line=[a*11.31-Z*8.46,a*14.13-Z*7.61,a*15.02-Z*6.23,
              a*15.02+Z*4.68,a*14.29+Z*5.69,a*12.69+Z*6.61]
        g.cable([q-Y*1.58 for q in line],.39,brass,10)
        for j in range(5):
            q=Z*(j*2.15-4.51)+a*15.-Y*1.58
            g.button(q,X,Y,.624,.37,silver,10)
    for j in range(4):
        q=X*(3.92+j*1.74)-Z*8.66-Y*1.11
        g.box(q,X*.7,Y*.34,Z*.79,gunmetal)
        g.button(q-Y*.47,X,Z,.46,.39,amber_lamp if j<3 else red_lamp,8)
    g.finish('Governor',2,angle=.91)


if __name__=='__main__':
    bpy.ops.object.select_all(action='DESELECT')
    palette_rng.seed(97211)
    for fn in (flight_lounge,bathyscope,tidal_fork,lift_house,solar_falcon,seed_vault,
               orrery,firebox,induction_tower,pressure_walk,governor):
        fn()
    for name in MODELS:bpy.data.objects[name].select_set(True)
    result=bpy.ops.export_scene.gltf(
        filepath=str(OUT/'Tour.glb'),export_format='GLB',use_selection=True,
        export_apply=True,export_yup=True,export_vertex_color='ACTIVE',
        export_cameras=False,export_lights=False,export_animations=False)
    assert 'FINISHED' in result
    print('SURVEY KIT',len(MODELS),'assemblies',sum(len(m[1]) for m in MODELS.values()),'triangles')
