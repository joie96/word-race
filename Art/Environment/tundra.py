"""Snow-cut gorges, the orange truss over Frostfall Rim, ice galleries
and the geodesic conservatory at the start of Polar Towers."""
from atelier import *
from habitat import Habitat
from setting import UP,unit,heading,angle
import bulkheads


def snow_branch(g,p,d,w,lean,key,level):
    # The outermost needles curve down, then lift at the tips. Snow sits
    # on the branch instead of enclosing the tree in a continuous cone.
    a=Vector((d.x,d.y,0.)).normalized()
    b=Z.cross(a)
    def frame(t):
        drift=sin(key*1.14)*w*.36*t*t
        center=p+d*t+Z*(.71*w*t**6-.47*w*sin(pi*t))+b*drift
        return center,b+Z*(lean+.136*sin(key+t*3.13))
    def skin(origin,axis,side,stations,n,m,scale):
        rows=[]
        for t,span,h in stations:
            q,across=frame(origin+axis*t)
            q=q+b*(w*side*t)+Z*(w*h*scale)
            radius=w*scale*span
            rows.append([q+(across*cos(j*tau/n)+Z*sin(j*tau/n)*.673)*radius for j in range(n)])
        g.rings(rows,m)
    tone=jade if key%6==1 else pine
    if level<3:
        # Keep a visible rim of dark needles below the rolled snow edge.
        needles=[(.01,.262,.0),(.27,.97,.0),(.59,.901,-.13),(.81,.683,-.12),(.938,.421,-.062),(1.,.139,-.04)]
        powder=[(.04,.331,.236),(.234,.796,.491),(.464,.846,.492),(.677,.728,.306),
                (.82,.644,.246),(.912,.469,.156),(.953,.169,.107)]
        choose=lambda points,ids:[points[i] for i in ids[level]]
        skin(0.,1.,0.,choose(needles,[range(6),(0,1,3,5),(0,2,5)]),[9,7,4][level],tone,1.)
        skin(0.,1.,0.,choose(powder,[range(7),(0,1,3,5,6),(0,2,6)]),[10,7,4][level],snow,1.)
        if level<=1:
            for sign in (-1,1):
                start=.292+.112*sin(key+sign)
                span=.468+.057*cos(key*3.05+sign)
                reach=sign*(1.138+.214*sin(key*2.15-sign))
                if level==0:
                    skin(start,span,reach,[(0.,.824,.0),(.53,.73,-.17),(.884,.446,-.33),(1.,.087,-.216)],6,tone,.731)
                    skin(start,span*.958,reach*.906,[(0.,.46,.536),(.42,.811,.58),(.781,.682,.31),(1.,.227,.129)],7,snow,.717)
                else:
                    skin(start,span*.972,reach,[(0.,.617,.236),(.54,.861,.191),(1.,.089,-.05)],4,snow,.83)
    else:
        # A folded section still has a dark lower half. Both colours
        # share a common boundary at the farthest viewing distance.
        rows=[]
        for t,r in [(0.,.39),(.41,1.063),(.79,.756),(1.,.119)]:
            q,across=frame(t)
            q+=Z*(.18*w*r)
            rows.append([q+w*r*axis for axis in (across,Z*.915,-across,-Z*.78)])
        first=len(g.faces)
        g.rings(rows,tone)
        for i in range(3):
            for j in range(2):
                g.slots[first+i*4+j]=snow


def alpine(level,tiers):
    g=Cast()
    def spine(h):
        return Z*h+X*(h*.034)+Y*(.17*sin(h*.493))
    g.cable([spine(h) for h in (-3.31,.0,2.1,8.6,13.,18.1,19.86)],
            [.673,.551,.463,.371,.211,.104,.019],bark,[16,12,8,5][level])
    for i,(rim,droop) in enumerate(tiers):
        scale=1.-i*.103
        radius=4.61-.49*i
        for j,u in enumerate(rim):
            rise=sin(3.49*j+i*1.41)*.43
            h=5.81+1.958*i+rise+(.76 if j%2 else -.216)
            reach=u*radius
            fall=-1.52*scale+droop[j]-.36*scale*rise
            w=(1.03 if j%2 else 1.24)*scale
            snow_branch(g,spine(h),reach+Z*fall,w,.134*cos(i*4.+j),15*i+j,level)
    for k in range(9):
        a,b=rotate2(k*2.395+.613)
        snow_branch(g,spine(17.19+.23*k),a*(1.06-k*.089)+Z*(.31+.087*k),.327,.07*sin(k*2.),109+k,level)
    g.finish("AlpineFir"+("_Form"+str(level) if level else ""),1,mode=1,angle=1.27)


def ice_fan(level,spines):
    """Cut the same nineteen peaks in every view. Roll the edges through
    the reflected horizon without rounding off the central planar facets.
    UV2.x follows the contour, UV2.y follows the slant of the crystal.
    """
    g=Cast()
    g.skin={}
    g.grain_chart=True
    # The first and last profiles preserve the silhouette of the hand
    # placed cluster. Narrow polish bands stay on the nearest forms.
    section=[(0.,1.31),(.16,1.12),(.37,1.083),(.598,1.008),(.643,.992),
             (.67,.97),(.721,.934),(.784,.853),(.81,.81),(.833,.756),
             (.933,.403),(.986,.219),(1.,.159)]
    sample=[range(len(section)),(0,1,3,5,7,8,9,11,12),(0,1,5,8,11,12),(0,1,8,12)][level]
    rim_steps=[(-.128,-.046,0.,.046,.128),(-.128,0.,.128),(-.064,.064),(0.,)][level]
    for index,(p,h,w,slope,rim) in enumerate(spines):
        rows=[]
        start=len(g.vertices)
        for k in sample:
            z,r=section[k]
            row=[]
            for j,point in enumerate(rim):
                # Stress chips the shoulders at differing heights. All
                # three projections of a point meet on the same arris.
                phase=2.76*j+index*1.1
                recess=.077+.071*cos(phase)
                chip=1.-recess*max(.0,1.-abs(z-(.734+.132*sin(phase)))*6.13)
                top=.079*sin(phase*.826)
                radius=w*r*chip
                for d in rim_steps:
                    offset=point.lerp(rim[(j+(1 if d>0 else -1))%6],abs(d))
                    # Convex crown of each shoulder. All changes remain
                    # inside the former cut face and its driving envelope.
                    if level<2:
                        wear=max(.0,1.-abs(d)*7.813)
                        offset=offset.lerp((rim[j-1]+rim[(j+1)%6])*.5,.071*wear*wear)
                    height=z*h if k else -6.
                    delta=offset.x*.76+offset.y*.37+top*z
                    row.append(p+offset*radius+slope*height+Z*(height+delta))
                    u=(j+d-rim_steps[0])/6.
                    g.skin[start]=(u,z,1.)
                    start+=1
            rows.append(row)
        g.rings(rows,glacier,caps=False)
        g.plate(rows[-1],snow)
    g.lathe(O,[(-13.,4.7),(-6.43,9.33),(-3.11,9.84),(.36,6.91),(1.3,1.96)],snow,[26,18,11,8][level])
    g.finish("Serac"+("_Form"+str(level) if level else ""),1,angle=.797)


def glacial_debris(boulders,level):
    # Rounded drift over the angular boulder. Reuse its original rim and
    # individual low points so the snow sits on the same nine rocks.
    g=Cast()
    stations=[(0,0.,1.11),(0,.93,1.191),(1,0.,1.24),(1,.22,1.227),
              (1,.65,1.152),(2,0.,1.1),(2,.24,1.057),(2,.53,.993),
              (2,.76,.909),(2,.931,.826),(3,0.,.77),(3,.46,.704),
              (3,.93,.562),(3,1.,.486)]
    ids=[range(14),(0,2,3,5,7,9,10,12,13),(0,2,5,8,10,13),(0,2,5,13)][level]
    for j,(p,ring,margins) in enumerate(boulders):
        bands=[]
        for k in ids:
            s,f,r=stations[k]
            row=[]
            for i,u in enumerate(ring):
                h=margins[s][i]*(1.-f)+margins[s+1][i]*f
                wave=sin(j*3.1+i*.886+k*.243)
                extra=(.019+.013*wave)*sin(pi*f)
                row.append(p+u*(r+extra)+Z*h)
            bands.append(row)
        weathered_edges(g,bands,snow,level,j*2.332,.229)
    g.finish("Moraine"+("_Form"+str(level) if level else ""),1,mode=5,angle=1.27)


def rime():
    rng=random.Random(9206)
    tiers=[]
    for i in range(7):
        rim=[az(j*tau/15+i*.497)*rng.uniform(.61 if j%2 else .96,1.197) for j in range(15)]
        droop=[rng.uniform(-1.22,-.13)*(.97-.07*i) for j in range(15)]
        tiers.append((rim,droop))
    for level in range(4):alpine(level,tiers)

    spines=[]
    # Splintered ice catches the sky on its cut face. Asymmetric, stepped
    # points and a base of frozen debris keep the outline from repeating.
    for i in range(19):
        u=az(i*2.39)
        p=u*(sqrt(i)*2.16)-Z*.89
        h=rng.uniform(8.7,21.1)*(1.-.043*i)
        w=rng.uniform(.91,2.31)
        slope=u*rng.uniform(.053,.42)
        rim=[az((j+rng.uniform(-.17,.17))*tau/6.+.61*i)*rng.uniform(.76,1.14) for j in range(6)]
        spines.append((p,h,w,slope,rim))
    for level in range(4):ice_fan(level,spines)

    boulders=[]
    for i in range(9):
        a=az(i*2.39)
        p=a*rng.uniform(.21,6.41)
        h=rng.uniform(1.37,5.1)
        ring=[az((j+rng.uniform(-.198,.198))*tau/8)*rng.uniform(1.54,4.2) for j in range(8)]
        margins=[]
        for z in (-6.,.18*h,.64*h,.966*h,h):
            margins.append([z+t.x*.16+.14*t.y+rng.uniform(-.097,.097) for t in ring])
        margins[-1]=[max(b,a+.092) for a,b in zip(margins[-2],margins[-1])]
        boulders.append((p,ring,margins))
    for level in range(4):glacial_debris(boulders,level)

    g=Cast()
    for i in range(6):
        p=az(i*2.39)*2.39
        g.ellipsoid(p,(2.75,2.14,rng.uniform(1.,1.6)),snow,10,5)
    for i in range(14):
        a=az(i*2.39)
        p=a*rng.uniform(.96,4.01)
        q=p*1.38+Z*rng.uniform(1.51,3.98)
        g.cable([p-Z*1.16,p+Z*.91,q],[.147,.117,.061],darkwood,5)
        for j in range(3):
            u=q+a*.461-Z*.363*j
            g.tube(q-Z*.49*j,u,.079,bark,5)
            g.ellipsoid(u,(.38,.329,.396),scarlet if j==1 else pine,7,4)
            g.ellipsoid(u+Z*.28,(.381,.32,.217),snow,6,3)
    g.finish("Winterberry",0,shadow=False,angle=1.12)


def trusses():
    # A rib fitted to the exact spacing of the snow truss over the grid.
    g=Cast()
    rng=random.Random(231)
    for k in (-1,1):
        a=X*k
        q=a*10.08+Z*11.41-Y*.74
        g.button(q,X,Z,.936,.71,ink,16)
        g.button(q-Y*.389,X,Z,.831,.38,silver,16)
        g.hoop(q-Y*.68,X,Z,.561,.131,.14,amber_lamp,18)
        g.button(q-Y*.791,X,Z,.384,.26,brass,8)
        g.cable([q+a*2.37-Z*1.11,q+a*5.61-Z*1.46,
                 a*16.98+Z*8.15,a*17.09+Z*3.7,a*14.61+Z*1.27],.428,amber,9)
        g.plaque(O,a,Z,[(10.,12.11),(14.,12.91),(15.26,12.31),(14.86,7.77),
                        (13.19,7.13),(11.41,8.61)],2.1,gunmetal)
        g.box(q+a*3.38-Z*1.18,a*1.12,Y*.46,Z*1.67,blue)
        for j in range(3):
            g.box(q+a*3.34-Z*(.37+.81*j)-Y*.524,a*.91,Y*.21,Z*.226,porcelain)
        g.box(a*5.91-Y*.91+Z*11.73,a*2.49,Y*.22,Z*.421,gunmetal)
        for j in range(5):
            g.box(a*(3.92+.986*j)-Y*1.18+Z*11.77,a*.31,Z*.396+a*.19,Y*.16,amber)
        g.box(a*10.43+Z*12.69,a*4.17,Y*1.53,Z*.36,snow)
        for j in range(9):
            p=a*rng.uniform(10.27,14.4)+Z*12.43-Y*1.42
            g.swept(p,p-Z*rng.uniform(.87,2.77),rng.uniform(.117,.29),.014,
                    frost if j%2 else aqua,6)
    g.finish("SnowSill",1)

    g=Cast()
    for k in (-1,1):
        a=X*k
        q=a*11.949+Z*14.
        g.button(q-Y*1.31,X,Z,1.963,.84,gunmetal,20)
        g.button(q-Y*1.97,X,Z,1.577,.81,silver,16)
        g.button(q-Y*2.54,X,Z,1.19,.47,scarlet,14)
        g.hoop(q-Y*2.88,X,Z,.93,.113,.11,amber_lamp,14)
        g.button(q-Y*3.068,X,Z,.61,.41,brass,7)
        g.plaque(q,a,Z,[(-.74,-3.3),(1.16,-3.71),(3.36,.1),(1.03,4.87),
                 (-1.81,6.91),(-1.73,2.36)],1.9,gunmetal)
        g.box(q+a*1.29+Z*2.63,a*.497+Z*.19,Y*1.61,Z*2.31-a*.934,amber)
        for j in range(5):
            p=q+Z*(3.41+j*2.77)-a*(.21*j+.17)
            g.box(p,a*.83,Y*1.08,Z*.377,scarlet if j%2 else gunmetal)
            g.box(p-Y*1.084,a*.617,Y*.127,Z*.161,white_lamp)
        g.beam(q-a*1.36+Z*3.81,q-a*5.63+Z*1.81,.517,porcelain)
        g.beam(q-a*1.36+Z*3.81,q-a*8.61+Z*14.86,.241,gunmetal)
        g.plaque(q,a,Z,[(-9.74,.19),(-2.41,.19),(-2.41,3.41),(-7.71,2.74)],.89,marine)
        for i in range(6):
            g.box(q-a*(3.04+i*.961)-Y*.64+Z*1.473,a*.341,Y*.31,Z*.66+a*.36,cyan_lamp if i==0 else silver)
        g.cable([q+a*1.24,a*17.2+Z*11.6,a*17.2+Z*7.76,a*12.61+Z*4.27],.49,silver,9)
        g.beam(q+a*1.4,a*13.9+Z*27.37,.46,scarlet)
    g.box(Z*29.87,X*11.6,Y*1.91,Z*.654,snow)
    g.box(Z*13.99,X*10.51,Y*.67,Z*.41,cobalt)
    g.finish("WinchPair",1)

    # A bent supply line crosses the dark ravine before the first gate.
    # The long downturned legs meet the rock on both sides. The warning
    # stencil runs *around* the pipe including its underside.
    g=Cast()
    begin,end=v(-49,0,20),v(48,0,-16)
    b=(end-begin).normalized()
    a=b.cross(Y)
    center=begin.lerp(end,.5)
    g.cable([v(-57,0,-122),v(-57,0,10),v(-54,0,17),begin,
             begin+b*4.,end-b*4.,end,v(54,0,-22),v(57,0,-31),v(57,0,-122)],2.48,porcelain,18)
    for step in (-39.,-18.,7.,35.):
        p=center+b*step
        g.button(p,Y,a,3.051,4.83,ink,18)
        for j in range(12):
            t=j*tau/12
            rows=[]
            for h in [-1.76,1.76]:
                rows.append([p+b*h+(Y*cos(u+.076*h)+a*sin(u+.076*h))*3.119
                             for u in [t,t+.156,t+.314]])
            g.sheet(rows,yellow)
        for k in [-1,1]:
            q=p+b*2.661*k
            g.button(q,Y,a,3.16,.63,gunmetal,18)
            g.hoop(q+b*k*.361,Y,a,2.994,.147,.116,amber_lamp,18)
    g.finish("RavinePipe",2)

    g=Cast()
    # Both sides of the spiral borrow their pitch from the crane shaft.
    for i in range(12):
        t=tau*i/12
        a,b=rotate2(t)
        p=a*81.9
        g.arc(O,X,Y,79.7,84.43,t-.192,t+.192,2.51,gunmetal,6)
        g.arc(O,X,Y,78.96,80.34,t-.179,t+.179,1.69,porcelain,6)
        g.arc(O,X,Y,78.64,79.43,t-.153,t+.153,.73,cyan_lamp,6)
        for k in [-1,1]:
            q=p+b*k*13.47
            g.box(q,a*3.06,b*1.23,Z*3.61,amber)
            g.box(q-a*2.46,a*1.17,b*.94,Z*2.63,ink)
            for j in range(3):g.box(q-a*3.76+Z*(j*1.86-1.76),a*.19,b*.69,Z*.43,amber_lamp)
            g.cable([q,q-a*1.46+Z*6.51,q-a*1.33+Z*12.61,q+a*2.31+Z*16.51],.61,silver,8)
    g.finish("ShaftSeal",1)

    g=Cast()
    # An icicle-fringed bevel around the dark-blue box fascias.
    for k in [-1,1]:
        a=Y*k
        for sign in (-1,1):
            p=X*12.26*sign
            g.box(p+a*12.67,X*1.54,Y*1.12,Z*7.63,gunmetal)
            for j in range(3):
                q=p+a*13.86+Z*(j*4.74-4.81)
                g.button(q,X,Z,1.81,.96,amber,14)
                g.button(q+a*.63,X,Z,1.34,.66,silver,12)
                g.button(q+a*1.06,X,Z,.78,.46,ink,8)
        g.box(a*12.54+Z*12.34,X*13.38,Y*1.31,Z*1.,snow)
        for j in range(19):
            q=a*13.48+X*rng.uniform(-13.1,13.1)+Z*11.88
            g.swept(q,q-Z*rng.uniform(1.81,5.63),rng.uniform(.124,.640),.039,frost,7)
        g.fan(a*4.81+Z*13.16,X,Y,4.43,1.26,cobalt,amber,10)
    g.finish("GearJacket",1)

    g=Cast()
    # A snowy frame around a pair of steel chimneys on the fork island.
    for k in [-1,1]:
        p=X*k*8.
        for j in range(6):
            a,b=rotate2(tau*j/6)
            g.plaque(p,a,Z,[(4.9,24.21),(6.1,25.61),(6.1,34.41),(4.5,37.41),(4.1,31.61)],2.17,amber)
            g.box(p+a*6.23+Z*30.14,a*.27,b*.87,Z*2.37,ink)
            for i in range(3):
                g.box(p+a*6.63+Z*(28.61+1.41*i),a*.21,b*.65,Z*.217,cyan_lamp)
            g.swept(p+a*5.31+Z*39.,p+a*5.71+Z*32.41,.481,.071,frost,7)
        for z,r,h,m in [(31.,6.,.367,silver),(37.,5.73,.63,gunmetal),(39.,5.46,.51,snow),
                        (46.,4.71,.661,scarlet),(49.,5.96,.81,ink),(50.21,5.73,.47,amber_lamp)]:
            g.ring(p+Z*z,r,.58,m,h,24)
        g.fan(p+Z*50.38,X,Y,5.06,.91,gunmetal,amber,11)
        g.cable([p+X*k*4.21+Z*44.81,X*k*17.81+Z*41.51,
                 X*k*17.81+Z*34.74,X*k*16.34+Z*30.,X*k*16.34+Z*14.61],1.111,silver,10)
    g.finish("MillVent",2)


def exhibit():
    g=Cast()
    # Broadcast drum in the roof of the Polar Towers geodesic starting dome.
    # The road passes underneath, so provide a finished underside as well.
    for j in range(8):
        t=j*tau/8
        a,b=rotate2(t)
        g.beam(a*7.21+Z*63.4,a*12.33+Z*38.1,.38,gunmetal)
        g.beam(a*4.41+Z*63.4,a*12.33+Z*38.1,.171,amber)
        g.arc(Z*31.4,X,Y,13.,14.,t-.376,t+.376,11.4,marine,6)
        g.arc(Z*30.9,X,Y,13.71,14.23,t-.362,t+.362,7.21,glass,6)
        g.arc(Z*35.61,X,Y,13.11,14.61,t-.341,t+.341,.421,cyan_lamp,6)
        p=a*14.24+Z*30.83
        for i in range(8):
            w=b*cos(i*pi*.25)+Z*sin(i*pi*.25)
            g.tube(p+w*.43,p+w*3.33,.183,white_lamp,6)
        g.hoop(p,b,Z,1.74,.19,.218,white_lamp,8)
        g.box(a*10.83+Z*23.38,b*3.4,a*3.416,Z*1.49,gunmetal)
        g.disc(a*12.33+Z*21.84,Z,1.51,.19,cyan_lamp,12)
    for z,r,h,m in [(24.,14.63,.93,silver),(25.41,14.41,.41,amber_lamp),(37.63,14.51,.98,silver)]:
        g.ring(Z*z,r,.74,m,h,24)
    g.button(Z*24.,X,Y,14.31,1.1,ink,32)
    g.fan(Z*22.87,-X,Y,7.37,1.21,silver,cyan_lamp,12)
    g.finish("IceClock",2)

    g=Cast()
    # Curved observation bay with four banks of warm punch-outs and
    # a recessed service grille facing inwards.
    p=-Y*71.94
    g.plaque(p,X,Z,[(-5.71,-4.41),(5.71,-4.41),(5.71,8.7),
                    (4.11,10.17),(-4.11,10.17),(-5.71,8.7)],1.86,gunmetal)
    g.plaque(p+Y*1.14,X,Z,[(-4.14,-3.51),(4.14,-3.51),(5.,-2.51),
                    (5.,6.33),(3.96,8.41),(-3.96,8.41),(-5.,6.33),(-5.,-2.51)],.91,porcelain)
    for i in range(4):
        g.block(p+Y*1.671+Z*(i*1.57-1.74),(7.13,.46,1.14),marine)
        for j in range(3):
            g.block(p+Y*1.923+Z*(i*1.57-1.74)+X*(2.31*j-2.31),
                    (1.76,.11,.61),amber_lamp if (i+j)%3==1 else glass)
    for k in (-1,1):
        a=k*X
        q=p+a*5.38+Y*1.47
        g.cable([q-Y*2.31-Z*4.,q-Z*2.14,q+Z*8.81,q+Z*11.43-Y*2.41],.521,amber,8)
        g.box(q+Z*7.,X*.76,Y*.677,Z*1.43,cobalt)
        g.box(q+Z*7.+Y*.73,X*.33,Y*.211,Z*1.04,cyan_lamp)
    g.fan(p+Y*1.31+Z*6.51,-X,Z,2.619,1.82,blue,silver)
    g.finish("Galley",1)

    g=Cast()
    for k in (-1,1):
        a=k*X
        q=a*12.83
        g.plaque(q,a,Z,[(-1.11,4.78),(2.65,4.78),(3.74,9.37),
                 (2.31,23.41),(-.239,26.61),(-1.81,26.61)],5.73,gunmetal)
        g.box(q+a*3.13+Z*14.77,a*.74,Y*1.94,Z*7.31,amber)
        for i in range(6):
            g.box(q+a*4.06+Z*(9.21+2.09*i),a*.19,Y*1.61,Z*.581,ink if i%2 else silver)
        g.cable([q-Y*2.4+Z*25.23,q-Y*6.4+Z*21.84,q-Y*8.6+Z*8.43,
                 q-Y*10.1+Z*6.43,q-Y*10.1+Z*1.94],.743,porcelain,10)
        g.button(q-Y*5.63+Z*8.11,X,Y,3.83,1.14,cobalt,12)
        g.button(q-Y*5.63+Z*8.93,X,Y,3.41,.577,snow,12)
    g.box(Y*4.86+Z*13.9,X*14.23,Y*2.98,Z*7.42,silver)
    for k in range(3):
        q=Y*8.04+Z*14.1+X*(8.56*k-8.56)
        g.box(q,X*3.84,Y*.47,Z*6.21,marine)
        g.fan(q+Y*.51+Z*1.48,-X,Z,3.26,1.13,gunmetal,amber)
        for i in range(3):
            g.block(q+Y*.61-Z*(2.84+1.01*i),(6.49,.62,.56),cyan_lamp if i==0 else silver)
    g.finish("Compressor",1)


def model():
    bulkheads.make(7)
    rime()
    trusses()
    exhibit()


def place(s):
    west=s.key=="ic2"
    bulkheads.install(s,7)
    for a,b in (("GearBlock","GearJacket"),("CableGate","WinchPair"),
                ("Mill","MillVent"),("Petro","Compressor")):
        for m in s.anchors(a):s.attach(b,m)

    if west:
        for m in s.anchors("SnowTruss"):
            for i in range(7):
                s.attach("SnowSill",m,(0.,-114.+i*15.75,0.))
        # The yellow tape of the overhead lines is visible on the lower
        # branch of the initial canyon in the reference. The second branch
        # and the full aerial trajectory remain part of the clearance test.
        for d in (159.,211.,239.,351.):
            p,m,w=s.at(d,1)
            for h in (23.,28.,35.,41.):
                if s.put("RavinePipe",p+UP*h,heading(-m[2])):break
    else:
        for m in s.anchors("PolarHall"):
            s.attach("IceClock",m,(0.,-37.5,0.))
            for i in range(40):
                t=tau*(i+.5)/40
                if abs(sin(t))<.38 or i%3!=1:continue
                s.attach("Galley",m,(0.,-37.5,0.),turn=t)
        for name in ("Winch","Downshaft"):
            for m in s.anchors(name):
                for i in range(5):s.attach("ShaftSeal",m,(0.,0.,75.+51.13*i))

    env=Habitat(s,"Horn Col Cirque Massif Saddle Shelf Schist Ridge Iceberg Shiver Crust Basalt")
    rng=s.rng
    for q,n,kind,p,m,width,d in env.verge(6.96,9.,119.):
        if q[1]<s.water-.15 or n[1]<.28 or abs(p[1]-q[1])>146.:continue
        if not west and (np.linalg.norm((q-[-1210,0,21])[[0,2]])<93. or
                         np.linalg.norm((q-[-593,0,-650])[[0,2]])<71.):continue
        distance=s.distance(q)
        if distance<13.7:continue
        scale=rng.uniform(.821,1.55)
        spin=rng.uniform(-pi,pi)
        if n[1]<.56 or rng.random()<.33:
            s.put("Moraine",q-UP*.84,env.incline(n,spin,.67),scale,6.16*scale)
            continue
        if q[1]>148. or kind in ("Iceberg","Shelf","Shiver") or rng.random()<(.476 if west else .617):
            if not env.supported(q,scale*7.37,scale*6.4):continue
            s.put("Serac",q-UP*1.36,env.incline(n,spin,.48),scale,5.3*scale)
        elif q[1]<126. and n[1]>.62:
            for i in range(4):
                if i:
                    probe=env.ledge(q+angle(spin+i*2.39)[0]*rng.uniform(7.,14.1))
                    if not probe or probe[1][1]<.59 or probe[0][1]<s.water-.36:continue
                    if probe[2] in ("Iceberg","Shelf","Shiver"):continue
                    p=probe[0]
                else:p=q
                r=scale*rng.uniform(.62,1.23)
                s.put("AlpineFir",p-UP*.43,spin+i,r,radius=3.63*r)
    for q,n,kind,p,m,width,d in env.verge(8.41,3.,33.):
        if q[1]<s.water+.46 or q[1]>97. or n[1]<.73 or abs(p[1]-q[1])>28.:continue
        r=rng.uniform(.71,1.29)
        if env.supported(q,3.8*r,1.63*r):
            s.put("Winterberry",q-UP*.69,env.incline(n,rng.uniform(0.,tau),.781),r,2.77*r)
