"""Volcanic quarry. Gantries, cargo nets, warning projections and casting bays."""
from worlds import (Model, v, X, Y, Z, O, az, rotate2, pi, tau, sin, cos, black,
                    steel, white, pearl, silver, bronze, cyan, led, amber, red,
                    cobalt, carbon, window, marble, royal, holo, sun, orange,
                    gold, ash, granite, soil, rock)
from math import sqrt


def foundry():
    # The origin is the timing line, +Y points down the straight.
    g=Model()
    low,high=-88.,48.
    mid=Y*((low+high)*.5)
    half=(high-low)*.5
    rim=[(-23.3,-5.),(-23.3,9.),(-14.6,18.42),(-10.,20.),
         (10.,20.),(14.6,18.42),(23.3,9.),(23.3,-5.)]
    for j in range(len(rim)-1):
        a,b=[X*x+Z*z for x,z in rim[j:j+2]]
        c=(a+b)*.5
        d=(b-a)*.5
        out=Y.cross(d).normalized()
        g.box(mid+c-out*.46,d*1.022,Y*half,out*.499,carbon)
        for i in range(17):
            offset=Y*(low+(i+.5)*8)
            g.box(offset+c,d*.993,Y*3.952,out*.136,steel if j not in (2,4) else black)
            g.box(offset+c+out*.143,d*.916,Y*3.81,out*.064,pearl if j in (0,1,5,6) else silver)
            if j in (2,4):
                g.box(offset+c+out*.219,d*.117,Y*3.49,out*.072,led)
            if j in (1,5):
                for e in (-.81,.81):
                    g.box(offset+c+d*e+out*.21,d*.031,Y*2.83,out*.071,steel)
    for k in (-1,1):
        g.box(mid+X*k*17.53-Z*2.61,X*6.11,Y*half,Z*2.72,black)
        g.box(mid+X*k*17.14+Z*.13,X*5.81,Y*half,Z*.41,silver)
        g.box(mid+X*k*18.2+Z*1.1,X*3.85,Y*half,Z*.66,steel)
        g.box(mid+X*k*14.19+Z*1.18,X*.23,Y*half,Z*.19,cyan)
        for i in range(17):
            pos=v(k*12.67,low+(i+.5)*8,.63)
            g.box(pos,X*.78,Y*3.06,Z*.12,carbon)
            for s in range(-4,5):
                g.box(pos+Y*s*.607+Z*.13,X*.71,Y*.15,Z*.051,silver)
        for y in (low,high):
            g.block(v(k*18.6,y,4.78),(9.05,1.52,12.41),black)
            g.block(v(k*15.3,y,4.81),(1.2,1.61,11.63),pearl)
            g.beam(v(k*18.9,y,9.),v(k*11.87,y,17.),3.77,silver,Y,2.1)
    # Pier pairs pick up the undersides of both galleries. The apron and
    # the segmented access hatch stay visible from the bend at the dragon.
    g.box(mid-Z*3.89,X*23.89,Y*half,Z*2.35,steel)
    for n in range(5):
        y=low+3.1+(high-low-6.2)*n/4.
        g.box(Y*y-Z*5.47,X*24.16,Y*1.94,Z*1.86,black)
        for k in (-1,1):
            p=v(k*18.6,y,-5.27)
            g.rounded(p-Z*67.32,3.98,3.41,67.,.89,steel)
            g.rounded(p-Z*4.,4.47,3.98,2.1,.69,silver)
            g.rounded(p-Z*4.,4.51,4.01,.71,.71,orange)
    for end,sign in [(low,-1),(high,1)]:
        for j in range(len(rim)-1):
            a,b=[X*x+Z*z for x,z in rim[j:j+2]]
            c=Y*(end+sign*1.06)+(a+b)*.5
            d=(b-a)*.5
            inward=Y.cross(d).normalized()
            g.box(c+inward*.69,d*1.14,Y*1.15,inward*1.31,steel)
            g.box(c+inward*1.84,d*1.04,Y*1.27,inward*.19,orange)
            g.box(c+inward*2.19,d*1.06,Y*1.18,inward*.13,led)
            g.box(c+inward*.24+Y*sign*1.15,d*1.048,Y*.16,inward*.71,silver)
            for k in (-1,1):
                g.disc(c+inward*.29+Y*sign*1.44+d*k*.81,Y,.221,.24,black,8)
        for k in (-1,1):
            p=v(k*18.3,end+sign*2.47,5.32)
            g.rounded(p,3.07,.614,6.41,.56,carbon)
            g.rounded(p+Y*sign*.61,2.42,.19,5.52,.17,orange)
            for i in range(-4,5):
                q=p+Y*sign*.92+Z*(i*1.081)
                g.box(q,X*1.99,Y*.19,Z*.32,steel)
                g.box(q+Y*sign*.197,X*1.84,Y*.08,Z*.094,amber if i%2 else black)
    g.obj("Smelter")
    g=Model()
    path=[v(x,0,z) for x,z in [(-18.,.92),(-18.,10.4),(-15.3,13.4),(-10.,15.2),
                                (10.,15.2),(15.3,13.4),(18.,10.4),(18.,.92)]]
    for a,b in zip(path,path[1:]):
        d=(b-a).normalized()
        g.tube(a-d*.11,b+d*.11,1.672,sun,16)
    for j,c in enumerate(path):
        d=(path[min(len(path)-1,j+1)]-path[max(0,j-1)]).normalized()
        g.disc(c,d,2.21,3.54,pearl,16)
        for side in (-1,1):
            g.disc(c+d*1.57*side,d,2.38,.26,steel,16)
            g.disc(c+d*1.764*side,d,2.204,.15,silver,16)
            g.disc(c+d*1.848*side,d,1.855,.126,bronze,16)
            g.disc(c+d*1.94*side,d,1.743,.112,amber,16)
        if j in (1,2,3,4,5,6):
            g.disc(c-Y*2.16,-Y,.59,.56,carbon,12)
            g.disc(c-Y*2.46,-Y,.354,.1,led,12)
    g.obj("KilnArc")


def warning():
    # The warning casts hollow eyes by recessing the front surface.
    g=Model()
    for sign in (-1,1):
        p=v(8.17*sign,.44,3.56)
        q=v(-8.17*sign,.44,-3.56)
        g.tube(q,p,.664,holo,12)
        for end in (p,q):
            for side in (-1,1):
                g.ellipsoid(end+v(side*.336,.0,-sign*side*.624),(.846,.861,.863),holo,10,6)
    rows=[]
    for z,rx,ry in [(-3.,2.21,1.73),(-2.31,3.24,2.32),(-1.3,3.68,2.87),
                    (0.,4.18,3.2),(1.42,4.53,3.48),(2.47,4.31,3.46),
                    (3.53,3.76,3.11),(4.57,2.41,2.09),(4.99,.79,.69)]:
        row=[]
        for i in range(42):
            a=tau*i/42
            x=rx*sin(a)
            y=-ry*cos(a)
            socket=(abs(x)-1.96)**2+(.53-z+.26*(abs(x)-1.96))**2
            if cos(a)>.31:y+=1.51*max(0.,1.-socket*.45)**1.81
            row.append(v(x,y,z))
        rows.append(row)
    g.rings(rows,holo)
    for k in (-1,1):
        g.ellipsoid(v(k*1.86,-2.61,.51),(1.21,.73,1.07),red,24,12)
        g.ellipsoid(v(k*3.28,-1.47,-1.63),(.72,.96,.78),holo,16,10)
        g.ellipsoid(v(k*.374,-2.65,-1.54),(.315,.41,.731),red,12,8)
    for j in range(-3,4):
        g.rounded(v(.64*j,-1.46-.092*(9.-j*j),-3.07+.086*j*j),.293,.49,.751,.092,holo)
        g.rounded(v(.628*j,-1.34-.078*(9.-j*j),-4.33+.068*j*j),.291,.42,.424,.13,holo)
    g.ellipsoid(v(0,-.8,-4.47),(2.34,1.67,.88),holo,22,10)
    g.obj("Skull",True)


def crane():
    """The hoist axis is the pivot. The mast stands 37 m off to one side."""
    g=Model()
    x=37.
    for a in (-1,1):
        for b in (-1,1):
            p=v(x+a*2.78,b*2.78,-113.)
            g.beam(p,p+Z*119.,.536,orange)
    for z in range(-108,1,7):
        for a in (-1,1):
            for side in (X,Y):
                p=v(x,0,z)+side*a*2.78
                t=Y if side==X else X
                g.beam(p-t*2.78,p+t*2.78,.339,steel)
                diag=1 if z%2 else -1
                g.beam(p+t*diag*2.78,p-t*diag*2.78+Z*7.,.268,
                       orange if z<-27 else pearl)
        if z in [-10,-31,-52]:
            g.rounded(v(x,0,z),3.7,3.66,1.4,.51,pearl)
            g.rounded(v(x,0,z),3.785,3.77,.385,.51,orange)
    g.disc(v(x,0,3.2),Z,4.97,1.12,steel,24)
    g.rounded(v(x,0,4.89),4.61,4.41,1.31,1.,white)
    for b in [-1,1]:
        g.block(v(x+1.6,b*4.447,4.79),(3.8,.21,1.54),cobalt)
    # The boom has two triangular truss webs with alternating bracing.
    for i in range(11):
        p=v(-2.5+i*4.81,0,.7)
        for side in (-1,1):
            q=p+Y*side*1.797
            g.beam(q,q+X*4.81,.281,steel)
            g.beam(q,p+Z*3.18,.182,pearl)
            g.beam(q,p+X*4.81+Z*3.18,.22,orange if i%2 else silver)
        g.beam(p+Z*3.18,p+X*4.81+Z*3.18,.39,steel)
        g.beam(p-Y*1.8,p+Y*1.8,.22,steel)
    g.rounded(v(47.,0.,.59),4.7,3.43,2.43,.68,steel)
    for k in (-1,1):
        g.block(v(47.,k*3.45,.59),(8.64,.13,4.13),orange)
        g.tube(v(x,k,5.23),v(x-2,k,12.2),.27,steel,8)
        g.tube(v(x-2,k,12.2),v(1.,k,3.93),.105,silver,8)
        g.disc(Y*(k*.94),Y,1.29,.37,steel,16)
        g.disc(Y*(k*1.16),Y,.71,.18,orange,16)
    g.block(v(x-2,0,12.2),(.79,2.59,.48),red)
    g.obj("QuarryCrane")
    g=Model()
    g.tube(Z*.27,Z*-7.61,.126,steel,8)
    g.disc(Z*-7.85,Z,.69,.76,orange,12)
    g.disc(Z*-8.17,Z,.83,.26,silver,12)
    rock_center=Z*-25.34
    rows=[]
    for j in range(14):
        a=pi*(j/13.-.5)*.972
        row=[]
        for i in range(21):
            t=tau*i/21.
            n=1.+.054*cos(t*4.+a*4.)+.127*sin(a*3.1+t*2.)+.062*cos(a*7.+t*7.)
            row.append(rock_center+az(t)*5.97*cos(a)*n+Z*6.66*sin(a)*n)
        rows.append(row)
    g.rings(rows,rock)
    # Braided diagonal ropes surround the load and attach to the hook.
    for k in range(23):
        for hand in [-1,1]:
            points=[]
            for j in range(26):
                t=j/25.
                angle=tau*k/23.+hand*t*1.786
                z=-8.24-24.65*t
                radius=(.341+11.89*t) if t<.469 else 7.23*sqrt(max(.001,1.-((z+25.37)/7.6)**2))
                points.append(Z*z+az(angle)*radius)
            g.cable(points,.087,bronze if hand>0 else steel,6)
    g.obj("QuarryNet")


def bulkhead():
    # Match the eight inner vertices generated along the road, widening out
    # to a shell cast into the bore. Keep the servicing lugs behind the lip.
    g=Model()
    def ring(x,z,y):
        return [v(x*sin(a),y,1.35+z*cos(a)) for a in (pi/8.+j*tau/8. for j in range(8))]
    for m,loops in [(steel,[(14.81,9.61,-2.14),(16.4,11.43,-2.63),(22.5,20.7,-.39),(24.,22.,3.)]),
                    (pearl,[(15.37,10.29,-2.43),(16.41,11.54,-2.68),(17.2,12.42,-2.412)]),
                    (cyan,[(14.83,9.65,-2.16),(15.1,9.93,-2.279)]),
                    (orange,[(18.,13.7,-2.14),(19.6,15.24,-1.69)]),
                    (silver,[(19.63,15.31,-1.68),(20.3,16.3,-1.44)])]:
        g.rings([ring(x,z,y) for x,z,y in loops],m,False)
    corners=ring(16.1,11.17,-2.654)
    for j in range(8):
        a,b=corners[j],corners[(j+1)%8]
        for k in range(5):
            p=a.lerp(b,k*.21+.08)
            g.disc(p,Y,.186,.126,black,8)
            g.disc(p-Y*.081,Y,.12,.068,silver,6)
    g.obj("QuarryPortal")


def heat_sink(name,r,lip,cap):
    """Umbrella cooling towers between the opposite wall rides."""
    g=Model()
    b=lip-6.
    h=cap-lip
    g.spin(O,X,Y,[(-154.,21.),(-22.,21.),(-17.,18.),(b-38.,10.4),
                  (b-24.,5.72),(b-16.,5.91),(b-7.,11.),(b,19.)],steel,24)
    for z,rad in [(-18.,21.41),(b-38.,11.),(b-22.,6.15),(b-7.,11.3),(b-2.,17.54)]:
        g.disc(Z*z,Z,rad,1.76,black,24)
        g.disc(Z*z,Z,rad+.27,.83,silver,24)
        g.disc(Z*(z+.61),Z,rad+.34,.23,cyan,24)
    g.spin(Z*b,X,Y,[(0.,17.),(1.,r*.65),(3.25,r*.87),(6.,r*.893)],cyan,32)
    g.disc(Z*(b+5.79),Z,r*.952,1.576,black,32)
    g.disc(Z*(b+6.46),Z,r*.965,.74,pearl,32)
    g.hoop(Z*(b+5.94),X,Y,r*.961,.22,.21,led,32)
    g.spin(Z*lip,X,Y,[(.86,r*.954),(h*.63,r*.41),(h-1.,r*.24),
                     (h,r*.19)],pearl,32)
    for i in range(16):
        a,bside=rotate2(tau*i/16.+pi/32)
        st=a*7.7+Z*(b-10.12)
        top=Z*(b+4.05)+a*(r*.986)
        g.beam(st,top,1.39,steel,Z,1.1)
        g.beam(top-Z*.13,top+Z*2.48,1.78,silver,a,1.78)
        g.beam(top+a*1.89,top+a*1.89+Z*2.56,.54,orange,a,.22)
        p=Z*(lip+h-1.42)+a*(r*.231)
        g.beam(p,top+Z*2.2,1.34,steel,Z,.76)
        g.beam(p+Z*.78,top+a*2.87+Z*2.6,.673,silver,Z,.51)
        if i%2==0:
            end=top+a*7.69-Z*4.74
            g.beam(top+Z*2.,end,.99,orange,a,1.72)
            g.beam(end-1.04*a,end-2.54*a,.56,led,a,.41)
            g.beam(a*10.56+Z*(b-38.),a*5.61+Z*(b-22.),.27,silver)
    for u,s,d,m in [(.946,.297,2.52,orange),(.999,.323,.87,steel),
                    (1.021,.285,.44,cyan),(1.056,.251,1.037,orange)]:
        g.disc(Z*(lip+h*u),Z,r*s,d,m,32)
    g.disc(Z*(cap+h*.061),Z,r*.171,1.271,black,32)
    g.hoop(Z*(cap+h*.067+.6),X,Y,r*.165,.52,.24,amber,32)
    g.obj(name)


def projector():
    # Physical hardware at the bores through the side walls. A second mesh
    # carries light only, so no support ever cuts across an airborne route.
    g=Model()
    rays=Model()
    for side in (-1,1):
        a=X*side
        o=a*41.+Z*24.
        axis=(-a*.941-Z*.339).normalized()
        cross=axis.cross(Y).normalized()
        for d in (-1,1):
            p=o+Y*(d*6.23)
            g.beam(p-a*3.47,p+a*16.76+Z*7.,.93,steel)
            g.beam(p+a*2.17,p+a*18.11-Z*1.4,.61,silver)
            g.beam(p+a*7.13,p,1.2,carbon)
            g.tube(o,p,.61,cyan,12)
        for j in range(5):
            p=o+cross*(j-2)*1.31
            g.disc(p,axis,1.61,4.63,steel,16)
            g.disc(p+axis*2.21,axis,1.77,.57,pearl,16)
            g.disc(p+axis*2.563,axis,1.45,.31,carbon,16)
            g.disc(p+axis*2.75,axis,1.21,.25,cyan,16)
            lens=p+axis*2.913
            g.disc(lens,axis,.45,.22,led,16)
            target=a*8.46+Z*13.4+Y*.51+cross*((j-2)*.708)
            rays.cable([lens,lens.lerp(target,.42),target],[.176,.126,.097],cyan,8)
            rays.cable([lens,lens.lerp(target,.42),target],[.647,.39,.255],holo,10)
            for k in range(1,4):
                rays.disc(lens.lerp(target,k*.25),axis,.254,.391,led,8)
    g.obj("Projector")
    rays.obj("ScanBeam",True)


def sky_dragon():
    """A continuous spine curled back over the entry to the foundry."""
    g=Model()
    # Local +Y along the road, facing the driver. Head at (0,0,0).
    knots=[(0,0,0),(1.6,4.,1.4),(4.1,8.35,3.8),(9.,12.,6.1),
           (18.,17.,8.86),(23.,23.,10.26),(24.,29.,10.),(22.,35.,7.14),
           (15.,41.,3.18),(5.,42.75,.96),(-7.,46.,1.4),(-12.,48.,8.),
           (-10.,51.,14.1),(-6.,52.,19.36),(.7,53.42,22.58),(8.,53.,24.86),
           (16.,50.,24.17),(21.,50.,21.75)]
    pts=list(map(lambda p:v(*p),knots))
    extended=[2*pts[0]-pts[1]]+pts+[2*pts[-1]-pts[-2]]
    spine=[]
    for j in range(len(pts)-1):
        a,b,c,d=extended[j:j+4]
        for k in range(6):
            t=k/6.
            spine.append(b+.5*t*(c-a+t*((2.*a-5.*b+4.*c-d)+t*(3.*(b-c)+d-a))))
    spine.append(pts[-1])
    widths=[.34+2.52*(1.-(i/(len(spine)-1))**1.67) for i in range(len(spine))]
    g.cable(spine,widths,red,20)
    g.cable([p-Z*r*.78 for p,r in zip(spine,widths)],[r*.37 for r in widths],holo,10)
    for i in range(2,len(spine)-2,2):
        p=spine[i]
        r=widths[i]
        a=(spine[i+1]-spine[i-1]).normalized()
        side=a.cross(Z).normalized()
        normal=side.cross(a).normalized()
        crest=p+normal*r*.87
        g.cable([crest,crest+normal*r*.51+a*r*.23,crest+normal*r*.81+a*(r*.87+.28)],
                [r*.34,r*.237,.021],holo if i%6 else cyan,8)
        if i%4==0:
            for s in (-1,1):
                q=p+side*(s*r*.97)
                g.cable([q,q+a*.69+side*(s*r*.24),q+a*2.35+side*(s*r*.12)],[.28,.21,.03],red)
    # Head, muzzle, lower jaw, nostrils, eyelids, swept-back horns and ears.
    g.ellipsoid(v(0,.1,.76),(3.79,4.41,3.59),red,24,16)
    g.ellipsoid(v(0,-3.16,-.02),(2.81,3.25,1.43),red,24,14)
    g.ellipsoid(v(0,-3.56,-2.14),(2.76,2.77,.68),holo,20,10)
    g.ellipsoid(v(0,-5.24,.32),(2.88,1.83,1.19),red,20,10)
    for s in (-1,1):
        def at(x,y,z):
            return v(x*s,y,z)
        g.ellipsoid(at(1.48,-6.69,.67),(.52,.25,.473),cyan,12,8)
        g.ellipsoid(at(2.49,-2.87,1.39),(.91,.67,.91),holo,16,10)
        g.ellipsoid(at(2.41,-3.46,1.51),(.24,.17,.62),led,12,8)
        g.cable([at(1.13,-3.98,1.5),at(2.59,-3.29,2.64),at(4.53,-1.89,3.09)],
                [.24,.46,.082],red)
        g.cable([at(2,.61,2.99),at(2.81,2.14,4.89),at(3.21,4.74,6.12),at(4.24,5.51,7.88)],
                [.78,.62,.36,.025],holo,12)
        g.cable([at(3.06,3.63,5.61),at(4.27,3.94,5.79),at(5.46,5.37,6.67)],
                [.43,.26,.043],holo,10)
        for k in range(4):
            p=at(2.63,.66,2.18-k*1.164)
            g.cable([p,p+at(2.71,1.,1.-k*.33),p+at(4.21,5.,.85-k*.84)],
                    [1.32,.82,.055],holo if k in [0,2] else red,10)
        for k in range(4):
            p=at(1.68+.21*k,-5.94+.72*k,-.47)
            g.cable([p,p+Z*(-1.28+.18*k)],[.27,.011],led,8)
        far=[(2.45,-5.65,-.23),(5.5,-5.71,-.73),(10.1,-4.21,-.51),
             (13.8,-1.61,.39),(14.6,.06,2.71),(13.1,.11,4.01),(10.82,.97,4.47)]
        g.cable([at(*p) for p in far],[.29,.21,.157,.15,.13,.103,.031],holo)
        for k in [14,48]:
            shoulder=spine[k]+at(1.2,0.,0.)
            wrist=shoulder+at(4.,2.,-4.1)
            g.cable([shoulder,shoulder+at(3.,4.,.2),wrist],[1.26,.91,.58],red,12)
            for claw in [-1,0,1]:
                tip=at(.92*claw,-2.14,.42)
                g.cable([wrist,wrist+tip,wrist+tip+at(.18,-.34,1.)],[.38,.29,.031],holo)
    g.obj("SkyDragon",True)


def build():
    foundry()
    warning()
    crane()
    projector()
    bulkhead()
    heat_sink("Condenser",53.,73.,146.)
    heat_sink("Radiator",76.,62.,102.)
    sky_dragon()
