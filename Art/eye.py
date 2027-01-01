"""Hollow structures and the two split approaches in Pyramid Dash."""
from worlds import *
from necropolis import cartouche, sun_disk


def amulet(g,p,u,w):
    # Inlaid sun-eye with a lapis eyelid and tapered tear. Draw on the
    # interior walls facing the car on the upper lane.
    n=Z.cross(u)
    def pt(x,z):return p+u*x*w+Z*z*w
    def line(points,r,m):
        g.cable([pt(*a) for a in points],[k*w for k in r],m,8)
    g.disc(p,n,.55*w,.19*w,bronze,20)
    g.hoop(p,u,Z,.58*w,.072*w,.16*w,gold,28)
    g.disc(p-.12*w*n,n,.372*w,.06*w,teal,20)
    g.disc(p-.16*w*n,n,.171*w,.091*w,cyan,24)
    line([(-2.41,.63),(-1.41,.89),(-.74,1.14),(.32,1.22),(1.72,.87),(2.62,.31)],
         [.107,.081,.142,.133,.119,.021],gold)
    line([(-2.36,.32),(-1.33,.06),(-.48,.61),(.28,.65),(1.23,.25),(1.79,-.08),(2.51,.02)],
         [.037,.128,.11,.08,.113,.09,.024],cyan)
    line([(-1.33,.06),(-.51,-.47),(.21,-.57),(1.13,-.39),(1.79,-.08)],
         [.11,.079,.081,.104,.11],gold)
    line([(-.18,-.59),(-.11,-1.34),(.0,-1.95)],[.142,.1,.036],gold)
    line([(-.65,-.48),(-1.38,-1.21),(-1.99,-1.35),(-2.21,-.86),(-1.94,-.66),(-1.73,-.84)],
         [.067,.093,.132,.117,.086,.061],gold)


def vault():
    # The upper landing is a bridge above the S in the lower lane.
    # A flared slot pierces the entire pyramid in the jump direction.
    g=Model()
    for side in (-1,1):
        for end in (-1,1):
            # Two truncated lower terraces and a series of dressed courses.
            def course(z):
                width=110.35-(z-6.46)*.791
                outer=97.44-(z-6.46)*.733
                aperture=16.48-.028*(z-6.46)
                return [v(side*x,end*y,z) for x,y in
                        [(aperture,outer-6.51),(width*.75,outer-16.11),(width,outer),
                         (aperture+4.41,outer)]][::(side*end)]
            # A solid entrance wall up to the edge of the lower S, with
            # staggered jambs covering the cavity behind each diagonal.
            y0=95.7 if end<0 else 86.93
            for y,x,w in [(100.,16.8 if end<0 else 18.4,11.02),
                          (89.,20.2 if end<0 else 27.01,12.33),(77.,35.,12.51)]:
                a=(x+106.)*.5
                q=v(side*a,end*y,0.)
                g.block(q-Z*42.4,(106.-x,w,98.),sand)
                g.block(q+Z*6.49,(106.-x+.4,w+.7,.82),ochre)
            g.rings([[v(side*x,end*y,z) for x,y in [(15.91,y0-7.9),(106.,y0-13.53),(106.41,y0+3.1),(16.47,y0+3.1)]][::(side*end)]
                     for z in (5.91,17.4)],ochre)
            for k in range(10):
                h=7.21+7.13*k
                g.rings([course(h),course(h+7.18)],sand)
                a=course(h)
                b=course(h+.31)
                g.rings([[p+v(0.,end*.41,0.) for p in row] for row in (a,b)],gold if k in (0,8) else ochre)
            # Polished returns from the chamfer into the dark inner hall.
            for k in range(2):
                h=8.11+34.89*k
                a=course(h)[::(side*end)][-1]
                b=course(h+34.89)[::(side*end)][-1]
                g.beam(a,b,.72,gold,X,.38)
                g.beam(a+X*side*1.36,b+X*side*1.36,.56,bronze,X,.44)
                g.beam(a+X*side*2.44,b+X*side*2.44,.32,amber,X,.27)
                g.plate([a,b,b-Y*end*10.,a-Y*end*10.],bronze)
        # Cheeks and side bulkheads. A separate gallery contains the lower path.
        g.block((side*76.,0.,-37.),(66.,145.,101.),ochre)
        for t in range(-6,7):
            p=v(side*43.2,t*10.52,0.)
            g.rounded(p-Z*8.74,2.77,3.98,21.5,1.31,sand)
            g.block(p-X*side*2.83,(.41,6.14,21.),cobalt)
            cartouche(g,p-X*side*3.1,-side*Y,2.74)
            g.rounded(p+Z*10.2,3.21,4.52,1.16,.79,gold)
            g.block(p+v(-side*3.17,0.,9.26),(.46,7.63,.43),amber)
        for end in (-1,1):
            # Gently battered outer flank, cut off where it meets the cap.
            g.rings([[v(side*x,end*y,z) for x,y in
                     [(37.42,0.),(110.46-.79*z,0.),(110.46-.79*z,98.61-.727*z),(37.42,94.08-.727*z)]][::(side*end)]
                     for z in (5.6,78.61)],sand)
        g.block((side*31.23,0.,42.),(13.13,96.24,73.),steel)
        g.rounded(v(side*24.86,0.,41.66),1.25,45.68,27.23,1.12,cobalt)
        for y in (-37.,37.):
            p=v(side*22.2,y,42.22)
            g.rounded(p,1.71,4.41,29.3,1.2,bronze)
            cartouche(g,p-X*side*1.97,-side*Y,6.51)
        for z in (13.,16.,66.,72.):
            g.block((side*22.9,0.,z),(1.45,93.,1.61),gold)
            g.block((side*22.,0.,z-.97),(.52,91.3,.51),cyan if z>50. else amber)
        amulet(g,v(side*22.19,0.,42.6),-Y*side,10.43)
    # The lower level has space for the bank and both shoulders of its S-bend.
    g.block((0.,-5.,-36.),(121.,223.,21.),sand)
    g.block((0.,-19.,9.14),(87.,159.,3.16),bronze)
    g.block((0.,-17.,7.88),(78.,162.,3.66),steel)
    for k in range(12):
        t=-94.+k*13.53
        g.rounded(v(0.,t,6.06),41.,1.91,.54,.42,bronze)
        g.block((0.,t,5.51),(76.,.46,.17),cyan if k%4==0 else amber)
    g.block((0.,0.,78.85),(93.,90.,4.39),steel)
    for k in range(7):
        y=-37.8+k*12.61
        g.rounded(v(0.,y,75.61),24.52,3.34,1.21,.37,bronze)
        g.block((0.,y,74.31),(43.61,.76,.35),cyan)
    for k in range(9):
        z=78.33+k*6.36
        r=55.33-k*5.2
        q=v(0.,1.12+k*.74,0.)
        g.taper(q,[(z,r,r*.79),(z+6.41,r-5.01,r*.79-3.98)],sand)
        if k%3==0:
            g.block(q+Z*z,(2.*r+.64,1.58*r+.53,.48),gold)
    g.taper(v(0.,7.31,0.),[(135.42,9.54,8.36),(146.4,.11,.11)],gold)
    for d in (-1,1):
        p=v(0.,d*43.48+1.12,78.74)
        g.block(p,(33.,3.,5.46),bronze)
        g.block(p+v(0.,d*1.51,-1.26),(31.24,.49,.59),amber)
        if d<0:sun_disk(g,p-Y*2.11,4.31)
    # Retaining walls, end rail, inset cut stone and a solar emblem.
    for s in (-1,1):
        p=v(s*53.89,-106.14,0.)
        g.block(p-Z*45.62,(79.78,4.87,89.41),sand)
        g.block(p+Z*.48,(80.4,5.17,4.07),bronze)
        g.block(p+Z*3.13,(81.,5.72,1.48),gold)
        g.block(p+Z*5.26,(82.,6.37,2.88),sand)
        g.block(p+Z*7.37,(82.,6.61,1.61),marble)
        for j in range(7):
            a=p+v((j-3)*10.76,-3.,-16.1)
            g.rounded(a,4.74,2.13,15.,.41,ochre)
            g.block(a-Y*2.13,(7.89,.59,26.),sand)
            cartouche(g,a-Y*2.47,X,3.54,bronze)
        g.block(p+v(-38.91*s,-3.,1.02),(1.72,2.01,13.61),gold)
        g.block(p+v(-38.91*s,-4.42,1.02),(.77,.93,13.61),amber)
        for j in range(3):
            a=v(s*(42.9+j*16.36),-94.5-2.67*j,6.63)
            g.block(a,(9.71,4.,4.51),ochre)
            g.block(a+Z*2.36,(10.99,4.47,.74),gold)
    g.block((0.,-106.,8.37),(34.,18.63,3.37),bronze)
    g.block((0.,-114.,9.77),(30.,3.12,3.54),cobalt)
    sun_disk(g,v(0.,-116.17,9.81),2.52)
    # Sled under the upper launch pad. The first ten metres project
    # beyond the foundation of the upper course.
    g.block((0.,-99.,11.11),(25.,38.97,1.53),black)
    g.block((0.,-100.,12.32),(25.91,36.69,.94),bronze)
    for x in (-11.81,11.81):
        g.block((x,-101.,11.22),(.97,37.66,.57),amber)
    g.obj("EyeVault")


def facade():
    """Ten niches on each bank of the Sphinx jump."""
    g=Model()
    for s in (-1,1):
        p=v(s*57.5,0.,0.)
        g.block(p-Z*48.61,(84.,10.4,133.02),ochre)
        g.block(p+Z*19.24,(86.1,13.7,3.54),sand)
        g.block(p+Z*21.2,(87.4,14.4,1.07),gold)
        g.block(p+Z*22.2,(87.7,14.6,1.23),cobalt)
        g.block(p+Z*23.27,(88.25,15.46,1.02),gold)
        g.block(p+Z*24.54,(89.,16.22,1.74),sand)
        g.block(p+Z*25.76,(89.37,16.79,.72),marble)
        g.block(p-Z*14.,(86.,16.13,5.73),sand)
        for j in range(10):
            x=s*(19.41+8.41*j)
            a=v(x,-5.24,2.38)
            g.rounded(a,3.54,1.,15.4,.51,bronze)
            g.block(a-Y,(6.26,.27,28.76),cobalt)
            cartouche(g,a-Y*1.08,X,3.18,gold)
            for t in (-1,1):
                g.rounded(a+v(t*3.67,-2.,0.),.86,1.96,15.21,.48,sand)
            g.block(a-Y*2.88+Z*15.1,(8.74,2.88,.84),ochre)
            g.block(a-Y*3.52+Z*14.64,(7.47,.67,.29),amber)
        # Recessed screens run beside the ramp under the raised deck.
        for j in range(4):
            q=v(s*16.62,21.+30.4*j,0.)
            g.block(q-Z*40.,(2.42,30.39,102.),ochre)
            g.block(q+Z*17.91,(4.32,30.4,11.44),sand)
            g.block(q+Z*23.93,(4.84,30.4,.74),bronze)
            g.block(q+Z*24.61,(5.14,30.4,.69),gold)
            g.block(q-X*2.184*s+Z*15.69,(.19,30.4,.195),amber)
            g.block(q+Z*11.74,(3.47,30.4,1.52),bronze)
            g.block(q-X*1.25*s+Z*.16,(.34,30.37,23.63),black)
            g.block(q-X*1.47*s+Z*.17,(.22,29.89,22.64),rose)
            for h in (-10.75,10.96):
                g.block(q-X*1.61*s+Z*h,(.32,30.39,.93),bronze)
                g.block(q-X*1.81*s+Z*h,(.22,30.39,.28),amber)
            for k in (-1,1):
                g.block(q-X*1.54*s+Y*k*14.9,(.38,.42,24.02),steel)
    g.obj("GalleryScreen")
    g=Model()
    for j in range(3):
        q=Y*(28.+36.1*j)
        g.rounded(q+Z*10.91,17.35,1.53,1.22,.55,carbon)
        g.block(q+Z*9.67,(27.81,1.6,.38),bronze)
        g.block(q+Z*9.43,(22.61,.71,.22),amber)
    g.block((0.,60.,-24.76),(43.,128.,7.53),ochre)
    g.obj("GalleryTie")


def carrier():
    # The heavy power runs are segmented, with splices and dark bronze
    # ferrules. Size along the local forward vector is set in avenue.py.
    g=Model()
    g.tube(-Y*25.,Y*25.,.53,bronze,12)
    for i in (-1.,1.):
        g.tube(Y*23.16*i,Y*25.*i,.81,steel,12)
        g.tube(Y*22.68*i,Y*23.36*i,.71,gold,12)
        g.tube(Y*22.15*i,Y*22.57*i,.61,cyan,12)
    g.obj("Conductors")
    g=Model()
    g.taper(O,[(-191.,7.3,7.3),(-7.,6.86,6.86),(-3.21,6.28,6.28),(-1.,4.46,4.46)],sand)
    g.rounded(Z*-.81,6.78,6.81,1.54,.78,bronze)
    g.rounded(Z*.61,6.94,7.02,.37,.78,gold)
    g.rounded(Z*1.1,5.78,5.78,.41,.78,cyan)
    g.taper(O,[(1.51,5.1,5.1),(8.64,.04,.04)],gold)
    for i in range(4):
        a,b=rotate2(i*pi*.5)
        g.box(a*6.99-Z*19.61,a*.41,b*2.87,Z*14.41,cobalt)
        cartouche(g,a*7.51-Z*19.61,b,2.76)
        g.beam(a*6.44-Z*3.1,a*9.41,.84,bronze,b)
        g.disc(a*9.56,b,1.77,2.86,black,12)
        g.disc(a*9.56,b,1.31,3.37,gold,12)
    g.obj("SunMast")


def build():
    vault()
    facade()
    carrier()
