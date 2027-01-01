"""Tree roots, greenhouse and sawmill for the two forest circuits."""
from worlds import *
from timber_yard import timber_yard


def greenhouse():
    # A ribbed circular greenhouse encloses the 270 degree climb. Wide
    # portals cut through the lower and upper rings for each road.
    g=Model()
    panel=Model()
    n=48
    for j in range(n):
        a,b=[az((j+t)*tau/n) for t in (0,1)]
        for t,h in [(85.,83.),(111.,108.),(136.,129.)]:
            g.beam(a*h+Z*t,b*h+Z*t,.98,teal)
        g.beam(a*125.+Z*77.,a*129.+Z*136.,.44,white)
        for t in (88.,122.):
            g.beam(a*124.+Z*t,b*124.+Z*t,1.17,steel,Z,.83)
            g.beam(a*123.1+Z*t,b*123.1+Z*t,.45,cyan,Z,.77)
        # Keep the canopy open to the sky.
        if j%4==0:
            g.cable([a*125.+Z*80.,a*125.+Z*122.,a*123.+Z*134.,a*100.+Z*143.,a*66.+Z*149.],1.27,silver,8)
            g.beam(a*85.+Z*85.,a*125.+Z*79.,1.16,steel)
            g.beam(a*85.+Z*85.,a*108.+Z*111.,1.16,steel)
        p=a*125.;q=b*125.
        panel.plate([p+Z*76.,q+Z*76.,q+Z*122.,p+Z*122.],window)
        if j<=7 or 20<=j<=26 or j>=36:
            g.beam(p+Z*76.,q+Z*76.,1.34,steel)
            if j in [1,5,21,23,36,45]:
                g.beam(p-Z*91.,p+Z*76.,1.7,white)
                g.beam(p+Z*35.,p+Z*76.,2.05,steel)
                g.beam(p-a*2.+Z*43.,p-a*2.+Z*67.,.34,cyan)
            continue
        g.beam(p-Z*86.,p+Z*86.,1.3,steel)
        for t in (-14.,21.,46.,74.):
            g.beam(p+Z*t,q+Z*t,1.07,silver)
            g.beam(p-a+Z*t,q-b+Z*t,.33,cyan,Z,.47)
        panel.plate([p-Z*30.,q-Z*30.,q+Z*76.,p+Z*76.],window)
    g.ring(Z*149.,66.,1.41,steel,.8,48)
    g.ring(Z*148.,66.,.48,cyan,.67,48)
    g.obj("Nursery")
    panel.obj("Condensation",True)


def plantains():
    """Long folded leaves in the first two turns of the greenhouse.
    Surveyed ribs run through all four forms. The splits near the tips open
    towards the edge and end well before the heavy midrib.
    """
    from figwood import ambient,suffix
    rng=random.Random(74187)
    forms=[Model() for _ in range(4)]
    for g in forms: g.skin={}
    for j in range(7):
        a,b=rotate2(2.4*j)
        start=Z*rng.uniform(-3.,-1.)
        width=rng.uniform(1.47,3.3)
        height=rng.uniform(8.,16.)
        reach=rng.uniform(4.5,10.)
        bend=rng.uniform(-4.2,4.2)
        droop=rng.uniform(3.,7.)
        # Reserve sway clearance at the inside of the last uphill turn.
        # Limit the combined sweep, including the sideways curve.
        spread=min(1.,9.45/(reach*reach+bend*bend)**.5)
        reach*=spread
        bend*=spread
        def axis(t):
            return start+a*(t**1.45*reach)+Z*(t*height+sin(pi*t)*droop)+b*(t*t*bend)
        for level,g in enumerate(forms):
            steps=(39,26,13,13)[level]
            sides=(10,6,4,2)[level]
            veins=(26,13,13,7)[level]
            g.cable([axis(i/veins) for i in range(veins+1)],
                    [.18-.143*i/veins for i in range(veins+1)],jade,(9,7,5,3)[level])
            offset=len(g.vertices)
            for i in range(steps+1):
                t=i/steps
                p=axis(t)
                h=max(.002,sin(t**1.15*pi))**.61*width
                v1=Z*cos(t*1.2)-a*sin(t*1.2)
                v2=b+v1*(.36*sin(t*4.7+j))
                for k in range(sides+1):
                    u=2.*k/sides-1.
                    edge=abs(u)
                    # Preserve the torn silhouette at 13-row anchors. In
                    # the finest mesh a small curl lifts the lip on one side.
                    slot=(7+(j*3+int(u<0.))%3 if i*2<1.53*steps else 10+(j+int(u>0.))%3)
                    notch=max(0.,1.-abs(t*13.-slot)*2.87)
                    rip=.26+.196*(.5+.5*sin(j*91.42+slot*8.137+u))
                    # Pull at the edge monotonically, retaining separate
                    # columns all the way to the very narrow tip.
                    fold=u*(1.-notch*rip*(.63+.37*edge))
                    curl=sin(31.*t+.46*j+u)*.06+sin(54.*t+.73*j)*.021
                    crease=.53*abs(fold)+(.14*sin(t*26.+j)+curl*edge)*fold*fold
                    crease+=.067*sin(5.1*edge)*(1.-edge)*sin(pi*t)
                    g.skin[len(g.vertices)]=(fold,t)
                    g.vertices.append(p+v2*(fold*h)+v1*(crease*h))
                if i:
                    row=offset+(i-1)*(sides+1)
                    for n in range(row,row+sides):
                        g.face((n,n+sides+1,n+sides+2,n+1),leaf if j%2 else green)
    for level,g in enumerate(forms):
        ob=g.obj("Banana"+suffix(level),True)
        ambient(ob,(18,12,8,6)[level])
    return rng


def canopy():
    r=plantains()
    import figwood
    g=figwood.Grove(seed=813)
    # Broad, twisted strangler-fig climbing across both guard rails.
    centers=[v(-29.,-2.,-85.),v(-26.,-2.,-16.),v(-23.,-2.,-4.),v(-20.,1.,6.),
             v(-18.,3.,14.),v(-11.3,3.,18.),v(-6.,2.,18.7),v(0.,-.43,17.4),
             v(8.,0.,15.4),v(15.,2.,14.5),v(20.,4.,11.8),v(23.,5.,4.),
             v(25.,5.,-6.),v(29.,5.,-17.),v(32.,5.,-74.)]
    sizes=[10.,10.,8.,6.4,5.24,4.82,4.54,4.64,4.2,4.1,4.6,6.,6.7,7.9,8.52]
    g.root(centers,sizes,bark,23)
    for i in range(7):
        phase=i*.938
        offsets=[]
        for j,c in enumerate(centers):
            d=(centers[min(j+1,len(centers)-1)]-centers[max(0,j-1)]).normalized()
            a=d.cross(Y).normalized();b=d.cross(a)
            theta=j*.37+phase+.22*sin(j*.91+i)
            offsets.append(c+(a*cos(theta)+b*sin(theta))*(sizes[j]*.93))
        g.root(offsets,[z*r.uniform(.09,.23) for z in sizes],jade if i==3 else bark,8)
    for j in range(24):
        p=r.choice(centers[4:11])+v(r.uniform(-2.,2.),-3.,-1.)
        l=min(p.z-8.3,r.uniform(3.44,10.8))
        g.root([p,p-Z*l*.31+Y*.42,p-Z*l*.77+X*.41,p-Z*l],[.17,.145,.117,.037],jade,5)
    figwood.crown_bridge(g,centers,sizes,False)
    g.obj("FigArch")
    from canopy import Crown
    from leaflets import Branches
    tiers,sprays,axils=figwood.strangler()
    g=Crown()
    boughs=Branches(g.forms,90834,"Raincrown")
    # Train 176 shoots on the lower shoulders, leaving 352 on the
    # inner leaders. The underside is visible on the two wall rides.
    for j,(p,a,b) in enumerate(tiers):
        inside=j%2==1
        for k in range(4):
            t=j*.66+k*1.57
            axis=az(t)*(6.43 if inside else 7.87)+a*(.06 if inside else 1.94)
            lift=1.42+2.55*sin(t*1.72) if inside else 1.77+4.41*sin(t*1.59)
            boughs.fork(p,axis+Z*lift,6.51,0,8 if inside else 12)
    for j,(p,a,b) in enumerate(sprays):
        for k in (-1,1):
            axis=a*4.28+b*(k*3.61)+Z*(1.71*sin(j*2.57+k)-.48)
            boughs.fork(p,axis,3.98,0,9)
    for j,(p,a,b) in enumerate(axils):
        axis=a*(3.46+.47*sin(j*.95))+b*3.63+Z*(1.71*sin(j*1.7)-.65)
        boughs.fork(p,axis,3.98,0,8)
    g.plant("Raincrown")


def build():
    timber_yard()
    greenhouse()
    canopy()
