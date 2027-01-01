"""Buildings of the two rainforest circuits. Local Z is the vertical."""
from worlds import (Model,v,X,Y,Z,O,az,rotate2,tau,pi,sin,cos,steel,white,black,
                    silver,pearl,bronze,gold,led,amber,cyan,lime,orange,marble,
                    cobalt,jade,carbon,teal,window,timber,holo,royal)
import math


def prism(g,points,axis,m):
    g.rings([[p+axis*k for p in points] for k in (-1,1)],m)


def leaf_logo(g,p,u,w,n,s):
    for k,j in [(-1,-1),(1,-1),(-2,0),(0,0),(2,0),(-1,1),(1,1)]:
        c=p+(k*u*.87+j*w*1.52)*s
        rays=[(-.83,-.88),(0.,1.17),(.83,-.88),(0.,-.35)]
        for t in (0,1):
            prism(g,[c+(u*x+w*y)*s for x,y in (rays[t],rays[t+1],rays[-1])],n*.079,lime)


def rampart():
    # A tall folded aluminium wall. The opening has five sides. Side
    # fins continue the machine's zigzag, visible above the canopy.
    g=Model()
    for k in (-1,1):
        for i in range(2):
            x=k*(71.*i+71.)
            g.taper(X*x,[(-171.,37.72,6.6),(-1.,35.27,6.33),(59.,32.,6.3),
                         (76.,16.8,5.4),(100.,.51,4.6)],bronze)
            for sign in (-1,1):
                u=Y*sign
                for j in range(2):
                    p=X*x+u*(6.73 if j else 5.41)
                    a=p-X*34.-Z*.79
                    b=p+X*34.-Z*.79
                    c=p+Z*(97.14 if j else 83.)
                    if j==0:
                        a+=X*2.+Z*16.43
                        b-=X*2.-Z*16.43
                    prism(g,[a,b,c],Y*.283,steel if not j else pearl)
                    g.beam(a,c,.71,silver,Y,.44)
                    g.beam(b,c,.71,silver,Y,.44)
                    g.beam(a,b,.78,bronze,Y,.49)
                    if j==1:
                        for h in (.18,.39,.61,.79):
                            l=a.lerp(c,h)+u*.346
                            r=b.lerp(c,h)+u*.346
                            g.beam(l,r,.173,bronze,Y,.091)
                        for s in (-1,1):
                            v1=a if s<0 else b
                            start=v1+u*.481
                            g.beam(start.lerp(c,.07),start.lerp(c,.83),.233,led,Y,.146)
                p=X*x+u*7.52+Z*31.09
                prism(g,[p-X*13.,p+X*13.,p+Z*23.],Y*.18,black)
                prism(g,[p-X*11.+Z*.87,p+X*11.+Z*.87,p+Z*21.6],Y*.289,silver)
        g.taper(X*k*25.,[(-172.,10.44,6.16),(.0,10.43,6.16),(26.,8.59,6.16),
                        (58.,6.56,6.05)],marble)
        g.box(v(k*16.,0.,12.),X*1.06,Y*6.37,Z*14.1,steel)
    for sign in (-1,1):
        face=Y*sign
        top=Z*98.+face*6.21
        nose=Z*47.+face*6.21
        for k in (-1,1):
            corner=X*k*35.+face*6.21+Z*19.
            prism(g,[top,corner,nose],Y*.37,pearl)
            g.beam(corner+face*.18,top+face*.18,.67,silver,Y,.62)
            g.beam(corner,nose,.87,steel,Y,.812)
            g.beam(corner+face*.78,nose+face*.78,.29,led,Y,.14)
            start=X*k*15.+Z*21.4+face*6.75
            for j in range(6):
                p=start+X*k*2.88*j+Z*(2.47*j)
                g.beam(p,p+Z*8.46,.17,gold,Y,.07)
            for j in range(9):
                p=v(k*17.73,sign*6.46,2.+j*2.75)
                g.box(p,X*1.16,Y*.53,Z*.95,black)
                g.box(p+face*.56,X*.91,Y*.17,Z*.36,cyan if j%3==0 else silver)
        leaf_logo(g,face*6.88+Z*63.,X,Z,Y,3.54)
    # The upper crown spans the opening. The lower soffit sits well
    # above a short flight on either side of the main split.
    g.taper(Z*45.62,[(.0,28.,6.16),(3.,25.1,6.16),(47.,2.61,6.16)],pearl)
    g.box(Z*46.,X*27.,Y*5.96,Z*.49,led)
    g.obj("ChevronWall")


def lookout():
    # Slender observation towers. The final drum is glazed on all sides.
    g=Model()
    g.lathe(O,[(-174.,10.65),(-36.,9.2),(-7.,9.42),(-1.,11.67),(7.,10.87),
               (16.,12.32),(22.,14.86),(32.,14.38),(36.,12.84),
               (42.,14.3),(48.,15.08),(51.,13.27),(54.,8.41),(56.,.28)],pearl,32)
    for z,r,h in [(-4.,11.77,.68),(.1,11.86,.39),(11.3,12.41,.71),
                  (19.87,14.61,.78),(32.,14.8,.51),(40.1,15.46,.86),(48.,15.48,.67)]:
        g.ring(Z*z,r,.45,bronze,h,32)
        g.ring(Z*z,r+.45,.143,silver,h*.56,32)
        if z>10.:g.ring(Z*(z+h),r,.21,led,.109,32)
    for j in range(20):
        u,w=rotate2(j*pi/10)
        g.box(u*13.+Z*24.16,u*2.25,w*2.22,Z*3.25,steel)
        g.box(u*15.42+Z*24.24,u*.21,w*1.83,Z*2.82,window)
        g.box(u*15.61+Z*24.31,u*.056,w*.178,Z*2.86,bronze)
        g.box(u*15.68+Z*26.8,u*.064,w*1.84,Z*.184,led)
        g.box(u*14.66+Z*44.23,u*.52,w*2.12,Z*2.86,window if j%5 else steel)
        g.box(u*15.24+Z*44.22,u*.071,w*1.84,Z*1.91,teal if j%5 else cyan)
        g.beam(u*10.67-Z*15.48,u*13.72+Z*19.56,.636,silver,w,.54)
        g.beam(u*10.67-Z*10.42,u*14.51+Z*20.17,.264,gold,w,.239)
        g.beam(u*11.52+Z*.19,u*14.82+Z*19.55+w*4.74,.34,steel,w,.34)
    g.obj("CanopyTower")


def fins():
    """Overlapping drums and inclined relay leaves, outboard of the landing."""
    g=Model()
    for i in range(-2,3):
        p=Y*(i*39.4)+X*(2.54*abs(i))
        h=-.71*abs(i)
        g.lathe(p,[(-166.,16.42),(-41.,17.42),(-21.,17.81),(-9.,23.12),(2.,25.39),
                    (7.,25.61),(11.,23.63),(22.+h,24.38),(26.+h,22.94),
                    (31.+h,21.88),(34.+h,20.06),(38.+h,14.42),(41.+h,4.61)],pearl,32)
        for z,r,m in [(-10.,23.85,silver),(6.,25.78,steel),(13.+h,24.53,bronze),
                      (22.+h,24.76,black),(27.+h,23.42,bronze)]:
            g.ring(p+Z*z,r,.61,m,.76,32)
            g.ring(p+Z*(z+.61),r+.51,.22,led if z==6. else silver,.23,32)
        for j in range(8):
            n,u=rotate2(pi*j/4)
            g.box(p+Z*(17.91+h)+n*24.6,u*4.11,n*.74,Z*3.51,steel)
            for k in range(-2,3):
                g.box(p+Z*(17.91+h)+n*25.39+u*(k*1.49),u*.548,n*.12,Z*2.96,window)
            g.box(p+Z*(14.47+h)+n*25.51,u*3.99,n*.12,Z*.16,led)
            g.beam(p-Z*9.1+n*23.41,p+Z*5.83+n*25.81,.61,steel,u,.61)
        if i%2==0:
            g.ellipsoid(p+Z*(27.57+h),(22.91,22.91,15.69),silver,32,12)
            g.ring(p+Z*(33.46+h),21.92,.427,black,.391,32)
    # Profile 55 degrees. The lower edge meets the curved roofs.
    for i in (-1,1):
        base=X*10.7+Y*i*41.23+Z*35.2
        up=X*.557+Z*.83
        out=Z*.557-X*.83
        for sign in (-1,1):
            p=base+up*37.58+Y*sign*31.96
            g.box(p,Y*3.65,up*42.91,out*3.04,bronze)
            for t in range(-6,7):
                a=p+Y*sign*3.77+up*(6.64*t)
                g.box(a,Y*.31,up*2.93,out*2.88,steel)
                g.beam(a+out*2.61-up*2.86,a-out*2.61+up*2.86,.25,silver,Y,.147)
                g.beam(a-out*2.61-up*2.86,a+out*2.61+up*2.86,.25,silver,Y,.147)
        p=base+up*37.58
        g.box(p,Y*29.84,up*42.62,out*2.39,steel)
        g.box(p+out*2.53,Y*29.13,up*41.81,out*.66,pearl)
        for h in (-39.,39.):
            g.box(p+out*3.31+up*h,Y*27.15,up*.723,out*.27,led)
        for k in (-1,1):
            g.box(p+out*3.25+Y*k*27.43,Y*.33,up*38.11,out*.14,gold)
        if i==-1:
            leaf_logo(g,p+out*3.41,Y,up,out,7.63)
            for h in (-25.,-21.,23.,27.):
                g.box(p+out*3.34+up*h,Y*18.,up*.537,out*.12,steel)
        else:
            g.box(p+out*3.26,Y*26.27,up*37.5,out*.11,cobalt)
            for j in range(5):
                c=p+up*(j*12.41-25.)+out*3.47
                for k in (-1,1):
                    g.beam(c+up*3.1,c+Y*k*20.-up*3.1,2.4,white if j!=2 else cyan,out,.17)
    g.obj('SkyFin')

def decks():
    # Paired antigravity pods on the blue-lit landing piers. The middle of
    # the upper one is very thin to leave the full tunnel height underneath.
    g=Model()
    g.rounded(-Z*1.04,19.,11.37,.64,2.13,steel)
    for k in (-1,1):
        p=X*k*18.28
        for sign in (-1,1):
            side=Y*sign
            g.beam(p*.51+side*11.37-Z*.82,p+side*11.37-Z*.84,.44,cyan,Z,.29)
            g.beam(p*.68+side*11.37-Z*.21,p+side*11.37-Z*.23,.188,silver,Z,.23)
        g.lathe(p,[(-4.1,3.8),(-3.76,5.1),(-1.81,5.45),(-1.,7.1),(2.,7.34),(4.1,5.3)],steel,18)
        g.rounded(p+X*k*2.+Z*1.21,7.36,11.42,1.9,4.2,pearl)
        for z,r,m in [(-3.77,4.21,cyan),(-3.22,5.22,royal),(-2.87,5.27,led),
                      (-2.45,5.39,cyan),(-1.96,5.68,royal),(-1.41,6.32,silver)]:
            g.ring(p+Z*z,r,.29,m,.222,24)
        g.lathe(p,[(-4.61,.71),(-4.13,4.1),(-3.79,4.64)],cyan,24)
        g.rounded(p+Z*2.88,5.87,9.43,1.63,2.6,bronze)
        g.rounded(p+Z*4.05,5.81,9.73,.86,2.46,pearl)
        g.rounded(p+Z*5.12,3.41,6.78,.347,1.46,black)
        for i in range(-4,5):
            g.box(p+Z*5.531+Y*1.24*i,X*2.78,Y*.369,Z*.12,cyan if i==0 else silver)
        g.box(p-X*k*5.84+Z*2.26,X*.144,Y*7.12,Z*1.43,cobalt)
        for i in range(-2,3):
            a=p-X*k*6.01+Y*2.63*i+Z*2.41
            for sign in (-1,1):
                g.beam(a+Y*.64,a-Y*.69+Z*.83*sign,.211,cyan,X,.059)
    g.obj("HoverDeck")
    # Arch carrying the centre of the upper road above the lower one.
    g=Model()
    for k in (-1,1):
        g.taper(X*k*16.72,[(-131.,2.8,1.31),(-12.,2.81,2.8),(.2,2.63,3.27),
            (7.,3.45,4.21),(11.,3.09,4.51),(13.,2.7,4.72)],steel)
        g.beam(X*k*16.89+Z*9.2,X*k*8.15+Z*14.14,2.112,steel,Y,4.27)
        for i in (-1,1):
            p=X*k*16.84+Y*i*4.32
            g.beam(p+Z*9.13,p-X*k*8.6+Z*14.01,.31,bronze,Y,.42)
            g.beam(p+Z*8.13,p-X*k*8.8+Z*13.23,.146,led,Y,.113)
            for j in range(4):
                g.box(p+Z*(7.3-j*2.69)-Y*i*(.52+.31*j),X*2.39,Y*.41,Z*.13,silver)
    g.box(Z*14.37,X*11.61,Y*4.77,Z*1.13,steel)
    for j in range(-7,8):
        g.box(X*j*1.41+Z*13.17,X*.39,Y*4.17,Z*.11,bronze if j%3 else led)
    g.obj("Underbrace")
    # Acute swept plates beside the loop.
    g=Model()
    for k in (-1,1):
        a=k*X
        p=a*13.48
        tip=p+Y*8.7+Z*9.6-a*2.06
        for side in (-1,1):
            edge=p+side*Y*14.36-Z*1.67
            q=edge+a*12.7-Z*1.74
            prism(g,[edge,q,tip],a*.78,pearl)
            g.beam(edge,tip,.51,silver,X,.76)
            g.beam(q,tip,.47,steel,X,.88)
            g.beam(q,edge,.49,bronze,X,.86)
            g.beam(edge+a*.52,tip+a*.52,.24,led,X,.37)
        g.box(p+a*5.53-Z*2.69,a*6.46,Y*14.35,Z*1.69,steel)
        # Slanted inner face, a triangular cut with seven leaf prints.
        p0=p-Y*14.36-Z*2.1
        p1=p+Y*14.36-Z*2.1
        prism(g,[p0,p1,tip],a*.73,pearl)
        g.beam(p0-a*.289,tip-a*.289,.67,silver,X,.61)
        g.beam(p0-a*.98+Z*.1,tip-a*.98+Z*.1,.248,led,X,.083)
        leaf_logo(g,p-a*2.23+Y*4.+Z*2.1,Y,Z,X,.911)
    g.obj("WingSign")


def cutting():
    # A two-sided trench at the start. Main wall rakes outward, above
    # waist-height metal cladding and an inset run of narrow shadow ribs.
    g=Model()
    for k in (-1,1):
        a=X*k
        for i in range(-4,5):
            p=a*28.5+Y*(i*19.86-11.)
            radius=9.94
            h=25.-abs(i-1)*1.46+4.4*cos(i*1.94)
            rows=[]
            for x,z in [(0.,-79.),(0.,-.5),(-1.,6.41),(-1.,9.26),(3.1,h-2.),(4.6,h)]:
                rows.append([p+a*(x+dx)+Y*dy*radius+Z*z for dx,dy in [(0.,-1.),(4.1,-1.),(4.1,1.),(0.,1.)]])
            g.rings(rows,bronze)
            for j in range(10):
                height=j*.974-.292
                q=p-a*(.12+min(j,6)*.168)+Z*height
                g.box(q,a*.189,Y*(radius-.08),Z*.453,pearl if j<9 else silver)
                g.box(q-a*.19-Z*.352,a*.085,Y*(radius-.09),Z*.066,steel)
            q=p-X*k+Z*9.41
            axis=a*4.2+Z*(h-11.31)
            normal=axis.normalized().cross(Y)*k
            g.box(q+axis*.5,axis*.5,Y*(radius-.12),normal*.37,pearl if i%3 else silver)
            g.box(q+axis*.11+normal*.447,axis*.084,Y*(radius-.24),normal*.31,steel)
            g.box(q+axis*.65+normal*.405,axis*.014,Y*(radius-.14),normal*.12,bronze)
            g.beam(q+axis+Y*radius,q+axis-Y*radius,.63,steel,normal,.659)
            g.beam(q+axis+Y*radius+normal*.69,q+axis-Y*radius+normal*.69,.103,led,normal,.131)
            g.beam(q+Y*radius,q+axis+Y*radius,.26,steel,normal,.827)
    g.obj("BasinWall")


def build():
    rampart()
    lookout()
    fins()
    decks()
    cutting()
    airships()
    gate()
    strangler_gate()
    skybridge()
    from karst import rainforest
    rainforest()

def airships():
    # Blue and white spectator dirigible, nose along the course. Each
    # longitudinal gore has its own colour, normal and a double seam.
    g=Model()
    rows=[(-67.,1.24),(-61.,4.7),(-52.,8.17),(-46.,10.12),(-33.,13.78),(-19.,16.8),
          (-6.,18.1),(8.,18.65),(22.,18.27),(32.,16.68),(43.,13.6),
          (51.,10.31),(55.,7.14),(57.,4.17),(57.71,.41)]
    for j in range(32):
        def spoke(u):
            a=u*pi/16.
            return X*cos(a)+Z*sin(a)*.936
        points=[Y*s+spoke(j)*r for s,r in rows]
        m=pearl if 2<j<14 or 17<j<30 else (cobalt if j in (0,1,14,15,16,31) else teal)
        start=len(g.vertices)
        for s,r in rows:
            g.vertices.extend([Y*s+spoke(j+t*.5)*r*(.999+.004*(t==1)) for t in (0,1,2)])
        for k in range(len(rows)-1):
            for i in range(2):
                o=start+k*3+i
                g.face([o,o+3,o+4,o+1],m)
        if j%2==0:g.cable(points,.047,silver,5)
    for k in (3,7,10):
        s,r=rows[k]
        g.hoop(Y*s,X,Z*.936,r,.184,.198,gold,48)
    for j in range(4):
        u,w=(X,Z) if j%2==0 else (Z,X)
        if j>=2:u=-u
        tip=-Y*65.+u*22.2
        a=-Y*63.+u*2.
        b=-Y*35.+u*10.
        c=tip+Y*11.83
        prism(g,[a,b,c,tip],w*.53,pearl if j%2 else cobalt)
        g.beam(c,b,.44,gold,w,.56)
        g.beam(tip,c,.46,steel,w,.52)
        g.ellipsoid(tip,(.71,.71,.71),amber)
        for k in (-1,1):
            side=w*k
            g.beam(tip+side*.56-u*4.,c+side*.56-u*4.+Y*6.4,.94,royal,w,.081)
    g.rounded(Y*11.-Z*17.53,4.14,12.41,1.98,2.77,steel)
    g.rounded(Y*12.-Z*19.12,3.54,10.96,1.17,2.27,window)
    g.rounded(Y*12.-Z*20.36,3.34,10.47,.38,2.41,pearl)
    g.ellipsoid(-Z*20.6+Y*18.,(1.47,1.27,1.39),steel)
    g.ellipsoid(-Z*21.6+Y*18.,(.86,.86,.75),cyan)
    for k in (-1,1):
        for j in range(7):
            g.box(X*k*3.55+Y*(j*2.7+4.)-Z*19.56,X*.12,Y*.11,Z*.89,bronze)
        for t in (-15.,17.):
            p=X*k*12.47+Y*t-Z*15.42
            g.beam(p,p-X*k*5.+Z*5.,.53,bronze)
            g.disc(p,Y,2.6,4.85,pearl,24)
            g.hoop(p-Y*2.46,X,Z,2.47,.39,.29,gold,32)
            g.hoop(p-Y*2.78,X,Z,2.36,.16,.12,led,32)
            g.disc(p-Y*2.54,Y,2.13,.37,steel,24)
            g.disc(p-Y*2.83,Y,.693,.64,cyan,24)
    g.obj("Airship",[pearl,cobalt,teal])
    # Each floating screen is self-contained and held aloft by a pair
    # of little turbine nacelles. Use the same animated team art as the city.
    from aerodrome import panel,finish
    g=Model()
    panel(g,O,16.76,16.91)
    for k in (-1,1):
        a=X*k
        for sign in (-1,1):
            tip=a*12.83+Y*4.22+Z*sign*6.38
            g.beam(a*8.+Z*sign*7.18,tip,.61,steel)
            g.beam(a*8.+Z*sign*6.11,tip-Z*sign,.28,cyan)
            g.lathe(tip,[(-2.87,.59),(-2.29,1.41),(-1.39,1.84),(1.3,1.98),
                          (1.84,1.39),(2.11,.42)],royal,18)
            g.ring(tip-Z*1.43,1.87,.13,cyan,.19,18)
            g.ring(tip+Z*1.05,1.97,.138,led,.19,18)
        g.beam(a*12.71+Y*4.32-Z*6.47,a*12.71+Y*4.32+Z*6.47,.64,silver)
        for j in range(5):g.box(a*11.7+Y*4.09+Z*(j*1.41-2.86),X*.86,Y*.42,Z*.36,cyan)
    finish(g,"SkyAd")

def gate():
    g=Model()
    for k in (-1,1):
        a=k*X
        for sign in (-1,1):
            d=Y*sign
            p=a*15.25
            b=p+Z*9.41
            c=Z*20.8
            for j in range(5):
                step=1.36*j
                mat=marble if j else royal
                u=a*step+d*1.78
                v1=u+Z*step*.463
                v2=d*1.78+Z*step*1.14
                g.beam(p+u-Z*5.19,b+v1,.69,mat,Y,1.9)
                g.beam(b+v1,c+v2,.79,mat,Y,1.91)
                if j==0 or j==4:
                    g.beam(p+u+d*1.958,b+v1+d*1.958,.097,cyan,Y,.08)
                    g.beam(b+v1+d*1.958,c+v2+d*1.958,.095,cyan,Y,.08)
            for i in range(4):
                s=p+d*3.64+Z*(i*2.7+.55)
                g.box(s+a*2.79,a*2.94,d*.216,Z*.107,silver)
                g.box(s+a*.26,a*.61,d*.351,Z*.27,amber)
            foot=Z*19.04+a*2.42+d*3.76
            g.beam(foot,foot-a*2.42+Z*1.67,.42,led,Y,.51)
    g.obj("ShalePort")

def strangler_gate():
    # The low root crosses at a shallow angle. Its two buttresses bend
    # around the rails, leaving a broad, flat portion over the race.
    from worlds import bark
    import figwood
    g=figwood.Grove(seed=951)
    row=[(-27.,.5,-59.,6.1),(-23.,.1,-13.,5.64),(-19.,-2.,-3.,5.42),
         (-17.,-2.6,1.,4.46),(-14.55,-3.,5.84,3.8),(-11.,-2.37,7.53,2.77),
         (-7.15,-1.7,8.24,2.47),(-3.8,-1.,8.42,2.396),(.6,-.42,8.15,2.54),
         (5.,.19,7.94,2.65),(8.,.61,7.86,2.47),(11.,1.4,7.43,2.53),
         (14.41,2.,5.98,3.51),(18.,2.14,1.52,4.27),(20.,1.,-2.,5.53),
         (24.,-.07,-15.,7.53),(31.,-.7,-64.,7.98)]
    path=[v(x,y,z) for x,y,z,r in row]
    radii=[k[-1] for k in row]
    g.root(path,radii,bark,22)
    for i in range(13):
        fibre=[];width=[]
        for j,c in enumerate(path):
            d=(path[min(j+1,len(path)-1)]-path[max(0,j-1)]).normalized()
            a=d.cross(Y).normalized()
            b=d.cross(a)
            theta=j*.23+i*.497+.21*sin(j*.64+.37*i)
            fibre.append(c+(a*cos(theta)+b*sin(theta))*(radii[j]*.93))
            width.append(radii[j]*(.156+.07*sin(j*.42+i*.47)))
        g.root(fibre,width,bark,9)
    for sign in (-1,1):
        p=X*sign*18.
        for j in range(3):
            a=p+Y*(1.71*j+sign*.7)
            g.root([a-Z*26.,a-Z*4.,a+Y*(4.+j),a+Y*(7.+j)+X*(1.+j)*sign-Z*.9,
                     a+Y*(10.+2.*j)+X*3.*sign-Z*7.,a+Y*(12.+j)*1.3-Z*27.],
                     [2.4,2.2,1.83,1.42,.84,.417],bark,9)
    figwood.crown_bridge(g,path,radii,True)
    g.obj('RootArch')


def skybridge():
    # Blue glass underside and light ribs above the underpass at the
    # first crossing in Wildwood. The upper surface carries a ramp.
    g=Model()
    g.rounded(-Z*1.41,17.92,44.31,.87,6.21,steel)
    for k in (-1,1):
        a=k*X
        g.box(a*13.47-Z*2.33,X*3.47,Y*37.31,Z*.114,pearl)
        for t in range(12):
            p=a*5.07+Y*(t-5.5)*7.19
            g.box(p-Z*2.32,X*4.85,Y*3.47,Z*.157,cobalt if t%2 else royal)
            g.box(p+a*5.17-Z*2.61,X*.141,Y*3.46,Z*.07,led)
            g.box(p-a*4.5-Z*2.567,X*.087,Y*3.46,Z*.067,silver)
            g.box(p+a*10.67-Z*2.56,X*.47,Y*2.56,Z*.12,window)
            for i in (-1,1):
                g.beam(p+a*8.01-Z*2.48,p+a*6.86+Y*1.27*i-Z*2.48,.33,lime,Z,.116)
        for s in (-1,1):
            p=a*16.36+Y*s*33.26
            g.rounded(p-Z*1.38,4.43,9.95,3.03,1.83,silver)
            g.box(p+a*4.43-Z*1.3,X*.38,Y*8.17,Z*2.7,marble)
            leaf_logo(g,p+a*4.89-Z*1.16,Y,Z,X,.73)
            # The roads cross diagonally. Use the opposing pair of
            # corner pylons only, spanning the lower curve in between.
            if k*s<0:continue
            g.beam(p+a*2.78-Z*3.14,p+a*13.1-Z*14.1,2.16,steel,Y,2.57)
            g.beam(p+a*3.76-Z*2.17,p+a*13.84-Z*13.03,.47,white,Y,2.84)
            g.beam(p+a*3.47-Z*2.39,p+a*13.1-Z*13.9,.26,cyan,Y,2.99)
            g.lathe(p+a*13.1,[(-98.,3.72),(-21.,3.28),(-15.,4.62),(-12.,4.86)],pearl,14)
            g.ring(p+a*13.1-Z*14.,4.8,.26,led,.34,18)
    for j in range(-2,3):
        q=Y*15.3*j-Z*2.87
        g.box(q,X*17.64,Y*.93,Z*.42,steel)
        g.box(q-Z*.43,X*16.96,Y*.76,Z*.11,window)
        for i in range(-13,14):
            g.box(q+X*1.26*i-Z*.59,X*.584,Y*.53,Z*.084,led)
    g.obj("Bowspan")
