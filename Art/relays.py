"""Orbital power relays and the wheel beside the Orbit Break landing."""
from worlds import (Model,v,X,Y,Z,O,az,rotate2,tau,pi,sin,cos,steel,carbon,
                    black,white,bronze,gold,silver,cyan,cobalt,pearl,
                    amber,red,window,orange,led,teal,lightblue,sun)


def emitter(g,datum,r):
    g.lathe(datum,[(-9.96,r*.711),(-9.42,r*.971),(-8.66,r),(-4.2,r*.993),
                   (-3.15,r*.742),(1.72,r*.694)],steel,64)
    g.ring(datum-Z*8.766,r,.29,bronze,.33,64)
    g.ring(datum-Z*9.641,r*.908,.346,gold,.225,64)
    g.ring(datum-Z*10.1,r*.676,r*.142,amber,.412,64)
    g.ring(datum-Z*10.21,r*.491,r*.041,black,.278,64)
    g.disc(datum-Z*10.57,Z,r*.488,1.66,cyan,56)
    g.ring(datum-Z*11.41,r*.476,.253,led,.211,64)
    for i in range(32):
        a,b=rotate2(tau*i/32)
        p=datum+a*r*.949
        g.box(p-Z*6.37,a*r*.073,b*r*.079,Z*1.93,black)
        g.box(p-Z*6.46+a*r*.081,a*.146,b*r*.059,Z*1.422,amber)


def dome(g,p,r,h):
    rings=[]
    for j in range(12):
        a=pi*.5*j/11.
        rings.append([p+az(i*tau/44)*(r*cos(a)+.002)+Z*(h*sin(a)) for i in range(44)])
        if j<10:g.ring(p+Z*h*sin(a),r*cos(a),.181,steel,.086,44)
    g.rings(rings,lightblue)
    for i in range(0,44,2):g.cable([row[i] for row in rings],.143,cobalt,6)
    g.ring(p,r,.286,cyan,.18,44)
    g.lathe(p+Z*(h-.26),[(-.41,r*.173),(.167,r*.144),(1.12,r*.079)],carbon,24)
    g.disc(p+Z*(h+1.16),Z,r*.058,.671,red,20)


def satellite():
    g=Model()
    # The upper collector sits over two golden induction rings. Aim the
    # radial cooling vanes downwards so they catch the camera on approach.
    g.lathe(O,[(-10.,10.4),(-6.19,16.86),(-4.11,18.43),(-3.48,25.9),
               (-.763,34.81),(1.38,34.98),(3.91,31.27),(4.36,26.83),
               (7.19,23.61),(8.64,20.2)],carbon,72)
    g.ring(Z*.24,34.66,1.024,silver,.87,72)
    g.ring(Z*.263,35.63,.213,cyan,.19,72)
    g.ring(Z*3.86,31.36,.231,bronze,.421,72)
    g.ring(Z*4.38,27.14,.873,gold,.32,72)
    for i in range(36):
        n,d=rotate2(tau*i/36)
        def ring_panel(inner,outer,low,high,tint,spread):
            x=n*inner+Z*low
            y=n*outer+Z*high
            g.plate([x-d*inner*spread,y-d*outer*spread,y+d*outer*spread,x+d*inner*spread],tint)
        ring_panel(17.,34.13,-6.47,-1.364,bronze,.084)
        ring_panel(18.14,33.13,-6.38,-1.91,amber,.058)
        ring_panel(19.51,30.23,-6.14,-2.974,gold,.011)
        ring_panel(18.62,33.43,10.06,2.38,cobalt if i%4 else steel,.082)
        g.beam(n*16.8-Z*6.43,n*34.7-Z*1.25,.236,carbon,d,.271)
        g.box(n*34.97+Z*1.24,n*.982,d*1.812,Z*.679,steel)
        g.box(n*35.884+Z*1.47,n*.211,d*1.41,Z*.221,cyan)
        if i%3==0:
            g.beam(n*16.8+Z*9.67,n*32.5+Z*3.16,1.03,silver,d,.796)
            g.disc(n*29.47+Z*5.34,Z,.581,1.818,red,10)
    for z,r in [(-6.4,17.1),(-9.48,15.77),(-12.97,13.39)]:
        g.ring(Z*z,r,2.36,steel,1.281,64)
        g.ring(Z*(z-.31),r+2.35,.143,amber,.314,64)
        g.ring(Z*(z-1.29),r+.54,1.,gold,.14,64)
    g.lathe(O,[(-18.51,14.54),(-15.27,12.41),(-8.9,12.22)],bronze,48)
    emitter(g,Z*-17.62,16.83)
    dome(g,Z*8.22,19.73,15.14)
    g.obj("Collector")
    beam=Model()
    for z1,z2,r in [(-27.67,-385.,3.84),(25.2,333.,1.61)]:
        beam.spin(Z*z1,X,Y,[(0.,r),(z2-z1,r*1.186)],cyan,32,False)
    beam.obj("BeamColumn",True)


def dynamo():
    g=Model()
    g.lathe(O,[(-10.,5.2),(-2.,7.14),(1.,9.26),(3.86,9.78),(10.23,9.78),
               (13.26,8.19),(15.11,7.44)],bronze,44)
    g.ring(Z*8.33,9.88,.621,window,3.54,44)
    g.ring(Z*2.35,9.76,.81,cobalt,.48,44)
    for z in [4.93,7.46,10.04]:g.ring(Z*z,10.453,.218,cyan,.129,44)
    dome(g,Z*13.19,7.94,5.291)
    emitter(g,Z*-5.1,7.99)
    g.ring(Z*7.71,34.36,3.277,bronze,3.547,72)
    g.ring(Z*8.24,34.762,3.22,amber,1.43,72)
    g.ring(Z*8.28,30.87,.284,gold,.36,72)
    g.ring(Z*5.744,37.77,.277,steel,.24,72)
    for i in range(6):
        a,b=rotate2(tau*i/6.)
        g.box(a*20.34+Z*7.4,a*11.885,b*1.36,Z*1.41,bronze)
        g.box(a*20.84+Z*8.97,a*10.81,b*.426,Z*.214,gold)
        g.box(a*20.84+Z*5.89,a*10.81,b*.426,Z*.213,amber)
        g.box(a*30.96+Z*7.46,a*3.241,b*1.88,Z*2.51,steel)
    for i in range(48):
        a,b=rotate2(tau*i/48.)
        g.box(a*37.81+Z*8.18,a*.432,b*.224,Z*3.33,carbon)
        g.box(a*34.51+Z*11.38,a*2.68,b*2.05,Z*.195,steel)
        if i%6==0:g.disc(a*34.9+Z*12.18,Z,.427,1.374,red,10)
        g.box(a*34.47+Z*4.013,a*1.367,b*1.894,Z*.273,gold)
    g.obj("Dynamo")
    h=Model()
    h.spin(Z*-15.,X,Y,[(0.,3.51),(-325.,4.18)],cyan,32,False)
    h.obj("PowerBeam",True)


def build():
    satellite()
    dynamo()
