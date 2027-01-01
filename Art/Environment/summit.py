"""Mountain quarry and lava refinery. The large cut rock, bridge trusses,
tall orange and white chutes and strips of green on the mountainside come
from the two World Race mountain circuits. Work in a steel, not a town, scale.
"""
from atelier import *
from habitat import Habitat
from setting import UP,unit,heading,angle


def pad(g,p,w,h,rng,colors,brood=11):
    # Scalloped, spreading pads like a mountain pine, with denser cool
    # undersides and pale new shoots at the top. One mesh, no cutout sort.
    rim=[az((j+rng.uniform(-.27,.27))*tau/brood)*rng.uniform(.83,1.21) for j in range(brood)]
    tilt=rng.uniform(-.17,.17)
    rows=[]
    for z,b in [(-.536,.36),(-.231,.879),(.169,1.),(.78,.68),(1.,.181)]:
        row=[]
        for j,r in enumerate(rim):
            u=r*w*b*rng.uniform(.897,1.099)
            row.append(p+u+Z*(h*(z+rng.uniform(-.18,.18))+u.y*tilt))
        rows.append(row)
    for j in range(4):
        g.rings(rows[j:j+2],colors[j],caps=False)
    g.plate(rows[0][::-1],colors[0])
    g.plate(rows[-1],colors[-1])


def crown(g,p,w,h,rng,colors,level):
    """Layered pads, with the same branch ends through all view distances.
    The mass and ridges are solid. Tiny outer sprays only break the outline.
    """
    phase=rng.uniform(-.42,.42)
    tilt=az(rng.random()*tau)*rng.uniform(.016,.14)
    def dome(seed,center,radius,depth,kind,steps):
        turn=seed*1.623
        if steps>6:
            levels=[(-.57,.356),(-.31,.799),(.12,1.),(.56,.91),(.86,.566),(.99,.231)]
        elif steps>4:levels=[(-.56,.471),(.02,1.05),(.676,.881),(.983,.248)]
        else:levels=[(-.5,.515),(.25,1.08),(.926,.48)]
        rim=[]
        for j in range(steps):
            a=turn+j*tau/steps
            rim.append((a,az(a)*radius*(1.+.118*cos(seed+3.*a)+.071*sin(2.*seed+5.*a))))
        rows=[]
        for z,s in levels:
            line=[]
            for a,r in rim:
                t=r*s
                rise=z+.127*cos(seed+4.*a)+.069*sin(a*7.+seed*3.1)
                line.append(center+t+Z*(depth*rise+t.dot(tilt)))
            rows.append(line)
        slots=[colors[0],colors[1],colors[2],colors[2],colors[kind]]
        if steps<7:slots=[colors[0],colors[2],colors[kind]]
        if steps<5:slots=[colors[1],colors[2]]
        start=len(g.slots)
        g.rings(rows,colors[1])
        for j,c in enumerate(slots):
            g.slots[start+j*steps:start+(j+1)*steps]=[c]*steps
        g.slots[-2:]=[colors[0],colors[kind]]
    # The base remains opaque even under the lowest angled view of the road.
    dome(phase,p,w*(.917 if level<3 else 1.064),h,3,[14,11,9,7][level])
    for j in range(12):
        a,b=rotate2(phase+2.39996323*j)
        edge=j<8
        dist=rng.uniform(.655,.863) if edge else rng.uniform(.14,.55)
        rise=rng.uniform(-.21,.49) if edge else rng.uniform(.562,.8)
        center=p+a*(dist*w)+Z*(h*rise+dist*w*a.dot(tilt))
        span=w*rng.uniform(.286,.462)
        depth=h*rng.uniform(.436,.763)
        tint=3 if not edge or rng.random()>.43 else 2
        if level<2 or (level==2 and edge and j%2==0):
            dome(phase+j,center,span,depth,tint,[8,5,4][level])
        if level:continue
        spray=random.Random(round(phase*10000)+71*j)
        for k in range(7):
            outward,side=rotate2(phase+2.39996323*j+spray.uniform(-1.51,1.51))
            root=center+outward*(span*spray.uniform(.54,.728))+Z*depth*spray.uniform(.067,.492)
            length=span*spray.uniform(.276,.553)
            along=outward*length+Z*depth*spray.uniform(.141,.547)
            lateral=side*length*spray.uniform(.18,.391)
            # A folded, forked tip. No alpha overdraw or shadow cutout.
            tint0=colors[tint if k%4 else 3]
            base=len(g.vertices)
            g.vertices.extend([root,root+along*.48-lateral,
                  root+along*.895-lateral*.834,root+along*.712-lateral*.21,
                  root+along,root+along*.564+lateral*.29,root+along*.777+lateral*.91,
                  root+along*.46+lateral,root+along*.51+Z*(length*.16)])
            for j0 in (0,1,2,3,4,5,6,7):
                g.face([base+j0,base+(j0+1)%8,base+8],tint0 if j0<5 else colors[2])


def tree(variant,level):
    rng=random.Random(3106+variant)
    g=Cast()
    p=v(.91,.27,5.1)
    knee=v(2.27,-.67,9.73)
    end=v(.72,.18,14.23)
    n=[21,13,9,6][level]
    curve=[(-3.2*Z,1.076),(-.21*Z,1.29),(v(.16,.041,1.188),.917),
           (v(.38,.19,2.77),.748),(p,.627),(v(1.69,.06,6.622),.621),
           (knee,.532),(v(1.947,-.26,11.),.457),(end,.369)]
    rows=[]
    for j,(pivot,radius) in enumerate(curve):
        axis=(curve[min(j+1,len(curve)-1)][0]-curve[max(0,j-1)][0]).normalized()
        a=X.cross(axis).normalized()
        b=axis.cross(a)
        row=[]
        for k in range(n):
            angle=tau*k/n+.112*j
            weight=1.+(.108 if j<3 else .059)*cos(angle*5.+.041*j)+.058*sin(angle*3.-.271*j)
            row.append(pivot+(a*cos(angle)+b*sin(angle))*(weight*radius))
        rows.append(row)
    g.rings(rows,bark)
    if level<3:
        for j in range(7):
            a,b=rotate2(.91+j*tau/7)
            def collar(center,radius,width,s):
                return [center+(a*(sin(k*tau/s)*radius)-b*(cos(k*tau/s)*width)) for k in range(s)]
            sides=8 if level==0 else 5
            curve=[(a*2.345-Z*2.54,.18,.17),
                   (a*1.912-Z*.36,.671,.354),
                   (a*1.11+Z*.418,.678,.397),
                   (a*.79+b*.071+Z*1.11,.469,.32),
                   (a*.718+X*.216+Z*2.17,.23,.197),
                   (a*.421+X*.58+Z*3.48,.171,.118)]
            g.rings([collar(c,r,w,sides) for c,r,w in curve],darkwood)
    colors=[garnet,terracotta,orange,bud] if variant else [pine,jade,grass,leaf]
    for j in range(7):
        a,b=rotate2(2.39*j)
        q=p if j<3 else knee
        c=q+a*(5.17-.16*j)+Z*(1.71+1.168*(j%3))
        joint=q*.41+c*.59-Z*.36
        # A continuous tapered fork prevents a cut end at the elbow.
        axis=(c-q).normalized()
        across=axis.cross(Z).normalized()
        up=axis.cross(across)
        steps=[11,8,6,4][level]
        branch=[]
        for pivot,width in [(q,.41),(joint*.87+q*.13,.346),(joint,.312),(joint*.67+c*.33,.251),(c,.141)]:
            branch.append([pivot+width*(across*cos(k*tau/steps)+up*sin(k*tau/steps)) for k in range(steps)])
        g.rings(branch,bark)
        crown(g,c,4.-j*.061,2.1 if variant else 1.64,rng,colors,level)
        if j%2==0:
            tip=c+a*2.35+Z*.93
            g.swept(joint,tip,.206,.083,bark,5)
            crown(g,tip,2.44,1.51,rng,colors,level)
        if level<=1:
            for side in (-1,1):
                tip=c+a*1.581+b*side*1.87-Z*.189
                g.swept(joint,tip,.17,.078,bark,5)
    crown(g,end+Z*1.6,4.7,2.12,rng,colors,level)
    name="RedMaple" if variant else "StonePine"
    g.finish(name+("_Form"+str(level) if level else ""),1,mode=1,angle=1.29)


def woods():
    rng=random.Random(3106)
    for variant in (0,1):
        for level in range(4):tree(variant,level)

    g=Cast()
    for j in range(6):
        a,b=rotate2(2.39*j)
        p=a*rng.uniform(1.31,4.01)+Z*rng.uniform(.21,1.18)
        palette=[pine,jade,grass,apple if j==3 else leaf]
        pad(g,p,3.47,1.95,rng,palette,9)
        for k in range(5):
            q=p+b*rng.uniform(-1.41,1.41)
            t=a*(1.91+.51*k)
            g.plate([q-b*.641,q+t*.61-b*.427+Z*2.62,q+t+Z*2.16,q+t*.61+b*.51+Z*2.43,q+b*.47],apple if k%3 else grass)
    g.finish("CloudShrub",1,mode=1,angle=1.19)

    g=Cast()
    # Long ribbons of bamboo grass growing out between flat chalk fragments.
    for j in range(32):
        a,b=rotate2(2.39*j)
        q=a*rng.uniform(.41,2.11)-Z*.68
        h=rng.uniform(2.41,4.13)
        rows=[]
        for t,r in [(0.,.131),(.37,.386),(.81,.248),(1.,.022)]:
            p=q+Z*h*(1.7*t-.98*t*t)+a*(h*.73*t**1.87)
            rows.append([p-b*r,p+Z*r*.31,p+b*r])
        g.sheet(rows,apple if j%5==1 else (leaf if j%2 else grass))
    for j in range(5):
        a,b=rotate2(j*2.399)
        p=a*1.94+Z*(3.46+.47*sin(j))
        g.swept(a*.56-Z*.81,p,.073,.043,grass,5)
        for k in range(3):
            q=p-Z*.393*k
            g.swept(q,q+Z*.62+a*(.23+.123*k),.187,.023,linen if k!=1 else yellow,6)
    g.finish("SilverReeds",0,mode=1,shadow=False)

    g=Cast()
    # Deeply footed footing lets the upper ledges merge with an existing
    # mountain, even at grazing camera angles.
    for i in range(6):
        p=az(i*2.39)*rng.uniform(.41,6.83)
        w=rng.uniform(2.89,6.69)
        h=rng.uniform(.41,7.19)
        ring=[az((j+rng.uniform(-.16,.16))*tau/10)*rng.uniform(.78,1.22) for j in range(10)]
        rows=[]
        for z,r in [(-12.,1.26),(-1.,1.21),(.31*h,1.22),(.64*h,.91),(.89*h,.94),(h,.56)]:
            rows.append([p+u*r*w+Z*(z+u.x*.63+u.y*.17+rng.uniform(-.24,.24)) for u in ring])
        g.rings(rows,clay)
    g.finish("ChalkLedge",1,mode=5,angle=.91)


def colonnade(spires,level):
    # The shoulders step in at a cooling joint. The roots flare into a
    # connected plinth, even for the outermost shaft at a cliff edge.
    g=Cast()
    profile=[(-14.,1.811),(-4.3,1.19),(0.,1.062),(.26,1.04),
             (.53,.961),(.568,.937),(.578,.89),(.594,.876),(.612,.987),
             (.651,.992),(.913,.971),(.945,.956),(.968,.926),(.995,.829),(1.,.763)]
    ids=[range(15),(0,1,3,5,7,8,10,11,12,14),(0,2,6,8,11,14),(0,2,10,14)][level]
    for j,(p,w,h,lean,rim) in enumerate(spires):
        bands=[]
        for k in ids:
            t,r=profile[k]
            z=t if t<0. else t*h
            row=[]
            for i,u in enumerate(rim):
                phase=i*1.43+j*7.9
                notch=.053*max(0.,cos(phase))**4 if k in (6,7,12,13,14) else .0
                fracture=.029*sin(phase)*sin(t*pi) if t>0. else .0
                height=z+.391*u.x+.21*u.y+fracture
                row.append(p+u*w*(r-notch)+Z*height+lean*max(0.,z))
            bands.append(row)
        weathered_edges(g,bands,basalt,level,j*.91,.091)
    g.finish("BasaltOrgan"+("_Form"+str(level) if level else ""),1,mode=5,angle=.707)


def foundry():
    rng=random.Random(631)
    spires=[]
    for j in range(14):
        p=az(j*2.39)*(sqrt(j)*3.33)
        w=rng.uniform(1.71,2.64)
        h=rng.uniform(6.,15.2)*(1.43-.066*j)
        lean=az(.42+j)*rng.uniform(.02,.261)
        rim=[az((i+rng.uniform(-.121,.121))*tau/6+.05*j)*rng.uniform(.931,1.08) for i in range(6)]
        spires.append((p,w,h,lean,rim))
    for level in range(4):colonnade(spires,level)

    g=Cast()
    # Broad vents have an actual throat, hot lip and a dark cooling skin
    # built from irregular slag plates. The hot parts stay below the player.
    for i in range(7):
        a,b=rotate2(i*tau/7)
        p=a*rng.uniform(1.,4.)
        z=rng.uniform(.31,2.21)
        g.lathe(p,[(-8.,4.11),(-.39,3.8),(z,2.86),(z+.38,2.31)],coal,8)
    g.lathe(O,[(-2.,6.81),(1.2,5.74),(2.81,4.32),(3.25,4.07)],basalt,15)
    g.button(Z*3.23,X,Y,3.61,.217,heat,18)
    g.ring(Z*3.32,2.86,.11,amber_lamp,.051,20)
    for i in range(9):
        n=(i+.28)*tau/9
        g.arc(Z*3.57,X,Y,3.44,4.51,n+.023,n+.651,.89,coal if i%2 else basalt,4)
        a,b=rotate2(n)
        g.ellipsoid(a*rng.uniform(.18,2.51)+Z*3.26,(1.41,.671,.291),coal if i%2 else amber_lamp,7,4)
        if i%2:continue
        g.cable([a*3.74+Z*3.47,a*4.31+Z*3.11,a*5.73+Z*1.41-b*.36,
                 a*6.41+Z*.83+b*.36,a*7.7-Z*1.1],.097,torch,6)
    g.finish("SlagPool",1)

    g=Cast()
    # Cased pressure vessel with a ring of the folded steel cheeks visible
    # around the quarry in the original footage.
    g.lathe(O,[(-87.,5.2),(-5.71,5.3),(-1.,7.14),(4.16,7.36),(16.,4.1),(26.,3.71)],gunmetal,12)
    for z,r,h,m in [(-8.,6.1,.63,brass),(-4.,7.81,.59,silver),(3.,8.17,.82,silver),
                    (5.71,7.54,.59,scarlet),(13.1,5.64,.717,silver),(17.51,4.74,.61,amber),
                    (25.,4.89,.59,gunmetal),(26.53,4.47,.35,ink)]:
        g.ring(Z*z,r,.39,m,h,12)
    g.button(Z*26.73,X,Y,4.21,.43,ink,18)
    g.ring(Z*26.86,3.68,.176,amber_lamp,.137,18)
    for i in range(8):
        a,b=rotate2(i*tau/8)
        g.plaque(O,a,Z,[(6.71,-4.36),(9.,.39),(8.11,4.29),(5.14,12.41),
                        (4.11,16.33),(3.89,8.82)],3.81,silver if i%2 else ivory)
        g.box(a*6.52+Z*9.18,a*.312+Z*.127,b*1.36,Z*3.79-a*1.31,amber if i%2 else scarlet)
        g.beam(a*5.39-Z*12.7,a*9.78+Z*1.81,.461,silver)
        g.box(a*7.29-Z*.341,a*.46,b*2.23,Z*2.36,ink)
        for j in range(3):g.box(a*7.814-Z*(j*1.17-.7),a*.11,b*1.81,Z*.23,amber_lamp if j==1 else brass)
        g.cable([a*3.8+Z*23.6,a*5.+Z*22.3,a*6.37+Z*13.9,a*8.81+Z*10.4,
                 a*9.77+Z*5.71,a*9.86+Z*.24,a*8.88-Z*4.95,a*4.17-Z*10.9],.367,gunmetal,8)
        g.button(a*5.66+Z*18.81,b,Z,.911,.69,brass,9)
    g.finish("FlueStack",2)

    g=Cast()
    for k in (-1,1):
        a=k*X
        q=a*17.53
        for j in range(3):
            p=q+a*.46*j+Z*(1.71+7.61*j)
            g.plaque(p,a,Z,[(-2.51,-3.81),(1.86,-3.81),(4.73,-1.69),(4.73,2.47),
                 (2.76,3.61),(-1.61,3.61),(-2.46,2.37)],11.41,gunmetal)
            q2=p-Y*5.91
            g.button(q2,X,Z,2.68,.94,silver,16)
            g.button(q2-Y*.51,X,Z,2.21,.81,ink,16)
            g.hoop(q2-Y*.99,X,Z,1.64,.267,.218,amber_lamp,16)
            g.button(q2-Y*1.41,X,Z,.96,.58,brass,12)
        for i in range(2):
            wt=.981-.43*i
            g.cable([q+a*2.47+Z*24.63,q+a*(6.36+i*2.1)+Z*23.8,q+a*(6.76+i*2.21)+Z*20.36,
                     q+a*(6.76+i*2.21)-Z*3.71,q+a*5.01-Z*6.62,q-a*1.47-Z*6.92],wt,scarlet if i else silver,10)
    g.finish("AditWinch",1)

    g=Cast()
    for i in range(8):
        a,b=rotate2(tau*i/8.)
        # Rotate the XY frame of an octagonal pressure door into XZ.
        a=v(a.x,0.,a.y)
        b=v(b.x,0.,b.y)
        t=i*tau/8
        g.arc(-Y*6.71,X,Z,15.23,18.16,t-.361,t+.361,1.41,silver if i%2==0 else gunmetal,5)
        g.arc(-Y*7.52,X,Z,15.54,16.18,t-.321,t+.32,.37,amber_lamp if i%2 else amber,4)
        g.box(a*17.33-Y*7.53,a*1.27,b*1.39,Y*.541,ink)
        for k in (-1,1):
            g.box(a*17.77+b*4.64*k-Y*7.43,a*1.01,b*.581,Y*.481,scarlet)
        g.button(a*17.27-Y*8.216,X,Z,.89,.53,gold,9)
    g.finish("FurnaceSeal",1)


def crossing():
    # A cascade of lacquered orange-red lanterns suspended from the same
    # pair of steel posts as the large blue-white originals.
    g=Cast()
    for k in (-1,1):
        a=k*X
        for j in range(3):
            p=a*(6.47+j*3.47)+Z*(1.12-.34*j)
            g.cable([p-Z*1.41,p+Z*1.04,p+Z*(1.94+.631*j)],.079,ink,7)
            g.lathe(p,[(-1.29,.49),(-1.13,.91),(-.74,1.12),(.21,1.22),(1.,1.02),(1.29,.62)],scarlet,12)
            for i in range(-2,3):
                g.ring(p+Z*i*.417,1.236-.061*i*i,.068,amber_lamp,.041,12)
            for side in (-1,1):
                g.button(p+Z*1.26*side,X,Y,.76,.39,gold,12)
            g.swept(p-Z*1.35,p-Z*2.39,.141,.327,red_lamp,7)
        g.beam(a*16.98+Z*4.86,a*12.61+Z*5.96,.21,scarlet)
    g.finish("LanternLine",1)

    g=Cast()
    for k in (-1,1):
        a=X*k
        q=a*17.42
        g.plaque(q,a,Z,[(-2.87,-7.84),(2.84,-7.84),(4.86,1.63),(2.18,7.56),
                 (.391,9.37),(-2.47,6.41)],5.11,gunmetal)
        g.plaque(q-Y*2.73,a,Z,[(-2.64,-2.671),(2.59,-2.41),(4.26,1.69),(1.49,7.11),
                 (-1.88,5.63)],.56,amber)
        g.button(q-Y*3.13+Z*1.66,X,Z,2.4,.861,silver)
        g.button(q-Y*3.781+Z*1.66,X,Z,1.81,.69,ink)
        g.hoop(q-Y*4.17+Z*1.66,X,Z,1.36,.19,.076,cyan_lamp,18)
        g.star(q-Y*4.21+Z*1.66,-Y,X,5,1.11,.58,ivory)
        g.cable([a*5.39+Z*15.3,a*12.5+Z*14.19,a*17.19+Z*10.86,q+Z*6.],.576,amber,9)
        for i in range(4):
            q=a*(4.39+2.36*i)-Y*2.53+Z*(13.43-1.11*i)
            g.box(q,a*.97-Z*.46,a*.271+Z*.61,Y*.49,ivory)
    g.finish("HaulPortal",1)


def model():
    woods()
    foundry()
    crossing()


def stack_location(s,env,plant,q,base,r,side,spin):
    # Base of the steel skirt may be buried, the service deck must stay clear.
    for offset in (0.,14.,-10.,29.,47.,65.):
        x=q+side*offset
        level=env.ledge(x)
        if level is None:continue
        pos=level[0].copy()
        pos[1]=max(base,pos[1]+4.3*r)
        if pos[1]-base>45. or pos[1]-s.floor(pos)>81.*r:continue
        if s.distance(pos)<20.+5.*r:continue
        if plant.blocked(pos,-4.*r,28.*r,9.2*r) or env.blocked(pos,-4.*r,28.*r,9.2*r):continue
        if s.put("FlueStack",pos,spin,r,radius=11.*r):return


def place(s):
    volcanic=s.key=="om2"
    for parent,part in [("Adit","AditWinch"),("Refinery","FurnaceSeal"),
                        ("Lampion","LanternLine"),("QuarryPortal","HaulPortal")]:
        for m in s.anchors(parent):s.attach(part,m)
    peaks="Karst Basalt Crag Butte Stack Ridge Tor"
    if not volcanic:peaks+=" Limestone TwinBluff BlueDivide SlateBridge FlueRidge FumeArch"
    env=Habitat(s,peaks)
    plant=Habitat(s,"Adit Refinery Cataract BeamColumn Condenser Radiator Retort Fractionator Furnace "
                    "Smelter LavaJet Crane KilnArc Bore Sepulchre Sluice QuarryCrane Throat Trestle "
                    "Lattice QuarryPortal Crucible")
    rng=s.rng
    # Keep deposits of metal work local to the furnaces in the original.
    # A very long pylon sinks through both terrain resolutions.
    for d in range(14,int(s.length),52):
        p,m,w=s.at(d)
        if volcanic:
            if min(np.linalg.norm(p-q[3]) for k in ["Adit","Throat","KilnArc","Furnace","Smelter"]
                    for q in s.anchors(k))>157.:continue
        elif not (d<601 or d>s.length-666.):continue
        for side in (-1,1):
            q=p+side*m[0]*(w+rng.uniform(21.,43.))
            top=s.floor(q)
            if top>p[1]+4.:continue
            base=max(p[1]-17.,top+.67)+rng.uniform(-1.7,10.)
            r=rng.uniform(.77,1.52)
            if base-top>81.*r:continue
            stack_location(s,env,plant,q,base,r,side*unit(m[0]*[1.,0.,1.]),rng.random()*tau)
    for q,n,kind,p,m,w,d in env.verge(7.31,7.,107.):
        if q[1]<s.water-1. or abs(q[1]-p[1])>145.:continue
        spin=rng.uniform(-pi,pi)
        dist=s.distance(q)
        if dist<12.5:continue
        r=rng.uniform(.72,1.54)
        hot=volcanic and (q[1]<-24. or abs(q[0]-444.)+abs(q[2]+175.)*.37<96. or
                       abs(q[0]+4.)+abs(q[2]-467.)<97.)
        if hot:
            if n[1]>.73 and rng.random()<.32:
                s.put("SlagPool",q-UP*.71,env.incline(n,spin,.5),r,radius=6.01*r)
            elif n[1]>.33:
                s.put("BasaltOrgan",q-UP*1.53,env.incline(n,spin,.36),r,radius=8.1*r)
            continue
        if n[1]<.3:continue
        if rng.random()<(.48 if volcanic else .22):
            s.put("BasaltOrgan" if volcanic else "ChalkLedge",q-UP*1.63,
                  env.incline(n,spin,.71),r*(1.28 if dist>56. else .71),radius=6.41*r)
        elif n[1]>.58 and (not volcanic or rng.random()<.57):
            if dist>29. and rng.random()>.34:
                maple=not volcanic and (abs(d-1940.)<411. or abs(d-1093.)<129.) and rng.random()<.34
                scale=r*(1.28 if dist>58. else .96)
                if plant.blocked(q-UP*.27,3.*scale,17.*scale,6.*scale):continue
                s.put("RedMaple" if maple else "StonePine",q-UP*.27,
                      env.incline(n,spin,.21),scale,5.67*scale)
            else:
                if plant.blocked(q-UP*.86*r,.5*r,4.*r,3.*r):continue
                s.put("CloudShrub",q-UP*.86*r,env.incline(n,spin,.84),r,4.52*r)
    # Smaller plantings fill the changes of gradient next to the guard.
    for q,n,kind,p,m,w,d in env.verge(8.43,3.8,29.3):
        if n[1]<.52 or q[1]<s.water+.63 or (volcanic and q[1]<-9.) or abs(p[1]-q[1])>29.:continue
        for i in range(2):
            r=rng.uniform(.68,1.48)
            t=rng.random()*tau
            if i:
                near=env.ledge(q+angle(t)[0]*4.)
                if not near:continue
                q,n,_=near
                if n[1]<.58:continue
            s.put("SilverReeds",q-UP*.26,env.incline(n,t,.67),r,1.49*r)
