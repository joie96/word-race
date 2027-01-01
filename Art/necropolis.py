"""Two sun-temple racing districts. Stone reliefs, lotus colonnades and the
hollow Sphinx at the lower jump, with two fork lanes around the pylons."""
from worlds import *

def sun_disk(g,p,w):
    for k in (-1,1):
        for j in range(10):
            a=p+v(k*w*(.64+.096*j),.28*w,.37*w)
            b=p+v(k*w*(1.17+.293*j),0.,w*(-.65+.131*j))
            g.beam(a,b,.143*w,gold if j%2 else cobalt,Y,.177*w)
            g.beam(b,b+v(k*.38*w,.0,w*(.02+j*.042)),.127*w,bronze,Y,.142*w)
    g.disc(p,Y,1.14*w,.48*w,cobalt,36)
    g.hoop(p-Y*.29*w,X,Z,.99*w,.096*w,.094*w,gold,36)
    g.disc(p-Y*.29*w,Y,.78*w,.17*w,amber,32)
    g.ellipsoid(p-v(0,.37*w,0),(.635*w,.091*w,.632*w),gold,18,8)

def lotus(g,p,h=1.):
    def profile(rows,m,n=16):
        g.lathe(p,[(a*h,b) for a,b in rows],m,n)
    profile([(0,3.54),(.52,3.54),(.81,3.03),(1.72,2.88),(2.01,2.49)],ochre)
    profile([(1.83,2.61),(2.05,2.67),(2.23,2.47),(17.92,1.97),(19.13,2.19),(21.64,3.43),(22.03,3.71)],sand)
    for j in range(12):
        a,b=rotate2(j*tau/12.)
        g.beam(p+a*2.35+Z*3.1*h,p+a*1.93+Z*17.99*h,.16,ochre,b,.33)
        g.beam(p+a*1.93+Z*18.13*h,p+a*3.45+Z*21.83*h,.19,gold if j%3==0 else cobalt,b,.36)
    for z,r,m in [(2.6,2.58,cobalt),(2.83,2.58,gold),(3.1,2.6,cobalt),
                (15.64,2.1,teal),(16.56,2.16,gold),(17.13,2.16,cobalt),(17.58,2.13,gold),(21.58,3.58,gold),(22.12,3.62,cobalt)]:
        g.ring(p+Z*z*h,r,.18,m,.17,16)
    g.rounded(p+Z*22.87*h,3.28,3.28,.57,.31,ochre)
    g.block(p+Z*23.54*h,(6.81,6.83,.56),sand)

def galleries():
    g=Model()
    for x in (-1,0,1):
        for z in (-1,1):lotus(g,X*8.46*x+Y*6.86*z)
    g.rounded(Z*(-.59),13.58,11.01,1.04,1.56,ochre)
    # Continuous plinth on the downhill side, including the steps.
    g.rounded(Z*(-16.4),13.3,10.82,15.2,1.58,sand)
    for j in range(5):
        h=.7-j
        g.block(v(0,-11.-.67*j,(h-33.)*.5),(19.+j,2.2,h+33.),sand)
    for z,h,w,d,m in [(24.9,2.6,25.9,20.44,sand),(26.42,.51,26.42,20.94,gold),(27.41,1.56,27.7,21.82,cobalt),
                      (28.66,.92,28.28,22.64,ochre),(29.46,.57,28.98,23.26,gold)]:
        g.block((0,0,z),(w,d,h),m)
    for side in (-1,1):
        for j in range(18):
            g.block((j*1.44-12.31,side*11.,27.37),(.62,.27,1.33),gold if j%3 else teal)
    g.taper(O,[(29.5,12.,9.),(33.64,7.23,4.82),(33.7,7.23,4.82)],sand)
    g.rounded(Z*33.9,7.57,5.08,.32,1.13,gold)
    sun_disk(g,v(0,-11.34,26.94),1.71)
    g.obj("Hypostyle")
    import papyrus
    papyrus.build()
    g=Model()
    g.taper(O,[(-41.,2.34,4.05),(-.28,2.34,4.05),(.25,2.07,4.06),(10.,1.62,4.06),(11.,1.94,4.06)],sand)
    g.block((0,0,10.02),(3.84,8.17,.54),ochre)
    g.block((0,0,10.53),(4.26,8.25,.25),gold)
    g.block((0,0,11.21),(4.54,8.32,1.04),cobalt)
    g.block((0,0,11.83),(4.74,8.44,.27),ochre)
    for k in (-1,1):
        p=X*k*2.
        g.block(p+Z*1.14,(.37,8.09,.21),amber)
        g.block(p+Z*9.23,(.34,8.09,.08),gold)
        for j in range(8):
            g.block((k*2.27,j-3.5,11.19),(.17,.55,.7),bronze if j%3==0 else gold)
    g.obj("Rampart")
    g=Model()
    g.taper(O,[(-68.,6.,6.),(1.,5.,5.),(2.,4.47,4.47),(5.,4.51,4.51),(6.,3.4,3.4),(30.,1.92,1.92)],ochre)
    g.taper(O,[(30.,2.,2.),(32.,2.,2.),(33.,2.7,2.7),(34.,2.7,2.7)],cobalt)
    g.taper(O,[(34.,2.4,2.4),(39.,.2,.2)],cyan)
    for z,w in [(2,9.34),(5.5,9.1),(8.,7.),(27.,4.67),(30.,4.8),(33.8,5.62)]:
        g.block((0.,0.,z),(w,w,.44),gold)
    for j in range(4):
        a=az(pi*.5*j)
        g.beam(a*3.3+Z*9.,a*2.21+Z*27.,.31,cobalt,a,.2)
        g.beam(a*3.45+Z*9.,a*2.35+Z*27.,.095,cyan,a,.1)
    g.disc(Z*124.,Z,.34,174.,cyan,8)
    g.obj("Heliostat")

def sphinx_pass():
    g=Model()
    for k in (-1,1):
        p=X*(k*25.)
        g.taper(p,[(-85.,9.3,19.),(-1.,9.2,18.57),(6.,8.15,16.),(31.,7.94,15.2),(48.,9.32,18.53),(59.,12.03,22.)],sand)
        for z in (1.,7.,38.,43.,46.):
            g.rounded(p+Z*z,9.62,18.,.72,2.,gold if z!=43. else cobalt)
        g.rounded(p+v(0,-16.,22.76),4.53,1.76,14.33,1.63,cobalt)
        g.ring(p+v(0,-18.,23.),3.61,.62,gold,.48,18)
        for j in range(5):
            q=p+v(0,-18.1,11.93+j*4.52)
            g.disc(q,Y,1.66,.52,gold,12)
            g.disc(q-Y*.27,Y,1.18,.27,amber if j%2 else cyan,12)
        for j in (-1,1):
            g.beam(p+v(j*3.67,-18,10.),p+v(j*3.67,-18,35.9),.43,gold)
    g.rounded(Z*57.4,32.01,21.3,6.71,2.76,ochre)
    g.rounded(Z*50.5,26.6,19.91,.73,1.65,gold)
    g.rounded(Z*51.5,31.,21.14,.21,1.76,cyan)
    # The beard hangs just above the oblique through-flight, while
    # both flanks of the upper road pass under the spread nemes.
    from gilding import portrait
    portrait(g,v(0.,-13.67,90.23),3.117,True)
    g.lathe(v(0.,-10.54,0.),[(104.,13.61),(115.,12.8),(122.1,11.31),(129.,.1)],gold,16)
    for j in range(4):g.ring(v(0.,-10.54,113.+2.13*j),13.3-.26*j,.64,cobalt,.79,16)
    g.lathe(O,[(57.,20.71),(63.,19.91),(72.3,15.85),(78.,17.65)],sand,32)
    for j in range(5):g.ring(Z*(63.+j*1.47),19.91-j*.62,.81,gold if j%2==0 else cobalt,.73,32)
    for s in (-1,1):
        # Curled forelegs below the elevated road. Inside the body,
        # amber ribs flank the jump through the open throat.
        for t in (-1.,1.):
            a=v(s*23.3,0.,0.)
            g.rounded(a+v(0,t*35.,1.37),7.51,21.82,6.86,2.01,ochre)
            g.ellipsoid(a+v(0.,t*31.,9.67),(7.13,20.56,6.36),marble,16,8)
            for j in range(3):
                g.ellipsoid(a+v((j-1)*3.94,t*53.41,7.63),(2.34,6.23,3.68),marble,14,7)
        for j in range(3):
            g.block((s*16.53,(j-1)*9.,25.),(2.81,3.2,46.),cobalt)
            g.block((s*15.06,(j-1)*9.,25.),(.33,.51,44.),amber)
    g.obj("SphinxPass",{marble,black,bronze})
def dwellings():
    galleries()
    sphinx_pass()
    court()
    start_galleries()

def cartouche(g,p,u,w,metal=gold):
    # Recessed casting of a solar boat, rippling water and a papyrus stem.
    n=Z.cross(u)
    def pt(x,y,d=.23): return p+u*x*w+Z*y*w-n*d*w
    def bar(x,y,a,b,r=.062,m=metal):
        g.beam(pt(x,y),pt(a,b),r*w,m,n,.085*w)
    cir=[pt(.94*sin(i*pi/12),2.33+.94*cos(i*pi/12)) for i in range(-6,7)]
    cir+=[pt(-.94*sin(i*pi/12),-2.33-.94*cos(i*pi/12)) for i in range(-6,7)]
    g.cable(cir+cir[:2],.067*w,metal,6)
    g.disc(pt(0.,2.15),n,.43*w,.22*w,metal,12)
    bar(-.68,1.63,-.43,1.33)
    bar(-.43,1.33,.43,1.33)
    bar(.43,1.33,.68,1.63)
    for i in range(4):bar(-.71+i*.35,.7+.27*(i%2),-.36+i*.35,.7+.27*((i+1)%2),.052)
    bar(0.,-1.6,0.,-.1)
    for s in (-1,1):
        bar(0.,-.81,s*.57,.21)
        bar(0.,-.96,s*.52,-.65)
    bar(-.6,-1.69,.6,-1.69)
    for j in range(3):bar(-.39+.39*j,-2.16,-.39+.39*j,-2.61,.081)

def court():
    # The long wall-ride comes down beside a low colonnade, behind the
    # last buttress. Its three amber indicators mark the double approach.
    g=Model()
    for k in (-1,1):
        p=X*k*35.
        g.taper(p,[(-85.,20.55,11.1),(8.,20.46,10.18),(43.1,19.81,8.61)],sand)
        for j in range(7):
            h=j*4.68+12.64
            g.block((k*35.,-9.78+.04*h,h),(38.4,1.84,4.59),gold if j%2==0 else cobalt)
        for x in (16.88,52.61):
            q=X*k*x
            g.block(q+Z*19.61,(5.4,21.88,45.4),ochre)
            g.rounded(q+Z*43.61,3.54,11.26,.91,.61,sand)
            g.block(q+v(0,-11.,22.),(3.88,.51,33.02),cobalt)
            for h in (13.,24.,34.57):
                cartouche(g,q+v(0,-11.27,h),X,1.41)
        for z,w,h,d,m in [(42.44,42.57,1.26,20.23,ochre),(43.39,43.58,.76,21.04,gold),
                          (44.62,44.,1.62,21.39,cobalt),(45.99,44.82,1.,22.1,sand)]:
            g.block(p+Z*z,(w,d,h),m)
        g.beam(v(k*12.69,-8.,11.1),v(k*12.69,-8.,-6.46),1.31,black)
        g.beam(v(k*12.69,-9.41,11.1),v(k*12.69,-9.41,-6.46),.33,steel)
        g.block((k*12.7,-8.12,6.43),(2.81,3.03,.62),cyan)
    g.rounded(Z*28.5,15.4,8.51,17.4,.61,ochre)
    g.rounded(Z*11.37,15.,9.67,1.98,.61,black)
    g.block((0.,-9.07,29.42),(26.53,.81,32.4),marble)
    for k in (-1,1):
        for a,b in [((0.,13.14),(12.51,33.34)),((12.51,13.07),(1.54,31.72)),((1.54,31.72),(12.51,43.61))]:
            g.beam(v(k*a[0],-9.61,a[1]),v(k*b[0],-9.61,b[1]),.227,gold,Y,.15)
    for x in (-8.26,0.,8.26):
        g.rounded(v(x,-9.61,11.36),3.35,.61,1.21,.36,bronze)
        g.rounded(v(x,-9.94,11.42),2.91,.56,1.,.51,amber)
    sun_disk(g,v(0,-10.51,37.31),3.32)
    g.obj("SunCourt")
    g=Model()
    g.taper(O,[(-83.,5.32,10.1),(-1.83,5.32,10.1),(1.39,4.92,10.06),(24.48,4.38,10.)],sand)
    g.rounded(Z*25.39,5.61,10.1,1.71,.41,ochre)
    g.rounded(Z*27.42,5.94,10.11,.38,.35,gold)
    for k in (-1,1):
        g.block((k*4.73,0.,10.29),(.77,18.19,16.9),ochre)
        for j in (-1,0,1):
            t=v(5.22*k,j*5.7,10.52)
            g.block(t,(.31,5.,15.49),cobalt)
            cartouche(g,t+X*k*.14,Y*k,2.1,bronze if j else gold)
        g.block((k*5.25,0.,19.91),(1.13,20.05,.63),gold)
        g.block((k*5.27,0.,20.77),(1.13,20.05,.53),cobalt)
        g.block((k*5.17,0.,1.25),(1.26,20.26,.193),amber)
        for j in [-1,1]:
            g.rounded(v(5.29*k,9.78*j,10.61),.65,.43,11.14,.12,sand)
    g.obj("SunWall")
    # Dipping under the upper course before the vertical shaft.
    g=Model()
    for k in (-1,1):
        g.rounded(X*k*16.78,4.44,8.45,17.77,1.41,ochre)
        g.taper(X*k*16.78,[(17.,4.67,9.1),(28.64,.1,.1)],sand)
        g.block(v(k*16.82,-8.47,7.63),(6.81,.61,13.),cobalt)
        cartouche(g,v(k*16.86,-8.97,7.54),X,1.78)
    g.rounded(Z*15.46,18.22,8.5,4.21,.64,ochre)
    g.rounded(Z*11.31,18.06,8.69,.51,.63,gold)
    g.taper(O,[(19.41,8.87,8.67),(29.41,.03,.03)],gold)
    g.obj("Abydos")

def start_galleries():
    g=Model()
    for k in (-1,1):
        g.block((16.83*k,0.,3.72),(2.92,12.01,18.71),black)
        g.block((16.49*k,0.,13.14),(3.22,12.01,1.41),ochre)
        g.block((15.25*k,-.04,4.52),(1.36,11.64,6.56),cobalt)
        for j in (-1,1):
            z=4.49
            a=v(14.55*k,j*5.41,z-3.1)
            b=v(14.55*k,j*5.41,z+3.1)
            h=v(13.71*k,0.,z)
            g.plate([a,b,h],teal)
            g.plate([a,v(14.55*k,0.,z-3.13),h],steel)
            g.plate([h,v(14.55*k,0.,z+3.13),b],lightblue)
            g.beam(a,h,.037,cyan)
            g.beam(b,h,.037,cyan)
        g.block((15.21*k,-5.96,4.),(1.34,.417,16.84),steel)
        g.block((14.51*k,0.,8.86),(2.28,12.,1.72),black)
        for z in [8.14,9.59]:g.block((13.26*k,0.,z),(.24,12.,.11),cyan)
        for i in range(6):
            # Inset band of moving and static glyphs running the length of the hall.
            y=i*2.-5.03
            q=v(13.31*k,y,8.83)
            g.block(q,(.28,.82,.162),teal)
            for j in [-1,1]:
                a=q+Y*(.22*j)-Z*.38
                g.beam(a,a+Y*(.31*j)+Z*.81,.067,cyan if i%2 else teal)
        g.beam(v(k*14.72,0.,9.53),v(k*9.39,0.,14.11),.63,steel,Y,6.01)
        g.beam(v(k*13.91,-5.96,9.48),v(k*9.16,-5.96,13.86),.27,black,Y,.24)
    g.block((0.,0.,14.47),(30.21,12.01,1.51),black)
    for k in (-1,1):
        g.block((k*4.3,0.,13.33),(.27,12.01,.71),cobalt)
        g.block((k*4.31,0.,12.98),(.083,11.86,.12),cyan)
    for i in range(7):
        y=-5.4+i*1.63
        g.block((0.,y,13.54),(7.98,1.43,.79),teal)
        g.block((0.,y,13.05),(3.76,.29,.26),gold if i%2 else amber)
    g.obj("RoyalVault")
    g=Model()
    # Red steel Warren truss. Alternating web members and open bays
    # reveal the dunes on the outside of the finish line.
    for k in (-1,1):
        p=X*k*14.35
        for z in (-2.73,1.71,6.34,11.3):
            g.block(p+Z*z,(2.86,12.03,.47),bronze)
            g.block(p+Z*(z+.54),(2.73,12.,.41),black)
        g.block(p-Y*5.94,(2.11,.51,25.),bronze)
        for i,z in enumerate([-.74,4.35,8.93]):
            for h in [-1,1]:
                v0=p+v(-.96*k,6.*h,z+1.93)
                v1=p+v(-.96*k,0.,z-2.12)
                g.beam(v0,v1,.27,bronze,X,.24)
                g.disc(v0+X*(-k*.27),X,.36,.19,steel,8)
        g.block((14.1*k,0.,12.3),(2.11,12.11,.53),steel)
        g.block((3.21*k,0.,11.17),(1.51,12.01,.56),bronze)
        for j in [-1,1]:
            g.block((k*3.21,j*2.56,10.81),(.77,3.91,.196),led)
        g.block((7.11*k,-5.96,10.39),(14.27,.45,.57),bronze)
    g.block((0.,0.,12.16),(30.66,12.03,1.36),black)
    g.obj("CrimsonSpan")
