"""Magma Switch has one triple-mouth lava cave. Its upper and lower roads
use the same lava stream, with a square-lined connection to the open hairpin.
The lantern and trestle are also used along Mistfall Pass."""
from worlds import *
import numpy as np
from undercroft import basalt_mesh,union


def chamber():
    # Coordinates are +X east, +Y north, +Z elevation. Origin 0,0,467.
    # A continuous implicit shell keeps the transition from the circular
    # volcanic cavity to the two straight galleries free of intersections.
    def cave(x,y,z):
        radius=np.interp(y,[-201,-111,-64,-43,-5,18,48,85],[21.,24.,26.,37.,51.,47.,34.,20.])
        top=np.interp(y,[-180,-92,-61,-32,-11,19,40,67,103],[36.,35.,38.,41.,44.,40.,28.,14.,11.])
        bottom=np.interp(y,[-180,-90,-50,-29,6,40,63,100],[-8.,-10.,-14.,-26.,-27.,-26.,-24.,-31.])
        h=(top-bottom)*.5
        a=np.abs(x)/radius
        b=np.abs(z-top+h)/h
        main=(1.-(a**2.5+b**2.5)**.4)*np.minimum(radius,h)
        # Double-height lateral adit. Never cut the upper slab between lanes.
        side_width=24.+14.*np.exp(-((x-25.)/29.)**2)
        side=23.*(1.-((np.abs(y)/side_width)**3.1+(np.abs(z-5.3)/26.)**3.1)**(1./3.1))
        side=np.minimum(side,x+8.)
        room=union(main,side,9.)
        height=np.interp(y,[-188,-105,-68,-20,13,65,112],[55.,63.,66.,78.,89.,59.,44.])
        height=height+6.*np.cos(x*.071+y*.046)+2.4*np.sin(x*.087-y*.123)
        body=((np.abs(x-10.)/83.)**4.3+(np.abs(y+37.)/143.)**4.3)**.2325
        spur=((np.abs(x-81.)/91.)**4.+(np.abs(y)/49.)**4.)**.25
        mass=-union((1.-body)*79.,(1.-spur)*57.,22.)
        cap=z-height+.0019*x*x
        return union(union(mass,cap,17.),room,4.)
    basalt_mesh("Furnace",(-104,187),(-200,119),(-113,105),cave,ochre,2.52)
    # A free stream leaves its top in the crown rock and joins the lower pool.
    # Elliptical sections, droplet streams and foam share the same UV flow.
    g=Model()
    g.ellipsoid(-Z*1.72,(14.,12.14,2.),amber,33,8)
    rr=random.Random(23672)
    for i in range(19):
        u=i*tau/19.
        p=v(14.*cos(u),12.*sin(u),0.)
        h=rr.uniform(.16,2.1)
        g.lathe(p,[(-24.,4.7),(-1.,3.4),(h-.52,2.67),(h,2.27)],ash if i%2 else granite,7)
    g.ground_offsets=[(0.,0.)]*len(g.vertices)
    def pour(p,r,phase):
        rows=[];uv=[]
        for i in range(36):
            z=-2.+2.08*i
            t=1.-i/35.
            rad=r*(1.-.21*sin(pi*t)+.18*t*t*t+.076*cos(t*16.+phase))
            pts=[]
            for j in range(36):
                a=tau*j/36.
                size=rad*(1.+.094*cos(3.*a+phase)+.12*sin(5.*a+phase+t*4.)+.056*cos(a*7.+t*9.))
                pts.append(p+az(a)*size+v(.66*cos(t*4.6+phase),.38*sin(t*4.9),z))
                uv.append((sin(a*2.+phase)*.89,71.-z))
            rows.append(pts)
        g.rings(rows,sun)
        g.ground_offsets.extend(uv)
    pour(O,6.11,.25)
    pour(v(5.2,3.8,0.),1.61,.76)
    pour(v(-4.3,-4.8,0.),1.07,1.56)
    g.obj("LavaJet",[sun,amber])


def liners():
    # One prefabricated 12.5 m panel with locking extrusion and inset
    # ceramic diagonals. The reverse side carries an insulated tie beam.
    def tile(g,p,a,b,dep,height):
        g.box(p-a*.67,a*.68,b*6.28,dep*height,steel)
        g.box(p+a*.16,a*.18,b*6.17,dep*(height-.26),white)
        g.box(p+a*.34,a*.04,b*5.82,dep*(height*.71),silver)
        g.box(p+a*.39,a*.036,b*5.71,dep*(height*.693),pearl)
        for k in (-1,1):
            g.box(p+dep*k*(height-.47)+a*.35,a*.14,b*6.19,dep*.27,black)
            g.box(p+dep*k*(height-.47)+a*.52,a*.081,b*5.29,dep*.118,led)
            g.box(p+dep*k*(height-.94)+a*.32,a*.207,b*6.15,dep*.148,bronze)
            g.box(p+dep*k*(height-1.08)+a*.39,a*.07,b*4.61,dep*.061,amber)
            g.box(p+b*k*6.1+a*.57,a*.21,b*.23,dep*(height-.84),white)
            for s in (-1.,1.):
                g.disc(p+b*k*5.99+dep*(height-.82)*s+a*.84,a,.109,.19,black,8)
        for j in range(4):
            q=p+a*.443+b*(j*2.7-4.1)
            u=b*.64;w=dep*(height*.62)-b*.69
            g.plate([q-u-w,q+u-w,q+u+w,q-u+w],orange)
    g=Model()
    for k in (-1,1):
        a=X*k
        for z in (-1.84,8.68,19.2):tile(g,a*14.64+Z*z,-a,Y,Z,5.26)
        g.block(a*15.4+Z*9.3,(3.1,.72,36.4),black)
        g.block(a*14.7+Z*26.32,(3.1,12.6,1.08),steel)
    g.block(Z*25.39,(34.,12.52,1.41),black)
    g.block(Z*24.49,(23.,11.21,.41),steel)
    for j in (-1,1):
        g.block(X*j*6.41+Z*24.19,(2.14,10.72,.34),led)
    g.obj("Adit")
    g=Model()
    for j in range(8):
        d=j*pi*.25
        a=X*cos(d)+Z*sin(d);b=a.cross(Y)
        if j%2==0:
            tile(g,a*16.11,-a,Y,b,6.61)
        else:
            g.box(a*16.38,a*.78,b*6.89,Y*6.31,steel)
            g.box(a*15.62,a*.32,b*6.,Y*5.82,black)
            for k in [-1,1]:
                g.box(a*15.19+b*k*5.81,a*.24,b*.69,Y*6.21,pearl)
                g.box(a*14.89+b*k*5.81,a*.17,b*.29,Y*5.94,orange)
                g.box(a*15.26+b*k*4.12,a*.18,b*.28,Y*5.76,silver)
            g.box(a*14.94,a*.25,b*3.1,Y*5.96,granite)
    g.obj("Refinery")


def suspension():
    g=Model()
    for k in (-1,1):
        p=X*17.6*k
        g.taper(p,[(-143.,3.,3.),(-26.,2.8,2.9),(5.,2.71,2.71),(13.,1.76,2.23),
                   (16.,3.,2.39),(18.,2.57,2.38),(22.,1.61,2.11)],steel)
        g.block(p+v(0,-2.62,1.8),(3.3,.57,9.),pearl)
        g.block(p+v(0,-2.99,1.8),(.46,.22,7.5),amber)
        for z in (-6.22,-5.36,9.3,18.7):
            g.rounded(p+Z*z,3.21,3.42,.34,.61,orange)
        for z in (2.,8.,12.5):
            g.beam(p+Z*z,X*k*(12.67 if z<8 else 7.7)+Z*(10.+z*.51),.83,silver,Y,2.12)
        for j in range(3):
            g.beam(p-Z*(6.+j*14.),-p-Z*(19.+j*14.),.52,silver)
            g.beam(p-Z*(7.+j*14.),-p-Z*(7.+j*14.),.84,pearl)
    for z in (12.36,17.92):
        g.block(Z*z,(37.2,4.76,.93),steel)
        g.block(v(0,-2.37,z),(36.3,.61,.31),orange)
    for j in range(7):
        a=X*(j*4.-13.)
        g.beam(a+Z*12.36,a+X*3.9+Z*17.93,.386,silver)
        g.beam(a+Z*12.36,a+Z*17.93,.447,white)
    g.rounded(Z*11.83,6.24,2.45,.54,1.,black)
    g.block(Z*11.18,(10.65,2.22,.21),led)
    g.obj("Trestle")
    g=Model()
    # Looped wire from the pylon and a lacquered ribbed lantern.
    g.cable([v(-17.,0.,4.8),v(-11.,0.,3.61),v(-4.,0.,2.9),Z*2.82,
             v(4.,0.,2.9),v(11.,0.,3.61),v(17.,0.,4.8)],.061,black,7)
    g.lathe(O,[(-1.92,.86),(-1.73,1.36),(-1.,1.73),(0.,1.96),(1.,1.73),(1.73,1.36),(1.92,.86)],led,32)
    for j in range(13):
        z=j*.268-1.608
        g.ring(Z*z,1.988-.213*z*z,.04,cyan,.042,32)
    for k in [-1,1]:
        g.disc(Z*k*1.96,Z,.94,.33,black,20)
        g.disc(Z*k*2.13,Z,.83,.09,gold,20)
        g.disc(Z*k*2.24,Z,.47,.21,red,20)
        g.block(v(-17.*k,0,-1.7),(.56,.56,13.43),steel)
        g.disc(v(-17.*k,0,4.8),Z,.47,.67,orange)
    g.disc(Z*2.52,Z,.082,.97,black,10)
    for j in range(8):
        a=az(j*tau/8.)
        g.cable([-Z*2.37,-Z*2.73+a*.12,-Z*3.2+a*.21,Z*-3.72+a*.47],.066,bronze,5)
    g.obj("Lampion")
    g=Model()
    # The upper gate spans two converging paths. The offset brace outboard
    # of the other branch keeps all foundations off the second deck.
    for wide in (False,True):
        g=Model()
        for k in (-1,1):
            x=-k*17.
            p=v(x,0.,-7.82)
            q=v(-40. if wide and k==1 else x,0.,-7.82)
            if p!=q:
                g.beam(p,q,.6,steel)
                g.beam(p+Z*5.,q,.43,steel)
                g.beam(p+Z*4.3,q+Z*4.3,.27,black)
                g.beam(q+Z*5.,q,.81,steel)
            g.disc(q-Z*65.,Z,.78,131.,steel,12)
            g.disc(q-Z*.53,Z,.86,1.3,bronze,12)
            g.disc(q-Z*.14,Z,.89,.24,amber,12)
            g.disc(q-Z*2.7,Z,.96,.46,orange,12)
        g.obj("Cantilever" if wide else "Post")


def build():
    chamber()
    liners()
    suspension()
