"""Greenhouse at the fork in Wildwood, and the rainforest understorey.

Local Y follows the jump axis, Z is height above the first takeoff.
The two racing decks exchange sides and heights inside the greenhouse.
"""
import random
from worlds import (Model,v,X,Y,Z,O,az,rotate2,tau,pi,sin,cos,steel,white,black,
                    silver,pearl,bronze,gold,led,amber,cyan,lime,orange,marble,
                    cobalt,jade,carbon,teal,window,timber,holo,royal,bark,leaf,
                    green,amethyst,rock,soil,rose,lightblue)
from verdant import prism


def relief(g,p,u,w,n,s):
    # Seven folded shield leaves. The porcelain rim separates the leaf
    # from the metal panel even in silhouette under the viaduct.
    for k,j in [(-1,-1),(1,-1),(-2,0),(0,0),(2,0),(-1,1),(1,1)]:
        c=p+(k*u*.87+j*w*1.52)*s
        rays=[(-.83,.88),(0.,-1.17),(.83,.88),(0.,.35)]
        for t in (0,1):
            points=[rays[t],rays[t+1],rays[-1]]
            prism(g,[c+(u*x+w*y)*s*1.17 for x,y in points],n*.15,white)
            prism(g,[c+n*.27+(u*x+w*y)*s for x,y in points],n*.14,lime if t else leaf)


def pod(g,p,a,l,h,sign,depth=42.,symbol=True):
    # Trapezoidal air scoops around the centreline. Service panels sit
    # on the inclined face, the inlet rim wraps all the way around.
    u=(X*cos(a)+Z*sin(a))*sign
    w=-X*sin(a)+Z*cos(a)
    out=-Y
    def rim(y,x,z,r):
        return [p+u*b+w*c-out*y for b,c in
                [(-x+r,-z),(x-r,-z),(x,-z+r),(x,z-r),(x-r,z),(-x+r,z),(-x,z-r),(-x,-z+r)]]
    q=min(l,h)*.236
    g.rings([rim(-.11,l*.88,h*.85,q),rim(.73,l*.938,h*.94,q),
             rim(5.41,l*1.03,h*1.05,q),rim(depth,l*1.12,h*1.13,q)],pearl)
    g.rings([rim(2.42,l*.98,h,q),rim(2.73,l,h*1.02,q),
             rim(4.29,l*1.034,h*1.04,q),rim(10.73,l*1.069,h*1.087,q)],steel)
    g.rings([rim(4.71,l*1.042,h*1.05,q),rim(5.13,l*1.05,h*1.065,q)],silver)
    g.rings([rim(10.12,l*1.062,h*1.08,q),rim(11.13,l*1.082,h*1.098,q)],cyan)
    for k in (-1,1):
        for j in range(3):
            c=p+w*(k*h*(.8-.048*j))+out*.22
            g.box(c,u*(l*.642-.27*j),w*.136,out*.096,silver if j else steel)
        g.box(p+u*(l*k*.756)+out*.211,u*(l*.046),w*(h*.547),out*.104,steel)
        for t in range(-4,5):
            c=p+u*(l*k*.756)+out*.349+w*(t*h*.118)
            g.box(c,u*(l*.041),w*(h*.028),out*.067,silver if t else cyan)
    if symbol:
        relief(g,p+out*.385,u,w,out,min(l*.198,h*.236)*1.088)
    else:
        g.disc(p+out*.41,out,h*.73,1.,carbon,24)
        g.hoop(p+out*.81,X,Z,h*.61,.64,.41,silver,24)
        g.hoop(p+out*1.11,X,Z,h*.48,.16,.17,amethyst,24)
        g.disc(p+out*1.06,out,h*.46,.79,royal,24)
        g.disc(p+out*1.37,out,h*.38,.59,amethyst,24)


def service_wall(g):
    # The upper spiral passes the back of the cooler. Recessed louvers,
    # split plenum and two protected fan rotors occupy the top panel only;
    # all service pipes run above the low-level crossover.
    fans=Model()
    g.rounded(v(0.,609.22,69.1),44.9,1.3,12.79,1.18,steel)
    for k in (-1,1):
        p=v(k*27.5,611.,69.21)
        g.beam(p-X*13.8-Z*12.98,p+X*13.8-Z*12.98,.681,silver,Y,.96)
        for t in (-1,1):
            g.beam(p+X*t*12.04-Z*12.,p+X*t*12.04+Z*11.,.79,white,Y,1.14)
        g.disc(p+Y*.23,Y,11.67,.67,black,44)
        for r,w,d,m in [(11.37,.631,.722,carbon),(10.96,.21,1.03,cyan),(10.3,.36,1.21,silver),(9.76,.21,1.31,steel)]:
            g.hoop(p+Y*d,Z,X,r,w,.36,m,48)
        g.disc(p+Y*1.98,Y,2.351,2.,steel,24)
        g.disc(p+Y*3.,Y,1.832,.62,silver,24)
        g.hoop(p+Y*3.35,Z,X,1.21,.18,.17,cyan,24)
        for j in range(12):
            a=j*pi/6
            u=X*cos(a)+Z*sin(a)
            t=Z*cos(a)-X*sin(a)
            fans.rings([[p+u*r+t*(w*side+b)+Y*(h+.188*side)
                         for side,h in [(-1.,1.02),(-1.,1.26),(1.,1.26),(1.,1.02)]]
                        for r,b,w in [(1.52,0.,.26),(5.4,.75,.821),(8.64,.13,1.49),(9.24,-.56,1.673)]],silver)
            g.beam(p+u*2.08+Y*2.19,p+u*9.92+Y*2.19,.124,steel,Y,.126)
        for j in range(-4,5):
            g.box(v(k*7.26,610.89,68.87+j*2.717),X*6.66,Y*.486+Z*.61,Z*.283,pearl)
            g.box(v(k*7.26,611.44,68.11+j*2.717),X*6.31,Y*.077,Z*.146,teal if j%2 else lightblue)
        for j in (0,1):
            x=k*(42.38+j*2.31)
            g.cable([v(x,609.8,56.9),v(x,611.1,59.42),v(x,611.57,77.4),v(x,610.56,80.8),v(x,607.88,83.37)],
                    [1.,.839,.891,.813,.694],silver,9)
            for z in [59.,66.,73.,77.]:
                g.disc(v(x,611.42,z),Z,1.087,.41,steel,10)
        g.beam(v(k*45.,610.8,81.97),v(k*1.,610.8,81.97),.571,white,Y,1.36)
        g.beam(v(k*44.,612.2,81.97),v(k*1.,612.2,81.97),.286,cyan,Y,.187)
        g.box(v(k*56.,611.74,28.),X*6.57,Y*1.21,Z*19.14,steel)
        g.box(v(k*56.,613.,28.),X*4.68,Y*.52,Z*18.78,window)
        for j in range(11):
            g.box(v(k*56.,613.74,10.06+j*3.61),X*4.73,Y*.139,Z*.326,teal)
    fans.obj("Extractor")


def atrium():
    g=Model()
    b=Model()
    for sign in (-1,1):
        r=X*sign
        pod(g,v(51.41 if sign>0 else -41.97,415.,14.65),.438*sign,20.54,10.36,sign,62.)
        pod(g,v(sign*60.54,404.,52.04),-.47*sign,19.37,15.92,sign,77.)
        pod(g,v(sign*83.21,432.,87.96),.485*sign,14.61,13.42,sign,62.,False)
        pod(g,v(sign*105.16,455.,31.46),-.28*sign,15.89,11.38,sign,49.,False)
        # Recessed translucent coolant between the heat exchangers.
        for j in range(2):
            c=r*(75.6+j*26.51)+Y*(506.+j*44.6)
            g.rounded(c-Z*2.7,22.,49.,5.72,7.21,steel)
            g.taper(c,[(-144.,13.25,28.),(-13.,17.13,36.),(-1.,19.,42.)],steel)
            g.rounded(c+Z*79.54,22.,48.,8.12,12.,pearl)
            g.rounded(c+Z*71.52,20.13,47.,1.16,9.,lightblue)
            b.rounded(c+Z*37.32,18.64,43.73,34.34,8.4,holo)
            for k in (-1,1):
                g.beam(c+Y*(k*38.)+r*20.,c+Y*(k*38.)+r*20.+Z*72.,3.91,silver,Y,2.1)
                g.beam(c+Y*(k*41.)+r*20.,c+Y*(k*41.)+r*20.+Z*71.,1.4,white,Y,.861)
        # High crossbeam, heavy outriggers, and suspended centre turbines.
        g.beam(v(0,480.,117.),r*106.+v(0,485.,76.),12.15,pearl,Y,27.)
        g.beam(v(0,474.,119.),r*104.+v(0,477.,78.),2.,window,Y,27.7)
        g.beam(v(0,477.,121.),r*106.+v(0,472.,81.),.76,led,Y,25.9)
        for j in (0,1):
            c=v(sign*(13.72+22.*j),451.+j*5.,61.26-j*2.)
            g.beam(c+Y*6.,c+Y*48.+Z*17.,10.1,steel,X,10.8)
            g.spin(c,X,Z,[(-15.,12.32),(-5.41,11.71),(3.1,8.49),(4.1,7.7)],pearl,20)
            g.spin(c,X,Z,[(4.,7.28),(6.,6.82),(7.13,5.97)],carbon,20)
            g.hoop(c-Y*5.,X,Z,6.91,.73,.573,silver,20)
            g.hoop(c-Y*6.37,X,Z,6.47,.231,.186,cyan,20)
            g.spin(c,X,Z,[(7.,5.81),(8.2,5.31),(9.7,2.18),(10.,.21)],amethyst,20)
        # A continuous row of recessed strips faces each of the two decks.
        # Neither the walls nor the ceiling are horizontal collision planes.
        g.block(r*57.18+v(0,544.,3.3),(13.,133.,88.),pearl)
        g.block(r*57.1+v(0,544.,-67.),(12.,131.,59.),steel)
        for j in range(8):
            c=r*50.69+Y*(486.+16.62*j)
            g.box(c+Z*19.68,r*.97,Y*7.97,Z*18.72,white)
            g.beam(c-r*1.03-Y*7.91+Z*3.,c-r*1.03+Y*7.91+Z*37.,.389,steel,r,.329)
            g.beam(c-r*1.11-Y*7.9+Z*4.8,c-r*1.11+Y*7.24+Z*37.18,.173,silver,r,.236)
            g.box(c-r*1.19+Z*31.7,r*.14,Y*5.17,Z*2.39,pearl)
            for i in range(-4,5):
                g.box(c-r*1.39+Y*1.065*i+Z*31.66,r*.19,Y*.193,Z*1.76,steel)
            g.beam(c+Y*8.01,c+Y*8.01+Z*41.,1.32,steel,Y,.37)
            g.box(c+Z*41.7,r*2.57,Y*8.19,Z*4.68,window)
            for i in range(-1,2):
                g.box(c-r*2.68+Z*(42.52+i*2.23),r*.27,Y*8.23,Z*.51,cyan)
            g.box(c-r*2.58+Z*37.48,r*.6,Y*8.27,Z*.61,led)
            g.beam(c-r*2.6+Z*45.4,c-r*11.11+Z*55.,.58,white,Y,8.23)
            g.beam(c-r*2.3+Z*44.85+Y*8.11,c-r*11.23+Z*54.91+Y*8.11,.63,steel,Y,.338)
        g.box(r*46.+v(0,544.,62.),r*9.51,Y*65.,Z*7.,silver)
        g.box(r*41.25+v(0,544.,54.92),r*1.61,Y*65.,Z*.45,led)
        g.taper(r*53.41+Y*479.,[(-69.,7.18,7.12),(31.,6.,6.3),(56.,5.87,8.1),(83.,10.4,13.3)],steel)
    g.block(v(0,544.,69.2),(91.,129.,27.),pearl)
    for j in range(9):
        c=v(0,478.+16.47*j,55.39)
        g.box(c,X*42.,Y*.64,Z*.64,steel)
        for k in (-1,1):
            g.box(c+X*k*24.,X*2.64,Y*2.26,Z*.721,window)
            g.box(c+X*k*24.-Z*.79,X*1.89,Y*1.84,Z*.174,led)
    service_wall(g)
    g.obj("Heliconia")
    b.obj("MistCurtain")


def turbine():
    # Paired ion lifters under each landing. A tapered box girder carries
    # the load from the twin span, with a recessed inspection deck above.
    g=Model()
    g.rounded(-Z*.98,19.7,11.13,.49,2.69,steel)
    for sign in (-1,1):
        p=X*sign*21.6
        g.rounded(p+Z*1.26,9.3,12.41,1.96,4.82,pearl)
        g.rounded(p+Z*3.48,8.88,11.91,.79,5.12,silver)
        g.rounded(p+Z*4.38,7.74,11.18,.37,4.73,pearl)
        for k in (-1,1):
            a=p+Y*6.11*k
            g.lathe(a,[(-1.92,4.92),(-1.73,5.23),(.86,6.09),(4.6,5.17)],carbon,18)
            g.lathe(a,[(-5.1,.19),(-4.3,2.72),(-3.3,3.98),(-1.97,4.68)],amethyst,20)
            g.lathe(a+Z*4.72,[(0.,4.47),(.19,4.49),(1.24,2.96)],pearl,18)
            for z,r,m in [(-2.01,4.89,steel),(-1.62,5.19,silver),(-1.26,5.36,royal),(-.98,5.4,cyan),(1.,6.,bronze),(4.78,4.38,steel)]:
                g.ring(a+Z*z,r,.264,m,.189,24)
            for j in range(-2,3):
                g.box(a+Z*6.04+Y*.803*j,X*1.87,Y*.274,Z*.11,steel)
            g.beam(p*.51+Y*k*11.-Z*.76,p*.96+Y*k*12.-Z*.741,.46,lightblue,Z,.32)
        g.box(p-X*sign*9.41+Z*1.66,X*.19,Y*6.71,Z*1.34,cobalt)
        for i in range(-2,3):
            a=p-X*sign*9.61+Y*2.54*i+Z*1.75
            for k in (-1,1):
                g.beam(a+Y*.74,a-Y*.69+Z*.839*k,.21,cyan,X,.063)
    g.obj("TwinLift")


def leaf_spine(profile,steps):
    """Round the shoulders between the surveyed base, belly and tip.
    Use a monotone cubic on the width so the blade never grows beyond
    the old planting envelope, even just below its widest rib.
    """
    slopes=[]
    for i,(_,d) in enumerate(profile):
        left=d-profile[max(0,i-1)][1]
        right=profile[min(len(profile)-1,i+1)][1]-d
        slopes.append(2.*left*right/(left+right) if left*right>0 else 0.)
    for j in range(len(profile)-1):
        a,b=profile[j]
        c,d=profile[j+1]
        for k in range(steps):
            f=k/steps
            width=b+(d-b)*f*f*(3.-2.*f)+f*(1.-f)*((1.-f)*slopes[j]-f*slopes[j+1])
            yield a+(c-a)*f,width,j+f
    yield *profile[-1],len(profile)-1


def plants():
    from figwood import ambient,suffix
    rng=random.Random(30144)
    for broad,name,n in [(False,"Sisal",17),(True,"Calathea",12)]:
        forms=[Model() for _ in range(4)]
        for g in forms:g.skin={}
        for k in range(n):
            u,w=rotate2(k*2.39996+rng.uniform(-.24,.24))
            age=(k+.5)/n
            col=rng.choice([leaf,leaf,green,jade]) if k>2 else leaf
            base=u*age*.37-Z*.25
            tip=rng.uniform(5.1,7.63)*(1.-age*.73) if broad else rng.uniform(8.7,12.41)*(1.-age*.746)
            reach=rng.uniform(3.6,5.22)*age+.72
            sag=rng.uniform(1.37,2.77)*age if broad else rng.uniform(-.22,.42)
            width=rng.uniform(.89,1.31) if broad else rng.uniform(.43,.88)
            bias=rng.uniform(-.51,.51)
            profile=[(0.,.019),(.27,.066),(.41,.36),(.58,.87),(.71,1.),(.85,.82),(.958,.37),(1.,.026)] if broad else [
                (0.,.13),(.197,.73),(.392,1.),(.64,.81),(.87,.41),(1.,.019)]
            for level,g in enumerate(forms):
                # The two near meshes have a raised midrib, rolled sides
                # and a subtle waviness. Keep the same silhouette anchors
                # on the coarse leaf and the same free tip for wind.
                columns=(8,4,4,2) if broad else (6,4,2,2)
                m=columns[level]+1
                start=len(g.vertices)
                spine=list(leaf_spine(profile,(3,2,1,1)[level]))
                if level==3:
                    spine=[pt for h,pt in enumerate(spine) if h not in ((2,5) if broad else (2,))]
                for j,(t,d,rib) in enumerate(spine):
                    a=t*t
                    p=base+u*(reach*(.61*t+.39*a))+Z*(t*tip+sag*sin(t*pi))+w*(bias*a)
                    b=(u*(reach*(.61+.78*t))+Z*(tip+pi*sag*cos(t*pi))+w*(bias*2*t)).normalized()
                    twist=bias*t+age*.12
                    side=w*cos(twist)+b.cross(w)*sin(twist)
                    vein=b.cross(side).normalized()
                    for col_index in range(m):
                        x=2.*col_index/(m-1)-1.
                        g.skin[len(g.vertices)]=(x,t)
                        q=abs(x)
                        bend=q*(.16+.27*t)+.079*x*sin(rib+age*7.) if broad else q*.31
                        fold=(.267 if broad else .148)*q*(1.-q)
                        curl=.069*q*q*sin(29.*t+2.7*x+1.84*k)*sin(pi*t) if level==0 and broad else 0.
                        lift=bend-fold+curl
                        g.vertices.append(p+(side*x+vein*lift)*width*d)
                    if j:
                        i=start+(j-1)*m
                        for h in range(i,i+m-1):
                            g.face((h,h+m,h+m+1,h+1),col)
        for level,g in enumerate(forms):
            ob=g.obj(name+suffix(level),True)
            ambient(ob,(18,12,8,6)[level])


def banks():
    # Interlocking slivers of damp soil held together by aerial roots.
    # X points away from the lane, origin is the most exposed planting pit.
    import figwood
    rng=random.Random(33847)
    for high,name in [(False,"Loam"),(True,"Buttress")]:
        g=figwood.Grove(seed=37+int(high))
        rings=[]
        levels=[(-109.,2.,11.),(-24.,.1,12.),(-9.1,-.9,11.38),(-1.26,-1.,9.1),(.1,.2,7.3),(1.3,4.,5.42)]
        if high:
            levels=[(-111.,1.,14.),(-23.,.4,14.),(-7.,-1.,13.),(5.5,.1,12.31),(24.,1.,10.),(38.,3.,9.),(66.,8.,7.),(81.,13.,4.1),(92.,14.,.57)]
        for z,step,width in levels:
            line=[]
            for j in range(14):
                a=j*tau/14
                t=cos(a)
                length=width*rng.uniform(.93,1.08)
                x=step+(t*.44 if t<0. else t*1.63)*length
                y=sin(a)*min(15.,length*1.37)
                line.append(v(x,y,z+rng.uniform(-.73,.73)))
            rings.append(line)
        for form in g.forms:
            form.rings(rings,rock if high else soil)
        if high:
            for j in range(5):
                c=Y*(j*5.-9.)
                g.root([c+X*6.-Z*53.,c-X*1.42-Z*5.,c-X*2.6+Z*8.,
                        c+Y*2.16-X*1.1+Z*19.,c+X*.43+Z*27.,c+X*3.+Z*39.,
                        c+X*8.46+Z*61.51],[6.1,3.8,2.1,2.6,2.13,1.7,.74],bark,9)
        else:
            for j in range(3):
                a=rng.uniform(-.23,1.24)
                p=X*(2.1*j-.34)+Z*.73
                g.root([p-Y*9.-Z*11.,p-Y*6.37-Z*1.17,p-Y*4.9+Z*a,p+Z*.19,
                        p+Y*3.+X*1.74+Z*.31,p+Y*6.19-Z*.57,p+Y*7.-Z*9.],
                       [.74,.41,.53,.42,.33,.23,.04],bark,7)
        figwood.wall(g,high)
        g.obj(name,[bark,soil,green,leaf,rose,jade])


def helix():
    """Terraced planting, swept using the same banking as the ribbon."""
    from roads import Graph
    from worlds import red
    g=Model()
    e=Graph("vj1").links[8]
    def local(q):return v(float(q[0]),-float(q[2]),float(q[1]))
    base=v(-155.,889.,0.)
    for sign in (-1,1):
        ids=list(range(13 if sign<0 else 6,267 if sign<0 else 234,2))
        def edge(j,x,z):
            return local(e.xyz[j]+e.right[j]*sign*(e.width[j]+x)+e.up[j]*z)-base
        def sweep(section,col):
            g.rings([[edge(j,x,z) for x,z in section] for j in ids],col)
        sweep([(0.,-.59),(1.3,-1.96),(8.44,-2.36),(16.,-1.11),(16.,-.44),
               (13.22,-.03),(6.13,-.31),(2.18,-.83)],soil)
        sweep([(-1.68,-.77),(-1.68,-1.34),(2.3,-3.63),(11.74,-3.84),
               (15.96,-1.79),(16.38,-.16),(15.67,-.14),(12.3,-1.32),(1.37,-1.41)],steel)
        sweep([(16.29,-1.14),(16.42,-.75),(16.43,-.31),(16.25,-.36)],teal)
        for j in ids[::5]:
            p=edge(j,8.64,-3.68)
            g.beam(p,edge(j,-1.04,-1.03),.36,carbon,Z,.721)
            g.beam(p,edge(j,16.12,-.78),.39,carbon,Z,.63)
            g.beam(edge(j,1.1,-2.51),edge(j,8.36,-4.43),.159,silver,Z,.18)
            g.beam(edge(j,8.41,-4.31),edge(j,15.92,-1.677),.164,lightblue,Z,.079)
    g.obj("GroveBelt")
    # Backlit individual red channels are attached to the inside of the
    # curved glass, visible through the foliage on the first rising turn.
    g=Model()
    text={
        "H":[[(0,1),(0,0)],[(1,1),(1,0)],[(0,.52),(1,.52)]],
        "I":[[(.5,0),(.5,1)]],
        "G":[[(1,.78),(.85,1),(.12,1),(0,.88),(0,.11),(.16,0),(1,0),(1,.49),(.51,.49)]],
        "W":[[(0,1),(.081,0),(.39,0),(.5,.52),(.62,0),(.932,0),(1,1)]],
        "A":[[(0,0),(.38,1),(.68,1),(1,0)],[(.17,.29),(.85,.29)]],
        "Y":[[(0,1),(.5,.53),(1,1)],[(.5,.53),(.5,0)]],
        "3":[[(0,1),(.87,1),(1,.86),(1,.59),(.83,.48),(.47,.48)],[(.83,.48),(1,.37),(1,.14),(.87,0),(0,0)]],
        "5":[[(.99,1),(0,1),(0,.541),(.847,.541),(1,.399),(1,.121),(.883,0),(0,0)]]}
    # The single stroke of the I and italic A need different spacing.
    # Leave an intentional space in front of the route number.
    advances=(-30.4,-24.5,-18.48,-9.84,-1.37,6.99,14.82,24.88,33.42)
    for i,c in enumerate("HIGHWAY35"):
        def place(pt,dist):
            x,y=pt
            dx=advances[i]+(x-.5)*5.82+(y-.5)*2.12
            a=1.86-dx/123.
            return az(a)*(122.16-dist)+Z*(55.83+(y-.5)*(14.56 if i>=7 else 9.41))
        n=-az(1.86-advances[i]/123.)
        for stroke in text[c]:
            for a,b in zip(stroke,stroke[1:]):
                for dist,w,h,m in [(0.,1.183,.61,steel),(.652,.857,.21,red)]:
                    p,q=place(a,dist),place(b,dist)
                    g.beam(p,q,w,m,n,h)
                    g.disc(p,n,w,.43 if dist else 1.21,m,8)
                    g.disc(q,n,w,.43 if dist else 1.21,m,8)
    g.obj("GardenLetters")


def build():
    atrium()
    helix()
    turbine()
    plants()
    banks()
