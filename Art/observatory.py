"""An enclosed observatory, gallery and steel truss deep in the two ice basins."""
from worlds import Model, az, v, X, Y, Z, O, tau, sin, cos, pi
from worlds import silver, black, steel, white, orange, cyan, led, window, amber, royal, red


def lattices():
    g=Model()
    # Frostfall Rim. Orange portal frames with a shallow aluminium roof truss.
    for j in range(9):
        y=-114.+15.75*j
        p=Y*y
        for sign in (-1,1):
            s=X*sign
            a=p+s*14.43
            b=p+s*10.08+Z*11.41
            g.beam(a-Z*2.88,b,.638,black)
            g.beam(a-Z*2.88-Y*.173,b-Y*.173,.531,orange,depth=.68)
            g.beam(a-Z*2.88+Y*.573,b+Y*.573,.455,orange,depth=.188)
            g.beam(a-s*.31+Z*.46,b-s*.32-Z*.33,.117,led)
            g.box(a-Z*.66,X*1.53,Y*1.47,Z*2.58,steel)
            g.box(a+Z*1.81,X*1.45,Y*1.48,Z*.21,orange)
            g.box(a+Z*1.5,X*1.54,Y*1.51,Z*.099,amber)
            g.disc(b,Y,.68,1.82,silver,10)
            g.disc(b,Y,.382,1.96,amber,10)
            if j<8:
                # The last two bays leave the centre clear for the timing gantry.
                b1=p+s*14.91+Z*12.21
                g.beam(a-Z*2.5,a-Z*2.5+Y*15.75,.54,steel)
                g.beam(b1,b1+Y*15.75,.379,silver)
                g.beam(b1-s*4.65,b1+Y*15.75-s*4.65,.192,black)
                g.beam(a+Z*1.43,b1+Y*15.75,.183,silver)
                g.beam(b1,a+Z*1.43+Y*15.75,.164,steel)
                g.beam(a+Z*3.1-s*.38,a+Z*3.1-s*.38+Y*15.75,.082,cyan)
                g.tube(a-Z*2.33,a-Z*30.,1.4,steel,10)
                g.beam(a-Z*12.,a+Y*15.75-Z*2.68,.514,silver)
                if j<6:
                    g.beam(b+Z*.9,b+Y*15.75+Z*.9-s*10.08,.166,steel)
                    g.beam(b+Z*.9-s*10.08,b+Y*15.75+Z*.9,.166,steel)
        g.block(p+Z*11.72,(21.5,1.31,1.21),black)
        g.block(p+Z*11.66-Y*.41,(20.9,.87,.91),orange)
        g.block(p+Z*11.1,(18.74,.44,.181),led)
        g.block(p+Z*12.36,(30.,.95,.36),silver)
    g.obj("SnowTruss")


def dome():
    # Polar Towers. A real open ring with two apertures, a service deck and
    # staggered rows of geodesic rafters around a glazed roof vent.
    g=Model()
    glass=Model()
    p=-Y*37.5
    rim=78.
    N=40
    for i in range(N):
        a,b=az(tau*i/N),az(tau*(i+1)/N)
        tangent=(b-a).normalized()
        normal=(a+b).normalized()
        half=(b-a).length*rim*.51
        q=p+(a+b)*rim*.5
        cut=abs((q-p).x)<25.
        def wall(h,r,z,mat,th=.7):
            g.box(q+normal*r+Z*h,normal*th,tangent*half,Z*z,mat)
        if not cut:
            wall(-9.83,.0,18.75,steel,2.4)
            wall(-3.76,-4.06,5.722,black,2.26)
            wall(2.48,-4.46,.766,silver,1.63)
            wall(2.31,-6.122,.236,cyan,.16)
            wall(7.,-4.1,.35,silver,1.91)
            wall(4.93,-3.47,1.88,window,1.)
            wall(8.15,-3.46,.84,white,1.6)
            for k in (-1,0,1):
                g.box(q+tangent*(3.92*k)-normal*4.72+Z*4.93,normal*.361,tangent*.164,Z*2.32,steel)
            g.beam(q+Z*7.,q+Z*14.48,.67,black)
            g.beam(q-normal*5.36+Z*6.23,q-normal*2.62+Z*14.48,.19,orange)
            wall(9.43,-1.62,.45,led,.61)
        else:
            wall(10.43,0.,.432,black,6.27)
            wall(10.88,-5.7,.126,amber,.582)
        wall(13.45,0.,2.15,steel,3.98)
        wall(14.98,-3.81,.68,white,.66)
        wall(11.25,-3.9,.21,cyan,.31)
        wall(14.53,-3.81,.151,orange,.67)
        wall(16.33,0.,.78,silver,4.07)
        wall(16.27,4.11,.353,red if i%5==1 else white,.23)
    def dome_p(j,i):
        t=j*pi/18.
        angle=(i-.5*(j%2))*tau/N
        return p+az(angle)*rim*cos(t)+Z*(16.8+49.*sin(t))
    # Weld the steel struts to real circular fittings. Use a second mesh
    # for the glass so transparency cannot flatten the frame.
    for j in range(8):
        for i in range(N):
            a=dome_p(j,i)
            b=dome_p(j,i+1)
            k=i-j%2
            c=dome_p(j+1,k)
            d=dome_p(j+1,k+1)
            g.beam(a,b,.129,steel)
            g.beam(a,c,.132,silver)
            g.beam(a,d,.144,silver)
            glass.plate([a,b,d],window)
            glass.plate([a,d,c],window)
            if j<6:
                direction=(a-p-Z*16.8).normalized()
                g.disc(a,direction,.352,.59,steel,7)
                if i%4==0:g.disc(a-direction*.304,direction,.184,.174,led,7)
    o=p+Z*64.976
    g.disc(o,Z,13.7,1.55,steel,40)
    g.disc(o-Z*1.1,Z,11.38,.763,window,32)
    g.ring(o-Z*1.517,10.63,.153,cyan,n=40)
    g.ring(o-Z*1.517,7.83,.326,led,n=40)
    for i in range(10):
        a=az(i*tau/10)
        g.beam(o-Z*1.6,o+a*12.84-Z*1.07,.21,silver)
    g.obj("PolarHall")
    glass.obj("PolarGlass")


def gates():
    for key in ["IceArcade","IceArcadeEast"]:
        g=Model()
        east=key.endswith("East")
        # A continuous overhead light crosses the fork. The outer wall
        # walks out with the diverging lane to keep the launch unobstructed.
        def sides(y):
            f=max(0.,min(1.,(y-42.)/73.))
            return (-13.64-11.29*f,13.64+7.86*f*f) if east else (-13.97-9.74*f*f,13.47+11.31*f*f)
        for i in range(19):
            start=31.98+i*4.7
            end=start+4.7
            color=orange if i%2 else white
            for side in (-1,1):
                k=1 if side>0 else 0
                x=sides(start)[k]
                w=sides(end)[k]
                a=v(x,start,-1.43)
                b=v(w,end,-1.43)
                q=v(x-side*4.41,start,10.85)
                t=v(w-side*4.41,end,10.85)
                inside=v(0.,start,10.85)
                out=v(0.,end,10.85)
                g.plate([a,q,t,b],color)
                g.plate([q,inside,out,t],color)
                g.beam(a,q,.114,steel)
                g.beam(q,inside,.132,steel)
                g.beam(q,t,.153,black)
                g.beam(q-X*side*.17-Z*.18,t-X*side*.17-Z*.18,.096,amber)
                g.beam(a,b,.457,steel)
                g.beam(a+Z*2.73-X*side*1.,b+Z*2.73-X*side*1.,.165,black)
                if i%3==0:
                    g.beam(a+Z*2.73-X*side*1.27,b+Z*2.73-X*side*1.27,.116,cyan)
            mid=v(0.,start+2.35,10.492)
            g.block(mid,(1.93,4.7,.445),black)
            g.block(mid-Z*.25,(1.36,4.47,.187),led)
            g.block(mid-Z*.32,(.68,4.39,.082),cyan)
        for start in [31.98,121.28]:
            left,right=sides(start)
            for side,x in [(-1,left),(1,right)]:
                q=v(x,start,-1.43)
                a=q-X*side*4.41+Z*12.29
                g.beam(q,a,.71,steel)
                g.beam(a,a-X*(x-4.41*side),.64,steel)
                g.disc(a,Y,.912,1.368,black,10)
                g.disc(a,Y,.414,1.41,orange,10)
        g.obj(key)

def ice_citadel():
    # The upper and lower roads cross this cupola at three different
    # heights. Shape the two hexagonal throats around both launch arcs and
    # the separate road climbing around the central tower.
    g=Model()
    glass=Model()
    count=48
    radius=195.
    step=tau/count
    def shell(i,j):
        a=-2.264+i*step
        b=j*pi/24.
        return az(a)*(radius*cos(b))+Z*(radius*sin(b))
    for j in range(11):
        for i in range(-10,count-10):
            if 1<=j<6 and (-2<=i<2 or 19<=i<25):continue
            a,b,c,d=shell(i,j),shell(i+1,j),shell(i+1,j+1),shell(i,j+1)
            g.beam(a,b,.38,steel)
            g.beam(a,d,.42,steel)
            if (i+j)%2==1:
                g.beam(a,c,.316,silver)
                glass.plate([a,b,c],window)
                glass.plate([a,c,d],window)
            else:
                g.beam(b,d,.316,silver)
                glass.plate([a,b,d],window)
                glass.plate([d,b,c],window)
            if j<9:
                g.disc(a,a.normalized(),1.14,1.82,steel,8)
                if i%4==0 and j%2==0:
                    g.disc(a-a.normalized(),a.normalized(),.552,.47,led,8)
    # Continuous sheet-metal shoulders transition into the glazing.
    for index,half,deep,w,h in [(0,2,177.,31.,46.),(22,3,166.,47.,53.)]:
        normal=az(-2.264+index*step)
        tangent=az(-2.264+index*step+pi*.5)
        origin=normal*deep+Z*(70. if not index else 77.)
        boundary=([(i,1) for i in range(-half,half)]+
            [(half,j) for j in range(1,6)]+
            [(i,6) for i in range(half,-half,-1)]+
            [(-half,j) for j in range(6,1,-1)])
        def ring(i,j):
            x=i/half
            y=(j-3.5)/2.5
            v=Z*h*y+tangent*w*x*(1.-abs(y)*.31)
            return [shell(index+i,j)]+[origin+v*scale+normal*s for scale,s in [
                (1.13,11.52),(1.095,13.),(1.,13.),(.978,12.41),
                (.967,11.19),(.962,10.48),(.958,9.97),(.958,-7.41),(.972,-8.12),
                (.98,-8.91),(1.08,-8.91),(1.17,-6.9)]]
        for k,r in enumerate(boundary):
            a=ring(*r)
            b=ring(*boundary[(k+1)%len(boundary)])
            g.beam(a[0],b[0],.72,black)
            g.beam(a[0],a[1],.41,steel)
            for l,m in enumerate([silver,white,steel,black,royal,cyan,led,steel,cyan,black,white,silver,steel]):
                t=(l+1)%len(a)
                g.plate([a[l],a[t],b[t],b[l]],m)
            g.beam(a[7],a[8],.31,royal)
    g.lathe(O,[(-7.3,196.),(-1.,196.),(1.,193.)],steel,64)
    g.ring(Z*2.,191.,1.4,white,1.7,64)
    g.ring(Z*4.,189.,.52,cyan,.381,64)
    g.ring(Z*193.45,25.44,.63,steel,1.17,48)
    # White glass office spire flanked by two smaller hourglass towers.
    def tower(p,r,h):
        for z,scale in [(0.,1.09),(.36,.849),(.66,1.),(.945,.714)]:
            high=h*(.36 if z==0. else .66 if z==.36 else .945 if z==.66 else 1.)
            low=h*z
            end=.849 if z==0. else 1. if z==.36 else .714 if z==.66 else .614
            g.lathe(p,[(low,r*scale),(high,r*end)],window,20)
            steps=max(2,int((high-low)/5.1))
            for j in range(steps):
                f=j/steps
                a=r*((1.-f)*scale+f*end)
                g.ring(p+Z*(low+(high-low)*f),a,.174,cyan if j==0 else silver,.171,20)
            for j in range(20):
                d=az(tau*j/20)
                span=2.61 if j%5==0 else .282
                g.beam(p+d*r*scale+Z*low,p+d*r*end+Z*high,span,white)
        g.disc(p+Z*h,Z,r*.7,1.24,white,20)
        g.disc(p+Z*(h+1.),Z,r*.622,.32,led,20)
        g.disc(p+Z*(h+2.4),Z,r*.27,3.8,silver,16)
        g.disc(p+Z*(h+7.),Z,.22,10.,steel,8)
        g.disc(p+Z*(h+12.02),Z,.364,.637,red,8)
    tower(O,23.96,234.)
    for x,y,r,h in [(87,72,12.66,85.),(-97,61,17.14,121.),(-138,-2,10.3,89.),
                    (-64,103,10.21,74.),(-44,76,15.,114.),(16,123,14.1,74.),
                    (31,-135,12.4,62.),(-108,-41,13.47,87.)]:
        tower(v(x,y),r,h)
    g.obj("IceCitadel")
    glass.obj("CitadelGlass")


def lifter(cargo=True):
    # A cargo hauler on four vector nozzles, seen from track level.
    # The silver docking cradle and loading rail are solid on the underside.
    g=Model()
    jets=Model()
    jets.card_uv=[]
    g.rounded(Z*1.12,18.26,9.24,2.52,3.98,steel)
    g.rounded(Z*1.76,18.89,9.36,1.53,4.91,silver)
    g.rounded(Z*3.18,18.3,9.19,.25,4.98,black)
    g.rounded(Z*3.46,17.6,8.41,.2,4.29,orange)
    g.rounded(Z*4.74,11.38,6.52,1.14,3.43,white)
    g.rounded(Y*1.63+Z*6.92,8.26,4.7,1.68,2.32,window)
    g.rounded(Y*1.63+Z*8.46,8.55,4.98,.49,2.36,silver)
    for k in (-1,1):
        for j in (-1,1):
            g.block(v(k*5.41,j*4.53,6.96),(1.54,4.28,3.69),steel)
        g.block(v(k*2.7,-3.04,7.01),(.59,.62,3.48),steel)
        g.block(v(k*7.42,1.1,8.94),(1.,1.,.52),red)
        g.rounded(X*(k*14.46)-Z*1.28,6.05,9.76,1.31,2.13,royal)
        g.block(X*(k*13.47)-Z*2.75,(4.49,14.53,.61),orange)
        if not cargo:
            g.rounded(X*k*5.61-Z*1.94,3.36,9.76,1.36,1.42,silver)
            g.rounded(X*k*5.61-Z*3.09,3.12,9.61,.64,1.41,black)
            for l in range(9):
                g.block(v(k*5.61,-8.+l*2.03,-3.81),(5.63,.37,.295),steel)
        if cargo:g.block(X*k*8.74-Z*3.45,(3.27,12.77,5.67),white)
        if cargo:g.block(X*k*8.74-Z*6.12,(3.33,12.94,1.21),black)
        for j in range(6 if cargo else 0):
            g.block(v(k*8.72,1.9*j-4.9,-6.8),(2.57,.79,.162),steel)
        for j in (-1,1):
            if not cargo:continue
            u=v(k*8.74,j*5.45,-8.7)
            g.beam(u+v(k*4.5,j*2.98,8.4),u,1.24,steel)
            g.block(u+Z*3.67,(2.81,3.14,7.44),silver)
            g.block(u+Z*1.03,(2.98,3.21,3.47),orange)
            g.block(u+Z*2.72,(3.04,3.33,.75),black)
            g.block(u+Z*2.74,(3.11,3.36,.22),amber)
            g.rounded(u-Z*.57,2.35,2.22,.642,.74,black)
        # Angled rear warning bands, hose guides and exhaust louvres.
        g.block(v(k*6.14,-8.72,-1.7),(1.94,3.62,5.25),silver)
        for l in range(4):
            q=v(k*6.14,-10.61,-2.74+.84*l)
            g.beam(q+v(-.76,0,-.38),q+v(.76,0,.38),.157,black)
        for l in range(5):
            g.block(v(k*(7.43+.94*l),-9.38,1.),(.52,.46,1.65),black)
        g.block(v(k*10.54,-9.6,2.54),(5.28,.31,.234),led)
        g.block(v(k*13.37,-9.54,.22),(1.28,.31,.649),red)
        g.ellipsoid(v(k*19.,.46,.46),(4.1,8.18,2.78),steel,18)
        for j in (-1,1):
            pod=v(k*16.36,j*10.91,0)
            g.beam(pod+Z*.46,pod-Y*j*9.61-X*k*5.04,1.73,black)
            g.beam(pod+Z*1.93,pod-Y*j*9.3-X*k*5.04+Z*2.86,.674,silver)
            g.lathe(pod,[(-3.48,3.32),(-2.87,3.63),(-.23,4.04),(1.28,3.67),(2.43,2.59),(2.76,.94)],steel,24)
            g.ring(pod-Z*.35,4.,.147,white,.43,24)
            g.ring(pod-Z*1.41,3.87,.143,orange,.66,24)
            g.ring(pod-Z*2.73,3.53,.241,black,.362,24)
            g.ring(pod-Z*3.186,3.165,.227,cyan,.32,24)
            g.lathe(pod,[(-3.9,2.81),(-3.42,3.22),(-2.9,3.3)],silver,24)
            g.ring(pod-Z*3.94,2.56,.227,black,.123,24)
            g.disc(pod-Z*3.93,Z,2.29,.214,led,24)
            g.disc(pod-Z*4.11,Z,1.47,.31,cyan,24)
            for l in range(10):
                a=tau*l/10
                g.block(pod+az(a)*3.77-Z*1.74,(.42,.51,2.67),steel,a)
            # UVs describe the full circumference and the distance from
            # the nozzle. Animate the two concentric plumes in the shader.
            for layer in (0,1):
                n=24
                start=len(jets.vertices)
                for t,r in [(0.,2.05),(.083,2.614),(.21,1.708),(.49,1.14),(.76,1.017),(1.,.682)]:
                    for m in range(n+1):
                        angle=tau*m/n
                        w=r*(1.3 if layer else .77)
                        jets.vertices.append(pod-Z*(3.92+t*(15.44 if layer else 13.26))+az(angle)*w)
                        jets.card_uv.append((m/n+layer*2,1.-t))
                for l in range(5):
                    for m in range(n):
                        p=start+l*(n+1)+m
                        jets.face([p,p+n+1,p+n+2,p+1],39)
    if not cargo:
        g.rounded(-Z*1.72,3.02,9.84,2.1,1.49,orange)
        g.rounded(-Z*3.87,2.91,8.48,.21,.65,red)
        for k in (-1,1):
            g.block(v(0,k*9.91,-1.8),(3.48,.14,2.07),black)
            for j in range(5):g.block(v(j*.67-1.32,k*10.,-1.87),(.21,.41,1.92),orange)
        g.obj("Escort")
        return
    # The cradle carries a slab of road stock above the lower lane.
    g.rounded(-Z*10.91,18.3,7.73,1.23,1.46,steel)
    g.rounded(-Z*12.01,17.38,7.04,.49,1.22,black)
    for k in (-1,1):
        g.block(v(0,k*7.72,-10.14),(34.,.49,.38),orange)
        g.block(v(0,k*6.73,-12.56),(32.,.47,.49),silver)
        g.block(v(k*16.14,0,-12.49),(.51,13.16,.52),silver)
        for j in range(4):
            g.block(v(k*6.92,-3.75+2.49*j,-12.49),(12.47,1.83,.198),steel)
        g.block(v(k*15.1,0.,-12.61),(.312,9.53,.286),led)
    g.obj("HoverLifter")
    jets.obj("LifterJets",True)


def build():
    lifter()
    lifter(False)
    ice_citadel()
    lattices()
    dome()
    gates()
