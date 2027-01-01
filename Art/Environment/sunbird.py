"""Two dynasties share the valley. Gold, lapis, turquoise and striped canopies
for Sphinx Sands. Carnelian, black lacquer and tall red standards on
Pyramid Dash. The wings and flared lotus capitals echo the original skyline.
"""
from atelier import *
import bulkheads
from setting import heading, UP


def wing(g,side,accent):
    # The upper row forms one smooth silhouette. The feather plates step
    # backwards in depth, sunlit along their exposed gold leading edges.
    a=X*side
    g.plaque(O,a,Z,[(.8,.1),(3.,1.64),(6.,2.15),(14.6,2.77),(20.,4.11),
        (16.71,1.34),(11.2,-.81),(3.1,-2.),(.81,-.74)],.89,brass)
    g.plaque(-Y*.49,a,Z,[(1.36,.41),(3.,1.47),(6.1,1.92),(14.61,2.59),
        (19.57,3.98),(17.16,2.02),(7.47,.34),(2.6,.02)],.36,accent)
    g.plaque(-Y*.74,a,Z,[(2.,.57),(5.92,1.69),(14.71,2.33),(19.8,4.11),
        (14.63,2.),(7.11,1.2)],.16,gold)
    for i in range(10):
        u=i/9.
        x=2.49+11.92*u
        z=-.21+1.79*u*u
        h=3.82-2.37*u*u
        p=a*x+Z*z-Y*(.531+.049*u)
        for j,m in enumerate([gold,accent if i%2 else indigo]):
            g.plaque(p-Y*(j*.192),a*(1.-j*.162),Z*(1.-j*.11),[
                (-.81,.34),(.68,.53),(3.27,-h*.83),(2.94,-h),
                (1.71,-h+.073)],.314-j*.167,m)
        g.beam(p+a*.644-Z*.184-Y*.321,p+a*2.35-Z*(h*.711)-Y*.321,.049,cream)


def emblems():
    g=Cast()
    for side in (-1,1):wing(g,side,turquoise)
    g.button(-Y*.631,X,Z,4.16,1.39,indigo,36)
    for r,w,h,m in [(4.02,.16,1.27,gold),(3.46,.21,1.48,turquoise),
                    (2.96,.21,1.56,brass),(2.64,.169,1.61,gold)]:
        g.hoop(-Y*h,X,Z,r,w,.17,m,36)
    g.ellipsoid(-Y*1.41,(2.75,.91,2.75),amber,32,14)
    # Winged horizon in the centre of the scarab.
    g.arc(-Y*2.344,X,Z,1.33,1.569,.0,pi,.131,cream,22)
    for j in range(3):g.block((0.,-2.351,-.127-j*.53),(3.48-.61*j,.14,.275),gold)
    g.finish("Daybreak",2)

    g=Cast()
    for side in (-1,1):
        wing(g,side,garnet)
        for z in (-1.72,.23,1.67):
            a=X*side
            g.cable([-Y*1.41+a*1.13+Z*z,-Y*1.71+a*2.27+Z*(z*1.17),
                     -Y*1.49+a*2.97+Z*(z*1.49),-Y*1.41+a*2.81+Z*(z*1.71-.28)],.148,gold,7)
    g.button(-Y*.74,X,Z,4.2,1.46,obsidian,36)
    g.hoop(-Y*1.39,X,Z,4.03,.22,.21,gold,36)
    g.hoop(-Y*1.51,X,Z,3.59,.131,.19,scarlet,36)
    g.ellipsoid(v(0,-1.62,1.39),(1.11,1.22,1.21),gold,18,8)
    g.ellipsoid(v(0,-1.91,-.44),(1.97,1.08,2.51),brass,18,8)
    for k in (-1,1):
        g.ellipsoid(v(.81*k,-2.32,-.61),(.99,.84,2.08),teal,18,10)
        g.button(v(.62*k,-2.63,1.87),X,Z,.187,.246,ink,10)
    g.button(v(0,-1.26,3.4),X,Z,1.13,.97,amber,20)
    g.finish("NightBeetle",2)


def crowns():
    g=Cast()
    # Two alternating rows of shaped lotus petals with relieved midribs.
    g.button(Z*.127,X,Y,3.62,.54,cream,24)
    g.ring(Z*.58,3.1,.42,gold,.271,24)
    g.lathe(O,[(.4,2.9),(1.3,1.74),(3.41,.84),(5.09,.076)],indigo,16)
    for i in range(12):
        a,b=rotate2(tau*i/12)
        h=4.16+.86*(i%2)
        rows=[]
        for t,w in [(0.,.61),(.29,.83),(.58,.68),(.82,.48),(1.,.026)]:
            p=a*(2.61-1.96*t*t)+Z*(.48+h*t)
            rows.append([p+b*w*x-a*(.21*x*x+.063*abs(x)) for x in (-1.,-.51,0.,.51,1.)])
        g.sheet(rows,turquoise if i%2 else cobalt)
        g.cable([row[2]+a*.013 for row in rows],.079,gold,6)
    g.button(Z*.01,X,Y,3.31,.27,brass,16)
    g.finish("LotusBud",1)

    g=Cast()
    # The obelisk tapers above the final line of hieroglyphs.
    g.taper(O,[(36.76,2.24,2.24),(37.49,2.41,2.41),(38.74,2.37,2.37),
               (39.82,2.73,2.73),(40.33,2.73,2.73)],indigo)
    for z,b,h,m in [(36.7,4.76,.39,gold),(37.43,4.89,.18,cream),(38.75,4.94,.37,turquoise),
                    (39.74,5.58,.22,brass),(40.26,5.51,.34,gold)]:
        g.block((0.,0.,z),(b,b,h),m)
    for j in range(4):
        a,b=rotate2(j*pi/2.)
        for k in range(-2,3):
            p=a*2.42+b*(k*.88)+Z*38.11
            g.plaque(p,b,Z,[(0.,.461),(.25,.0),(.0,-.46),(-.25,.0)],.211,gold)
        g.beam(a*1.88+Z*40.31,a*.16+Z*45.05,.081,amber_lamp,b,.149)
    g.finish("Electrum",1)

    g=Cast()
    # Fan of carnelian rays on the roofs of the column halls.
    g.lathe(O,[(-.74,4.81),(.31,4.61),(.69,3.54),(1.13,3.37)],sand,20)
    g.ring(Z*1.14,3.52,.243,gold,.19,20)
    p=Z*1.32
    for j in range(-6,7):
        a=X*cos(j*.181)-Z*sin(j*.181)
        b=X*sin(j*.181)+Z*cos(j*.181)
        h=6.9+1.6*cos(j*.686)
        g.plaque(p,a,b,[(-.07,1.52),(-.39,4.27),(-.61,h-.8),(0.,h),
                        (.61,h-.8),(.39,4.27),(.07,1.52)],.524,garnet if j%2 else scarlet)
        g.beam(p+b*2.,p+b*(h-.26),.086,gold,Y,.314)
    g.button(p,X,Z,2.38,1.33,obsidian)
    g.hoop(p-Y*.63,X,Z,2.08,.14,.23,gold)
    g.ellipsoid(p-Y*.54,(1.76,.81,1.76),amber,18,8)
    g.finish("RedFan",1)


def court():
    g=Cast()
    # Small textiles in a much larger masonry hall. Tension at the batten
    # keeps the stripe straight while the soft bottom hem bows in the breeze.
    for k in (-1,1):
        for j in (-1,1):
            p=X*k*35.+X*j*10.-Y*12.+Z*40.1
            g.beam(p+Y*3.,p-Y*1.,.51,brass)
            g.button(p-Y*1.01,X,Z,.918,.36,gold,12)
        g.tube(v(k*35.-12.,-12.,40.1),v(k*35.+12.,-12.,40.1),.29,gold,10)
        rows=[]
        for i in range(18):
            row=[]
            z=i/17
            for j in range(17):
                x=j/8.-1.
                y=12.+z*(2.3-.9*cos(x*9.+z*4.))+.67*sin(z*9.41)*z
                row.append(v(k*35.+x*9.58,-y,40.5-z*(29.-6.*abs(x))))
            rows.append(row)
        def pattern(i,j):
            x=min(j,15-j)
            if x==0 or i in (0,1,13,16):return gold
            if (i-7)**2+(7.5-j)**2<13.:return gold if i<9 else amber
            if x in (2,3) and i in (6,7):return turquoise
            return teal if i>13 or x==1 else indigo
        g.sheet(rows,pattern)
        for j in range(1,17,2):
            p=rows[-1][j]
            g.swept(p,p-Z*(1.74-.069*abs(j-8)),.084,.34,gold,7)
    # A three-dimensional falcon peering out of the gold lattice above
    # the exit. The visor follows the broad descending line of the feathers.
    p=v(0.,-9.76,22.26)
    g.plaque(p,X,Z,[(0.,-7.81),(6.1,-.66),(1.6,8.52),(-1.6,8.52),
                   (-6.1,-.66)],.89,indigo)
    for k in (-1,1):
        a=k*X
        g.plaque(p-Y*.57,a,Z,[(.11,4.32),(.03,6.1),(3.29,4.29),(5.32,-.61),
                 (2.31,-4.13),(.36,-3.93),(2.81,.93)],.391,gold)
        for i in range(5):
            g.beam(p+a*(2.34+i*.31)-Y*.89+Z*(-3.76+i*.76),
                   p+a*(3.28+i*.38)-Y*.89+Z*(-2.54+i*.76),.149,teal,Y,.169)
    g.ellipsoid(p-Y*1.68+Z*.61,(3.69,2.38,4.36),gold,30,13)
    for k in (-1,1):
        a=k*X
        g.plaque(p-Y*3.419,a,Z,[(.09,1.43),(1.97,2.88),(4.12,2.16),
                 (3.15,.84),(1.83,-2.36),(1.14,-1.62)],1.42,ink)
        g.plaque(p-Y*4.264,a,Z,[(.21,1.49),(1.88,2.57),(4.52,2.12),
                 (2.1,1.54),(.714,1.27)],.36,cream)
        q=p+a*1.71-Y*4.26+Z*1.04
        g.button(q,a,Z,.65,.201,turquoise,18)
        g.button(q-Y*.144,a,Z,.44,.126,cyan_lamp,18)
        g.plaque(p-Y*3.41,a,Z,[(1.36,-1.57),(1.71,-1.94),(1.54,-2.61),(.89,-2.14)],.82,brass)
    q=p-Y*4.
    rows=[]
    for y,z,r,h in [(0.,.21,1.13,1.21),(1.,-.37,1.12,1.31),(1.71,-1.17,.73,.96),(1.74,-2.69,.06,.12)]:
        rows.append([q+v(-r,-y,z),q+v(0.,-y,z+h),q+v(r,-y,z),q+v(0.,-y,z-h)])
    g.rings(rows,amber)
    g.finish("SunSilk",2)

    g=Cast()
    for k in (-1,1):
        q=X*23.*k-Y*8.
        for j in (-1,1):
            p=q+X*6.14*j
            g.beam(p+Y*1.34+Z*19.1,p-Y*.54+Z*19.1,.38,brass)
        g.tube(q-X*6.57+Z*19.1,q+X*6.57+Z*19.1,.26,gold,12)
        rows=[]
        for i in range(13):
            row=[]
            t=i/12
            for j in range(13):
                x=j/6.-1.
                row.append(q+v(x*4.2,-.581*t*(1.37+sin(7.*x+5.*t)),19.12-t*(17.18-3.4*abs(x))))
            rows.append(row)
        def pattern(i,j):
            x=min(j,11-j)
            if i in (0,9,11) or x==0:return gold
            return garnet if i==10 or x==1 else scarlet
        g.sheet(rows,pattern)
        # A woven lozenge follows the folds continuously across triangles.
        embroidery=[]
        for j in range(25):
            s=j/24
            t=.43+.261*cos(tau*s)
            x=.551*sin(tau*s)
            row=[]
            for width in (.76,1.08):
                u=x*width
                f=.43+(t-.43)*width
                y=-.581*f*(1.37+sin(7.*u+5.*f))
                row.append(q+v(u*4.2,y-.152,19.12-f*(17.18-3.4*abs(u))))
            embroidery.append(row)
        g.sheet(embroidery,cream)
        g.button(q+v(0.,-.773,11.67),X,Z,.979,.813,gold,20)
    g.finish("RoyalSilk",1)

    g=Cast()
    # Inset diamond on the blank faces between curves. Both surfaces are
    # modelled since the original ramps sometimes reverse their orientation.
    for side in (-1,1):
        a=side*Y
        n=side*X
        p=n*2.013+Z*5.61
        g.plaque(p,a,Z,[(-2.87,.31),(.0,3.37),(2.87,.31),(0.,-3.6)],.367,brass)
        g.plaque(p+n*.204,a,Z,[(-2.39,.31),(.0,2.91),(2.39,.31),(0.,-3.14)],.071,indigo)
        g.button(p+n*.291,a,Z,1.28,.174,gold,16)
        g.button(p+n*.384,a,Z,.99,.081,teal,16)
        g.plaque(p+n*.467,a,Z,[(-.72,.0),(.0,1.26),(.72,.0),(.0,-1.26)],.112,cream)
        for k in (-1,1):
            g.beam(p+a*3.39*k-Z*3.4+n*.167,p+a*3.39*k+Z*3.28-n*.243,.113,gold)
    g.finish("Sundial",1)


def raceme_axis(g,nodes,radii,n):
    """Continuous axial UVs for the fibres of each bent stem."""
    start=len(g.vertices)
    g.cable(nodes,radii,grass,n)
    arc=[0.]
    for p,q in zip(nodes,nodes[1:]):arc.append(arc[-1]+(p-q).length)
    for i,d in enumerate(arc):
        for j in range(n):
            g.skin[start+n*i+j]=(j/n,d/arc[-1],1.)


def raceme_tip(g,tip,axis,u,b,radius,length,level,shade):
    """A closed, rounded pollen head, with a planar chart through both poles."""
    n=(12,9,7,5)[level]
    segments=(7,5,4,3)[level]
    start=len(g.vertices)
    rows=[]
    for j in range(segments+1):
        a=(j/segments-.5)*pi*.998
        row=[]
        for i in range(n):
            x=cos(tau*i/n)*cos(a)
            y=sin(tau*i/n)*cos(a)
            row.append(tip+axis*(sin(a)*length)+radius*(u*x+b*y))
            g.skin[start+j*n+i]=(.5+.47*x,.5+.47*y)
        rows.append(row)
    g.rings(rows,shade)


def raceme_bell(g,end,axis,b,k,j,level):
    """Six flutes run from one sepal cup to a curled, scalloped lip.
    Keep the same centre line, taper and palette at all four distances.
    """
    u=b.cross(axis)
    phase=.336*j+.51*k
    opening=.53+.235*cos(j*1.632+k*.53)+.22*(1.-j/5.)
    profile=[(-.57,.034),(-.49,.082),(-.382,.171),(-.305,.217),
             (-.223,.238),(-.157,.245),(-.084,.216),(-.014,.166),
             (.056,.116+.048*opening),(.113,.094+.068*opening),
             (.156,.093+.076*opening),(.172,.084+.072*opening),
             (.151,.067+.067*opening),(.102,.063+.046*opening),
             (.054,.038)]
    cuts=(range(15),(0,2,3,5,7,8,10,11,12,14),(0,2,4,6,8,11,14),(0,3,5,7,10,14))
    n=(30,18,12,7)[level]
    start=len(g.vertices)
    rows=[]
    for row,h in enumerate(cuts[level]):
        z,r=profile[h]
        sheet=[]
        for i in range(n):
            turn=i*tau/n
            azimuth=phase+turn+(z+.2)*.253
            rib=0. if level==3 else .5-.5*cos(turn*6.)
            rim=max(0.,min(1.,(h-7)*.244))
            w=r*(.951+.067*rib+.121*rim*rib)
            w*=1.+.027*sin(turn*3.+phase+.43*h)
            tip=z+rim*(.061*opening*(rib-.39)+.012*sin(turn*2.+phase))
            sheet.append(end+axis*tip+(u*cos(azimuth)+b*sin(azimuth))*w)
            g.skin[start+row*n+i]=(i/n,h/14.,1.)
        rows.append(sheet)
    g.rings(rows,orange if k else yellow)
    center=end+axis*.158
    tone=bud if k else cream
    raceme_tip(g,center,axis,u,b,.072,.149,level,tone)
    if level<2:
        for i in range(3):
            a=phase+tau*i/3.
            direction=u*cos(a)+b*sin(a)
            left=b*cos(a)-u*sin(a)
            slope=(axis+direction*.362).normalized()
            mark=end+axis*(.218+.021*cos(a)) +direction*(.091+.017*opening)
            stem=end+axis*.012+direction*.011
            # The filaments and their heads touch inside the bell even
            # on a windy frame. Their independent tips catch the sun.
            start=len(g.vertices)
            g.swept(stem,mark,.019,.012,tone,6)
            for section in range(2):
                for f in range(6):
                    g.skin[start+section*6+f]=(.35+.021*f,.38+.22*section)
            raceme_tip(g,mark,slope,left,slope.cross(left),.032,.053,level+2,tone)


def agave_flowers(level):
    g=Cast()
    g.skin={}
    g.grain_chart=True
    n=(16,12,8,6)[level]
    segments=(5,3,2,1)[level]
    for k in (0,1):
        p=v(.37*k,.79*k,6.1-k*1.72)
        a,_=rotate2(5*2.39)
        q=p+Z*(5*.279)
        end=q+a*.535+Z*.56
        stem=[-Z*.76,p*.38-X*.161,p*.738+Y*.079,p,p+Z*1.14,q-Z*.041,q.lerp(end,.36)-Z*.08,q.lerp(end,.72),end]
        nodes=list(garden_curve(stem,segments))
        arc=[0.]
        for prev,tip in zip(nodes,nodes[1:]):arc.append(arc[-1]+(tip-prev).length)
        radii=[.172-.119*d/arc[-1] for d in arc]
        raceme_axis(g,nodes,radii,n)
        for j in range(6):
            a,b=rotate2(j*2.39)
            q=p+Z*(j*.279)
            end=q+a*(1.-.093*j)+Z*.56
            path=[q,q.lerp(end,.36)-Z*.08,q.lerp(end,.72),end]
            if j<5:raceme_axis(g,list(garden_curve(path,segments)),.058,max(5,n-3))
            raceme_bell(g,end,(end-q).normalized(),b,k,j,level)
    label="NileAgave"+("_Form"+str(level) if level else "")
    assert len(g.skin)==len(g.vertices)
    g.finish(label,0,mode=1,angle=1.36)


def courtyard_plants():
    rng=random.Random(938)
    # Reserve the original leaf random samples so the rocks stay unchanged.
    for _ in range(21):rng.random()
    for level in range(4):agave_flowers(level)

    g=Cast()
    # Broken limestone and fragments of fallen gate, sunk into both dunes.
    for x,y,z,height,tilt in [(0.,.3,1.1,3.4,.31),(3.,1.,.71,2.6,.59),(-3.52,1.7,.31,1.1,-.38)]:
        a,b=rotate2(tilt)
        p=v(x,y,z)
        rows=[]
        for t,w in [(-5.3,1.21),(-.21,1.07),(height*.86,.96),(height,.84)]:
            rows.append([p+a*(w*u)+b*(w*v0)+Z*(t+.14*u+.17*v0) for u,v0 in
                         [(-1.9,-1.3),(1.28,-1.3),(1.93,-.62),(1.96,1.54),(-1.4,1.52),(-1.94,.76)]])
        g.rings(rows,sand if x else cream)
    for j in range(7):
        a=az(tau*j/7.)
        g.ellipsoid(a*rng.uniform(3.1,4.33),(1.94,.93,1.14),marble if j%3 else sand,8,4)
    g.finish("FallenGate",0)


def gallery():
    """A low relief across each 30.4 m bay above the lower gallery.
    Leave a broad expanse of warm limestone around each of the suns.
    The wings shade the inlay beneath them and follow the lintel above.
    """
    g=Cast()
    for z,col,w,d in ((1.85,brass,.097,.083),(1.69,indigo,.166,.081),
                      (1.51,gold,.057,.054),(-1.482,terracotta,.129,.054),
                      (-1.623,brass,.057,.064)):
        g.block((0.,-d*.24,z),(30.39,d,w),col)
    # A thin crest and foot moulding carry the alternating glazed tiles.
    for j in range(24):
        x=(j-11.5)*30.4/24.
        g.box(v(x,-.088,1.67),X*.548,Z*.078,Y*.043,brass if j%3 else turquoise)
    for side in (-1,1):
        a=X*side
        g.plaque(-Y*.048,a,Z,[(.86,.34),(2.72,.87),(5.4,.772),
                  (9.17,1.27),(7.7,.32),(3.23,-.16),(1.23,-.7)],.143,terracotta)
        g.plaque(-Y*.141,a,Z,[(1.21,.39),(2.81,.762),(5.36,.641),
                  (8.81,1.13),(7.66,.47),(3.1,-.027),(1.087,-.53)],.09,gold)
        g.plaque(-Y*.213,a,Z,[(1.37,.338),(2.81,.66),(5.31,.53),
                  (8.38,.997),(7.653,.572),(3.016,.113),(1.239,-.321)],.086,indigo)
        for k in range(10):
            t=k/9.
            x=1.5+5.22*t
            z=-.21+.769*t
            end=-.96+.624*t
            p=a*x
            outline=[(-.213,z),(.32,z+.061),(1.234,end+.147),(.894,end-.093),(.492,end-.147)]
            g.plaque(p-Y*.096,a,Z,outline,.193,brass)
            g.plaque(p-Y*.218,a,Z,[(-.094,z-.053),(.253,z+.011),(.999,end+.125),
                     (.825,end-.011),(.572,end-.065)],.074,turquoise if k%4==0 else clay)
        # Recessed lotus capitals break up the long plain stretches.
        p=a*11.74
        g.plaque(p-Y*.041,a,Z,[(-1.53,.61),(-1.016,-.42),(-.28,-.85),(.28,-.85),
                 (1.016,-.42),(1.53,.61),(.58,.387),(0.,1.16),(-.58,.387)],.127,terracotta)
        for k in (-1.,1.):
            g.plaque(p-Y*.128,a*k,Z,[(.16,-.661),(.57,.231),(1.296,.492),(.864,-.339)],.118,brass)
            g.plaque(p-Y*.201,a*k,Z,[(.327,-.527),(.624,.18),(1.129,.348),(.786,-.264)],.052,indigo)
        g.plaque(p-Y*.154,a,Z,[(0.,1.026),(.438,.271),(0.,-.549),(-.438,.271)],.149,gold)
        g.plaque(p-Y*.242,a,Z,[(0.,.77),(.289,.257),(0.,-.367),(-.289,.257)],.064,turquoise)
        g.block(p-Y*.117-Z*.916,(1.27,.261,.183),brass)
        g.block(p-Y*.101-Z*1.14,(.98,.224,.177),indigo)
        for t in (9.49,14.18):
            p=a*t-Z*.21
            g.button(p-Y*.029,X,Z,.319,.157,brass,16)
            g.button(p-Y*.111,X,Z,.214,.124,garnet,16)
    g.button(-Y*.134,X,Z,1.29,.274,indigo,36)
    g.hoop(-Y*.269,X,Z,1.19,.084,.093,gold,36)
    g.hoop(-Y*.274,X,Z,.957,.043,.083,brass,36)
    g.ellipsoid(-Y*.213,(.834,.188,.834),garnet,32,12)
    g.arc(-Y*.398,X,Z,.4,.52,0.,pi,.083,gold,18)
    for j in range(3):
        g.block((0.,-.407,-.069-.148*j),(1.05-.152*j,.084,.092),gold)
    g.finish("SolarFrieze",1)


def model():
    bulkheads.make(6)
    gallery()
    emblems()
    crowns()
    court()
    courtyard_plants()


def place(s):
    bulkheads.install(s,6)
    dunes=s.key=="ed1"
    for m in s.anchors("GalleryScreen"):
        for side in (-1,1):
            for j in range(4):
                s.attach("SolarFrieze",m,(14.46*side,21.+30.4*j,20.18),turn=side*pi/2.)
    for m in s.anchors("SunGate"):
        s.attach("Daybreak" if dunes else "NightBeetle",m,(0.,-5.73,18.55))
        if not dunes:s.attach("RoyalSilk",m)
    for m in s.anchors("Lotus"):
        if s.rng.random()<(.73 if dunes else .29):s.attach("LotusBud",m,(0.,0.,23.71))
    for m in s.anchors("Obelisk"):
        s.attach("Electrum",m)
    for m in s.anchors("Hypostyle"):
        if s.rng.random()<.58:s.attach("RedFan",m,(0.,0.,34.13),1.32)
    for m in s.anchors("SunCourt"):
        s.attach("SunSilk",m)
    for j,m in enumerate(s.anchors("Rampart")):
        if j%3!=2:s.attach("Sundial",m)
    for m in s.anchors("Palm"):
        for j in range(1+s.rng.randrange(3)):
            pos=m[3]+m[0]*s.rng.uniform(-7.,6.)+m[2]*s.rng.uniform(-6.,6.)
            r=s.rng.uniform(.51,1.31)
            s.plant("NileAgave",pos,s.rng.random()*tau,r,radius=2.61*r)
    for d in range(11,int(s.length),22):
        p,a,w=s.at(d)
        side=s.rng.choice((-1,1))
        offset=w+s.rng.uniform(8.,39.)
        q=p+a[0]*offset*side
        if not -9.<p[1]-s.floor(q)<49.:continue
        r=s.rng.uniform(.68,1.51)
        if s.plant("FallenGate",q,s.rng.random()*tau,r,4.7*r):
            if s.rng.random()<.67:
                s.plant("NileAgave",q-a[0]*5.77*r*side+a[2]*4.3,s.rng.random()*tau,r*.86,1.67*r)
