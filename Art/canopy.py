"""Broadleaf and polar vegetation. Surface sheets follow the ribs of
branches in three dimensions. The layered branches are not camera sprites."""
from worlds import Model, X, Y, Z, O, v, rotate2, az, pi, tau, sin, cos, bark, jade, bronze, timber
from pinnae import grow as palm_frond
from rosette import tuft
import random
rng=random.Random(9217)
rand=rng.uniform


class Cards(Model):
    """A rib keeps its length and twist at all ranges. On a near tree use
    extra cross sections along both the curved spine and its rolled edges.
    Distant branches use the same end points and still turn in the breeze."""
    def __init__(self):
        super().__init__()
        self.card_uv={}

    def ribbon(self,curve,steps,folded,rolled=False):
        start=len(self.vertices)
        sides=(-1.,-.51,0.,.51,1.) if rolled else ((-1.,0.,1.) if folded else (-1.,1.))
        for row,t in enumerate(steps):
            middle,width,drop=curve(t)
            for k in sides:
                # The outer edge and centre vein are fixed. A rounded lip
                # changes only the profile between those two lines.
                depth=abs(k)*(.79+.21*abs(k)) if rolled else abs(k)
                if not folded:
                    depth=.52
                self.card_uv[len(self.vertices)]=(-1.-(k+1.)*.5,t)
                self.vertices.append(middle+width*k-Z*depth*drop)
        stride=len(sides)
        for i in range(len(steps)-1):
            for k in range(stride-1):
                j=start+i*stride+k
                self.face([j,j+1,j+stride+1,j+stride],39)


class Crown:
    """Construct every form in the same pass, consuming the random stream
    only once. The silhouette is shared across the four viewing ranges."""
    def __init__(self):
        self.forms=[Cards() for _ in range(4)]

    def sheet(self,p,axis,side,arch=0.,fold=.13,n=3):
        drop=side.length*fold
        def curve(t):
            return p+axis*t+Z*arch*sin(t*pi),side,drop
        steps=max(3,n+1)
        self.forms[0].ribbon(curve,[i/steps for i in range(steps+1)],True,n>=3)
        self.forms[1].ribbon(curve,[i/n for i in range(n+1)],True)
        if n>=5:  # Palm tips are narrow. Keep a smooth arc in silhouette.
            self.forms[2].ribbon(curve,(0.,.241,.513,.74,1.),True)
            self.forms[3].ribbon(curve,(0.,.339,.661,1.),True)
        else:
            bent=(0.,.5,1.) if abs(arch)>.14 else (0.,1.)
            self.forms[2].ribbon(curve,bent,drop>.88 or (n==3 and side.length<2.8))
            self.forms[3].ribbon(curve,(0.,1.) if abs(arch)<.94 else (0.,.5,1.),drop>1.61)

    def fan(self,p,a,b,reach,width,h,sag,side,yaw):
        def curve(t):
            elbow=-sag*sin(t*2.59)+.22*sag*t*t
            station=p+a*reach*t+b*(reach*yaw*t*t)+Z*(h*t+elbow)
            return station,b*width+Z*side,width*(.58+.49*t)
        self.forms[0].ribbon(curve,(0.,.19,.39,.59,.79,1.),True,reach>4.)
        self.forms[1].ribbon(curve,(0.,.39,.79,1.),True)
        # Keep the central crease even in the outer snow skirts. A flat
        # quad here would visibly open a gap under each whorl of needles.
        self.forms[2].ribbon(curve,(0.,.39,.79,1.) if sag>1.16 else (0.,.49,1.),True)
        # Keep the low point at the same height. A single flat section
        # makes narrow upper fans vanish in a horizontal view.
        self.forms[3].ribbon(curve,(0.,.49,1.) if sag>.27 else (0.,1.),True)

    def cable(self,pts,r,m,n):
        for i,g in enumerate(self.forms):
            width=max(r)
            if i>=2 and width<.23:continue
            if i==3 and width<1.01 and len(pts)<=3:
                pts=[pts[0],pts[-1]]
                r=[r[0],r[-1]]
            sides=[n*2,n,max(3,n//2),max(3,n//3)][i]
            if width>1.5 or len(pts)>6:
                sides=max(sides,6 if i==2 else 5)
            g.cable(pts,r,m,sides)

    def ring(self,p,r,w,m,d,n):
        # The ringlets along a palm are just 7 cm wide.
        self.forms[0].ring(p,r,w,m,d,n*2)
        self.forms[1].ring(p,r,w,m,d,n)

    def ellipsoid(self,p,size,m,n,s):
        self.forms[0].ellipsoid(p,size,m,n*2,s*2)
        self.forms[1].ellipsoid(p,size,m,n,s)
        self.forms[2].ellipsoid(p,size,m,4,3)

    def lathe(self,p,profile,m,n):
        for i,g in enumerate(self.forms):
            g.lathe(p,profile,m,[n*2,n,6,4][i])

    def plant(self,label):
        for i,g in enumerate(self.forms):
            ob=g.obj(label+("_Form"+str(i) if i else ""),[39,bark,timber,38])
            if hasattr(g,'skin'):
                from figwood import ambient
                ambient(ob,(14,10,8,6)[i])


def palm_stem(g,path):
    """Continuous curved stem with old leaf scars rather than floating rings.

    The first axis of Palm Tree Bark winds once around the stem. The other
    follows arc length, including the bend. All four stages use the same
    spine, flare at the foot and broader crownshaft.
    """
    from figwood import frames
    radii=[1.,.72,.60,.51,.45,.406,.38,.344,.32,.28,.35]
    spline=frames(path,radii,12)
    for level,model in enumerate(g.forms):
        model.skin={}
        n=(25,16,10,7)[level]
        start=len(model.vertices)
        rows=[]
        for p,a,b,axis,r,arc,z in spline[::(1,2,6,12)[level]]:
            row=[]
            for j in range(n):
                u=j/n
                azimuth=tau*u+.016*arc
                # Scars wander with the tilt of each former leaf socket.
                phase=arc*7.93+sin(arc*1.17)*.79+.67*cos(azimuth+arc*2.39)
                folds=.034*cos(azimuth*3.+z*.51)+.018*sin(azimuth*5.-z*.59)
                ridge=max(0.,cos(phase)*.71+.29)
                if level<2:
                    folds+=.098*ridge*ridge-.04*cos(phase-.91)
                width=r*(1.+folds)
                if z>8.5:width+=.216*((z-8.5)/1.5)**2
                row.append(p+(a*cos(azimuth)+b*sin(azimuth))*width)
                model.skin[start+len(rows)*n+j]=(u,arc/6.78,1.)
            rows.append(row)
        model.rings(rows,bark)


def forest():
    g=Crown()
    path=[v(.079*i+.72*sin(i*.36),.007*i*i,i*1.67-.83) for i in range(11)]
    palm_stem(g,path)
    for i in range(19):
        angle=i*2.39
        d,s=rotate2(angle)
        tilt=(i%5)*.24-.48
        tip=d*rand(6.7,10.43)+Z*(tilt*7.-2.4)
        side=s*rand(1.47,2.52)+Z*rand(-.73,.73)
        palm_frond(g,path[-1],tip,side,rand(1.33,2.8),i)
    for i in range(6):g.ellipsoid(path[-1]+az(i*tau/6.)*.73-Z*.61,(.39,.44,.67),bronze,7,4)
    g.plant("Palm")
    g=Crown()
    for i in range(19):
        a,b=rotate2(i*2.395)
        lift=rand(-.6,.6)
        tuft(g,O,a*(3.46-lift*2.7)+Z*(2.85+lift*3.1),b*rand(1.06,2.11)+Z*rand(-.41,.41),rand(.61,1.66),i)
    g.plant("Bush")
    from figwood import Grove
    from leaflets import Branches
    def broadleaf(tree,label,lift=0.):
        g=Crown()
        wood=Grove(g.forms,seed=220+tree)
        twigs=Branches(g.forms,13208+tree,label)
        buds=Branches(g.forms,43089+tree,label)
        chart=(2,0,1)[tree]
        bend=az(2.4*tree)
        crown=Z*rand(25.,31.)+bend*rand(1.,3.7)
        shoulder=Z*lift
        trunk=[-Z*3.3,O,crown*.16-bend]
        radii=[3.61,3.2,2.14]
        if lift:
            # Glasshouse specimens are trained above the flowers. Raise
            # the first fork and keep the leaf blades in natural proportion.
            trunk.extend([Z*(lift*.55)-bend*1.39,shoulder-bend*2.35,
                          shoulder+crown*.16-bend*1.96])
            radii.extend([2.11,1.98,1.88])
        trunk.extend([shoulder+crown*.36-bend*1.6,shoulder+crown*.63,
                      shoulder+crown*.87,shoulder+crown])
        wood.limb(trunk,radii+[1.71,1.42,.94,.46],bark,
                  (32,19,10,7),(6,3,2,1),ribs=.183,twist=.216,knots=6)
        for i in range(8):
            a=az(i*2.395)
            foot=a*4.74+Z*(.29*sin(2.41*i))
            wood.limb([Z*(7.61+1.93*sin(1.73*i))-bend*.91+a*.86,
                       a*2.21-bend*.42+Z*2.84,foot,a*8.29-Z*2.1],
                      [1.01,1.33,1.31,.26],bark,(13,8,5,4),(3,2,1,1),
                      ribs=.117,twist=.161,oval=.74,axis=tau*i/8.)
        for i in range(17):
            a,b=rotate2(i*2.39+.22*tree)
            c=i/16
            p=shoulder+crown*(.35+c*.58)-bend*(1.-c)*1.3
            elbow=p+a*rand(2.,4.)+Z*rand(2.,4.)
            q=p+a*(rand(7.21,11.67)-3.4*c)+Z*rand(5.2,9.3)
            # Let the wood swell at each socket, and carry the shoulder
            # around the corner to the first fork, underneath its leaf mass.
            root=p-a*.22-Z*1.21
            bulge=p.lerp(elbow,.34)-a*.42+b*(.317*sin(i*1.76))
            wood.limb([root,bulge,elbow,q],[.87-.26*c,1.2-.41*c,.66,.173],bark,
                      (13,8,5,4),(3,2,1,1),ribs=.163,twist=.247,oval=.873)
            if i%2==0:
                bud=elbow.lerp(q,.73)+b*2.051+Z*.66
                wood.limb([elbow-Z*.57,elbow+b*1.43,bud,bud+a+Z*1.81],
                          [.56,.38,.21,.066],bark,(8,6,4,3),(2,1,1,1),ribs=.133)
                buds.fork(bud+a+Z*1.81,a*2.71+b*1.41+Z*1.65,2.77,chart,5)
            for j in range(4):
                t,u=rotate2(2.28*j+i*1.75)
                axis=t*rand(4.,8.42)+Z*rand(.66,4.87)
                radius=rand(2.86,5.63)
                # Independent growth stream. Keep the trunk and all main
                # fork stations at the originally surveyed coordinates.
                for _ in range(3):rng.random()
                twigs.fork(q,axis,radius,chart)
            if not i%3:
                weight=rand(6.,14.)
                sweep=[q,q-Z*weight*.33+a*1.6,q-Z*weight+a*1.5]
                for form,n in zip(g.forms,(8,6,4,3)):
                    form.cable(sweep,[.153,.086,.016],jade,n)
                for j in range(4):
                    t=.21*j
                    p=sweep[0].lerp(sweep[1],t/.33) if t<.33 else sweep[1].lerp(sweep[2],(t-.33)/.67)
                    twigs.pendant(p,b*1.58-Z*2.87,a,chart)
        g.plant(label)

    for tree,label in enumerate(("Canopy","RainTree","Kapok")):
        state=rng.getstate()
        broadleaf(tree,label)
        if tree>0:
            later=rng.getstate()
            rng.setstate(state)
            broadleaf(tree,("HighAlbizia" if tree==1 else "HighKapok"),24.6)
            rng.setstate(later)
    spruce()

def spruce():
    # Irregular whorls carry overlapping, pendulous branches. The central
    # spine bears the snow and the combs of needles droop down on either
    # side. No flat vertical cross cards are visible in profile.
    g=Crown()
    g.lathe(O,[(-3.2,.73),(.25,.622),(2.3,.46),(13.,.37),(25.93,.077)],bark,9)
    def fan(p,a,b,reach,width,h,sag):
        side=rand(-.16,.16)*width
        yaw=rand(-.23,.23)
        g.fan(p,a,b,reach,width,h,sag,side,yaw)
    for layer in range(16):
        t=layer/16.
        n=8 if layer<11 else 7
        phase=layer*2.399+rand(-.11,.11)
        for j in range(n):
            a,b=rotate2(phase+(j+rand(-.15,.15))*tau/n)
            p=Z*(4.1+t*21.74+rand(-.34,.31))
            length=rand(6.26,8.94)*(1.-.91*t)**.832
            rise=rand(-.42,-.19)*length+.96*t**2
            droop=rand(.116,.26)*length
            fan(p,a,b,length,rand(.397,.55)*length,rise,droop)
            # Smaller lower lateral twigs show through gaps under the cap.
            if layer<11 and (j+layer)%3==0:
                q=p+a*(length*.329)+Z*(.33*rise-.76*droop)
                off=(-1 if j%2 else 1)*.39
                g.sheet(q,(a+b*off)*length*.52-Z*length*.28,b*length*.259,-.20,.61,2)
    for j in range(11):
        a,b=rotate2(j*2.39)
        fan(Z*(24.6+j*.176),a,b,rand(.53,1.27),rand(.52,1.1),rand(.91,2.1),.29)
    g.plant("Fir")
