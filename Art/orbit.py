"""Orbital greenhouse, relay stations and regolith for the two space tracks."""
from worlds import *
from mathutils import noise
import bmesh


def fragments():
    # Build craters into the surface, including asymmetric ejecta at the lip.
    rr=random.Random(5541)
    for k in range(6):
        g=Model()
        bm=bmesh.new()
        bmesh.ops.create_icosphere(bm,subdivisions=5,radius=1.)
        bm.verts.ensure_lookup_table()
        bm.verts.index_update()
        craters=[]
        for j in range(17):
            axis=v(*[rr.uniform(-1.,1.) for _ in range(3)]).normalized()
            radius=rr.uniform(.13,.46) if j>=2 else .6
            craters.append((axis,radius,rr.uniform(.14,.37)))
        offset=v(rr.uniform(1.,16.),-k*2.7,k*.9)
        def n(p,s):return noise.noise(offset+p*s,noise_basis="PERLIN_ORIGINAL")
        for vertex in bm.verts:
            p=vertex.co
            t=.95+.36*n(p,1.29)+.14*n(p,3.8)+.066*n(p,8.35)+.051*n(p,17.)
            if k%2:t*=1.-.17*math.sin(p.z*3.1+1.6*p.x)
            if k==1:t*=1.-.18*math.cos((p.x+p.y*.57)*3.94)
            shade=0.
            for axis,r,d in craters:
                a=p.dot(axis)
                if a<1.-1.4*r*r:continue
                s=(p-axis).length/r
                draw=math.exp(-((s-.946)/.222)**2)*.11
                floor=max(.0,1.-s**2)**.88
                t+=r*(draw-d*floor)
                shade+=floor
            g.vertices.append(p*t)
            if not hasattr(g,"ground_offsets"):g.ground_offsets=[]
            g.ground_offsets.append((min(1.,shade),t))
        for f in bm.faces:g.face([q.index for q in f.verts],rock)
        bm.free()
        g.obj("Meteor"+str(k),True)


def shell():
    # Flatten the poles to make a proper aperture for the track and its lights.
    shell=Model()
    cage=Model()
    count=36
    rings=[]
    for j in range(23):
        angle=(j/22.-.5)*2.46
        y=87.*sin(angle)
        r=80.*cos(angle)
        ring=[]
        for i in range(count):
            theta=tau*i/count
            p=X*cos(theta)*r+Z*sin(theta)*r+Y*y
            ring.append(p)
        rings.append(ring)
        if j%2==0:
            cage.hoop(Y*y,X,Z,r,.68,.49,bronze,count)
            cage.hoop(Y*(y-.66),X,Z,r+.18,.2,.11,gold,count)
    for i in range(count):
        cage.cable([row[i] for row in rings],.53 if i%3==0 else .28,bronze,6)
        if i%6==0:
            cage.cable([row[i]*1.005 for row in rings],.21,amber,6)
    for k in (-1,1):
        p=Y*(k*82.)
        cage.hoop(p,X,Z,27.23,2.47,2.25,steel,count)
        cage.hoop(p+Y*k*2.29,X,Z,27.23,1.77,.31,bronze,count)
        cage.hoop(p,X,Z,25.17,.71,2.41,carbon,count)
        cage.hoop(p,X,Z,24.53,.21,2.51,gold,count)
        for i in range(count):
            theta=tau*i/count
            a=X*cos(theta)+Z*sin(theta)
            b=X*-sin(theta)+Z*cos(theta)
            cage.box(p+a*27.19+Y*k*2.64,a*1.52,Y*.16,b*.284,black)
            cage.box(p+a*28.13+Y*k*2.79,a*.37,Y*.091,b*.19,amber)
    # A segmented green entrance seal, then a warm amber exit. Both
    # shapes are registered to the outer hoop of the greenhouse.
    trim=Model()
    for k in (-1,1):
        p=Y*(k*82.)
        trim.hoop(p,X,Z,23.41,1.04,2.48,cobalt if k<0 else orange,count)
        trim.hoop(p,X,Z,22.26,.136,2.65,cyan if k<0 else amber,count)
        trim.hoop(p,X,Z,23.94,.274,2.74,cyan if k<0 else amber,count)
        for i in range(count):
            theta=tau*(i+.5)/count
            a=X*cos(theta)+Z*sin(theta)
            b=X*-sin(theta)+Z*cos(theta)
            trim.box(p+a*27.13+Y*k*2.69,a*1.43,Y*.281,b*1.937,lime if k<0 else amber)
            for q in (-1,1):
                trim.box(p+a*27.13+Y*k*2.984+b*1.672*q,a*1.47,Y*.04,b*.032,steel)
    trim.obj("BotanicCollar")
    shell.rings(rings[::-1],window,False)
    shell.obj("Biosphere",True)
    cage.obj("Meridian")
    g=Model()
    # A hydroponic bed hangs from the curved side of the greenhouse.
    g.lathe(O,[(-10.,.57),(-6.,1.24),(-4.,2.85),(-3.,4.7),(-1.,6.81),(.41,7.27),(.84,6.61)],carbon,24)
    g.ring(Z*.58,6.79,.24,bronze,.33,24)
    g.ring(Z*-.29,7.04,.082,cyan,.13,24)
    g.ellipsoid(Z*.66,(6.68,6.68,2.43),jade,18,6)
    g.obj("Planter",True)
    g=Model()
    for k in (-1,1):
        a=v(0.,0.,19.8)
        b=v(18.64*k,0.,-2.)
        g.beam(a,b,1.13,steel,Y,2.)
        for t in [-1,1]:
            g.beam(a+Y*t*1.98,b+Y*t*1.98,.71,cyan,Y,.33)
            g.beam(a+Y*t*2.36,b+Y*t*2.36,.22,led,Y,.21)
        for i in range(7):
            p=a.lerp(b,(i+.57)/7.)
            g.tube(p-Y*2.57,p+Y*2.57,.31,silver)
        g.taper(v(16.*k,0.,-6.),[(-4.,1.11,2.),(.1,2.74,2.67),(7.,1.46,2.48)],cobalt)
    g.rounded(Z*19.21,2.74,2.39,1.12,.51,silver)
    # Blue domed observatory balanced on the two legs of the entrance.
    c=Z*21.82-Y*5.61
    g.beam(Z*19.68,c,.917,steel)
    g.lathe(c,[(-2.87,2.24),(-1.69,5.08),(-.78,8.52),(-.18,8.91),(.36,8.43),(.94,6.39)],cobalt,44)
    g.ring(c-Z*.099,8.831,.194,cyan,.101,44)
    g.ring(c-Z*1.094,7.292,.238,silver,.225,44)
    g.ring(c-Z*1.871,4.87,.171,cyan,.224,44)
    g.ellipsoid(c-Z*2.39,(2.668,2.668,1.344),lightblue,24,8)
    g.ring(c+Z*.599,7.991,.271,gold,.152,44)
    g.lathe(c,[(.674,6.475),(2.065,6.502),(2.263,6.19)],black,36)
    for i in range(36):
        n=az(tau*i/36)
        g.box(c+Z*1.406+n*6.477,n*.117,Z*.565,n.cross(Z)*.516,amber if i%6 else gold)
    rows=[]
    for j in range(9):
        a=j*pi*.5/8
        rows.append([c+az(k*tau/32)*(5.977*cos(a)+.002)+Z*(2.171+4.654*sin(a)) for k in range(32)])
        if j<8:g.ring(c+Z*(2.171+4.654*sin(a)),5.977*cos(a),.089,steel,.052,32)
    g.rings(rows,lightblue)
    for i in range(0,32,2):g.cable([row[i] for row in rows],.079,cobalt,5)
    g.ring(c+Z*2.286,6.01,.102,cyan,.049,36)
    g.obj("PrismGate",(lightblue,))


def terminals():
    g=Model()
    for r,w,deep,m in [(17.2,3.8,3.8,carbon),(16.6,2.96,4.1,steel),
                        (13.81,.32,4.3,gold),(19.69,.55,4.,cobalt),
                        (14.,.22,4.47,amber),(20.3,.47,1.56,cyan)]:
        g.hoop(O,X,Z,r,w,deep,m,32)
    for i in range(32):
        angle=tau*i/32
        a=X*cos(angle)+Z*sin(angle)
        b=X*-sin(angle)+Z*cos(angle)
        g.box(a*16.93,a*2.13,Y*4.29,b*1.38,orange)
        g.box(a*17.84,a*.56,Y*4.47,b*1.48,gold)
        g.box(a*13.39,a*.13,Y*3.84,b*1.21,black)
        for k in [-1,1]:
            g.box(a*13.32+Y*k*2.46,a*.18,Y*.58,b*1.08,amber)
    g.obj("LockRing")
    g=Model()
    for k in (-1,1):
        a=X*k
        q=a*20.8
        g.rounded(q-Z*4.,6.,8.7,21.6,1.9,carbon)
        g.rounded(q-Z*7.,6.41,9.12,8.74,2.4,silver)
        for i in range(9):
            p=q+Z*(-21.5+i*4.19)
            g.rounded(p,6.11,8.8,.26,2.,steel)
            if i>=6 or i<2:g.rounded(p+Z*.61,6.11,8.93,.48,2.,cyan)
        for i in range(4):
            p=q+X*(i*2.5-3.75)-Z*8.
            g.rounded(p,.87,9.31,7.88,.18,steel)
            g.block(p-Y*9.39,(1.13,.19,13.2),window)
        g.spin(q+Z*17.14,X,Y,[(0.,5.),(2.,6.9),(5.,7.),(8.,5.3)],steel,16)
        g.ring(q+Z*20.6,7.12,.18,cyan,.38,16)
        g.tube(q+Z*23.,q+Z*31.,.12,silver)
        g.ellipsoid(q+Z*31.21,(.41,.4,.48),red)
        for side in (-1.,1.):
            g.beam(q+Y*side*7.63+Z*1.6,a*11.41+Y*side*7.63+Z*11.18,1.12,cobalt)
    g.rounded(Z*14.77,34.3,7.61,4.7,2.49,steel)
    g.rounded(Z*13.96,33.64,7.86,3.16,2.19,carbon)
    for i in range(17):
        g.block(v(i*3.91-31.28,0.,14.02),(3.3,16.01,4.8),window)
        g.block(v(i*3.91-31.28,0.,16.8),(2.65,16.31,.27),cyan)
    g.block(Z*9.85,(28.,12.5,.4),black)
    for i in range(5):g.block(v(0.,-4.8+i*2.4,9.57),(24.,.25,.25),led)
    g.obj("SkyDock")
    # Independent rotating hubs with a clear axis through the middle.
    g=Model()
    for z in [-9.,9.]:
        g.ring(Z*z,51.18,9.1,steel,4.54,48)
        g.ring(Z*z,51.12,9.34,window,2.94,48)
        g.ring(Z*z,51.24,9.57,cyan,.41,48)
    for i in range(16):
        a,b=rotate2(tau*i/16)
        p=a*52.
        g.box(p,a*10.4,b*3.54,Z*12.7,cobalt)
        g.box(p+a*9.91,a*1.51,b*2.79,Z*6.67,steel)
        g.box(p+a*11.42,a*.28,b*1.11,Z*5.52,cyan)
        g.tube(a*41.+Z*10.,a*41.-Z*10.,.79,silver)
        if i%2==0:
            g.box(p+Z*15.46,a*6.35,b*4.45,Z*2.61,white)
            g.box(p+Z*17.51,a*4.62,b*3.51,Z*.91,window)
            g.box(p+Z*18.53,a*4.56,b*1.64,Z*.38,cyan)
    g.obj("Wheel")


def scout():
    """Watch craft hovering above the acceleration lanes in both space races."""
    g=Model()
    # Pressed, two-piece lenticular shell with a black waist and radiating ribs.
    g.spin(O,X,Y,[(-.281,.71),(-.236,1.39),(-.081,2.027),(-.032,2.084),(.01,2.082),
                  (.09,2.01),(.261,1.433),(.322,1.20),(.339,.98)],cobalt,64)
    g.hoop(O,X,Y,2.074,.023,.032,lightblue,64)
    g.hoop(Z*.229,X,Y,1.554,.05,.023,steel,48)
    g.hoop(Z*.322,X,Y,1.195,.044,.069,silver,48)
    g.hoop(Z*.381,X,Y,1.192,.048,.018,cyan,48)
    # Panoramic cockpit. Curved panes are separated by raised metal mullions.
    g.spin(O,X,Y,[(.379+sin(a*pi/2)*.907,1.161*cos(a*pi/2)+.006)
                  for a in [i/16. for i in range(17)]],window,48)
    for j in [1,2,3]:
        t=j*.293
        g.hoop(Z*(.379+.907*sin(t)),X,Y,1.163*cos(t)+.008,.014,.017,steel,48)
    for j in range(16):
        d,b=rotate2(j*tau/16)
        pts=[Z*(.379+.916*sin(t*pi/18))+d*(1.17*cos(t*pi/18)+.009) for t in range(10)]
        for p,q in zip(pts,pts[1:]): g.tube(p,q,.0175,carbon,5)
        g.tube(d*1.217+Z*.301,d*1.97+Z*.101,.023,steel,6)
        g.tube(d*.969-Z*.259,d*1.975-Z*.088,.018,silver,5)
    g.disc(Z*1.285,Z,.143,.048,silver,24)
    g.disc(Z*1.321,Z,.084,.046,led,16)
    for j in range(48):
        d,b=rotate2(j*tau/48)
        g.box(d*1.78+Z*.175,(d-Z*.27)*.197,b*.077,(Z+d*.27)*.021,black)
        g.box(d*1.782+Z*.196,(d-Z*.27)*.174,b*.055,(Z+d*.27)*.014,amber if j%6 else cyan)
    # Finned field generator and three concentric rings on the underside.
    g.spin(O,X,Y,[(-.955,.399),(-.86,.628),(-.34,.837),(-.21,.84)],teal,48)
    g.hoop(-Z*.291,X,Y,.877,.052,.044,steel,48)
    for j in range(24):
        d,b=rotate2(j*tau/24)
        g.tube(-Z*.347+d*.842,-Z*.859+d*.638,.024,carbon,6)
    for k in range(3):
        g.hoop(-Z*(.421+k*.205),X,Y,.832-k*.084,.024,.021,lightblue,48)
    g.spin(O,X,Y,[(-1.09,.301),(-.994,.464),(-.936,.482),(-.901,.45)],carbon,32)
    g.hoop(-Z*1.023,X,Y,.426,.027,.039,cyan,32)
    g.spin(O,X,Y,[(-1.185,.06),(-1.157,.143),(-1.091,.23),(-1.058,.229)],led,32)
    g.obj("Scout",{cobalt,teal,window,lightblue})


def reef():
    """Cratered island under the S bend. X and Y in the surface function
    are metres from the origin of the level, in Blender's horizontal plane.
    The two peaks and the low shelf preserve the silhouette on the descent.
    """
    g=Model()
    g.ground_offsets=[]
    rr=random.Random(86291)
    scars=[(121.,302.,21.,7.),(187.,186.,17.,6.3),(167.,274.,8.,3.7),
           (98.,213.,15.2,5.),(120.,129.,12.,6.4),(224.,235.,7.,3.)]
    for _ in range(63):
        r=rr.uniform(2.4,8.4)
        scars.append((rr.uniform(78.,245.),rr.uniform(87.,339.),r,r*rr.uniform(.17,.48)))
    def n(x,y,z):
        return noise.noise(v(x,y,z),noise_basis="PERLIN_ORIGINAL")
    def peak(x,y,a,b,h):
        # Radial ribs of harder rock interrupt the erosion channels.
        f=math.atan2(y,x)
        r=math.hypot(x/a,y/b)
        r*=1.+.117*sin(f*5.+.41)+.071*cos(f*8.-.096*r)+.055*sin(f*17.+3.*r)
        return h*max(0.,1.-r)**1.18
    def surface(x,y,t):
        grain=n(x*.055,y*.055,3.8)
        strata=n(x*.023,y*.057,8.1)
        h=max(peak(x-157.,y-219.,52.,87.,55.),
              peak(x-203.,y-142.,43.,73.,44.),
              peak(x-181.,y-178.,47.,53.,31.),
              peak(x-109.,y-268.,28.,69.,16.))
        h=-33.+h*(1.021+.197*grain+.073*strata)+2.71*grain+1.63*strata
        h+=1.36*n(x*.152,y*.152,7.23)+.746*n(x*.26,y*.26,11.)
        shade=0.
        for cx,cy,r,d in scars:
            if abs(x-cx)>r*1.6 or abs(y-cy)>r*1.6:continue
            u=math.hypot(x-cx,y-cy)/r*(1.+.12*grain)
            floor=max(0.,1.-u*u)**.586
            lip=math.exp(-((u-.997)*5.21)**2)
            h+=d*(.425*lip-floor)
            shade+=floor
        # Flat bearing surface for the steel foundation of the dish.
        level=min(1.,max(0.,(math.hypot(x-222.,y-175.)-10.)*.104))
        h=-31.7+(h+31.7)*level
        h-=4.*max(0.,(t-.866)*7.46)**2
        return h,min(1.,shade)
    center=v(168.,216.,-50.)
    count=181
    def row(r,z=0.,under=False):
        first=len(g.vertices)
        for j in range(count):
            angle=(j+rr.uniform(-.234,.234) if first else 0)*tau/count
            a,b=cos(angle),sin(angle)
            radius=r*(.974+.052*sin(5.*angle+.62)+.067*cos(3.*angle-.11)
                      +.077*n(a*3.1,b*3.1,z*.021))+(rr.uniform(-.007,.007) if r else 0.)
            x=168.+95.*radius*a
            y=216.+146.*radius*b
            if under:
                h=z+6.84*n(x*.061,y*.072,z*.042)+14.*n(x*.016,y*.012,z*.014)
                shade=.156
            else:
                h,shade=surface(x,y,r)
            g.vertices.append(v(x,y,h)-center)
            g.ground_offsets.append((shade,1.08+min(.19,(h+32.)*.006)))
            if not first:return
        for j in range(count):
            k=(j+1)%count
            if first==1:g.face([0,first+j,first+k],rock)
            else:g.face([first-count+j,first+j,first+k,first-count+k],rock)
    for k in range(57):row(k/56.)
    for r,z in [(.999,-46.),(.957,-52.),(.932,-61.),(.832,-66.),(.811,-73.),
                (.695,-82.),(.567,-83.),(.501,-86.),(.392,-95.),(.275,-98.),(.117,-101.)]:
        row(r,z,True)
    base=len(g.vertices)
    g.vertices.append(v(3.,1.,-57.))
    g.ground_offsets.append((.17,.82))
    for j in range(count):
        g.face([base-count+j,base,base-count+(j+1)%count],rock)
    g.obj("MeteorReef",True)

    g=Model()
    g.lathe(O,[(-7.1,10.18),(-1.6,10.76),(-.83,10.52),(-.48,9.82)],steel,48)
    g.disc(-Z*.412,Z,9.94,.229,silver,48)
    g.disc(-Z*.169,Z,8.59,.394,carbon,48)
    g.ring(-Z*.711,10.173,.342,cyan,.167,48)
    for j in range(24):
        d,t=rotate2(tau*j/24)
        g.box(d*10.47-Z*2.613,d*.687,t*.443,Z*1.835,pearl)
        g.box(d*10.46-Z*.715,d*.579,t*.414,Z*.156,bronze)
        if j%3==0:
            g.disc(d*10.23-Z*.24,Z,.266,.74,black,12)
            g.disc(d*10.23+Z*.129,Z,.247,.283,amber,12)
    g.obj("TrackingBase")


def orbit():
    reef()
    scout()
    fragments()
    from greenhouse import cultivate
    cultivate()
    shell()
    terminals()
