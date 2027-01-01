"""Blender kit for the two sky cities. Z up, +Y race direction.
Most silhouettes taper down to a point below the flight deck. Portal lengths
are deliberately short enough to follow the rotation of the racing surface.
"""
from worlds import (Model,v,X,Y,Z,O,pi,tau,sin,cos,az,steel,white,black,silver,
                    gold,cyan,red,amber,led,leaf,green,rose,bark,window,cobalt,
                    pearl,lime,orange,lightblue,teal,marble,holo,carbon,jade,rotate2)
import random, math

def corner(g,p,levels,m,cut=.29):
    def row(z,w,d):
        k=min(w,d)*cut
        return [p+v(x,y,z) for x,y in [(-w+k,-d),(w-k,-d),(w,-d+k),(w,d-k),
                        (w-k,d),(-w+k,d),(-w,d-k),(-w,-d+k)]]
    g.rings([row(*s) for s in levels],m)

def aerial(g,p,height=14.):
    g.lathe(p,[(0.,1.24),(1.2,1.3),(2.6,.64),(height*.65,.24),(height,.12)],silver,10)
    g.disc(p+Z*height,Z,.25,.81,red,10)
    g.disc(p+Z*(height*.47),Z,1.23,.37,steel,16)
    g.ring(p+Z*(height*.48),1.16,.093,cyan,.092,16)

def levitation():
    # Collector saucers, suspended sentinels and stepped control buildings.
    g=Model()
    g.lathe(O,[(-56,.26),(-30,2.),(-21,3.8),(-17,5.),(-12,5.1),
               (-10,7.),(-5,7.9),(-2,13.),(1,13.),(3,10.)],silver,28)
    for z,r in [(-43,2.7),(-35,3.3),(-31,5.6),(-14,6.)]:
        g.disc(Z*z,Z,r,.33,steel,18)
        g.ring(Z*z,r,.091,led,.061,18)
    g.lathe(O,[(1.2,13.),(2.4,16.),(5.1,19.5),(6.1,19.6)],teal,36)
    g.lathe(O,[(5.7,19.5),(6.4,22.6),(7.,24.),(8.7,23.48),(10.,17.9),
            (10.72,16.9),(12.4,8.5),(15.2,6.)],pearl,36)
    g.disc(Z*15.3,Z,6.,1.2,window,24)
    g.ring(Z*6.99,23.92,.17,gold,.19,36)
    g.ring(Z*7.65,23.81,.155,led,.081,36)
    for j in range(12):
        a=az(j*tau/12)
        g.beam(a*6.4-Z*8,a*16.+Z*2.39,.33,steel)
        g.beam(a*16.+Z*2.39,a*22.2+Z*6.4,.29,steel)
        g.block(a*22.+Z*7.73,(5.71,1.,1.21),cobalt if j%3 else red,j*tau/12+pi/2)
        g.beam(a*7.+Z*13.,a*21.2+Z*9.31,.11,silver)
        g.disc(a*13.-Z*1.6,Z,1.31,1.37,steel,12)
        g.disc(a*13.-Z*2.49,Z,.97,.45,cyan,12)
    aerial(g,Z*15.8,13.)
    g.obj("Skimmer")
    g=Model()
    corner(g,O,[(-106,.43,.43),(-81,3.5,4.),(-41,9.,8.),(-13,10.,11.),(8,12.,14.)],marble)
    for j in range(4):
        z=j*13.-67.
        w=j*1.4+5.9
        corner(g,O,[(z-6,w-2,w-2),(z+2,w+2,w+1),(z+4.71,w+1,w)],pearl)
        corner(g,O,[(z+2,w+2.1,w+1.1),(z+2.39,w+2.1,w+1.1)],gold)
    corner(g,O,[(-14.,13.,13.),(-6.,15.,15.),(3.,16.,16.)],window)
    corner(g,O,[(2.,16.,16.),(5.,17.,17.),(6.6,17.,17.),(9.4,13.,13.)],pearl)
    corner(g,O,[(4.94,17.1,17.1),(5.71,17.1,17.1)],gold)
    corner(g,O,[(9.11,12.41,12.),(17.2,8.6,8.6)],teal)
    corner(g,O,[(17.,9.2,9.2),(19.,9.,9.),(26.,5.3,5.3)],pearl)
    for j in range(4):
        d=az(j*pi/2.)
        g.beam(d*10.4-Z*31.,d*17.53+Z*4.8,.61,steel)
        g.beam(d*10.4-Z*31.+d*.5,d*17.53+Z*4.8+d*.5,.151,led)
    aerial(g,Z*25.,24.)
    g.obj("Needle")
    # Stacked, offset blocks resembling a harbour control centre.
    g=Model()
    corner(g,O,[(-68.,2.,3.),(-24.,10.,11.),(-5.,15.,13.),(24.,12.,13.)],silver)
    for b in (-1,1):
        g.beam(v(0,b*2,-67.),v(0,b*14.3,-4.),.344,teal)
        g.beam(v(0,b*2,-67.),v(0,b*14.8,-4.),.173,led)
    for j in range(3):
        p=v(j*4-4,2.-j*2.,j*16.-12.)
        corner(g,p,[(-7.1,13.,11.),(-4.3,17.,15.),(2.56,17.6,15.7)],pearl)
        corner(g,p,[(-.18,17.7,15.77),(1.11,17.85,15.85)],gold)
        corner(g,p,[(2.4,17.7,15.7),(6.3,15.,14.)],window)
        g.rounded(p+Z*6.65,16.7,14.4,.59,3.14,silver)
    corner(g,Z*27.,[(.0,12.,13.),(3.,11.,11.),(6.,6.,7.)],cobalt)
    aerial(g,Z*32.,17.)
    aerial(g,v(4,-3,32.),11.3)
    g.obj("Harbour")
    # A lattice dome on a below-track station in Cirrus Heights.
    g=Model()
    g.lathe(O,[(-62,4.),(-38,17.),(-25,29.),(-12,34.),(-7.5,42.),(-6,45.),
          (-3,44.),(-1.,40.),(1.,38.)],pearl,48)
    g.ring(Z*-6.,44.8,.28,cyan,.38,48)
    g.ring(Z*-12.,35.,.75,gold,.42,48)
    g.ring(Z*.4,39.,.58,led,.21,48)
    g.lathe(O,[(-14.,34.5),(-10.,39.)],window,40)
    for i in range(12):
        d=az(i*pi/6.)
        g.beam(d*34.-Z*13.,d*42.-Z*5.,.65,steel)
    rings=[]
    for j in range(10):
        r=36.*cos(j*pi/18.)
        z=33.*sin(j*pi/18.)
        rings.append([v(r*cos((i+j*.5)*tau/28),r*sin((i+j*.5)*tau/28),z) for i in range(28)])
        if j==0:continue
        for i in range(28):
            p=rings[j-1][i];a=rings[j-1][(i+1)%28];b=rings[j][i];c=rings[j][i-1]
            g.plate([p,a,b],window if i%7 else teal)
            g.beam(p,b,.15,silver)
            g.beam(p,a,.15,pearl)
            if j<9:g.plate([p,b,c],lightblue if (j%3==0 and i%3==0) else teal)
            g.beam(p,c,.16,silver)
    g.disc(Z*33.1,Z,8.,1.,steel,24)
    g.disc(Z*34.,Z,4.,1.,led,24)
    aerial(g,Z*34.,13.)
    g.obj("Astrodome")

def portico():
    g=Model()
    # Chamfered, sloping pylons. Front and back lit in cool blue.
    for b in (-1,1):
        p=X*b*20.
        g.taper(p,[(-8.,4.6,15.),(-1.,4.18,15.),(2.,4.8,15.),
                   (11.,6.35,15.),(17.,6.9,14.),(25.,5.72,12.)],pearl)
        g.beam(v(b*15.3,-15.04,.0),v(b*13.,-15.04,13.7),.76,steel,Y,.71)
        g.beam(v(b*15.23,-15.72,.0),v(b*12.98,-15.7,13.7),.139,cyan,Y,.08)
        g.beam(v(b*14.19,-14.85,4.7),v(b*14.19,14.85,4.7),.4,black,Z,.53)
        g.beam(v(b*13.72,-15.1,4.7),v(b*13.72,15.0,4.7),.18,cyan,Z,.21)
        for j in range(6):
            offset=p+Y*(j*4.8-12.)
            g.block(offset+v(b*5.7,0,9.),(2.48,2.4,11.76),silver)
            g.block(offset+v(b*6.66,0,9.),(.71,1.,9.2),cobalt)
            g.block(offset+v(-b*6.3,0,10.),(.79,.64,2.43),steel)
            g.block(offset+v(-b*6.77,0,10.),(.21,.57,1.71),led)
        g.beam(v(b*21.2,-11.,-8.5),v(b*28.,-11.,8.1),1.31,steel)
        g.beam(v(b*21.2,11.,-8.5),v(b*28.,11.,8.1),1.31,steel)
        g.rounded(p+v(0.,0.,19.91),4.8,15.86,3.54,1.,silver)
        for c in range(5):g.block(v(b*(17.+1.41*c),-15.93,19.84),(.74,.37,4.12),black)
    # Leave room under the drive surface for the twist between the portals.
    g.rounded(-Z*7.6,25.,13.82,2.1,2.,steel)
    g.taper(O,[(12.6,17.,15.),(15.7,24.,15.2),(25.,24.,13.)],pearl)
    g.block(v(0,-15.17,13.38),(27.5,1.59,1.65),steel)
    g.block(v(0,-16.,13.24),(26.,.26,.24),cyan)
    for side in (-1,1):
        a,b=v(13.81*side,-15.86,8.18),v(9.23*side,-15.86,13.13)
        g.beam(a,b,.64,pearl,Y,.68)
        g.beam(a-Y*.67,b-Y*.67,.211,cyan,Y,.114)
        for j in range(3):
            off=Y*(5.32+8.9*j)
            g.beam(a+off,b+off,.67,silver,Y,.5)
            g.beam(a+off-Y*.38,b+off-Y*.38,.114,led,Y,.244)
        for j in range(3):
            x=side*(16.91+j*2.9)
            g.block(v(x,-15.4,10.48),(.34,1.03,6.52),steel)
            g.block(v(x,-15.98,12.41),(.148,.23,1.75),orange)
    for j in range(3):
        g.block(v(0.,-15.93-j*.17,14.61+j*.39),(26.4,.51,.218),silver)
    g.rounded(Z*24.92,21.,12.6,.42,4.,black)
    g.rounded(Z*25.55,18.3,11.,.27,3.,gold)
    # Looking down the vertical chicane shows the roof before the portal.
    # Three fan bays sit in the otherwise exposed yellow maintenance deck.
    g.rounded(Z*25.819,17.92,10.43,.13,2.4,pearl)
    g.rounded(Z*25.98,16.9,7.99,.18,2.1,steel)
    for k in (-1,0,1):
        p=v(k*10.88,0.,26.16)
        g.rounded(p,5.08,7.74,.22,.93,carbon)
        g.disc(p+Z*.28,Z,4.76,.21,black,24)
        g.hoop(p+Z*.412,X,Y,4.42,.19,.17,silver,24)
        g.hoop(p+Z*.493,X,Y,4.06,.051,.056,cyan,24)
        for j in range(13):
            a,b=rotate2(j*tau/13)
            p0=p+Z*.49
            g.plate([p0+a*.94-b*.29,p0+a*3.47-b*1.23,p0+a*3.93+b*.04,p0+a*1.04+b*.21],silver)
        g.disc(p+Z*.54,Z,1.21,.36,steel,16)
        g.disc(p+Z*.79,Z,.88,.17,white,16)
        g.hoop(p+Z*.87,X,Y,.61,.087,.081,cyan,16)
        for sign in (-1,1):
            c=p+Y*6.01*sign
            for j in (-1,0,1):
                g.block(c+Y*(j*.66)+Z*.38,(8.24,.26,.24),silver if j else cobalt)
    for sign in (-1,1):
        g.block(v(0,sign*9.01,26.01),(29.,.77,.18),steel)
        for j in range(8):
            g.block(v((j-3.5)*3.54,sign*9.01,26.124),(2.84,.41,.13),led if j%2 else amber)
        for side in (-1,1):
            p=v(side*18.99,sign*8.46,25.61)
            g.disc(p,Z,.67,.67,black,10)
            g.disc(p+Z*.54,Z,.45,.58,red,10)
            g.disc(p+Z*.85,Z,.31,.16,led,10)
    g.block(v(0,-14.96,19.21),(30.58,2.59,7.23),silver)
    g.block(v(0,-16.3,19.21),(29.77,.41,6.6),black)
    g.block(v(0,-16.54,19.21),(29.15,.137,5.91),holo)
    for j in range(5):
        h=-11.2+j*5.6
        g.block(v(0,h,12.41),(27.3,.68,.38),steel)
        g.block(v(0,h,12.21),(21.6,.53,.06),cyan if j%2 else led)
        g.block(v(0,h,-5.51),(29.,1.4,.51),steel)
    g.obj("Portico")
    # Open-deck control room spanning the track over the second turbine set.
    g=Model()
    g.rounded(-Z*6.,32.,11.1,3.41,1.81,pearl)
    for b in (-1,1):
        p=X*20.8*b
        g.taper(p,[(-48.,.62,1.1),(-26.,4.5,5.),(-18.,6.6,9.),(-11.,8.58,10.),(-6.,9.11,9.)],silver)
        g.rounded(p+Z*6.5,7.15,10.5,15.,1.2,marble)
        g.rounded(p+Z*7.,7.53,10.9,2.24,1.,window)
        g.block(v(14.*b,.0,1.31),(.48,21.,.31),cyan)
        g.beam(v(20.*b,-7.,-5.),v(40.*b,-7.,29.),2.14,pearl)
        for j in range(5):
            g.block(v(20*b,-11.2,1.5+j*.75),(10.,.79,.24),silver)
        g.block(v(20*b,-11.12,15.),(8.7,.65,9.37),cobalt)
        g.beam(v(17.*b,-11.57,11.4),v(23.*b,-11.57,18.3),.56,led,Y,.44)
        aerial(g,p+Z*25.,9.)
    g.taper(O,[(10.,16.,11.),(14.,21.,11.),(17.,16.,10.)],pearl)
    g.rounded(Z*16.8,28.7,11.1,1.5,1.8,silver)
    g.rounded(Z*19.21,29.,11.34,2.,2.,window)
    g.rounded(Z*21.5,30.1,11.51,.675,1.9,pearl)
    g.rounded(Z*22.4,29.,11.1,.19,2.,amber)
    g.taper(O,[(22.,29.,10.),(27.,26.,9.),(35.,12.,6.)],marble)
    g.block(v(0,-11.,19.24),(25.5,1.1,3.76),teal)
    g.block(v(.0,-11.77,11.43),(28.,1.3,1.01),black)
    g.block(v(.0,-12.49,11.43),(27.,.21,.26),cyan)
    aerial(g,Z*35.,22.)
    g.obj("Control")
    # Half of a cheek that frames the long landing below the jump.
    g=Model()
    corner(g,O,[(-110,5.,6.),(-65,16.,12.),(-52,18.,13.),(-29,21.,19.),(57,21.,19.),(71,17.,16.)],pearl)
    for i in [-26.,-15.,18.,39.,60.]:
        g.rounded(Z*i,21.88,19.9,1.71,6.7,window)
        g.rounded(Z*(i+2.03),22.,20.,.25,6.6,gold)
        g.rounded(Z*(i-2.03),22.,20.,.21,6.6,silver)
    for i in range(-2,3):
        g.block(v(i*5.6,-19.05,29.),(4.5,.4,14.),silver)
        g.block(v(i*5.6,-19.32,29.),(3.2,.3,12.),teal)
    for b in (-1,1):
        g.block(v(b*20.97,.0,6.),(1.,23.,18.),steel)
        g.block(v(b*21.64,.0,6.),(.43,22.,17.),cobalt)
        for j in range(5):
            g.beam(v(b*22.,j*3.82-10.,.1),v(b*22.,j*3.82-5.,11.9),.43,led,X,.18)
        g.beam(v(b*23.4,0.,20.),v(b*23.4,0.,37.),2.1,steel)
    g.rounded(v(0,0,70.),16.3,15.,3.84,4.5,window)
    g.rounded(v(0,0,73.64),16.7,15.4,.51,4.5,pearl)
    g.disc(Z*75.,Z,8.,2.,steel,24)
    # Riveted ceramic skirt, maintenance slots and grounded display walls.
    from aerodrome import panel, finish
    for side in (-1,1):
        for j in range(9):
            p=v(side*9.7,-19.35,6.43+.58*j)
            g.block(p,(8.03,.82,.39),black)
            g.block(p-Y*.4,(7.86,.376,.143),silver)
        for j in range(5):
            p=v(side*(6.+j*1.72),-19.33,46.)
            g.block(p,(.86,1.12,5.),steel)
        g.beam(v(side*14.27,-18.54,-23.4),v(side*14.27,-18.54,57.),.52,gold)
        g.block(v(side*13.85,-19.26,49.),(.26,.26,16.),cyan)
        g.block(v(side*13.82,-19.18,-10.),(.21,.21,7.),red)
    for z in (14.,19.,23.,36.,43.,55.):
        g.rounded(Z*z,21.43,19.51,.293,6.45,steel)
    panel(g,v(0.,-19.87,-1.7),15.6,11.7)
    panel(g,v(0.,-20.46,49.8),18.6,13.95)
    finish(g,"Dockside")

def garden(level):
    # Balustrade and planting beds above the short tunnels at the marina.
    g=Model()
    for b in (-1,1):
        p=X*b*21.
        g.taper(p,[(-10.,4.22,15.),(-7.,6.87,18.),(1.,6.93,18.),(15.,6.91,18.)],pearl)
        for z in [-7.,6.2,12.6]:
            g.rounded(p+Z*z,7.3,18.25,.25,1.52,gold)
            g.rounded(p+Z*(z+1.),7.37,18.28,.163,1.3,gold)
        g.rounded(p-Z*2.7,7.21,18.16,1.72,1.43,teal)
        g.block(p+v(-6.97*b,.0,5.),(1.63,36.,8.81),steel)
        g.block(p+v(-7.82*b,.0,5.),(.22,35.86,7.53),window)
        g.block(p+v(-7.93*b,.0,5.),(.32,36.03,.22),cyan)
        g.beam(p+v(-b*6.92,-18.54,-2.5),p+v(-b*7.84,-18.54,10.),.58,orange)
        g.disc(p+v(-b*6.92,-19.3,.57),Y,.54,.42,red,16)
        for j in range(6):
            g.block(p+v(-7.69*b,-15.+6.*j,4.),(1.32,.68,8.94),steel)
            g.disc(p+v(7.*b,6*j-15.,14.),Z,.22,6.,steel,8)
        g.block(p+v(7.*b,.0,16.9),(.25,32.,.19),silver)
        g.rounded(p+Z*15.51,6.52,16.,.58,1.78,green)
    g.rounded(-Z*6.4,26.7,17.41,2.,1.46,pearl)
    g.rounded(Z*12.7,28.93,18.12,3.4,1.41,marble)
    g.rounded(Z*16.1,29.,18.26,.345,1.62,gold)
    g.rounded(Z*16.62,28.98,18.27,.125,1.6,silver)
    for x in range(-2,3):
        g.block(v(x*5.96,-18.41,12.63),(5.93,.84,5.57),steel)
        g.block(v(x*5.96,-18.9,12.63),(5.51,.32,5.13),lightblue)
        g.star(v(x*5.96,-19.16,12.63),-Y,X,5,1.93,1.,led)
        g.rounded(v(x*7.,-4.,17.31),3.37,11.6,.68,1.12,pearl)
        g.rounded(v(x*7.,-4.,17.86),3.08,11.35,.355,1.,green)
    for j in range(15):
        p=v(j*3.86-27.,-17.24,18.1)
        g.block(p,(.19,.25,3.54),steel)
        if j==0:continue
        for z in [-1.23,.25,1.65]:
            g.block(p+v(-1.93,0.,z),(3.86,.19,.15),steel if z<1. else silver)
    # The roof has two illuminated Vs following each portal, viewed
    # from underneath. Their tips point downhill towards the split.
    for j in range(4):
        for side in (-1,1):
            a=v(0,-17.1+j*9.36,9.03)
            b=v(side*13.47,-12.41+j*9.36,9.03)
            g.beam(a,b,.72,steel,Z,.309)
            g.beam(a-Z*.408,b-Z*.408,.49,cyan,Z,.115)
            for x in (-1,1):
                q=v(13.13*x,-16.91+j*9.41,7.61)
                if side==x:g.beam(q-Z*5.7,q+Y*4.29,.44,cyan,X,.19)
    from aerodrome import panel,finish
    for side in (-1,1):
        for x in (4.,16.):
            p=X*x*side-Y*15.46
            g.beam(p+Z*15.9,p+Z*29.31,.41,steel)
            g.beam(p+Z*23.1,p+Y*5.37+Z*16.36,.41,silver)
            g.disc(p+Z*16.46,Z,.72,.72,gold,12)
        panel(g,v(10.*side,-16.5,26.46),15.8,11.85)
        for k in range(8):
            x=side*(15.44+k*1.63)
            g.block(v(x,-18.62,6.),(.57,.33,1.56),teal)
        g.block(v(side*20.8,-18.64,4.),(12.88,.39,.27),amber)
        g.block(v(side*20.8,-18.64,3.54),(12.48,.39,.18),gold)
    # Individual trailing vines rooted in the metal channel along the lip.
    g.block(v(0,-18.62,16.67),(54.9,1.44,.76),green)
    from ivy import curtain
    curtain(g,level)
    finish(g,"Marina"+("_Form"+str(level) if level else ""))

def undercity():
    # Low-detail city blocks beneath the clouds. Different heights give
    # scale and parallax through transparent bridge panels and on jumps.
    rng=random.Random(80197)
    for k in range(3):
        g=Model()
        g.block(-Z*.98,(367.95,367.95,1.96),carbon)
        for i in range(-3,4):
            for j in range(-3,4):
                p=v(i*52.5,j*52.5,0.)
                g.block(p,(48.,48.,1.4),marble)
                if rng.random()<.14:
                    g.block(p+Z*.73,(41.,42.,.89),jade)
                    continue
                count=2 if rng.random()<.67 else 1
                for c in range(count):
                    for d in range(count):
                        h=rng.uniform(3.,41.)+38.*rng.random()**9
                        w=rng.uniform(21.,39.)/count
                        depth=rng.uniform(29.,41.)/count
                        center=p+v((c-.5)*21.,(d-.5)*21.,0.) if count==2 else p
                        g.block(center+Z*h*.5,(w,depth,h),rng.choice([pearl,marble,steel,teal]))
                        if h>32.:
                            g.block(center+Z*h,(w*.67,depth*.77,h*.15),silver)
                        if rng.random()<.22:
                            g.block(center+X*w*.51+Z*(h*.47),(.85,1.27,h*.91),cyan)
        g.obj("District"+str(k+1))

def build():
    import aerodrome
    aerodrome.build()
    levitation()
    portico()
    for level in range(4):garden(level)
    undercity()
