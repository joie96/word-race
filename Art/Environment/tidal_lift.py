"""An amber elevator hood over the dry climb of Sunken Grid.

Sweep the actual right and up vectors of the branch. Both mouths curve
away from the upright shaft. Sockets are separate fittings so the runtime
gets the exact lamp positions from the same transforms as the collars.
"""
from functools import lru_cache
from atelier import *
from setting import heading, unit

MID = 2506.
BAYS = 8
SPAN = 11.6
SIDES = (-1,1)


def headworks():
    # Four compression legs on two concrete floats. The near and far edge
    # are staggered so the vessel becomes visible as the car crests the lift.
    g=Cast()
    for s in SIDES:
        base=X*s*22.87
        g.rounded(base-Z*112.,10.321,19.927,12.549,8.21,marine)
        g.rounded(base-Z*99.164,10.117,19.686,1.256,7.99,silver)
        for t in SIDES:
            p=base+Y*(t*9.817)
            g.lathe(p,[(-100.,9.26),(-93.,9.46),(-92.,8.186),
                       (-42.,7.53),(-37.,8.886),(-32.,8.886),
                       (-30.,7.773),(7.13,7.913),(11.3,7.551)],ivory,40)
            g.ring(p-Z*34.54,8.83,.354,marine,1.336,40)
            g.ring(p-Z*32.87,8.936,.199,cyan_lamp,.278,40)
            g.ring(p-Z*96.42,9.43,.327,teal,.398,40)
            for k in range(10):
                a=az(k*tau/10)
                g.beam(p+a*8.331-Z*91.,p+a*7.729-Z*41.,.487,silver,a,.258)
                g.beam(p+a*7.932-Z*29.84,p+a*8.071+Z*6.738,.163,gunmetal,a,.241)
            g.lathe(p,[(6.71,8.124),(7.16,8.637),(10.17,8.637),
                       (12.867,7.85),(13.06,6.937)],gunmetal,40)
            g.ring(p+Z*8.14,8.623,.196,cyan_lamp,.379,40)
            g.ring(p+Z*10.4,8.688,.391,brass,.439,40)
            g.lathe(p,[(11.72,7.864),(12.48,8.04),(13.683,7.281),
                       (13.997,6.37),(14.237,1.031)],sand,40)
        # Curved bronze retaining plates, long white fins and blue enamel.
        for k in range(4):
            q=base-X*s*8.165+Z*(k*3.426-.832)
            g.rounded(q,1.186,14.427,1.61,.917,sand)
            g.rounded(q-Z*1.537,1.241,13.807,.126,.816,brass)
        g.rounded(base-X*s*7.363+Z*11.116,2.369,14.328,1.804,1.28,gunmetal)
        g.box(base-X*s*9.647+Z*11.397,X*.163,Y*12.964,Z*.172,amber_lamp)
        g.box(base-X*s*9.673+Z*10.856,X*.137,Y*12.964,Z*.117,gold)
        fin=v(s*13.986,-11.81,0.)
        g.plaque(fin,Y,Z,[(-5.,-14.),(4.,-14.),(3.2,9.17),(.22,15.68),
                          (-7.36,20.23),(-8.98,20.33),(-7.41,6.48)],2.14,porcelain)
        g.plaque(fin-X*s*1.04,Y,Z,[(-5.3,-4.),(2.42,-4.),(2.61,8.63),
                                   (-6.83,13.17)],.436,marine)
        g.box(fin-X*s*1.35+Z*4.4-Y*4.,X*.298,Y*.473,Z*7.73,ivory)
        g.box(fin-X*s*1.615+Z*4.16-Y*4.,X*.105,Y*.208,Z*6.67,cyan_lamp)
        # Longitudinal bracket under the fin and shaded returns.
        g.box(base-Z*11.78+X*(-7.1*s),X*2.661,Y*14.36,Z*1.809,gunmetal)
        for off in (-9.,9.):
            g.beam(base+Y*off-Z*37.,X*(14.*s)+Y*off-Z*11.7,1.41,teal,Y,1.732)
    g.finish("CrestPiers",2)


def funnel():
    # The vent sits on the main terminal. The engine gets the mouth height
    # with a separate transform so a distant plume stays pinned to its rim.
    g=Cast()
    g.lathe(O,[(-52.,10.345),(-48.,11.7),(-45.,11.7),(-44.1,8.357),
               (-10.897,5.1),(-9.78,6.145),(-2.51,6.145)],ivory,40)
    for h,r,w,m in ((-45.5,11.78,.41,gunmetal),(-31.,7.24,.26,teal),
                    (-17.53,5.926,.294,gunmetal),(-9.,6.327,.431,orange)):
        g.ring(Z*h,r,w,m,w*2.,40)
    for i in range(12):
        a,b=rotate2(tau*i/12)
        g.beam(a*8.295-Z*44.68,a*5.387-Z*11.54,.272,teal,a,.424)
        g.box(a*6.143-Z*6.028,a*.489,b*.687,Z*2.084,gunmetal)
        g.box(a*6.616-Z*6.124,a*.221,b*.454,Z*1.661,brass)
    g.lathe(O,[(-3.78,6.172),(-2.827,6.935),(-.98,6.936),(-.19,6.319)],gunmetal,40)
    g.ring(-Z*1.481,6.867,.232,amber_lamp,.284,40)
    g.disc(-Z*.343,Z,5.971,.683,ink,40)
    g.finish("TerminalVent",2)


def model():
    headworks()
    funnel()
    g=Cast()
    start=-SPAN*BAYS*.5
    def extrusion(section,a,b,coat,n=None):
        # Clockwise in x/z gives a cap facing along +Y.
        if sum(x*z1-x1*z for (x,z),(x1,z1) in zip(section,section[1:]+section[:1]))>0:
            section=section[::-1]
        if n is None:n=max(1,int((b-a)/1.44+.99))
        g.rings([[v(x,y,z) for x,z in section] for y in np.linspace(a,b,n+1)],coat)

    def extrusion_bar(p,a,b,depth,width,coat,bevel=.0):
        x,z=p
        u,w=width/2,depth/2
        k=min(bevel,u*.86,w*.86)
        loop=[(-u,-w),(u,-w),(u,w),(-u,w)]
        if k>.0:
            loop=[(-u+k,-w),(u-k,-w),(u,-w+k),(u,w-k),
                  (u-k,w),(-u+k,w),(-u,w-k),(-u,-w+k)]
        extrusion([(x+j,z+h) for j,h in loop],a,b,coat)

    # Continuous pressure shell. The upper fascia folds behind the lining.
    for s in SIDES:
        side=[(12.81,-2.14),(12.81,6.17),(9.02,11.31),(7.63,12.76),
              (0.,12.76),(0.,13.61),(8.86,13.61),(13.94,6.73),(13.94,-2.14)]
        # Open at the centre avoids a buried vertical wall down the roof.
        arcs=[[v(s*x,y,z) for x,z in side[:5]] for y in np.linspace(start,-start,73)]
        g.sheet(arcs,gunmetal)
        g.sheet([[v(s*x,y,z) for x,z in side[5:]+side[:1]] for y in np.linspace(start,-start,73)],ivory)
        extrusion_bar((s*13.966,3.8),start,-start,1.66,.594,teal,.18)
        extrusion_bar((s*14.19,3.55),start,-start,.176,.198,cyan_lamp,.041)
        extrusion_bar((s*12.69,1.29),start,-start,1.83,.57,gunmetal,.166)
        extrusion_bar((s*12.337,1.89),start,-start,.17,.29,silver,.063)
        extrusion_bar((s*12.53,4.23),start,-start,2.77,.671,ink,.17)
        extrusion_bar((s*12.29,4.19),start,-start,.41,.42,brass,.151)
        extrusion_bar((s*12.29,3.26),start,-start,.356,.41,silver,.089)
        extrusion_bar((s*12.073,3.69),start,-start,.104,.211,amber_lamp,.048)
        # Sleeves under the guard, leaving both forks and their supports clear.
        extrusion_bar((s*11.256,-1.323),start,-start,.43,3.79,gunmetal,.119)
        extrusion_bar((s*10.9,-1.187),start,-start,.152,2.3,teal,.051)
    extrusion_bar((0.,12.39),start,-start,.792,15.92,brass,.214)
    extrusion_bar((0.,12.02),start,-start,.457,5.68,heat,.172)
    extrusion_bar((0.,11.717),start,-start,.34,1.071,orange,.157)

    for i in range(BAYS):
        lo=start+SPAN*i
        hi=lo+SPAN
        y=(lo+hi)*.5
        for s in SIDES:
            # Outer and inner light strips with three recessed glass sections.
            extrusion_bar((s*4.77,12.01),lo+.341,hi-.341,.52,3.88,orange,.21)
            extrusion_bar((s*6.871,11.981),lo,hi,.57,.327,silver,.094)
            for cell in range(3):
                a=lo+cell*SPAN/3+.18
                b=a+SPAN/3-.36
                extrusion_bar((s*1.72,11.762),a,b,.321,1.492,amber_lamp,.148)
                extrusion_bar((s*4.823,11.717),a,b,.253,2.91,heat,.097)
                extrusion_bar((s*6.997,12.032),a,b,.443,.501,amber_lamp,.141)

            armour=[(12.092,5.72),(12.4,6.48),(8.014,12.519),(7.184,12.115),
                    (7.21,11.793),(11.543,5.942)]
            extrusion([(s*x,z) for x,z in armour],lo+.49,hi-.49,sand)
            extrusion_bar((s*12.241,5.704),lo+.411,hi-.411,.792,.876,silver,.116)
            extrusion_bar((s*12.304,2.534),lo+.316,hi-.316,.514,.603,ivory,.123)
            n=v(s*.804,0.,.595)
            rail=v(-s*.595,0.,.804)
            a=v(s*9.39,y,8.854)-n*.224
            # Narrow embossed access panel on the inclined face.
            def plate(center,w,d,h,slot):
                edge=[center+n*h*j+rail*w*k for j,k in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                extrusion([(p.x,p.z) for p in edge],y-d,y+d,slot)
            plate(a+n*.163,1.947,3.661,.19,gunmetal)
            plate(a+n*.012,1.782,3.432,.093,ivory)
            plate(a-n*.089-rail*.991,.176,3.43,.047,brass)
            for sign in SIDES:
                p=a-n*.09+Y*sign*2.85
                for t in SIDES:
                    g.disc(p+rail*t*1.361,n,.085,.134,gunmetal,8)
            for j in range(7):
                g.box(a-n*.101+rail*.57+Y*(j-3)*.51,n*.049,Y*.143,
                      rail*.398+Y*.167,gunmetal if i%2 else amber)
            # The pipe shoes alternate between bays. A glazed light runs
            # underneath the machinery so the rail still reads in silhouette.
            for j in SIDES:
                p=v(s*12.23,y+j*3.49,3.673)
                g.box(p,X*.24,Y*.347,Z*.918,gunmetal)
                for h in (3.26,4.19):
                    g.disc(v(s*11.998,p.y,h),X,.164,.22,brass,12)
                    g.disc(v(s*11.882,p.y,h),X,.087,.112,silver,6)

    # Rolled ribs run across the cassette seams, and return on the outside.
    for i in range(BAYS+1):
        y=start+SPAN*i
        end=i in (0,BAYS)
        for s in SIDES:
            curve=[(12.699,-1.986),(12.701,5.63),(11.904,7.01),(8.31,11.739),
                   (7.01,12.29),(0.,12.29)]
            def rib(offset,w,d,coat):
                for (x,z),(u,h) in zip(curve[:-1],curve[1:]):
                    a=v(x*s,y+offset,z)
                    b=v(u*s,y+offset,h)
                    e=(b-a).normalized()*.064
                    g.beam(a-e,b+e,w,coat,Y,d)
            rib(0.,.621,.386,ink)
            rib(-.319,.68,.093,brass)
            rib(.319,.68,.093,brass)
            if end:
                rib(0.,.743,.187,amber_lamp)
                sign=1 if i else -1
                lip=[(12.02,-2.17),(12.02,5.89),(7.714,11.539),(0.,11.539),
                     (0.,14.171),(8.891,14.171),(14.472,6.722),(14.472,-2.17)]
                extrusion([(s*x,z) for x,z in lip],y-.478,y+.478,gunmetal)
                u=y+.543*sign
                for (x,z),(x1,z1) in zip(lip[4:-1],lip[5:]):
                    g.beam(v(s*x,u,z-.3),v(s*x1,u,z1-.3),.196,silver,Y,.123)
                for j in range(5):
                    p=v(s*(12.981-j*.99),u,6.143+j*1.316)
                    g.disc(p,Y,.344,.346,brass,16)
                    g.disc(p+Y*.16*sign,Y,.207,.19,amber_lamp,16)
            else:
                g.beam(v(14.*s,y,-1.74),v(14.*s,y,6.6),.386,gunmetal,Y,.408)
                g.beam(v(14.*s,y,6.6),v(8.76*s,y,13.686),.37,teal,Y,.408)
                g.beam(v(8.76*s,y,13.686),v(0.,y,13.686),.34,teal,Y,.408)

    # Transform in Blender once. Use the same baked road samples as the race,
    # including their camber. A single shared origin preserves GPU precision.
    source=Setting("sc1",{})
    root,frame,_=source.at(MID,7)
    def relative(q):
        x,z,b=q@frame.T
        return v(x,-b,z)
    @lru_cache(maxsize=None)
    def knot(d):
        p,m,_=source.at(MID+d,7)
        return relative(p-root),relative(m[0]),relative(m[1])
    def wrap(p):
        origin,right,up=knot(p.y)
        return origin+right*p.x+up*p.z
    g.vertices=[wrap(p) for p in g.vertices]
    g.finish("LiftHousing",2)

    # Two faceted prismatic lamps in a swivel housing.
    g=Cast()
    for s in SIDES:
        p=X*7.68*s
        g.rounded(p,1.28,.689,.47,.223,gunmetal)
        g.rounded(p-Z*.48,1.08,.535,.184,.146,brass)
        g.rounded(p-Z*.654,.927,.398,.183,.16,amber_lamp)
        for j in SIDES:
            g.disc(p+Y*.693*j,Y,.353,.197,amber,16)
            g.disc(p+Y*.783*j,Y,.179,.157,ink,8)
    g.finish("LiftPrism",1)


def place(s):
    if s.key!="sc1":return
    p,b,_=s.at(2596.,7)
    if not s.put("CrestPiers",p,heading(unit(-b[2]*np.array([1.,0.,1.])))):
        raise ValueError("Piers must clear the crest and pressure tube")
    for dock in s.anchors("TideWorks"):
        if not s.attach("TerminalVent",dock,(78.13,22.,57.7)):
            raise ValueError("Check exhaust on the upper route")
    p,b,_=s.at(MID,7)
    if not s.put("LiftHousing",p,b):
        raise ValueError("Elevator hood crosses a racing or camera path")
    for bay in range(1,BAYS,2):
        p,b,_=s.at(MID+SPAN*(bay-BAYS/2),7)
        if not s.put("LiftPrism",p+b[1]*11.631,b):
            raise ValueError("Lamp interferes with the upper lift")
