"""Elevated strip lighting and the light projectors on the bend rails."""
from worlds import *

def build():
    g=Model()
    for sign in (-1,1):
        p=X*12.23*sign
        g.rounded(p+Z*.58,.517,.63,1.56,.16,black)
        g.rounded(p+Z*1.72,.548,.68,.138,.152,silver)
        g.rounded(p+Z*1.84,.53,.67,.072,.16,cyan)
        g.tube(p+Z*.76,p*.975+Z*10.47,.182,steel)
        g.tube(p+Z*1.55,p*.993+Z*4.2,.26,black)
        g.beam(p-Z*.78,p*.776-Z*.78,.241,steel)
        for k in range(5):
            a=p*.975+Z*10.47-X*.79*sign
            b=a+X*.79*sign*cos(k*.1*pi)+Z*.79*sin(k*.1*pi)
            c=a+X*.79*sign*cos((k+1)*.1*pi)+Z*.79*sin((k+1)*.1*pi)
            g.tube(b,c,.184,steel)
    g.tube(v(-11.19,0,11.26),v(11.19,0,11.26),.184,steel)
    g.rounded(v(0,0,11.07),1.79,.92,.4,.325,black)
    g.rounded(v(0,0,10.64),1.68,.846,.112,.29,silver)
    for x in (-1.,0.,1.):
        g.disc(v(x,0.,10.43),Z,.481,.235,black,16)
        g.disc(v(x,0.,10.28),Z,.389,.072,led,16)
    g.obj("Gantry")
    g=Model()
    g.beam(v(0,0,-1.58),v(0,0,1.18),.229,steel,Y,.291)
    g.rounded(v(0,0,.81),.44,.37,.11,.08,amber)
    g.rounded(v(0,0,1.11),.723,.41,.178,.161,black)
    g.beam(v(-2.01,0,1.34),v(2.01,0,1.34),.097,silver)
    for x in (-1.68,0.,1.68):
        g.disc(v(x,0,1.41),Z,.327,.134,steel,10)
        g.disc(v(x,0,1.52),Z,.237,.099,cyan,10)
    # Set the projecting bar on two cleats which hook into the rail.
    # Negative local Y always points towards the outside guard face.
    for sign in (-1,1):
        a=X*(.109*sign)
        g.beam(a+v(0,.021,.365),a+v(0,-.542,.365),.067,silver,Z,.127)
        g.beam(a+v(0,.005,-.421),a+v(0,-.53,.145),.064,steel,Z,.081)
        g.beam(a+v(0,-.431,-.288),a+v(0,-.431,.452),.08,black,X,.11)
        g.beam(a+v(0,0,.739),X*sign*1.551+Z*1.313,.061,steel,Z,.093)
        g.beam(X*sign*1.987+Z*1.361,X*sign*2.081+Z*1.474,.096,black)
        g.beam(X*sign*1.826+Z*1.422,X*sign*2.012+Z*1.437,.047,led)
    g.block(v(0,.231,.185),(.313,.063,.831),black)
    for h in (0.,.162,.324):
        g.beam(v(-.14,.28,h),v(.14,.28,h),.033,cyan)
    g.obj("Emitter")
    for direction,key in ((1,'RightGuide'),(-1,'LeftGuide')):
        g=Model()
        for i in range(-4,4):
            def point(x,z):
                return v(x,-.03*x*x,z)
            a=i*1.23;b=(i+1)*1.23
            g.plate([point(a,1.52),point(b,1.52),point(b,7.27),point(a,7.27)],10 if direction>0 else 11)
        g.obj(key)
