"""Elevated landing terminal, transfer halls and weather station masts.
Local +Y follows the high route through the sky city, +Z is altitude.
"""
from skyline import (Model, v, X, Y, Z, O, pi, tau, sin, cos, az, steel, white, black, silver,
                    gold, cyan, red, amber, led, pearl, window, cobalt, teal, marble, holo,
                    carbon, orange, corner, aerial)


def panel(g, p, w, h):
    """Recessed four-sided video cabinet. Local UVs face oncoming traffic."""
    g.block(p+Y*.49,(w+1.62,1.43,h+1.34),silver)
    g.block(p+Y*.19,(w+.78,1.17,h+.76),carbon)
    for k in (-1,1):
        g.block(p+X*k*(w*.5+.29)-Y*.33,(.119,.41,h+.76),cyan)
        g.block(p+Z*k*(h*.5+.41)-Y*.34,(w+.86,.37,.09),gold)
        for j in range(3):
            g.block(p+v(k*(w*.5+.74),-.11,h*.42-j*.76),(.35,.52,.33),led if j<2 else red)
    if not hasattr(g,'displays'): g.displays=[]
    g.displays.append((p,w,h))


def finish(g, name):
    g.ground_offsets=[(.0,.0)]*len(g.vertices)
    for i,uv in getattr(g,'ivy_uv',{}).items():g.ground_offsets[i]=uv
    for p,w,h in g.displays:
        g.plate([p+X*x*w*.5+Z*z*h*.5-Y*.431 for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]],holo)
        g.ground_offsets.extend([(.0,1.),(1.,1.),(1.,.0),(.0,.0)])
    g.obj(name,{10} if hasattr(g,'ivy_uv') else False)


def landing():
    # A tall, narrow glass concourse ties the two cheeks of the landing
    # together above the two ballistic paths. Its columns fit the shoulder
    # footprints of Dockside, 74 m apart.
    g=Model()
    for b in (-1,1):
        p=X*b*37.
        for sign in (-1,1):
            foot=p+Y*sign*12.
            g.rounded(foot+Z*65.,5.42,3.54,8.35,1.32,steel)
            g.beam(foot+Z*66.,foot+v(-b*8.46,0.,114.),3.09,pearl,Y,1.71)
            g.beam(foot+Y*sign*1.72+Z*66.,foot+v(-b*8.46,sign*1.81,114.),.45,gold,Y,.15)
            g.beam(foot+Z*72.,foot+v(b*7.,0.,99.),1.54,silver)
        corner(g,p,[(66.,8.,12.),(74.,9.,14.),(105.,12.,16.),(119.,11.,16.),(131.,8.,14.)],teal)
        for z in range(74,114,4):
            w=10.4+min(.073*(z-74),2.71)
            corner(g,p,[(z,w,16.3),(z+.21,w,16.3)],pearl if z%3 else gold)
        corner(g,p,[(111.,12.,15.),(115.,19.,23.),(116.7,19.,23.),(119.,15.,20.)],pearl)
        g.rounded(p+Z*116.61,19.1,23.41,.31,4.,gold)
        g.rounded(p+Z*117.23,18.3,22.58,.24,4.,cyan)
        corner(g,p,[(119.,15.,19.),(123.,15.,18.),(142.,9.,12.8),(156.,8.6,11.3)],pearl)
        for j in range(8):
            x=b*(j*1.25-4.1)
            g.block(p+v(x,-12.,150.),(.74,1.62,11.41),black)
        panel(g,p+v(0.,-18.42,131.),19.,14.25)
        for z in (158.,163.,169.):
            g.rounded(p+Z*z,8.74,11.24,2.24,3.8,window)
            g.rounded(p+Z*(z+1.46),8.83,11.46,.63,3.8,silver)
        corner(g,p,[(155.,7.,10.),(168.,8.,10.),(173.,6.,8.5),(179.,.54,1.69)],pearl)
        aerial(g,p+Z*177.,17.)
        g.beam(p+v(-6.*b,-7.72,89.),v(17.*b,-7.72,115.),1.91,silver,Y,2.24)
    corner(g,O,[(104.,29.,9.),(106.,33.,10.),(108.,34.,11.)],steel)
    corner(g,O,[(108.,34.,9.2),(116.,39.,13.)],window)
    corner(g,O,[(116.,37.,13.),(118.,38.,13.4),(119.,33.,12.)],silver)
    g.rounded(Z*118.94,36.,12.,.35,3.7,gold)
    for n in range(-5,6):
        x=n*4.82
        g.beam(v(x,-9.41,108),v(x,-13.4,116.),.286,pearl)
        g.block(v(x,-10.,107.),(3.13,.77,.24),led)
        g.block(v(x,.0,105.),(.39,17.92,1.4),silver)
    for j in range(-3,4):
        g.block(v(0,j*2.7,103.68),(38.4,.51,.73),gold if j%2==0 else black)
        if j%2==0:g.block(v(0,j*2.7,103.27),(37.,.29,.21),cyan)
    g.rounded(Z*122.,21.55,11.66,2.93,2.6,pearl)
    g.rounded(Z*125.,15.93,11.42,.45,3.,gold)
    g.block(v(.0,0.,132.2),(26.,17.4,14.),teal)
    panel(g,v(0.,-11.35,136.),24.3,18.23)
    corner(g,O,[(140.,13.,8.71),(146.,10.,8.),(151.,6.72,7.46)],silver)
    g.disc(Z*151.,Z,4.4,2.,steel,24)
    g.disc(Z*152.,Z,3.89,.64,cyan,24)
    aerial(g,Z*152.,19.)
    finish(g,"Concourse")


def weather_station():
    # Instrument towers. Spun bases, a tier of glass, faceted tapered
    # crowns, bands of polished aluminium and a bevelled service balcony.
    g=Model()
    corner(g,O,[(-254.,.84,1.6),(-189.,5.41,5.51),(-36.,8.71,9.12),(-16.,9.66,10.26)],marble,.21)
    for j in range(4):
        d=az(j*pi/2.)
        g.beam(d*4.81-Z*191.,d*10.31-Z*16.,.86,steel)
        g.beam(d*5.31-Z*192.,d*10.61-Z*16.,.19,gold)
    for z in (-108.,-97.,-79.,-44.):
        g.rounded(Z*z,10.,10.4,.63,3.25,silver)
        g.rounded(Z*(z+.81),9.98,10.34,.11,3.23,cyan)
    corner(g,O,[(-29.,10.,10.),(-17.,14.,14.),(-13.,17.,17.),(-11.,17.,17.)],silver)
    corner(g,O,[(-11.,17.,17.),(-3.,17.71,17.71),(2.3,16.,16.)],window)
    for i in range(-5,2):
        g.rounded(Z*i*1.52,17.91,17.91,.236,4.28,gold if i%3==0 else steel)
    for j in range(4):
        a=az(j*pi/2.)
        d=az(j*pi/2.+pi/2.)
        g.box(a*18.-Z*4.5,a*.44,d*11.,Z*.14,cyan)
        for m in (-1,1):
            g.beam(a*14.12+d*m*9.7-Z*17.,a*18.49+d*m*9.8+Z*1.9,.61,pearl)
    corner(g,O,[(1.,18.,18.),(2.,21.7,21.7),(3.43,21.,21.),(7.,15.8,15.8),(11.,13.,13.)],pearl)
    g.rounded(Z*2.57,21.67,21.67,.24,6.51,gold)
    corner(g,O,[(10.,13.3,13.3),(12.,12.96,12.96),(19.,11.,11.)],window)
    corner(g,O,[(18.,11.,11.),(22.,9.,9.),(31.,3.,3.)],silver)
    panel(g,v(0.,-14.9,13.23),14.7,11.03)
    g.rounded(Z*21.,10.,10.,.39,3.,gold)
    g.rounded(Z*22.2,9.86,9.86,.19,3.,led)
    aerial(g,Z*30.,12.)
    finish(g,"Aerostat")
    # Concentric receiver dish next to the long arc.
    g=Model()
    g.lathe(O,[(-101.,1.02),(-61.,1.71),(-8.,4.39),(-3.,5.8),(.0,4.)],silver,16)
    g.spin(O,X,Y,[(-6.3,4.),(-3.,10.),(-1.,15.),(1.7,19.),(2.4,19.)],steel,40,False)
    g.spin(O,X,Y,[(.29,.1),(.48,6.),(1.28,13.),(2.41,19.)],carbon,40,False)
    for j in range(1,11):
        g.ring(Z*(.46+.0203*j*j),1.81*j,.274,silver,.24,42)
    for j in range(12):
        d=az(j*pi/6.)
        g.beam(d*4.-Z*6.,d*17.96+Z*1.6,.59,pearl)
        g.disc(d*18.9+Z*2.31,Z,.21,.64,amber,8)
    g.ring(Z*2.67,18.97,.25,red,.26,40)
    g.lathe(O,[(.15,.85),(1.2,1.89),(2.46,.91)],pearl,24)
    g.obj("Heliport")


def build():
    landing()
    weather_station()
