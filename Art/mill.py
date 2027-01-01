"""Cable bridges, winch hall and lift machinery on the glacial courses."""
from worlds import *

def emblem(g,p,x,z,r,slot):
    d=x.cross(z)
    g.hoop(p,x,z,r*.78,r*.105,r*.032,slot,52)
    for i in range(20):
        a=tau*i/20.
        axis=x*cos(a)+z*sin(a)
        cross=z*cos(a)-x*sin(a)
        g.box(p+axis*r*.896,axis*r*.097,cross*r*.072,d*r*.027,slot)
    for i in [-1,1]:
        t=x*i
        g.beam(p+t*r*.125-z*r*.36,p+t*r*.114+z*r*.375,r*.044,slot,d,r*.032)
        g.beam(p+t*r*.125+z*r*.375,p+t*r*.483+z*r*.105,r*.049,slot,d,r*.032)
        g.beam(p+t*r*.41-z*r*.18,p+t*r*.41+z*r*.14,r*.049,slot,d,r*.032)

def cog():
    g=Model()
    g.hoop(O,X,Z,10.64,1.08,.544,black,64)
    g.hoop(O,X,Z,10.31,.53,.74,cyan,64)
    g.hoop(O,X,Z,9.52,.184,.692,steel,64)
    g.disc(O,Y,2.52,1.92,steel,32)
    g.disc(O,Y,1.84,2.083,black,24)
    g.disc(O,Y,.95,2.21,cyan,24)
    for i in range(24):
        angle=i*tau/24
        a=X*cos(angle)+Z*sin(angle)
        b=X*sin(angle)-Z*cos(angle)
        g.box(a*11.91,a*1.12,Y*.536,b*.727,steel)
        g.box(a*11.67,a*.95,Y*.692,b*.62,cyan)
        if i%4==0:
            g.beam(a*1.69,a*10.48,.61,steel,Y,.39)
            g.beam(a*3.67+b*.21,a*8.46+b*2.7,.224,silver,Y,.22)
        g.disc(a*10.34,Y,.181,1.62,black,8)
    g.obj("Cogwheel")
    g=Model()
    # Ring drive across the top of the lift. The shaft stays open below
    # the wheel, including the entrance to the two upper exit ramps.
    for r,w,z,h,m in [(72.,3.,1.,1.4,black),(70.,.62,-.48,.3,cyan),(66.,.48,1.,1.3,silver),
                       (55.,2.11,1.,1.2,steel),(49.,.43,0.,.59,amber),(35.,3.7,1.,1.11,black),
                       (32.,1.,0.,.67,silver),(37.,.46,-.32,.56,cyan),(13.,1.,1.,1.6,white)]:
        g.ring(Z*z,r,w,m,h,80)
    for i in range(40):
        a,b=rotate2(tau*i/40.)
        g.box(a*75.,a*3.1,b*2.7,Z*1.14,steel)
        g.box(a*77.1-Z*.76,a*.78,b*1.84,Z*.62,orange)
        g.box(a*63.+Z*1.1,a*8.46,b*1.1,Z*.87,silver)
        if i%2==0:
            g.box(a*45.+b*1.71+Z,a*12.01+b*4.22,b*3.72-a*1.31,Z*.654,lightblue)
            g.tube(a*31.8-Z*.27,a*57.+b*5.-Z*.27,.54,white)
        if i%5==0:
            g.box(a*23.,a*11.,b*1.53,Z*1.,steel)
            g.box(a*23.-Z*1.17,a*7.,b*.44,Z*.38,led)
    g.disc(O,Z,10.,3.7,silver,40)
    g.disc(-Z*1.67,Z,7.,.873,cyan,40)
    g.obj("Spindle")
    g=Model()
    for s in (-1,1):
        p=X*(s*12.69)
        for k,m in enumerate([steel,white,orange,steel]):
            g.block(p+Z*(k*1.3+.08),(1.83,3.8,1.31),m)
        a=p+Z*4.9
        b=p*.941+Z*14.
        c=p*.834+Z*29.31
        g.beam(a,b,.537,white,Y,1.13)
        g.beam(b,c,.631,white,Y,.98)
        g.beam(a-X*.524*s,b-X*.524*s,.061,led,Y,.34)
        for q in (b,c):
            g.block(q,(1.83,2.56,1.61),steel)
            g.disc(q,Y,.587,2.84,orange,16)
            g.disc(q,Y,.317,2.93,amber,16)
        g.beam(c-X*s*4.22,b+Z*9.37,.437,silver)
        for dy in (-1,1):
            q=b+Y*dy*.81
            r=p*1.058+Y*dy*21.+Z*.11
            g.tube(q,r,.107,steel)
            g.tube(r,r+(q-r)*.16,.233,orange)
            # Pin the cable eye to the outrigger instead of letting the
            # narrow sleeve disappear behind the rail on a curve.
            g.rounded(r,.463,1.154,.468,.117,steel)
            pylon=r+v(s*.471,0.,.367)
            for sign in (-1,1):
                g.box(pylon+X*.189*sign,X*.141,Y*.563,Z*.628,silver)
            g.disc(pylon+Z*.463,X,.417,.91,black,16)
            g.disc(pylon+Z*.463,X,.285,1.064,amber,16)
            g.disc(pylon+Z*.463,X,.142,1.171,steel,6)
            g.beam(pylon+Z*.429,r+(q-r)*.139,.214,orange)
            g.beam(r-Y*dy*.88-Z*.388,r+(q-r)*.143,.161,silver)
            g.box(r-Z*.378,X*.513,Y*.977,Z*.122,orange)
            g.beam(r-Z*.53,p-Z*.5,.34,steel,Z,.49)
            g.beam(r-Z*.53,p-Z*4.68,.22,silver,Z,.277)
        g.beam(p,p-Z*5.31,.84,steel,Y,1.52)
        g.beam(p-Z*5.,p*.59-Z*1.68,.49,silver)
        g.block(p*.65+Z*13.9,(1.64,.72,.44),led)
    g.block((0,0,-1.47),(25.92,2.38,1.),steel)
    g.block((0,0,29.35),(21.64,1.91,1.24),white)
    g.block((0,0,14.),(23.57,1.16,.697),steel)
    g.block((0,0,13.61),(14.6,.64,.19),led)
    g.obj("CableGate")

def mill():
    # A chamfered concrete terminal inside the Y split on Frostfall Rim.
    g=Model()
    g.rounded(Z*(-49.),14.3,14.3,43.,2.,steel)
    g.rounded(Z*(-14.),21.,21.,6.1,3.8,black)
    g.rounded(Z*.3,19.86,19.86,9.38,4.,steel)
    g.rounded(Z*11.,21.,21.,2.46,4.,black)
    g.rounded(Z*15.3,19.3,19.3,2.36,3.74,pearl)
    for z in (-11.6,-10.51,-9.41,9.34,10.38,11.38):
        g.rounded(Z*z,21.32,21.32,.236,4.2,cyan if z<0 else led)
    for i in range(4):
        a,b=rotate2(i*pi*.5-pi*.5)
        g.box(a*19.97,b*15.71,a*.63,Z*8.79,white)
        g.box(a*20.55,b*11.26,a*.18,Z*7.42,cobalt)
        emblem(g,a*20.95,b,Z,6.17,led)
        for s in (-1.,1.):
            p=a*15.6+b*s*15.6
            g.disc(p+Z*2.,Z,.671,28.,silver,10)
            g.disc(p+Z*17.37,Z,.462,2.9,orange,10)
            g.disc(p+Z*19.,Z,.277,.66,red,8)
    for j in [-1,1]:
        p=X*j*8.
        for z,r,h,m in [(17.,6.3,4.,black),(34.,4.47,29.,steel),(24.,5.6,6.,silver),
                        (37.,4.71,1.,orange),(45.,4.71,1.,white),(49.,5.2,1.86,black)]:
            g.disc(p+Z*z,Z,r,h,m)
        for z in (29.,30.,39.,46.):
            g.ring(p+Z*z,4.48,.381,orange if z==39. else silver,.27)
        for k in range(6):
            w=p+az(tau*k/6)*4.67
            g.tube(w+Z*27.,w+Z*48.,.127,bronze)
        g.ring(p+Z*50.,5.,.25,red,.26)
    g.obj("Mill")
    g=Model()
    g.rounded(Z*(-16.),14.,11.,22.,2.,pearl)
    for z in [-9.7,10.18]:
        g.rounded(Z*z,15.2,12.5,2.51,2.23,black)
        for k in (-1,0,1):
            g.rounded(Z*(z+k*1.36),15.43,12.71,.295,2.4,cyan if z<0 else led)
    g.rounded(O,14.75,11.88,8.29,1.82,white)
    for s in (-1,1):
        g.block((0,s*11.94,0),(18.1,.22,14.62),steel)
        emblem(g,Y*s*12.38,X,Z,6.45,cyan)
    g.obj('GearBlock')

def shaft(drop=False):
    # An open shaft accommodates both the spiral and the faster vertical
    # centre lane. Cut away a different gallery at each end of the climb.
    g=Model()
    radius=84.
    count=30
    da=tau/count
    # All parts touch the structural ribs. The top gallery opens north.
    for i in range(count):
        a,b=rotate2(da*i-pi*.5)
        width=radius*math.tan(pi/count)
        def panel(z,h,m,depth=1.1,inset=0.):
            g.box(a*(radius+inset)+Z*z,b*width,a*depth,Z*h,m)
        height=367.
        bottom=-122.
        entry=abs(i if i<=count//2 else i-count)
        if entry<4:bottom=57.
        if abs(i-(count*.25 if drop else count*.5))<(6 if drop else 5):height=307.
        if i%3!=1:
            panel((height+bottom)*.5,(height-bottom)*.5,steel)
            if bottom<0:
                panel(21.,15.,black,.58,-1.34)
                if i%3==2:
                    emblem(g,a*(radius-2.5)+Z*21.,b,Z,8.77,cyan)
            for k in range(6):
                z=78.+46.*k
                if z>height-2.:continue
                panel(z,2.1,silver,1.74)
                panel(z+1.,.317,cyan,1.79,-.08)
                panel(z-9.78,.44,black,1.82)
                panel(z-9.78,.16,amber if i%5==0 else led,1.9)
                if i%3==2:panel(z-5.22,2.27,window,1.287)
            panel(bottom+1.6,1.6,silver,1.97)
        else:
            panel((height+bottom)*.5,(height-bottom)*.5,window,.51,.51)
            for z in (2.,32.,104.,196.,288.):
                if z<bottom or z>height:continue
                panel(z,.77,orange,2.7,-.71)
        p=a*(radius-2.7)+b*width
        g.tube(p+Z*bottom,p+Z*height,1.68,silver,10)
        g.tube(p-a*1.78+Z*bottom,p-a*1.78+Z*(height-1.),.211,cyan,8)
        panel(height+1.27,1.43,white,2.5)
        panel(height+2.8,.29,cyan,2.54)
        g.disc(p+Z*(height+3.4),Z,.69,1.5,red,8)
    g.obj("Downshaft" if drop else "Winch")
    if drop:return
    # The cylinders guarding the shortcut terminate below the two exits.
    g=Model()
    for side in (-1,1):
        p=X*side*20.35
        for z,r,h,m in [(-27.,6.74,68.,black),(7.,5.76,9.,steel),(26.,4.32,32.,lightblue),
                         (48.,5.74,14.,black),(60.,4.48,12.,white)]:
            g.disc(p+Z*z,Z,r,h,m,24)
        for z in (11.,42.,46.,58.):
            g.ring(p+Z*z,5.61,.64,cyan if z in (11.,46.) else orange,.63)
        for i in range(12):
            q=p+az(tau*i/12.)*4.51
            g.tube(q+Z*11.,q+Z*42.,.1,led if i%3==0 else steel,7)
        g.beam(p+Z*62.,-Y*24.+Z*65.,.63,steel)
    g.obj('Piston')
    # A vertical rack with glazed observation slits behind the split.
    g=Model()
    for s in (-1,1):
        p=X*s*64.
        for z in range(48,308,52):
            g.box(p+Z*z,X*1.71,Y*1.51,Z*26.,white)
            g.box(p+Z*z,X*1.89,Y*1.63,Z*1.96,orange)
            for vdir in (-1.,1.):
                g.beam(p+Z*(z-26.),p+Y*11.*vdir+Z*z,.93,silver)
                g.beam(p+Z*(z+26.),p+Y*11.*vdir+Z*z,.93,silver)
        g.box(p+Z*158.,X*1.92,Y*.69,Z*121.,cyan)
    for z in range(52,313,52):
        g.block((0,0,z),(131.,3.2,2.31),steel)
        g.block((0,0,z-1.3),(119.,2.7,.37),led)
        for x in range(-4,5):
            g.block((x*13.,.6,z-3.72),(2.47,2.1,4.87),black)
    g.obj('LiftRack')

def build():
    cog()
    mill()
    shaft()
    shaft(True)
