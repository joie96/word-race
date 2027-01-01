"""Orbital greenhouse, pressure couplings, spacecraft and radio observatories.
Large gold foil, white ceramic fairings and cobalt ribbed solar collectors
pick up the old yellow trim and saturated blue Plexiglas of the racing line.
"""
from atelier import *
import bulkheads


def stations():
    g=Cast()
    # Docking pods bolted to the ends of the wheel spokes. Both sides
    # are detailed, as a second track circles underneath the hub.
    for j in range(8):
        a,b=rotate2((j+.5)*tau/8.)
        p=a*53.1
        g.box(p,a*6.71,b*4.11,Z*5.77,gunmetal)
        g.spin(p,b,Z,[(-15.,2.11),(-11.,3.72),(3.,3.83),(7.,5.46),
               (12.,5.48),(15.,3.92),(18.,3.91)],porcelain,12)
        for offset,r,m in [(-9.,4.11,gold),(-5.3,4.11,blue),(-4.,4.11,amber_lamp),
                    (7.,5.53,ink),(9.61,5.75,blue),(11.72,5.31,gold),(16.31,4.31,gunmetal)]:
            g.hoop(p+a*offset,b,Z,r,.33,.41,m,12)
        g.button(p+a*18.,b,Z,3.55,1.52,ink,16)
        g.hoop(p+a*18.78,b,Z,2.77,.27,.25,cyan_lamp,16)
        g.button(p+a*18.89,b,Z,2.12,.73,glass,16)
        for k in (-1,1):
            g.beam(p+a*13.4+b*2.35*k,p+a*8.74+b*8.51*k,.57,silver)
            g.beam(p-a*10.4+b*2.74*k,p-a*6.33+b*9.51*k,.437,blue)
    g.finish("DockingPods",2)

    g=Cast()
    g.lathe(O,[(-25.61,2.92),(-24.57,5.64),(-19.1,9.43),(-15.27,13.43)],silver,24)
    g.ring(-Z*20.78,8.52,.51,amber_lamp,.342,28)
    g.ring(-Z*19.08,9.48,.57,blue,.414,28)
    for j in range(8):
        a,b=rotate2(j*pi/4)
        g.plaque(O,a,Z,[(6.73,-21.),(11.13,-19.09),(23.73,-6.),(26.57,1.6),
                 (23.,8.34),(19.64,9.66),(19.91,-3.172),(9.37,-16.)],1.921,porcelain)
        g.button(a*24.61,b,Z,3.44,2.75,blue,16)
        g.button(a*26.36,b,Z,2.83,1.27,ink,16)
        g.hoop(a*27.13,b,Z,2.23,.38,.35,amber_lamp,16)
        g.beam(a*20.19-Z*8.1,a*9.89-Z*18.61,.376,amber,b,1.211)
    g.button(-Z*25.39,X,Y,3.1,1.51,gunmetal,16)
    g.button(-Z*26.23,X,Y,2.41,.331,cyan_lamp,16)
    g.finish("PearlHull",2)

    g=Cast()
    for side in (-1,1):
        a=X*side
        p=a*20.88-Y*9.67
        g.button(p+Z*5.09,X,Z,4.83,2.31,ink)
        g.button(p+Z*5.09-Y*1.1,X,Z,4.53,.81,teal)
        g.button(p+Z*5.09-Y*1.57,X,Z,4.14,.55,glass)
        g.hoop(p+Z*5.09-Y*1.91,X,Z,4.11,.141,.161,cyan_lamp,28)
        for j in range(8):
            t=tau*j/8
            g.arc(p+Z*5.09-Y*1.37,X,Z,4.46,5.12,t+.041,t+.648,.91,ivory if j%2 else amber,4)
        g.plaque(p-Y*1.92,a,Z,[(-2.31,3.41),(-2.31,4.06),(-.19,7.88),(.16,7.88),
                 (2.43,4.21),(2.43,3.41),(.017,5.71)],.29,white_lamp)
        for k in (-1,1):
            q=p+a*3.94*k
            g.cable([q+Y*1.17-Z*16.63,q-Z*14.23,q-Y*.67-Z*12.01,
                     q-Y*.67-Z*6.17,q+Y*.18-Z*3.42,q+Y*.18+Z*3.],.376,gold if k>0 else blue,9)
            for i in range(4):g.button(q-Y*.67-Z*(6.81+i*1.54),X,Y,.54,.39,silver,10)
        for i in range(7):
            q=p-Z*(2.27+i*1.81)
            g.box(q,X*2.67,v(0.,-.424,.382),v(0.,.37,.354),gunmetal)
            g.box(q-Y*.41-Z*.39,X*2.01,Y*.162,Z*.123,amber_lamp if i==1 else teal)
        g.plaque(a*29.84,a,Z,[(-4.11,-9.),(.91,-4.),(6.11,17.),(2.42,25.09),
            (-1.89,22.07),(-1.89,10.43),(-4.31,4.41)],7.1,blue)
        g.plaque(a*29.84-Y*3.63,a,Z,[(-3.78,-7.),(.0,-3.89),(4.79,16.91),
            (2.41,23.78),(-.87,21.9),(1.19,16.34)],.47,ivory)
    g.finish("HarbourLock",2)

    g=Cast()
    for j in range(12):
        t=tau*j/12.
        a=X*cos(t)+Z*sin(t)
        b=-X*sin(t)+Z*cos(t)
        p=a*19.56
        g.arc(-Y*4.68,X,Z,16.21,21.28,t-.236,t+.236,1.12,blue if j%3 else gold,6)
        g.arc(-Y*5.31,X,Z,16.71,17.26,t-.193,t+.193,.25,white_lamp if j%3 else amber_lamp,4)
        g.box(p+1.93*a,a*2.16,b*3.31,Y*3.92,gunmetal)
        g.box(p+3.83*a,a*.71,b*2.73,Y*3.11,silver)
        g.button(p-Y*5.26,X,Z,1.61,.89,ink,14)
        g.button(p-Y*5.76,X,Z,1.21,.47,glacier,14)
        for k in (-1,1):
            g.box(p+b*k*2.67-Y*5.33,a*1.37,b*.46,Y*.43,ivory)
            g.box(p+b*k*2.67-Y*5.821,a*.864,b*.241,Y*.128,cyan_lamp)
    g.finish("IrisPetals",1)


def relays():
    # The long blue wings are made of sixteen separate cells, with an
    # insulated backbone and gilded hinged struts between the two panels.
    g=Cast()
    for k in (-1,1):
        a=k*X
        p=a*20.8+Z*19.68
        g.tube(p,a*42.1+Z*24.66,.84,silver,10)
        g.swept(a*30.+Z*22.,a*43.4+Z*23.51,1.67,1.27,gold)
        g.button(v(k*41.11,0.,24.6),X,Z,3.39,3.94,gunmetal,12)
        g.button(v(k*41.11,-2.14,24.6),X,Z,2.38,.67,cyan_lamp,14)
        q=a*43.+Z*23.89
        side=(Z+Y*.29).normalized()
        g.beam(q-a*3.,q+a*32.1,.551,amber)
        for i in range(8):
            for j in (-1,1):
                c=q+a*(2.08+4.*i)+side*j*4.86
                g.box(c,a*1.93,side*4.22,v(0.,-.241,.069),indigo if (i+j)%3 else cobalt)
                for f in range(1,6):
                    d=c+side*(1.412*f-4.23)
                    g.box(d,a*1.89,side*.048,v(.0,-.268,.079),silver)
                g.box(c+a*1.96,a*.112,side*4.29,v(.0,-.261,.079),brass)
        for j in (-1,1):
            c=q+side*j*9.31
            g.beam(c,c+a*32.41,.174,silver)
            g.beam(q-a*3.,c,.25,gold)
            g.button(c+a*32.11,X,Z,.49,.897,red_lamp,9)
    g.finish("SolarBays",2)

    g=Cast()
    # Double horns and signal amplifiers on the existing parabolic reflector.
    p=Z*27.
    a,b=X,v(.0,.62,.7846).normalized()
    normal=a.cross(b).normalized()
    for j in range(8):
        t=tau*j/8
        u,w=a*cos(t)+b*sin(t),-a*sin(t)+b*cos(t)
        q=p+u*19.98+normal*8.46
        g.arc(p+normal*8.87,a,b,19.92,21.64,t-.381,t+.381,1.74,ivory if j%2 else blue,5)
        g.arc(p+normal*9.88,a,b,20.11,20.71,t-.31,t+.31,.46,gold,5)
        g.box(q,w*2.17,u*2.61,normal*1.7,gunmetal)
        g.box(q+normal*1.91,w*1.68,u*1.81,normal*.36,silver)
        g.box(q+normal*2.27,w*1.35,u*.56,normal*.11,amber_lamp)
        g.beam(q-normal*1.14,p+u*4.59-normal*.47,.39,gunmetal)
    for k in (-1,1):
        q=p+k*a*7.26
        g.beam(p-normal*1.03,q,.97,blue)
        g.spin(q,a,b,[(-5.4,1.83),(-4.27,2.11),(-1.43,2.11),(1.72,1.04)],gold,10)
    q=p+normal*19.
    g.hoop(q,a,b,3.77,.27,.39,cyan_lamp,24)
    g.button(q+normal*.97,a,b,1.88,1.34,silver)
    for j in range(4):
        t=j*pi/2.
        u=a*cos(t)+b*sin(t)
        g.tube(q,q+u*3.94,.18,blue,7)
    for z,r,h,m in [(1.07,6.21,1.71,ink),(2.03,5.91,.427,amber_lamp),(3.1,5.61,1.58,silver),
                    (7.21,4.41,2.56,blue),(16.08,3.61,1.13,gold),(19.31,3.91,.451,cyan_lamp)]:
        g.button(Z*z,X,Y,r,h,m,16)
    g.finish("Wideband",2)

    g=Cast()
    # Mechanical claws around the light columns at Orbit Break. The hot
    # orange inside rim and blue cool side are both visible from a jump.
    for j in range(8):
        a,b=rotate2(tau*j/8.)
        g.plaque(O,a,Z,[(22.34,.0),(28.18,7.36),(37.01,8.48),(39.61,-2.14),
                 (36.21,-7.16),(26.87,-7.21),(21.64,-11.03)],3.84,gunmetal)
        g.plaque(b*1.99,a,Z,[(23.4,.31),(29.98,7.12),(36.11,7.92),(38.84,-2.01),
                 (35.51,-6.11),(31.21,-6.86),(34.48,2.48)],.66,ivory)
        g.button(a*39.12+Z*.71,b,Z,3.83,1.91,amber,16)
        g.button(a*40.21+Z*.71,b,Z,2.61,1.76,ink,16)
        g.hoop(a*41.11+Z*.71,b,Z,2.43,.27,.212,amber_lamp,18)
        g.button(a*41.27+Z*.71,b,Z,1.63,.43,glass,16)
        for k in (-1,1):
            g.cable([a*16.1+b*k*2.4-Z*14.61,a*21.6+b*k*3.39-Z*12.98,
                     a*34.7+b*k*3.39-Z*7.38,a*34.91+b*k*1.42-Z*4.43],.64,gold,8)
    g.ring(-Z*6.82,32.11,.376,amber_lamp,.49,48)
    g.ring(-Z*8.01,29.52,.47,blue,.58,48)
    g.finish("MagnetCage",2)


def garden_lily(variant,level):
    """Fold real tissue along a gently twisted midrib. Keep the same
    outer lip, throat, organs and root sockets across the four meshes.
    """
    g=Cast()
    g.skin={}
    g.grain_chart=True
    p=Z*1.41
    bend=v(2.94,-2.14,8.33)
    tip=v(4.,-4.1,10.48)
    axis=v(.37,-.629,.71).normalized()
    a=X.cross(axis).normalized()
    b=axis.cross(a)
    cuts=(4,2,1,1)[level]
    segs=(14,8,4,2)[level]
    n=(16,10,7,5)[level]
    stem=[p,p+v(.0,-.7,2.77),v(.7,-.81,6.51),bend,tip,tip+axis]
    g.cable(list(garden_curve(stem,cuts)),.473,jade,n)
    rib=[p+X*.41,p+v(.38,-.7,2.77),v(.99,-.81,6.51),bend+X*.37,tip+X*.39]
    g.cable(list(garden_curve(rib,cuts)),.143,lime,max(4,n//2))

    def band(sections,columns,slot):
        for i,(t,point) in enumerate(sections):
            for j in range(columns+1):
                f=j*2./columns-1.
                k=len(g.vertices)
                g.skin[k]=(f*.5+.5,t)
                g.vertices.append(point(f))
                if i and j:g.face((k-columns-2,k-1,k,k-columns-1),slot)

    for k in range(13):
        d,w=rotate2(2.39*k)
        h=3.37+k%4
        def blade():
            length=(18,10,6,4)[level]
            for j in range(length+1):
                t=j/length
                r=.018+(.126*(1.-t)+1.34*max(0.,sin(pi*t**1.19))**.744)
                q=p+d*t*(5.32+h*.212)+Z*(1.63*h*t-.81*h*t*t)
                twist=.19*sin(4.21*k+3.*t)
                yield t,lambda x: q+w*r*x+Z*r*(.31*abs(x)+.074*x*x+twist*x+.033*sin(t*16.+k)*x*x)
        band(blade(),(10,6,4,2)[level],leaf if k%2 else celadon)
    profile=[Vector(entry) for entry in (
        (.0,.34,.0,.186),(.28,1.16,.83,.62),(.52,1.47,2.33,.88),
        (.66,2.37,3.8,1.14),(.84,4.27,5.,1.66),(.92,5.81,4.46,1.26),
        (1.,6.37,2.81,.079))]
    petals=7 if variant else 9
    for k in range(petals):
        theta=tau*k/petals
        d=a*cos(theta)+b*sin(theta)
        w=axis.cross(d)
        def petal():
            for t,r,h,width in garden_curve(profile,cuts):
                q=tip+d*r+axis*(h+.4*sin(k*2.39)*t)
                def point(f):
                    curl=.34*f*f+.081*f*sin(theta*3.+4.*t)
                    pleat=.036*cos(11.*f+t*3.)+.029*sin(k*4.43+21.4*t)*f*f
                    crease=.063*max(.0,1.-4.*abs(f))
                    return q+w*(width*f)+axis*(width*(curl+pleat+crease))+d*(.44*t*f)
                yield t,point
        band(petal(),segs,(orange if k%2 else yellow) if variant else (rose if k%2 else magenta))
    # Seed head radiating into six tapered filaments with twin pollen sacs.
    g.ellipsoid(tip+axis*.87,(.82,.81,.76),bud,n,max(3,n//2))
    for k in range(6):
        d=a*cos(tau*k/6.)+b*sin(tau*k/6.)
        w=axis.cross(d)
        q=tip+axis*(6.34+.91*sin(k*1.36))+d*1.47
        path=list(garden_curve([tip,tip+axis*2.08+d*.21,tip+axis*4.31+d*.37,q],cuts))
        g.cable(path,[.145-.068*i/(len(path)-1) for i in range(len(path))],linen,(10,7,5,4)[level])
        polar=(12,8,6,5)[level]
        rings=(9,6,4,3)[level]
        for j in [-1,1]:
            levels=[]
            for i in range(rings+1):
                u=pi*(i/rings-.5)*.995
                center=q+d*(.139*j)+axis*(.457*sin(u))+w*(.117*sin(u)+j*.086)
                levels.append([center+(.221*cos(u))*(d*cos(tau*l/polar)+w*(1.296*sin(tau*l/polar)))
                               for l in range(polar)])
            g.rings(levels,amber_lamp)
    label="SolarLily" if variant else "CometLily"
    g.finish(label+("_Form"+str(level) if level else ""),1,mode=1,angle=1.16)


def greenhouse():
    for variant in (0,1):
        for level in range(4):garden_lily(variant,level)
    g=Cast()
    for i in range(6):
        a,b=rotate2(i*tau/6.)
        g.plaque(O,a,Z,[(2.13,-6.11),(4.71,-4.43),(7.81,-.61),(7.47,1.9),
            (6.2,1.77),(5.14,-1.47),(1.38,-5.24)],1.32,porcelain)
        g.button(a*7.52+Z*.67,b,Z,.911,.86,gunmetal,12)
        g.button(a*8.01+Z*.67,b,Z,.636,.29,cyan_lamp,10)
    g.ring(-Z*3.92,4.11,.276,teal,.347,20)
    g.ring(-Z*4.41,3.81,.111,cyan_lamp,.154,20)
    g.finish("PetalBasket",1)


def habitation():
    # The armature and the ten pressure vessels already exist in the base
    # scenery. Fit the window bands and airlocks onto the actual castings.
    # The two tracks approach the ring from different sides.
    g=Cast()
    for hand in (-1,1):
        a,b=Y,Z*hand
        axis=a.cross(b)
        g.spin(O,a,b,[(7.2,10.94),(8.2,11.86),(11.3,11.92),(12.48,10.82),
                      (12.52,10.31),(12.07,9.91),(11.,9.67)],porcelain,72,False)
        for offset,r,w,d,finish in [(7.,11.18,.27,.39,blue),(8.86,11.86,.19,.41,amber),
                (11.24,11.85,.21,.53,gunmetal),(12.58,10.45,.41,.32,silver),
                (13.01,8.36,.51,.23,brass),(13.14,7.44,.32,.38,blue),
                (13.54,6.51,.359,.41,ink),(14.,6.34,.173,.129,cyan_lamp)]:
            g.hoop(axis*offset,a,b,r,w,d,finish,72)
        g.button(axis*13.39,a,b,5.04,1.43,cobalt,48)
        g.button(axis*14.23,a,b,3.737,.981,glass,24)
        g.hoop(axis*14.71,a,b,2.553,.13,.155,white_lamp,24)
        g.button(axis*14.72,a,b,1.92,.337,gunmetal,12)
        g.plaque(axis*14.91,a,b,[(-1.32,-.347),(-.39,-.347),(-.39,-1.31),
                 (.39,-1.31),(.39,-.347),(1.32,-.347),(1.32,.347),(.39,.347),
                 (.39,1.31),(-.39,1.31),(-.39,.347),(-1.32,.347)],.141,amber_lamp)
        g.hoop(axis*4.31,a,b,36.,.89,.409,gunmetal,120)
        g.hoop(axis*4.82,a,b,35.63,.24,.192,gold,120)
        for j in range(10):
            t=tau*j/10
            radial=a*cos(t)+b*sin(t)
            tangent=axis.cross(radial)
            g.arc(axis*12.98,a,b,8.76,10.24,t-.196,t+.196,.521,blue,7)
            g.arc(axis*13.37,a,b,9.1,9.78,t-.127,t+.127,.33,white_lamp if j%5==0 else silver,4)
            # Pairs of braided braces flank each service lift. Short gold
            # couplings break up the long white struts from the base shell.
            g.beam(radial*9.9+axis*4.4,radial*34.+axis*3.1,.617,gunmetal,X)
            g.beam(radial*10.4+axis*4.41,radial*22.2+axis*.24,.38,silver,X)
            g.beam(radial*24.+axis*3.83,radial*32.72+tangent*4.27+axis*4.6,.39,blue,X)
            g.beam(radial*24.+axis*3.83,radial*32.72-tangent*4.27+axis*4.6,.39,blue,X)
            for k in (14.2,21.8,27.7):
                h=4.4-(k-9.9)*.053
                g.box(radial*k+axis*(h-.071),radial*.37,tangent*.768,axis*.667,brass)
            g.arc(axis*4.36,a,b,37.61,38.39,t+.2,t+.428,.513,blue,9)
            base=radial*37.+axis*6.16
            octagon=[(-4.69,-6.47),(-3.74,-8.13),(3.17,-8.13),(5.05,-6.42),
                     (5.05,6.42),(3.17,8.13),(-3.74,8.13),(-4.69,6.47)]
            g.plaque(base,radial,tangent,octagon,.55,cobalt if j%5 else amber)
            g.plaque(base+axis*.38,radial,tangent,[(r*.88,s*.916) for r,s in octagon],.447,porcelain)
            g.plaque(base+axis*.682,radial,tangent,[(.19,-7.38),(2.14,-7.38),
                      (3.03,-6.37),(3.03,6.37),(2.14,7.38),(.19,7.38)],.265,glass)
            for u in (-5.85,-3.91,-1.97,.0,1.97,3.91,5.85):
                center=base+radial*1.41+tangent*u+axis*.911
                g.box(center,axis*.127,tangent*.67,radial*.52,cyan_lamp if (int(u*10)+j)%3 else blue)
            seat=base-radial*1.889+axis*.679
            g.button(seat,radial,tangent,1.938,.569,gunmetal,20)
            g.hoop(seat+axis*.283,radial,tangent,1.447,.19,.186,silver,20)
            g.button(seat+axis*.334,radial,tangent,.94,.228,brass,12)
            for k in (-1,1):
                g.box(seat+tangent*k*4.81,axis*.258,tangent*1.98,radial*1.56,gunmetal)
                for s in (-.99,-.33,.33,.99):
                    g.box(seat+tangent*k*4.81+axis*.314+radial*s,axis*.214,
                          tangent*1.762,radial*.136+axis*.183,silver)
            g.box(base+radial*4.83,axis*.436,tangent*3.197,radial*.487,blue)
            g.box(base+radial*4.84+axis*.517,axis*.11,tangent*1.442,radial*.317,amber_lamp)
    # Rib the sides of each transfer lock and fit antennae behind the
    # opaque blocks. Avoid the open spans between the spokes.
    for j in range(10):
        d=Y*cos(tau*j/10)+Z*sin(tau*j/10)
        u=X.cross(d)
        for k in (-1,1):
            q=d*37.+u*8.01*k
            g.box(q,d*4.67,u*.373,X*4.93,gunmetal)
            for t in range(-2,3):
                g.box(q+u*.396*k+X*t*1.726,d*4.33,u*.312,X*.62,porcelain)
                g.box(q+u*.715*k+X*t*1.726,d*1.81,u*.073,X*.44,blue)
            g.box(d*42.161+u*7.18*k,d*.683,u*.536,X*6.03,silver)
        if j%5==0:
            g.button(d*43.37,u,X,2.843,1.3,amber,16)
            g.swept(d*43.82,d*51.75,.499,.129,silver,12)
            g.button(d*51.81,u,X,.47,.691,red_lamp,10)
    g.finish("HabitationRing",2,shadow=False,angle=.516)


def model():
    bulkheads.make(2)
    habitation()
    stations()
    relays()
    greenhouse()


def place(s):
    bulkheads.install(s,2)
    radio=s.key=="sp2"
    for m in s.anchors("Wheel"):s.attach("DockingPods",m)
    for m in s.anchors("Halo"):s.attach("HabitationRing",m)
    for m in s.anchors("Dome"):s.attach("PearlHull",m)
    for m in s.anchors("LockRing"):s.attach("IrisPetals",m)
    for m in s.anchors("SkyDock"):
        s.attach("HarbourLock",m)
        if radio:s.attach("SolarBays",m)
    for m in s.anchors("Dish"):s.attach("Wideband",m)
    for m in s.anchors("Collector"):s.attach("MagnetCage",m)
    for j,m in enumerate(s.anchors("Planter")):
        s.attach("PetalBasket",m)
        if j%3!=1:
            name="CometLily" if (j%4!=3)==radio else "SolarLily"
            r=s.rng.uniform(.51,1.22)
            s.attach(name,m,(4.36 if j%2 else -3.1,-.4,.51),r,s.rng.random()*tau)
