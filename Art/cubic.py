"""Architecture for the desert test facility, in Blender's Z-up space.

The two short covers either side of the timing line are straight and only
44 m long. The air cleaners in the middle sector sit well below the deck,
with the intake on top just above the surrounding glass road.
"""
from worlds import (Model, v, X, Y, Z, O, az, rotate2, pi, tau, sin, cos, black,
                    steel, white, pearl, silver, bronze, cyan, led, amber, red,
                    cobalt, carbon, window, marble, royal)


def service_hall():
    g = Model()
    height = 8.53
    # Roof cope, recessed ceiling and a beam carrying the light rail.
    g.rounded(Z*(height+.71), 10.44, 22., .76, .52, black)
    g.block(Z*(height-.02), (19.8,43.92,.17), white)
    g.block(Z*(height-.36), (1.66,44.22,.81), steel)
    g.block(Z*(height-.78), (1.54,44.24,.15), black)
    for sign in (-1,1):
        a = v(14.98*sign,0,-1.23)
        b = v(9.49*sign,0,8.86)
        length=(b-a).length
        up=(b-a).normalized()
        facing=v(-sign*up.z,0,up.x*sign)
        mid=(a+b)*.5
        # The dark aluminium frame contains an array of individually
        # slanted ceramic panels. Warm grazers sit below each one.
        g.box(mid-facing*.583, facing*.639, Y*22., up*(length*.51), black)
        for i in range(11):
            p=mid+Y*(4*i-20.)+facing*.082
            g.box(p,facing*.086,Y*1.98,up*(length*.483),white)
            g.box(p+up*.06+facing*.091,facing*.034,Y*1.883,up*(length*.427),pearl)
            c=p-up*3.93+facing*.318
            g.box(c,facing*.219,Y*1.333,up*.163,steel)
            g.box(c+up*.17,facing*.124,Y*1.242,up*.046,led)
            g.box(c+facing*.212,facing*.021,Y*.85,up*.079,amber)
            for s in (-1,1):
                g.disc(p+Y*(1.71*s)+up*3.65+facing*.14,facing,.11,.08,steel,8)
            g.box(v(sign*5.25,p.y,height-.156),X*4.31,Y*1.95,Z*.112,pearl if i%2 else white)
        for s in (-1,1):
            p=mid+Y*(21.83*s)
            g.box(p,facing*.581,Y*.49,up*(length*.526),steel)
            g.box(p+Y*(.502*s),facing*.17,Y*.023,up*(length*.469),white)
        g.block(v(sign*14.64,0,-2.14), (3.15,44.36,3.8),steel)
        g.block(v(sign*14.8,0,-.213), (2.99,44.21,.17),silver)
        g.block(v(sign*12.98,0,-.17), (.153,44.28,.19),cyan)
        g.block(v(sign*.86,0,height-.573), (.092,44.38,.16),bronze)
        for s in (-1,1):
            g.block(v(sign*4.99,s*21.88,8.77), (9.74,.94,1.51),steel)
            g.block(v(sign*4.99,s*22.38,8.36), (9.11,.073,.135),silver)
        g.block(v(sign*7.42,0,10.05), (2.6,42.2,.27),silver)
        for j in range(12):
            g.block(v(sign*7.42,j*3.5-19.25,10.19),(2.21,3.1,.135),cobalt)
    for j in range(15):
        p=v(0,-20.+j*2.85,height-.85)
        g.block(p,(1.039,2.4,.15),silver)
        g.block(p-Z*.074,(.887,2.16,.104),led)
        g.block(p-Z*.116,(.172,2.17,.063),white)
    for y in (-15.,15.):
        g.block(v(0,y,-3.16), (30.63,2.16,2.09), black)
    g.obj("LabHall")


def cleaner():
    """Air handling plant with a turbine and blue baffles in the conical cap."""
    g=Model()
    g.lathe(O,[(-102.,10.),(-51.,9.2),(-16.,9.1),(-14.,11.),(-8.,11.6),
               (-4.2,12.4),(-1.,12.5),(.1,12.1),(.85,11.31),(2.25,10.),
               (7.72,6.52),(8.2,6.)],pearl,48)
    g.disc(-Z*6., Z,12.6,1.65,black,48)
    g.disc(Z*8.227,Z,5.86,.13,carbon,48)
    g.disc(Z*8.316,Z,2.21,.23,steel,32)
    for j in range(18):
        a,b=rotate2(tau*j/18.)
        c,d=rotate2(tau*(j+.77)/18.)
        g.plate([a*1.82+Z*8.347, c*5.31+Z*8.34, d*.41+c*5.31+Z*8.35,
                 b*.34+a*1.88+Z*8.35],silver)
        g.beam(a*9.39-Z*58.,a*9.21-Z*17.,.214,steel)
        if j%3: continue
        dl=(Z*5.47-a*3.48).normalized()
        out=Z*(-dl.dot(a))+a*dl.z
        p=a*8.283+Z*4.957
        g.box(p+out*.05,out*.115,b*1.811,dl*3.17,cobalt)
        for k in range(5):
            q=p+dl*(k*1.173-2.346)+out*.173
            g.box(q,out*.056,b*1.47,dl*.503,window)
            g.box(q+out*.059,out*.024,b*1.38,dl*.061,cyan)
        g.box(a*12.61-Z*6.,a*.12,b*1.22,Z*.68,marble)
    for z,r,w,m in [(8.2,5.7,.19,silver),(8.,6.19,.137,black),(.07,12.3,.142,silver),
                    (-.34,12.58,.11,cyan),(-4.84,12.5,.24,steel),(-7.2,12.55,.47,silver),
                    (-7.92,12.11,.12,amber),(-15.27,10.01,.36,steel),(-39.,9.26,.23,silver)]:
        g.ring(Z*z,r,w,m,n=48)
    g.obj("LabIntake")


def collar():
    """Pressure vessel inside the second fork, lit along its service catwalk."""
    g=Model()
    g.lathe(O,[(-109.,30.6),(-39.,29.9),(-26.,29.9),(-19.,31.3),(-1.,30.4),
               (1.,29.9),(5.4,28.),(9.3,24.4),(12.47,18.),(13.71,7.)],steel,64)
    g.disc(Z*13.4,Z,7.44,1.731,carbon,48)
    for z,r,w,m in [(14.2,7.47,.34,silver),(14.43,6.4,.18,led),(11.,21.94,.09,black),
                    (.08,30.52,.47,silver),(-1.32,31.17,.57,black),(-1.68,31.6,.234,cyan),
                    (-5.,31.1,.184,black),(-15.2,31.61,.481,black),(-23.3,31.17,.26,silver)]:
        g.ring(Z*z,r,w,m,n=64)
    for j in range(64):
        a,b=rotate2(tau*j/64.)
        g.box(a*30.95-Z*10.4,a*.137,b*1.364,Z*4.3,carbon if j%4 else steel)
        g.beam(a*30.97-Z*.29,a*28.28+Z*5.46,.11,black)
        g.beam(a*28.28+Z*5.46,a*24.6+Z*9.43,.11,black)
        g.beam(a*24.6+Z*9.43,a*18.31+Z*12.49,.117,black)
        g.beam(a*18.31+Z*12.49,a*7.71+Z*13.89,.12,black)
        if j%4==0:
            g.box(a*31.22-Z*3.61,a*1.08,b*2.85,Z*.867,pearl)
            for s in [-1,0,1]:
                g.box(a*32.23+b*1.691*s-Z*3.94,a*.176,b*.617,Z*.397,led)
            g.box(a*31.21-Z*10.42,a*.241,b*1.24,Z*4.42,steel)
            g.box(a*31.477-Z*8.69,a*.091,b*.31,Z*2.03,bronze)
    g.obj("LabPressure")


def jump_arch(label,signal):
    """Folded aluminium U-section with two recessed linear light guides.

    The datum is the middle of the coloured lens at its apex. The bottom
    of each stanchion is buried in the canyon floor. Cars on either
    branch can return under the crossbar at their own landing height.
    """
    g=Model()
    c,r=10.63,5.79
    arc=[(v(c,0.,z),X) for z in (-104.,-64.,-29.)]
    for side in [1,-1]:
        centre=v(c*side,0.,-r)
        for j in range(19):
            a=pi*.5*((1-side)*.5+j/18.)
            arc.append((centre,X*cos(a)+Z*sin(a)))
    arc.extend([(v(-c,0.,z),-X) for z in (-29.,-64.,-104.)])

    def ribbon(profile,metal):
        rows=[[p+n*(r+x)+Y*d for x,d in profile] for p,n in arc]
        g.rings(rows,metal)

    ribbon([(-1.61,-2.36),(-1.32,-2.79),(1.73,-2.79),(2.21,-2.34),
            (2.21,2.34),(1.73,2.79),(-1.32,2.79),(-1.61,2.36)],carbon)
    for k in (-1,1):
        for a,b,width,h,metal in [(0.,2.77,.707,.16,black),(0.,2.94,.571,.096,signal),
                                   (-1.005,2.794,.118,.121,led),(1.443,2.82,.12,.17,steel)]:
            bevel=min(width,h)*.48
            outline=[(-width,-h),(width,-h),(width,h-bevel),(width-bevel,h),
                     (-width+bevel,h),(-width,h-bevel)]
            ribbon([(a+x,k*(b+y)) for x,y in outline[::k]],metal)
    ribbon([(-1.618,-.63),(-1.618,.63),(-1.693,.42),(-1.693,-.42)],steel)
    ribbon([(-1.67,-.166),(-1.67,.166),(-1.726,.128),(-1.726,-.128)],signal)
    # Detachable side covers with fasteners and ribbed cooling slots.
    for sign in (-1,1):
        a=X*sign
        for j in range(11):
            p=a*(c+r)+Z*(-10.-8.7*j)
            g.box(p+a*2.159,a*.174,Y*2.095,Z*4.293,steel)
            g.box(p+a*2.363,a*.101,Y*1.711,Z*3.955,black)
            for i in range(-2,3):
                g.box(p+a*2.469+Z*(i*1.389),a*.077,Y*1.248,Z*.145,steel)
            for end in (-1,1):
                g.disc(p+a*1.13+Y*end*2.824+Z*3.692,Y,.159,.186,silver,8)
        p=a*(c+r)-Z*101.89
        g.taper(p,[(-182.,3.41,4.14),(-6.,3.41,4.14),(-3.,4.46,4.62),
                   (-1.,4.46,4.62),(.59,2.614,3.54)],steel)
        g.rounded(p-Z*2.05,4.629,4.887,.282,1.08,silver)
    g.obj(label)


def build():
    from worlds import amethyst
    jump_arch("TestLaunch",cyan)
    jump_arch("TestLanding",amethyst)
    service_hall()
    cleaner()
    collar()
