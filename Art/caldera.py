"""Casting floor, suspended projections and the Mistfall Pass refinery."""
from worlds import (Model,v,X,Y,Z,O,az,rotate2,pi,tau,sin,cos,steel,white,
                    black,silver,orange,pearl,cyan,led,amber,red,carbon,
                    window,sun,cobalt,ash,granite,rock,bronze)


def apron():
    g=Model()
    # Molten feed is seen behind the left and right galleries.
    for k in (-1,1):
        p=X*20.8*k
        g.rounded(p+Z*14.15,4.81,5.57,2.38,1.35,black)
        g.rounded(p+Z*14.38,4.87,5.62,1.66,1.36,silver)
        g.rounded(p+Z*12.69,4.71,5.39,.33,1.38,orange)
        g.rounded(p+Z*11.87,3.8,4.94,.39,.59,carbon)
        g.rounded(p+Z*1.35,4.23,5.06,1.21,.79,steel)
        g.rounded(p+Z*2.52,4.73,5.52,.51,.79,carbon)
        g.rounded(p+Z*2.99,4.33,5.17,.23,.79,orange)
        g.rounded(p+Z*3.23,3.87,4.77,.16,.71,sun)
        g.taper(p,[(2.8,3.28,4.26),(3.86,2.96,4.),(10.47,2.76,3.74),
                   (11.57,3.13,4.24)],sun)
        for t in (-1,1):
            q=p+Y*t*4.77
            g.box(q+Z*7.19,X*2.77,Y*.34,Z*4.82,steel)
            g.box(q+Z*7.33-Y*t*.36,X*2.65,Y*.08,Z*4.37,orange)
            g.box(q+Z*7.42-X*2.81*k,X*.12,Y*.24,Z*4.32,amber)
            g.beam(p+v(2.4*k,3.86*t,11.86),p+v(8.9*k,3.86*t,8.17),.52,silver,Y,.83)
            g.beam(p+v(-.2*k,3.86*t,1.31),p+v(5.7*k,3.86*t,-1.7),.68,steel,Y,1.04)
            for x in range(-2,3):
                g.disc(q+X*(1.38*x)+Y*(t*.93)+Z*14.16,Y,.21,1.41,black,8)
        q=p-X*4.32*k+Z*1.67
        for line in (0.,1.4):g.tube(q+Z*line-Y*5.31,q+Z*line+Y*5.31,.134,orange,8)
        for n in range(6):
            a=q+Y*(-5.28+n*2.112)
            g.tube(a-Z*1.31,a+Z*1.47,.112,steel,8)
            g.beam(a,a+Y*1.06+Z*1.41,.088,silver,X)
            g.beam(a+Y*1.06+Z*1.41,a+Y*2.12,.088,silver,X)
        # Refractory ribs with inset amber safety lamps.
        for n in range(7):
            a=p+Y*(n*1.14-3.42)+Z*13.39
            g.box(a-X*4.88*k,X*.13,Y*.429,Z*.67,steel)
            g.box(a-X*4.98*k,X*.08,Y*.344,Z*.123,amber)
        for n in range(3):
            a=p+X*(n*.86-1.6)+Z*14.58
            g.cable([a,a+Y*6.61,a+v(1.,8.18,0.),a+v(6.*k,9.12,-.76),
                     a+v(10.14*k,9.12,-4.)],.34,bronze if n==1 else silver,12)
    g.obj("Sluice")
    # Letterbox-like slivers of light between the projection's two faces
    # preserve the actual depth at the edge as the player overtakes it.
    g=Model()
    for col in range(3):
        for row in range(3):
            p=X*((col-row)*2.59)+Z*((row+col-2)*2.26)+Y*(abs(row-col)*.49)
            g.box(p,(X*1.22+Z*1.08),(Z*1.08-X*1.22),-Y*.19,cyan)
            g.box(p,(X*.971+Z*.85),(Z*.85-X*.971),-Y*.216,red if (col+row)%2==0 else cyan)
    g.obj("SignalTiles")


def retort():
    g=Model()
    g.lathe(O,[(-138.,4.51),(-34.,3.15),(-20.,3.08),(-15.8,2.12)],steel,8,pi/8)
    g.lathe(O,[(-18.,2.34),(-15.8,2.23),(-12.4,4.45),(-9.,4.43),
               (-7.,3.12),(7.13,3.14),(10.99,4.32),(12.47,4.32),
               (16.71,2.35),(19.93,2.16)],silver,8,pi/8)
    for k in (-1,1):
        cap=Z*(k*10.29)
        g.lathe(cap,[(-1.14,4.86),(-.98,5.24),(.89,5.24),(1.2,4.85)],steel,8,pi/8)
        g.ring(cap,4.85,.226,orange,.39,24)
        for j in range(8):
            n,u=rotate2(j*pi/4)
            g.beam(n*3.16+Z*k*6.28,n*4.81+Z*k*9.68,.143,steel,u,.14)
            g.beam(n*3.16+Z*k*6.28,n*4.75+u*1.94+Z*k*9.68,.134,silver,u,.14)
            g.box(cap+n*4.85,n*.14,u*1.89,Z*.75,orange if j%2==0 else pearl)
            g.box(cap+n*4.99,n*.08,u*.97,Z*.11,amber if j%2==0 else led)
        g.ring(Z*k*6.59,3.43,.156,orange,.17,16)
    g.lathe(Z*18.78,[(-1.,2.34),(-.78,2.38),(.73,2.35),(.89,2.21)],black,8,pi/8)
    g.ring(Z*19.8,2.01,.22,orange,.21,16)
    g.ring(Z*20.05,1.81,.16,amber,.11,16)
    # Alternating refractory squares on the tapered upper flue.
    for j in range(8):
        u,w=az((j-.5)*pi/4),az((j+.5)*pi/4)
        levels=[(12.04,4.418),(14.49,3.471),(16.78,2.47),(17.92,2.38)]
        for t,((h,r),(z,d)) in enumerate(zip(levels,levels[1:])):
            g.plate([u*r+Z*h,w*r+Z*h,w*d+Z*z,u*d+Z*z],orange if (j+t)%2 else pearl)
    g.lathe(O,[(-7.6,3.69),(-6.48,4.51),(-.4,8.11),(.4,8.11),(6.48,4.51),(7.6,3.69)],pearl,6,pi/6)
    for sign in (-1,1):
        for j in range(6):
            n,u=rotate2(j*pi/3)
            a=n*7.+Z*.35*sign
            b=n*3.89+Z*6.5*sign
            g.beam(a+u*4.02,b+u*2.24,.14,silver,n,.16)
            c=a*.63+b*.37
            out=n*.873+Z*.487*sign
            g.box(c+out*.04,u*1.88,(b-a)*.201,out*.067,steel)
            for i in (-1,0,1):
                g.box(c+out*.11+(b-a)*(.091*i),u*(1.36-.21*i),(b-a)*.019,out*.05,
                      amber if sign==1 and i==1 else silver)
        g.lathe(O,[(sign*.47-.111,8.12),(sign*.47+.111,8.12)],steel,6,pi/6)
    g.obj("Retort")


def refinery():
    g=Model()
    g.lathe(O,[(-172.,12.61),(-37.,9.54),(-26.,11.1),(-16.,16.08),(-10.,18.6),
               (-9.3,18.64),(-1.,8.13),(.23,8.11),(6.54,12.25),(11.77,14.64),
               (18.,19.84),(25.,24.67),(34.,26.14)],silver,8,pi/8)
    g.lathe(O,[(-3.92,12.57),(-2.87,13.12),(-.31,9.61),(2.36,9.86),
               (3.3,11.73)],steel,8,pi/8)
    for z,r,h in [(-9.,18.68,.62),(-2.7,13.12,.38),(6.,13.41,.46),(11.81,16.,.48),
                  (17.91,23.99,.86),(24.,29.,.76),(33.5,35.67,.88)]:
        g.lathe(Z*z,[(-h,r-.56),(-h*.68,r),(h*.68,r),(h,r-.39)],steel,16,pi/16)
        g.ring(Z*z,r-.08,.15,orange,.176,32)
    for j in range(16):
        n,u=rotate2(j*pi/8)
        for z,r,next_z,next_r in [(1.8,10.18,6.,13.4),(6.,13.3,11.8,15.77),
                                    (11.8,15.78,18.1,23.68),(18.1,23.68,24.,28.67),
                                    (24.,28.7,33.85,35.41)]:
            p=n*r+Z*z
            q=n*next_r+Z*next_z
            g.beam(p,q,.304,silver,u,.374)
            g.beam(p,az((j+1)*pi/8)*next_r+Z*next_z,.211,steel,Z,.224)
            if z>=11.8:
                g.beam(p,az((j-1)*pi/8)*next_r+Z*next_z,.197,silver,Z,.192)
        for z,r,w in [(-9.,18.4,2.71),(3.,11.55,1.78),(11.78,15.73,2.65),(17.86,23.67,4.08)]:
            g.box(n*r+Z*z,u*w,n*.296,Z*.256,led if z>0. else amber)
        if j%2==0:
            g.beam(n*12.-Z*111.,n*16.9-Z*9.8,1.38,black,u,1.64)
            g.beam(n*17.78-Z*9.03,n*8.-Z*.79,.33,pearl,u,.32)
        # Portholes, observation deck and cooling fins behind the truss.
        for z,r,w in [(8.74,12.86,2.1),(21.31,21.79,4.24),(28.78,25.39,4.94)]:
            g.box(n*r+Z*z,u*w,n*.69,Z*1.88,carbon)
            for i in (-1,1):
                g.box(n*(r+.74)+Z*z+u*(i*w*.48),u*(w*.431),n*.16,Z*1.62,window)
                g.box(n*(r+.93)+Z*(z+1.61)+u*(i*w*.48),u*(w*.406),n*.082,Z*.097,
                      cyan if j%2==0 else amber)
        for k in (-1,1):
            p=n*33.54+u*k*3.32+Z*32.47
            g.box(p,u*3.16,n*.51,Z*1.16,pearl if j%2==0 else orange)
    g.lathe(O,[(33.46,34.),(35.12,35.45),(36.62,34.41),(42.3,21.6),(47.,18.91),
               (49.,18.65),(59.,12.03),(69.,9.),(73.31,9.72)],pearl,16,pi/16)
    for z,r in [(36.,35.27),(42.,23.5),(47.,19.62),(58.,13.52),(71.,9.92)]:
        g.ring(Z*z,r,.71,steel,1.08,32)
        g.ring(Z*z,r+.71,.24,orange,.43,32)
    g.ring(Z*73.33,9.41,.41,amber,.23,32)
    g.obj("Fractionator")


def build():
    apron()
    retort()
    refinery()
    from karst import mountain
    mountain()
    pass_gate()
    scaffold()
    yoke()

def pass_gate():
    # Blue concrete-framed aperture with inset indicators on both faces.
    g=Model()
    centre=Z*3.1
    for radius,w,b,m in [(17.87,2.4,2.68,steel),(15.54,.63,2.81,silver),
                         (14.89,.17,2.83,cyan),(19.91,.54,2.96,black),(18.56,.31,2.94,cobalt)]:
        g.hoop(centre,X,Z,radius,w,b,m,48)
    for k in (-1,1):
        p=centre+X*k*24.71
        g.box(p+Z*2.,X*7.52,Y*2.08,Z*7.08,steel)
        g.beam(p+X*k*6.86+Z*8.01,p-X*k*18.72+Z*19.89,2.09,silver,Y,2.14)
        g.beam(p+X*k*6.86-Z*3.58,p-X*k*15.61-Z*10.83,1.66,steel,Y,2.09)
        for t in (-1,1):
            q=p+Y*t*2.13
            g.box(q+Z*1.54,X*6.35,Y*.2,Z*4.86,black)
            g.box(q+Z*1.54+Y*t*.218,X*6.08,Y*.14,Z*4.61,cobalt)
            for i in range(-1,2):
                u=q+Y*t*.38+Z*1.54+X*k*(3.74*i)
                g.beam(u+Z*1.97+X*k*.62,u-X*k*.89,.48,amber,Y,.161)
                g.beam(u-Z*1.97+X*k*.62,u-X*k*.89,.48,amber,Y,.161)
            g.beam(p+X*k*6.27+Y*t*2.12+Z*8.15,p-X*k*16.57+Y*t*2.12+Z*18.94,.37,cyan,Y,.209)
            g.beam(p+X*k*6.77+Y*t*2.14-Z*4.47,p-X*k*12.23+Y*t*2.17-Z*10.59,.48,orange,Y,.27)
    for i in range(24):
        a=(i+.5)*pi/12
        n=X*cos(a)+Z*sin(a)
        u=Y.cross(n)
        p=centre+n*16.93
        g.box(p,u*.143,Y*2.83,n*1.22,pearl)
        for sign in (-1,1):
            g.disc(p+Y*sign*2.89,Y,.26,.23,black,8)
            g.box(p+Y*sign*2.79+n*.62,u*1.55,Y*.23,n*.22,led if i%2 else orange)
    g.obj("GorgeGate")


def scaffold():
    # White octagonal trusses. The centre of the structure is hollow.
    g=Model()
    for height,radius in [(-82.,3.43),(-24.,3.42),(-7.,3.71),(0.,4.87),
                          (9.,5.42),(19.,3.47),(29.,2.46),(31.,3.25)]:
        g.ring(Z*height,radius,.39,steel,.24,8)
        g.ring(Z*(height+.24),radius,.32,orange,.13,8)
    for j in range(8):
        u,w=az(j*pi/4),az((j+1)*pi/4)
        g.beam(u*3.41-Z*148.,u*4.78,.27,silver)
        for h,z,d,r in [(.0,9.,4.87,5.42),(9.,19.,5.42,3.47),(19.,29.,3.47,2.46)]:
            p=u*d+Z*h
            a=w*d+Z*h
            b=w*r+Z*z
            q=u*r+Z*z
            g.beam(p,q,.19,pearl)
            g.beam(p,b,.136,orange)
            g.beam(a,q,.136,silver)
            if h<1.:
                g.plate([p,a,(b+q)*.5],white if j%2==0 else orange)
                g.plate([p,(q+b)*.5,q],orange if j%2==0 else pearl)
                g.plate([a,b,(q+b)*.5],orange if j%2==0 else pearl)
        g.plate([u*2.41+Z*29.,w*2.41+Z*29.,w*3.41+Z*32.,u*3.41+Z*32.],orange if j%2 else pearl)
    g.ring(Z*32.,3.26,.24,amber,.14,16)
    g.obj("Lattice")
    # Swinging crane claws are housed above the lower bore.
    g=Model()
    g.lathe(O,[(-1.9,1.21),(-1.42,2.01),(-.24,2.43),(1.2,2.96),(2.14,2.31),
               (2.47,1.36),(4.,.67),(7.,.53)],steel,16)
    for h,r,m in [(-1.56,2.,black),(-.35,2.61,cyan),(.12,2.84,led),
                  (1.13,3.14,silver),(2.1,2.27,orange),(3.1,1.04,black)]:
        g.ring(Z*h,r,.21,m,.17,24)
    g.disc(-Z*1.88,Z,1.27,.39,cyan,16)
    g.disc(Z*16.73,Z,.21,27.,black,12)
    for j in range(3):
        n,u=rotate2(j*tau/3)
        p=-Z*2.1+n*1.14
        a=p+n*1.12-Z*2.88
        b=a-n*.86-Z*3.23
        g.disc(p,u,.56,1.25,black,9)
        g.beam(p,a,.39,silver,u,.54)
        g.beam(a,b,.38,steel,u,.41)
        g.beam(b,b-n*.78-Z*.86,.31,orange,u,.22)
        g.disc(a,u,.53,.98,black,9)
        g.disc(a,u,.24,1.1,cyan,9)
    g.obj("Grapple")

def yoke():
    # Uprights take the load of the inverted deck, 47 m above the road.
    # The upper crown is open so both the car and camera fit through.
    g=Model()
    for k in (-1,1):
        p=X*20.8*k
        g.taper(p,[(-126.,3.42,3.8),(-9.,3.,5.73),(-2.,5.,9.),(5.,4.7,8.31),
                   (13.,3.4,6.15),(19.,2.21,4.76),(29.,2.21,4.76),(36.,3.39,6.12),
                   (43.,4.33,8.67),(54.,4.51,8.67),(58.,3.89,6.55)],steel)
        for z in (-8.,4.1,43.,54.):
            g.rounded(p+Z*z,5.13,9.12,.41,1.14,pearl)
            g.rounded(p+Z*(z+.61),4.97,9.07,.23,1.,orange)
        for sign in (-1,1):
            c=p+Y*sign*4.68
            g.box(c+Z*24.4,X*1.93,Y*.32,Z*5.79,pearl)
            g.box(c+Y*sign*.31+Z*24.4,X*.36,Y*.21,Z*5.29,cyan)
            for z in (-.7,46.6):
                a=p+Y*sign*8.46+Z*z
                g.box(a,X*4.06,Y*.47,Z*2.9,silver)
                for j in range(-2,3):
                    g.box(a+X*j*1.54+Y*sign*.49,X*.71,Y*.22,Z*2.66,orange if j%2 else pearl)
        g.beam(p+Z*3.1,p*.31+Z*13.9,1.43,silver,Y,2.38)
        g.beam(p+Z*44.6,p*.44+Z*34.1,1.47,silver,Y,2.42)
        for z in (14.63,33.23):
            g.box(p*.5+Z*z,X*11.1,Y*2.77,Z*1.14,steel)
            g.box(p*.51-Y*2.78+Z*z,X*10.31,Y*.161,Z*.51,orange)
        g.box(p*.81+Z*56.1,X*6.67,Y*8.36,Z*2.35,silver)
        g.box(p*.9+Z*58.56,X*5.11,Y*7.79,Z*.23,orange)
        for sign in (-1,1):
            g.beam(-p+Y*sign*1.3+Z*14.7,p+Y*sign*1.3+Z*33.1,.71,pearl,Y,.68)
            g.beam(p+Y*sign*1.3+Z*14.7,p+Y*sign*1.3+Z*33.1,.54,pearl,Y,.68)
    g.box(Z*56.81,X*19.86,Y*6.48,Z*2.06,black)
    g.box(Z*55.01,X*19.34,Y*6.12,Z*.37,pearl)
    for i in range(-4,5):
        g.box(Z*54.52+X*3.97*i,X*1.41,Y*5.06,Z*.12,carbon)
        g.box(Z*54.4+X*3.97*i,X*1.18,Y*3.98,Z*.06,led)
    g.obj("SkyYoke")
