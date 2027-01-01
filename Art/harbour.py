"""Maritime terminal for Sunken Grid. Coordinates are in metres from the
upper lip of the twin jump, with the ocean 77.19 m below that datum.
"""
from worlds import (Model,X,Y,Z,O,v,az,rotate2,tau,pi,sin,cos,steel,white,black,
                    silver,pearl,cyan,red,amber,led,bronze,teal,window,carbon,
                    lightblue,cobalt,orange,canvas,royal)


def barrel(g,p,w,d,clip,levels,metal,steps=6):
    loops=[]
    for z,shrink in levels:
        line=[]
        for i in range(4):
            q=p+v((w-clip)*(1 if i in (0,3) else -1),(d-clip)*(1 if i<2 else -1),z)
            line.extend(q+az((i+j/steps)*pi*.5)*(clip-shrink) for j in range(steps+1))
        loops.append(line)
    g.rings(loops,metal)


def channel_letters(g):
    glyphs={
        'W':[(0,1),(.14,0),(.38,0),(.5,.53),(.62,0),(.86,0),(1,1)],
        'O':[(.13,0),(0,.2),(0,.8),(.13,1),(.87,1),(1,.8),(1,.2),(.87,0),(.13,0)],
        'R':[(0,0),(0,1),(.88,1),(1,.86),(1,.6),(.84,.48),(0,.48),(.56,.48),(1,0)],
        'L':[(0,1),(0,0),(1,0)],'D':[(0,0),(0,1),(.69,1),(1,.75),(1,.25),(.69,0),(0,0)],
        'A':[(0,0),(.45,1),(.56,1),(1,0),(.86,.32),(.14,.32)],
        'C':[(1,.78),(.82,1),(.18,1),(0,.78),(0,.22),(.18,0),(.82,0),(1,.22)],
        'E':[(1,0),(0,0),(0,1),(1,1),(0,1),(0,.5),(.79,.5)]}
    for i,c in enumerate('WORLD RACE'):
        if c==' ':continue
        def at(x,y,h):
            a=-.64+((i-4.5)*10.78+(x-.5)*8.+(y-.5)*1.8)/162.
            return az(a)*(164.75-7.5*y+h)+Z*(-24.1+y*10.15)
        strokes=glyphs[c]
        for j,(a,b) in enumerate(zip(strokes,strokes[1:])):
            if (c=='E' and j in [3,4]) or (c=='R' and j==6):continue
            n=az(-.64+((i-4.5)*10.78)/162.)
            for depth,t,m in ((0.,1.24,black),(1.21,.746,led)):
                p,q=at(*a,depth),at(*b,depth)
                g.beam(p,q,t,m,n,.91 if depth==0 else .19)
                g.disc(q,n,t,.9 if depth==0 else .41,m,8)


def dome():
    g=Model()
    g.lathe(O,[(-157.,156.),(-91.,170.),(-78.4,184.),(-73.,188.),
               (-62.,188.),(-58.9,184.),(-56.,181.),(-44.,181.)],steel,104)
    for h in (-75.,-73.,-62.,-59.):
        g.ring(Z*h,188.1 if h<-60. else 184.8,.418,teal if h<-70 else black,.31,104)
    g.lathe(O,[(-58.,183.),(-51.,185.),(-42.,191.),(-38.,191.),
               (-36.,190.),(-34.,187.),(-32.,176.)],white,104)
    g.lathe(O,[(-54.,184.4),(-52.,185.),(-51.,184.4)],orange,104)
    g.lathe(O,[(-32.8,177.),(-29.,177.),(-28.,174.),(-28.,165.)],carbon,104)
    for h in (-31.1,-30.1):
        g.ring(Z*h,177.1,.271,cyan,.35,104)
    g.lathe(O,[(-28.5,167.),(-26.,166.),(-11.,155.),(-1.,145.),(.31,142.)],pearl,104)
    g.lathe(O,[(-1.3,146.),(.9,144.),(1.02,132.),(4.7,130.3),(5.4,135.),(6.6,133.)],black,104)
    for h in (1.1,2.31,3.52):
        g.ring(Z*h,132.54-.475*h,.5,led,.39,104)
    g.lathe(O,[(5.6,135.),(8.,133.),(23.,104.),(26.6,96.),(40.9,49.),(41.8,45.)],white,104)
    g.lathe(O,[(40.,46.),(42.,43.),(46.,38.),(47.,26.)],steel,80)
    g.lathe(O,[(46.,27.),(49.7,20.),(51.,12.),(51.5,1.)],window,64)
    g.ring(Z*44.,41.,.59,amber,.56,80)
    # Radial ribs and separate access doors on the wave breaker.
    for i in range(52):
        a,b=rotate2(i*tau/52)
        if i%2==0:
            g.beam(a*134.9+Z*6.,a*96.4+Z*26.8,.457,silver,b,.65)
            g.beam(a*96.4+Z*26.8,a*48.+Z*41.4,.51,silver,b,.62)
        g.beam(a*191.3-Z*39.,a*184.6-Z*52.,.37,steel,b,.97)
        g.box(a*184.5-Z*53.,a*.516,b*1.35,Z*1.86,black)
        g.box(a*185.11-Z*52.8,a*.15,b*.49,Z*.91,amber)
        g.box(a*182.-Z*56.1,a*1.91,b*5.82,Z*.57,carbon)
    channel_letters(g)
    g.obj("TideHall",{window,pearl})


def terminal():
    g=Model()
    def skin(steps,m):
        barrel(g,O,122.,62.,21.,steps,m)
    skin([(-170,14.),(-79,13.),(-72,6.),(-66.,5.),(-60.,2.)],carbon)
    skin([(-61.,2.),(-53.,1.),(-16.,1.),(-14.,3.)],white)
    skin([(-15.,2.),(-13.,0.),(-9.4,0.),(-8.1,.43)],teal)
    skin([(-9.,.3),(-4.9,1.3),(-2.,2.)],black)
    for z in (-8.7,-7.39,-6.08):
        skin([(z,.766),(z+.68,.822)],led)
    skin([(-4.5,1.47),(6.2,6.),(7.,8.4),(7.,18.7)],pearl)
    skin([(6.4,17.),(8.,19.5)],carbon)
    for i in range(9):
        x=i*24.-96.
        size=17. if i%2 else 11.
        for sign in (-1,1):
            p=X*x+Y*(sign*23.)+Z*8.15
            g.rounded(p,size*.5,16.,.48,2.,steel)
            for j in range(8):
                g.block(p+Y*(j*3.22-11.28)+Z*.64,(size-1.,1.86,1.2),black)
    for side in (-1,1):
        for j in range(7):
            p=v(side*121.,j*12.-36.,-56.)
            g.block(p+Z*21.,(.68,.58,40.),steel)
            g.block(p+X*side*1.04+Z*1.6,(.47,1.68,3.16),black)
            g.block(p+X*side*1.35+Z*1.6,(.38,.67,1.41),amber)
        for j in range(5):
            p=v(side*94.,j*14.-28.,7.53)
            g.block(p,(15.,.26,.32),led)
    # Each bay has a shutter, a rounded guide rail and a power unit.
    # This side faces the fork, visible from both sides of the glass.
    for i in range(-2,3):
        p=v(37.1*i,-61.,-36.)
        g.box(p,X*15.54,Y*1.41,Z*15.16,steel)
        g.box(p-Y*1.46,X*14.66,Y*.34,Z*14.17,carbon)
        g.box(p-Y*1.76,X*12.98,Y*.44,Z*13.56,teal)
        g.box(p-Y*2.15-Z*.1,X*12.27,Y*.51,Z*11.87,steel)
        for j in range(7):
            q=p+Z*(j*3.13-9.41)-Y*2.46
            g.box(q,X*11.7,Y*.39,Z*1.42,pearl if j>1 else teal)
            g.box(q+Z*1.12-Y*.38,X*11.58,Y*.19,Z*.115,black)
        for side in (-1,1):
            q=p+X*(side*14.386)-Y*2.73
            g.box(q,X*.66,Y*.87,Z*14.88,silver)
            g.box(q+Z*1.44-Y*.84,X*.319,Y*.27,Z*7.66,cyan)
            g.disc(q+Z*12.46,Y,1.31,2.38,carbon,18)
            g.disc(q+Z*12.46-Y*1.28,Y,.718,.577,amber,14)
            for x in (4.,8.,12.):
                a=p+X*(side*x)-Y*2.21+Z*12.88
                g.beam(a-X*.619-Z*.72,a+X*.619+Z*.72,.493,bronze,Y,.371)
        g.box(p-Y*3.488+Z*15.42,X*15.836,Y*2.85,Z*.531,steel)
        g.box(p-Y*6.37+Z*15.18,X*13.53,Y*.354,Z*.214,led)
    for i in (0,1,2,3):
        m=v((i-1.5)*37.1,-62.7,-36.)
        g.tube(m-Z*22.4,m+Z*19.1,1.74,teal,14)
        for h in (-15.,-4.,7.,16.):
            g.disc(m+Z*h,Z,2.19,1.447,steel,16)
            g.ring(m+Z*h,2.14,.186,silver,.24,16)
    # Sea end of the hall. Compression housings pick up the sunset.
    for i in range(6):
        p=v(121.17,i*12.-30.,-34.56)
        g.box(p,X*.963,Y*4.876,Z*15.22,steel)
        g.box(p+X,X*.663,Y*4.227,Z*14.24,carbon)
        g.box(p+X*1.516+Z*5.336,X*.713,Y*3.973,Z*8.46,pearl)
        for k in range(7):
            q=p+X*1.973+Z*(k*1.317-12.86)
            g.box(q,X*.489+Z*.31,Y*3.848,Z*.249,silver)
        g.box(p+X*2.27+Z*10.,X*.17,Y*3.937,Z*1.12,teal)
        g.box(p+X*2.46+Z*10.67,X*.21,Y*2.968,Z*.104,led)
        g.disc(p+X*2.21+Z*4.11,X,2.676,1.073,steel,20)
        g.disc(p+X*2.78+Z*4.11,X,2.143,.424,window,20)
        g.hoop(p+X*3.01+Z*4.11,Y,Z,1.968,.133,.094,silver,20)
    # The watchtower is offset away from the raised lanes.
    c=X*(-42.)+Y*9.
    g.lathe(c,[(6.,32.),(12.,31.),(13.,29.),(43.,28.),(48.,38.),(52.,38.)],white,36)
    g.lathe(c,[(41.,28.4),(47.,38.6),(51.,38.6)],window,36)
    for z in (48.,50.):
        g.ring(c+Z*z,38.67,.32,led)
    g.lathe(c,[(51.,39.),(55.,39.),(56.,34.)],red,36)
    g.obj("TideWorks")


def manta():
    """A long-range flying tender, moored across the long jump."""
    g=Model()
    def loft(stations,m,n=40,s=0.,t=tau,close=True):
        # Around +Y. Reverse the station order to keep the normals outside.
        lines=[]
        for y,w,h,mid in stations:
            lines.append([v(w*cos(s+(t-s)*i/n),y,mid-h*sin(s+(t-s)*i/n)) for i in range(n)])
        g.rings(lines,m,close)
    loft([(-1.,1.,1.,0.),(.25,7.,7.,0.),(3.1,13.,12.,0.),(8.,18.,16.,0.),
          (17.,21.7,19.,0.),(29.,23.,20.,0.),(49.,22.,19.,.5),
          (93.,20.8,15.1,1.),(141.,19.8,13.3,1.),(154.,16.,11.,2.),
          (184.,13.4,8.5,4.),(227.,11.1,7.3,5.),(266.,9.,5.6,6.),(271.,6.,4.7,6.)],white)
    loft([(6.,16.,14.,0.),(7.,17.65,15.9,0.),(10.,19.31,17.,0.)],steel)
    loft([(30.,23.2,20.45,.03),(31.21,23.2,20.4,.03)],bronze)
    for y in (95.,98.,138.,142.):
        w=21.31-(y-95.)*.021
        h=15.45-(y-95.)*.033
        loft([(y,w,h,1.),(y+.72,w,h,1.)],steel)
    # Large inset canopy, flared skids and a pair of radar blisters.
    g.ellipsoid(Y*25+Z*14.,(14.4,23.2,7.02),cobalt,32,12)
    g.ellipsoid(Y*24.+Z*15.3,(13.,20.,7.),window,32,12)
    for side in (-1,1):
        p=v(20.3*side,25.,3.2)
        g.disc(p,X,6.21,4.81,steel,28)
        g.disc(p+X*side*2.39,X,4.91,.73,black,28)
        g.disc(p+X*side*2.86,X,3.8,.46,window,24)
        g.disc(p+X*side*3.1,X,1.43,.34,amber,16)
        g.hoop(p+X*side*3.04,Y,Z,4.7,.18,.13,led,28)
        # Recessed navigation lamp, three vane pods and a low ventral fin.
        for j in range(10):
            ang=j*tau/10
            a=Y*cos(ang)+Z*sin(ang)
            q=v(23.01*side,25.,3.2)+a*5.56
            g.disc(q,X,.346,.735,silver,10)
            g.disc(q+X*(side*.33),X,.193,.342,carbon,6)
        for j in range(3):
            y=44.+14.48*j
            rad=21.76-.033*(y-44.)
            q=v(rad*side,y,3.54)
            # Curved rim follows the hull. The slots are visible from the
            # jumping car as it crosses below and beside the tender.
            def vent(offset,width,height,finish):
                rings=[]
                for along,x in ((-width,.81),(-width*.88,1.),(width*.88,1.),(width,.81)):
                    ring=[]
                    for d,z in ((-.81,-.931),(-.78,.9),(.45,1.),(.916,.62),
                                (1.,.06),(.942,-.56),(.391,-.886)):
                        ring.append(q+v((offset+(d-1.)*2.96*x+.312*(1.-x))*side,
                                       along,z*height*x))
                    rings.append(ring)
                g.rings(rings if side==1 else rings[::-1],finish)
            vent(2.416,6.52,4.631,steel)
            vent(2.737,5.75,3.693,carbon)
            for k in range(5):
                p=q+X*side*2.69+Y*(k*1.86-3.72)
                g.box(p,X*.251,Y*.339-X*(.226*side),Z*2.74,silver)
            g.beam(q+v(2.79*side,-4.,.147),q+v(2.79*side,4.,.147),.148,cyan,X,.229)
        p=v(15.71*side,63.4,-9.6)
        for i in range(3):
            q=p+Z*i*.79
            g.beam(q,v(15.421*side,119.6,-7.59+i*.79),.272,bronze if i==0 else cobalt,X,.83)
        for k in range(3):
            p=v(21.3*side,94.,3.2-k*1.22)
            q=v(20.13*side,139.5,3.47-k*1.22)
            g.beam(p,q,.512,steel,X,.43)
            g.beam(p+X*side*.44,q+X*side*.44,.361,led,X,.18)
        # Winglets sweep up to turbine pods. Each wing has a separate
        # lower shell, a thin red leading edge and its own position light.
        stations=[(6.,164.,9.,48.,3.3),(14.,190.,11.,36.,2.6),
                  (26.,216.,17.,23.,1.95),(56.,240.,29.,12.,1.63),
                  (65.,243.,29.7,10.,1.54)]
        rows=[]
        for x,y,z,d,h in stations:
            rows.append([v(x*side,y+d*.5*cos(i*tau/10),z+h*sin(i*tau/10)) for i in range(10)])
        g.rings(rows if side>0 else rows[::-1],silver)
        g.cable([v(x*side,y-d*.5,z) for x,y,z,d,h in stations],.43,red,8)
        q=v(64.*side,243.,30.)
        g.ellipsoid(q,(4.35,13.4,3.17),steel,20,8)
        g.disc(q-Y*9.41,Y,2.77,2.9,black,16)
        g.hoop(q-Y*10.91,Z,X,2.49,.33,.13,cyan,24)
        g.ellipsoid(q+X*(4.17*side),(.56,2.9,.61),amber if side>0 else red,10,6)
        # Red rails return into the hull beside a pair of capture collars.
        g.cable([v(side*8.,55.,14.),v(side*10.68,65.,20.821),v(side*11.,69.,21.),
                 v(side*11.,93.,20.),v(side*10.36,97.,19.367),v(side*8.,105.,12.)],1.18,red,16)
    for y in (68.013,92.013):
        # The two hook axes were transformed into the ship's coordinates
        # from the cantilevers, 24 m apart across the tower.
        p=v(8.013,y,0.)
        g.rounded(Y*y+Z*16.36,11.31,3.98,2.796,1.21,steel)
        g.rounded(Y*y+Z*19.421,11.93,2.81,.764,1.316,bronze)
        g.rounded(Y*y+Z*20.423,7.618,2.134,.526,1.148,carbon)
        g.lathe(p,[(17.,3.42),(19.8,4.14),(21.937,4.14),(22.974,3.24)],steel,28)
        g.ring(p+Z*21.43,4.13,.37,red,.41,28)
        g.lathe(p,[(22.674,3.13),(23.143,3.13),(23.677,2.27),(24.17,2.19)],black,24)
        g.ring(p+Z*23.157,3.08,.24,cyan,.253,28)
        g.disc(p+Z*25.68,Z,1.367,4.39,silver,24)
        for i in range(8):
            a=az(i*tau/8)
            g.disc(p+a*2.587+Z*23.699,Z,.182,.643,bronze,8)
            if i%2:continue
            g.tube(p+a*2.029+Z*23.964,p+a*1.759+Z*27.899,.165,carbon,10)
    # Curved canopy divided by bands of the same radius as the glass.
    for dy in (-13.,-4.,5.):
        w=(1.-(dy/20.)**2)**.5
        arch=[v(cos(t)*w*13.29,dy+24.,15.3+7.147*w*sin(t))
              for t in (i*pi/24. for i in range(25))]
        g.cable(arch,.161,steel,8)
    g.cable([v(0.,24.+20.11*cos(a),15.3+7.12*sin(a))
             for a in (i*pi/28. for i in range(29))],.203,bronze,8)
    g.hoop(v(0,271.,6.),Z,X,5.13,.53,.73,cyan,28)
    g.obj("Manta",{white,silver,window})


def mooring():
    g=Model()
    # Long axis across two foundations, linked by a gantry and crane arms.
    c=Y*33.
    for sign in (-1,1):
        p=c+Y*sign*28.
        g.lathe(p,[(-151.,10.),(-78.,14.),(-66.,13.8),(-54.,9.1),(-45.,9.1)],carbon)
        g.ring(p-Z*70.,13.96,.29,cyan)
        for j in range(10):
            a=az(tau*j/10.)
            g.beam(p+a*14.-Z*67.,p+a*9.1-Z*47.,.61,white)
    def layers(steps,m):
        barrel(g,c,9.52,37.,8.75,steps,m)
    layers([(-61.,2.),(-54.,0.),(-43.,.4),(-41.,1.)],steel)
    layers([(-46.,.18),(-43.,.09)],red)
    layers([(-42.,.4),(-11.,.4)],lightblue)
    layers([(-12.,0.),(43.,0.),(47.,1.)],steel)
    for z in (-41.,-13.,3.,15.,25.,42.):
        layers([(z-.61,-.12),(z+.61,-.12)],led if z in (-41.,-13.,25.,42.) else red)
    layers([(14.,-.12),(25.,-.12)],window)
    layers([(44.,1.),(47.,2.),(55.,6.),(56.,6.)],white)
    for k in range(7):
        a,b=rotate2((k/6.-.5)*pi-pi*.5)
        p=c+a*9.33-Y*28.-Z*27.
        g.beam(p-Z*12.,p+Z*12.,.218,steel)
    for x in (-9.76,9.76):
        for k in range(5):
            p=c+v(x,k*11.-22.,-27.)
            for sign in (-1,1):
                g.beam(p+Y*4.-Z*(10.*sign),p-Y*3.,1.31,led,X,.36)
        for k in range(15):
            g.block(c+v(x,k*4.-28.,19.5),(.86,.61,10.6),steel)
        for i in range(4):
            q=c+v(x,(i-1.5)*14.,33.34)
            side=1 if x>0 else -1
            g.box(q,X*.847,Y*6.321,Z*6.81,silver)
            g.box(q+X*side*.829,X*.536,Y*5.61,Z*5.963,carbon)
            for k in range(6):
                g.box(q+X*side*1.471+Z*(k*1.649-4.11),X*.497+Z*.366,
                      Y*5.17,Z*.32,steel)
            g.box(q+X*side*1.67+Z*5.36,X*.36,Y*5.034,Z*.253,red if i%2 else led)
    # Two distinct cantilever trusses cradle the hovering hull.
    for x in (-12.,12.):
        a=v(x,46.,23.8)
        b=v(x,99.,23.8)
        d=b+v(0.,6.,-9.)
        g.beam(a-X*x,b-Y*27.,1.61,red)
        g.beam(a,b,1.83,red)
        g.beam(b,d,1.87,red)
        g.beam(a-Z*4.,b-Z*4.,.7,black)
        for j in range(7):
            p=a+Y*(j*7.5)
            g.beam(p,p+v(0.,7.5,-4.),.64,red)
        g.beam(b-Y*34.,b-Y*12.+Z*6.,.81,silver)
        g.beam(b-Y*12.+Z*6.,b,.81,silver)
        g.disc(d-Z*1.47,Z,2.2,1.9,steel,12)
        g.disc(d-Z*2.56,Z,1.3,.44,cyan,12)
        for k in (-1,1):
            t=X*k
            g.disc(b+t*1.781,X,2.369,.93,steel,28)
            g.disc(b+t*2.22,X,1.776,1.051,bronze,24)
            g.disc(b+t*2.741,X,.976,.91,silver,8)
            g.disc(d+t*1.69,X,1.49,.721,black,20)
            g.disc(d+t*2.031,X,.913,.622,cyan,20)
            g.cable([a+t*1.367-Z*1.671,a+Y*22.+t*1.69-Z*3.271,
                     b+t*1.413-Z*2.34,d+t*1.387-Z*1.28],.241,carbon,8)
    c=Y*7.
    g.lathe(c,[(48.,4.1),(56.,3.),(59.,2.3),(78.,2.1),(79.,2.6),(87.,1.35),(91.,.69)],white,18)
    g.ring(c+Z*78.,2.53,.29,red)
    g.ellipsoid(c+Z*91.,(1.,1.,1.4),amber)
    g.obj("TideDock")


def viaduct():
    # The flying deck between the sea launch and its split. Each portal
    # supplies two outriggers and a pair of steel feet below the splash line.
    g=Model()
    g.rounded(-Z*3.94,12.41,1.43,.75,.66,steel)
    g.block(-Z*4.68,(21.37,2.4,.46),carbon)
    for side in (-1,1):
        for y in (-1.,1.):
            a=v(14.86*side,y,-21.5)
            b=v(10.47*side,y,-4.)
            g.beam(a,b,.369,steel,Y,.37)
            g.beam(a-X*.32*side,b-X*.32*side,.123,silver,Y,.24)
            g.beam(a+Z*5.1,b-X*(4.4*side),.31,steel,Y,.445)
            g.beam(a+Z*5.1,a-X*(3.25*side),.326,carbon,Y,.22)
            g.beam(v(2.5*side,y,-4.41),v(9.68*side,y,-4.41),.10,led,Y,.21)
            for x in (4.,7.,9.5):
                p=v(x*side,1.25*y,-4.17)
                g.disc(p,Y,.14,.23,bronze,8)
        g.beam(v(14.69*side,0,-21.5),v(10.43*side,0,-4.),.153,teal,Y,.927)
        g.block(v(13.14*side,0.,-21.51),(6.16,3.54,1.4),steel)
        g.block(v(13.2*side,0.,-20.95),(4.93,2.77,.44),bronze)
        g.block(v(12.74*side,0.,-20.51),(3.36,2.32,.37),canvas)
        g.block(v(13.51*side,0.,-15.58),(2.08,3.02,1.77),carbon)
        g.block(v(13.51*side,-1.55,-15.58),(1.54,.18,.98),amber)
        c=X*side*13.9
        g.lathe(c,[(-112.,1.91),(-52.,1.87),(-48.,2.74),(-42.,2.74),
                   (-41.,1.88),(-24.,1.47),(-23.,2.01),(-22.,2.01)],steel,16)
        g.ring(c-Z*42.7,2.77,.122,cyan,.146,16)
        for z in (-23.37,-32.12,-36.92):
            g.ring(c+Z*z,2.,.24,orange,.39,16)
    g.obj("DoublePier")


def build():
    viaduct()
    dome()
    terminal()
    manta()
    mooring()
