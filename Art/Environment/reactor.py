"""Volt Vault. Faceted metal at dusk, blue coils and amber lock tabs."""
from atelier import *
from setting import angle, heading, UP


def beacon():
    """The small flare to the right of the first jump in the test canyon."""
    g=Cast()
    # The riser continues into the canyon below the maintenance floor.
    g.lathe(O,[(-68.,4.51),(-4.,4.84),(-1.6,6.1),(.1,6.1),(.61,5.51)],gunmetal,20)
    g.lathe(O,[(.48,4.52),(3.3,4.52),(4.83,3.83),(5.,3.55)],blue,20)
    for z,r,w,h,c in [(-2.,6.07,.23,.36,silver),(.33,5.815,.26,.12,amber_lamp),
                    (3.41,4.34,.27,.11,ivory),(5.07,3.41,.2,.17,brass)]:
        g.ring(Z*z,r,w,c,h,32)
    for j in range(10):
        a,b=rotate2(tau*j/10.)
        g.arc(Z*1.94,X,Y,4.41,4.63,tau*j/10.+.07,tau*(j+1)/10.-.07,1.73,glass,6)
        g.swept(a*5.82-Z*1.71,a*5.82+Z*.8,.133,.119,ink,8)
        g.swept(a*5.82+Z*.8,a*5.82+Z*2.08,.076,.073,ivory,8)
        g.box(a*5.84+Z*.32,a*.31,b*.437,Z*.282,obsidian)
        g.box(a*6.14+Z*.32,a*.04,b*.304,Z*.138,cyan_lamp)
    for z in [1.32,2.01]:g.ring(Z*z,5.82,.066,silver,.06,40)
    g.lathe(O,[(4.56,2.49),(6.16,2.41),(7.22,1.74),(36.62,1.175),
               (43.21,1.1),(43.61,1.27),(45.22,1.4)],porcelain,24)
    for i in range(6):
        a,b=rotate2(tau*i/6.)
        h=8.2 if i%2 else 13.1
        g.plaque(O,a,Z,[(1.51,4.46),(3.46,4.46),(3.11,6.72),(1.741,h),(1.51,h)],.59,gunmetal)
        g.cable([a*1.47+Z*42.1,a*1.64+Z*36.,a*2.177+Z*9.51,
                 a*3.47+Z*6.,a*3.47+Z*3.79],.112,brass if i%2 else scarlet,8)
    for i in range(8):
        r=1.763-i*.091
        z=9.+i*4.29
        g.ring(Z*z,r,.162,gunmetal,.18,24)
        g.ring(Z*(z+.23),r,.127,ivory,.093,24)
        for side in (-1,1):
            g.box(Y*side*(r+.16)+Z*z,X*.407,Y*.171,Z*.147,ink)
            g.box(Y*side*(r+.334)+Z*z,X*.296,Y*.019,Z*.084,amber_lamp)
    for z,r,h,c in [(39.,1.16,.62,scarlet),(41.1,1.16,.52,scarlet),(43.36,1.51,.3,ink),
                    (43.83,1.38,.19,brass),(44.29,1.37,.136,torch),(45.16,1.49,.18,gunmetal)]:
        g.ring(Z*z,r,.151,c,h,28)
    for j in range(14):
        a,b=rotate2(j*tau/14.)
        g.swept(a*1.35+Z*44.06,a*1.499+Z*45.49,.113,.083,gunmetal,7)
    g.button(Z*45.3,X,Y,1.312,.19,amber_lamp,24)
    g.finish("PilotStack",2,angle=.707)


def housing():
    # Keep both luminous strips uninterrupted. Bolted lids and short
    # inspection windows sit just outside the original aperture.
    g=Cast()
    for side in (-1,1):
        a=X*side
        for z in (-8.17,-14.86,-21.55,-28.24,-34.93,-41.62):
            mid=a*18.419+Z*z
            g.box(mid,a*.586,Y*2.802,Z*.661,gunmetal)
            for face in (-1,1):
                center=mid+Y*2.783*face
                g.box(center,a*.62,Y*.166,Z*.482,silver)
                g.box(center+Y*.165*face,a*.525,Y*.074,Z*.327,ink)
                g.box(center+Y*.247*face,a*.364,Y*.026,Z*.128,brass)
                for k in (-1,1):
                    g.button(center+a*.47*k+Y*.243*face,X,Z,.064,.082,ivory,8)
            g.box(mid+a*.61,a*.085,Y*1.713,Z*.357,blue)
            g.box(mid+a*.71,a*.081,Y*1.167,Z*.113,cyan_lamp)
        g.arc(a*10.63-Z*5.79,a,Z,7.516,8.481,.084,1.486,4.85,gunmetal,21)
        for j in range(6):
            t=.116+.226*j
            radial=a*cos(t+.096)+Z*sin(t+.096)
            tangent=Z*cos(t+.096)-a*sin(t+.096)
            for face in (-1,1):
                p=a*10.63-Z*5.79+Y*(2.521*face)
                g.arc(p,a,Z,7.463,8.641,t,t+.192,.769,blue if j%3 else silver,4)
                center=p+radial*8.112+Y*.394*face
                g.box(center,radial*.311,tangent*.612,Y*.043,ink)
                g.box(center+Y*.046*face,radial*.089,tangent*.411,Y*.021,ivory)
    for j in range(-2,3):
        q=X*j*4.06+Z*2.372
        g.box(q,X*1.968,Y*2.56,Z*.314,gunmetal)
        g.box(q+Z*.326,X*1.714,Y*1.97,Z*.079,silver)
        for k in (-1,1):
            g.box(q+Y*2.619*k,X*1.51,Y*.217,Z*.193,blue)
            for r in (-1,0,1):
                g.box(q+X*.866*r+Y*2.844*k,X*.24,Y*.049,Z*.082,ivory)
    g.finish("JumpClamps",2,shadow=False,angle=.614)


def exchanger(level):
    g=Cast()
    g.plaque(O,X,Z,[(-15.,-5.),(11.,-5.),(15.,-1.),(15.,5.),(-12.,5.),(-15.,2.)],1.81,ink)
    g.plaque(-Y*.956,X,Z,[(-14.,-4.1),(10.,-4.1),(14.,-.47),(14.,4.1),(-11.,4.1),(-14.,1.4)],.66,gunmetal)
    for x in (-9.91,9.91):
        g.impeller(v(x,-1.38,0.),X,Z,3.37,.64,ivory,amber,9,level)
    for j in range(11):
        z=-3.+j*.591
        g.box(v(0,-1.65,z),X*5.94,v(0,.27,-.24),v(0,.16,.18),silver if j%4 else brass)
    g.beam(v(-10.4,-1.3,-5.7),v(11.,-1.3,-5.7),.76,ink)
    for j in range(4):
        g.block((-7.96+5.25*j,-2.12,-5.6),(4.93,.273,.41),amber_lamp if j==0 else cyan_lamp)
    g.finish("HeatExchanger"+("_Form"+str(level) if level else ""),2)


def vortex_cap(level):
    g=Cast()
    for z,w,h,m in [(0,13,1.22,ink),(.87,12.41,.84,silver),(1.61,11.84,.86,gunmetal),(2.41,10.41,.91,blue)]:
        if level==3:g.disc(Z*z,Z,w,h,m,16)
        else:g.button(Z*z,X,Y,w,h,m,(64,36,24)[level])
    g.impeller(Z*3.,X,Y,9.31,1.47,amber,white_lamp,13,level)
    for i in range(9):
        a,b=rotate2(tau*i/9)
        g.box(a*11.41+Z*1.74,a*1.59,b*.79,Z*1.6,ink)
        g.box(a*11.41+Z*3.41,a*1.4,b*.41,Z*.21,blue)
        g.box(a*13.04+Z*1.85,a*.09,b*.36,Z*.77,amber_lamp)
    g.finish("VortexCap"+("_Form"+str(level) if level else ""),2)


def model():
    beacon()
    housing()
    g=Cast()
    # Broad iris recessed between interlocking points. A small replica of
    # the floating core is visible behind the lens, in front of the vanes.
    g.button(O,X,Z,9.42,2.13,ink,40)
    for r,w,h,m in [(9.18,.21,1.08,silver),(8.66,.241,1.09,brass),(8.31,.102,1.16,amber_lamp),
                    (7.51,.278,1.17,gunmetal),(6.85,.143,1.54,silver),(4.97,.49,1.23,obsidian),
                    (4.29,.35,1.69,teal),(3.86,.124,1.78,cyan_lamp),(3.11,.149,1.55,blue)]:
        g.hoop(-Y*h,X,Z,r,w,.216,m,52)
    for i in range(12):
        t=tau*i/12
        a=X*cos(t)+Z*sin(t)
        b=-X*sin(t)+Z*cos(t)
        g.arc(-Y*1.52,X,Z,7.12,8.07,t+.026,t+.484,.67,gunmetal if i%3 else amber,5)
        g.arc(-Y*1.97,X,Z,7.52,7.82,t+.104,t+.386,.245,white_lamp if i%3 else amber_lamp,4)
        g.plaque(-Y*1.33,a,b,[(5.3,-1.47),(6.60,-1.),(6.31,1.91),(5.24,1.19)],.49,silver)
        for k in range(3):
            g.box(a*5.87+b*(-.73+k*.68)-Y*1.661,a*.45,b*.133,Y*.132,ink)
        g.button(a*8.98-Y*1.12,X,Z,.241,.75,silver,8)
    g.button(-Y*1.074,X,Z,3.98,.87,glass,36)
    for side in (-1,1):
        g.plaque(-Y*1.85,X*side,Z,[(.12,.91),(.12,2.81),(2.54,1.18),(2.54,-1.12),(.12,-2.61),(.12,-.89),(1.24,-.26),(1.24,.26)],.37,cyan_lamp)
    g.star(-Y*2.08,-Y,X,6,.67,.39,white_lamp)
    g.finish("Inductor",2)

    # Ladder trunks. Several differently sized, painted pipes turn the
    # corner together but terminate in separate sockets.
    g=Cast()
    for x,w,m in [(-2.01,.71,silver),(-.58,.44,amber),(.68,.57,gunmetal),(2.31,.74,blue)]:
        path=[v(x,.98,-22.),v(x,-.64,-21.4),v(x,-1.08,-20.),v(x,-1.08,-7.),
              v(x,-1.08,-5.),v(x+.54,-1.08,-4.),v(x+2.67,-1.08,-1.89),
              v(x+3.09,-1.08,-.54),v(x+3.09,-1.08,19.1),
              v(x+3.09,-.28,20.72),v(x+3.09,1.,21.38)]
        g.cable(path,w,m,10)
        for z in (-18.1,-13.7,-8.7,1.8,11.,17.2):
            p=v(x+(3.09 if z>0 else 0.),-1.08,z)
            g.disc(p,Z,w*1.24,.47,ink,12)
            g.disc(p,Z,w*1.27,.18,amber_lamp if z==1.8 else brass,12)
    for z in (-19.,-9.4,3.,12.,18.7):
        x=3.09 if z>0 else 0.
        g.block((x,.36,z),(7.41,1.44,.891),ink)
        g.block((x,-2.,z),(7.31,.32,.517),silver)
        for i in (-1,1):g.block((x+i*3.47,-.74,z),(.47,3.04,.81),gunmetal)
    g.finish("ElbowManifold",2)

    for level in range(4):exchanger(level)

    g=Cast()
    for side in (-1,1):
        p=v(12.74*side,0.,0.)
        g.plaque(p,X*side,Z,[(-.29,-.65),(1.27,-.65),(1.57,1.84),(.89,3.67),(-.09,3.11)],1.42,gunmetal)
        g.plaque(p-Y*.71,X*side,Z,[(.03,.86),(1.32,.89),(1.07,2.31),(.31,2.94),(.03,2.72)],.19,blue)
        for j in range(3):
            g.beam(p+v(.24*side,-.86,1.04+j*.36),p+v(.93*side,-.86,1.27+j*.36),.071,cyan_lamp)
        g.cable([p+v(.921*side,0.,3.16),p+v(.91*side,0.,8.86),
                 p+v(.66*side,0.,10.13),p+v(-.43*side,0.,11.37),
                 v(10.47*side,0.,11.84),v(4.5*side,0.,11.84),
                 v(3.41*side,0.,11.24)],.21,silver,8)
        g.plaque(p,X*side,Z,[(-.24,7.62),(1.06,9.02),(1.31,11.86),(-1.27,11.86),(-2.94,11.23),(-.52,10.)],.75,blue)
        g.button(p+v(.07*side,-.46,10.53),X,Z,.62,.31,ink,12)
        g.button(p+v(.07*side,-.67,10.53),X,Z,.397,.24,amber_lamp,12)
    g.finish("TimingArch",1,shadow=False)

    g=Cast()
    for j in range(8):
        a,b=rotate2(j*pi/4)
        p=a*16.3
        g.plaque(p,a,Z,[(-1.,8.6),(2.1,14.),(5.18,26.),(3.4,33.2),(-.34,32.2)],2.2,gunmetal)
        g.plaque(p+a*.42+b*1.12,a,Z,[(-.2,13.),(3.8,25.),(2.4,32.),(.86,31.8),(.636,23.)],.22,scarlet)
        g.button(a*19.68+Z*25.8,b,Z,2.6,.89,ink,16)
        g.button(a*20.17+Z*25.8,b,Z,2.18,.183,cyan_lamp,16)
    g.ring(Z*8.37,15.2,.51,silver,n=48)
    g.ring(Z*9.39,15.35,.24,amber_lamp,n=48)
    g.finish("CoolerFins",2)

    for level in range(4):vortex_cap(level)

    g=Cast()
    # A sequence of overlapping benches carries the mesa silhouette out
    # over its footing. It breaks up the single vertical blades in the canyon.
    rng=random.Random(741)
    for x,y,r,tall in [(0,0,9.,31.),(6.,4.,5.3,36.),(-7.,-1.,4.2,23.),(-1.,-5.,7.,14.),(11.,-4.,4.,19.)]:
        centre=v(x,y,0.)
        profile=[(-11.,1.4),(.05,1.23),(.25,1.13),(.41,.84),(.48,.97),(.53,.98),
                 (.58,.76),(.74,.73),(.77,.83),(.81,.8),(.88,.64),(.97,.64),(1.,.51)]
        skew=az(rng.random()*tau)
        n=rng.randint(12,17)
        ring=[az((i+rng.uniform(-.31,.31))*tau/n)*rng.uniform(.77,1.22) for i in range(n)]
        rows=[]
        for z,w in profile:
            h=z*tall if z>0 else z
            row=[]
            for a in ring:
                tilt=a.x*(.192+.086*sin(z*2.7))+.116*a.y
                row.append(centre+a*(w*r*rng.uniform(.927,1.077))+Z*(h+r*tilt+rng.uniform(-.41,.41))+skew*max(0.,z)*4.3)
            rows.append(row)
        g.rings(rows,clay)
    g.finish("ShaleSteps",2,mode=5,angle=.982)


def place(s):
    anchor=s.anchors("Vault")[0]
    for k in range(4):
        t=k*pi/2
        # The front of a part is local -Y. Put its lugs just inside the skin.
        def mount(name,x,h,scale=1.):
            a=angle(t)
            p=anchor[3]+np.array([x,h,60.87])@a@anchor[:3]
            s.put(name,p,a@anchor[:3],scale)
        for x,h in [(-25.,-6.),(22.,14.),(7.,-45.)]:
            mount("Inductor",x,h,1.14)
        for x,h in [(-49.,-16.),(-10.,10.),(1.,-12.),(43.,-20.),(40.,27.)]:
            mount("ElbowManifold",x,h)
        for x,h in [(-31.,23.),(23.,-17.),(-24.,-39.),(15.,44.)]:
            mount("HeatExchanger",x,h)
    for tag in ("TestLaunch","TestLanding"):
        for item in s.anchors(tag):s.attach("JumpClamps",item)
    first=s.anchors("TestLaunch")[0]
    s.attach("PilotStack",first,(27.73,12.41,-33.5),.836)
    for item in s.anchors("Gantry"):s.attach("TimingArch",item)
    for item in s.anchors("Exchanger"):s.attach("CoolerFins",item)
    for item in s.anchors("LabIntake"):s.attach("VortexCap",item,(0.,0.,7.82))
    for k,d in enumerate(range(120,int(s.length),43)):
        p,a,w=s.at(d)
        side=-1 if (k//5)%2 else 1
        if d<437:side=1
        for j in (0,1):
            if j and s.rng.random()<.54:continue
            pos=p+a[0]*side*(w+26.+j*27.+s.rng.uniform(-3.,8.))
            top=s.floor(pos)
            rise=max(.51,(p[1]-top+s.rng.uniform(-8.,27.))/33.)
            if rise>3.1:continue
            r=s.rng.uniform(.86,1.63)
            # Deeply footed canyon pillars remain visible beneath bridges.
            s.put("ShaleSteps",np.array([pos[0],top-3.,pos[2]]),s.rng.random()*tau,
                  (r,rise,r),radius=11.*r)
