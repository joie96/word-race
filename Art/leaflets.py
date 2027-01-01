"""Blender authoring for broadleaf crowns and feathered umbrella trees.

Seeded real branch sockets are shared by all four mesh levels. A shoot is
one of the eight CC0 sprigs in Environment/sprays.gd. In the foreground,
each blade bends separately about its petiole. Farther away only the fold
of the whole shoot remains. The trunk, leaf positions and atlas do not swap.
"""
from math import cos,sin,pi,tau
from random import Random
from worlds import X,Y,Z,az,rotate2


def unit(d):
    assert d.length_squared>1.e-8
    return d.normalized()


def limit(p,q):
    # The upper deck passes over these branches of the low umbrella trees.
    radius=p.xy.length
    if radius<=18.53 or p.z<=26.7:
        return p
    high=min(1.,(p.z-26.7)*.34)
    return p.lerp(q-Z*.49,min(.73,(radius-18.53)*.21)*high)


class Branches:
    def __init__(self,forms,seed,kind):
        self.forms=forms
        self.rng=Random(seed)
        self.kind=kind
        self.acacia=kind=="Acacia"
        self.fig=kind=="Raincrown"
        self.id=0

    def shoot(self,p,spine,side,width,bend,column,variant,base=None):
        """A narrow spine, folded paired blades, one raised terminal leaf.
        The diagonal splits stay in the transparent space *between* scans.
        No face is forced to look at the camera.
        """
        axis=unit(spine)
        side=unit(side-axis*axis.dot(side))
        norm=unit(side.cross(axis))
        if norm.z<0.:
            side=-side
            norm=-norm
        r=self.rng.uniform
        curl=r(.14,.43)
        twist=r(-.67,.67)
        flip=1 if self.rng.random()<.5 else -1
        shear=r(-.36,.37)
        stems=[r(-.301,.301) for _ in range(6)]
        self.id+=1
        # The next sheet's three or two rows. Keep this table shared
        # between mesh generation and the projection of the finer sheet.
        widths=(.829,.987,.963) if column==3 else (.889,.984,.674)
        end_widths=(.928,.989) if column==3 else (.984,.918)
        sheets=(((0.,.48,1.),widths),((0.,.48,1.),widths),((0.,1.),end_widths))
        frames=[{} for _ in self.forms]
        for lod,g in enumerate(self.forms):
            tag=57 if self.acacia else 39
            vein={}
            def point(x,t,section=-1,middle=False,keel=0.):
                if not x and t in vein:return vein[t]
                w=abs(x)
                s=x*flip
                a=t*twist
                f=cos(a)*side+sin(a)*norm
                n=cos(a)*norm-sin(a)*side
                roll=-curl*w*min(1.,t*3.1)*(.37+.65*t)
                if section>=0:
                    roll+=(stems[section]+(.147 if middle else -.04))*w
                m=p+spine*t+bend*(4.*t*(1.-t))+side*(shear*t*t*width)
                v=m+width*(f*(0. if keel else s)+n*(keel if keel else roll))
                if self.acacia:v=limit(v,base)
                i=len(g.vertices)
                g.vertices.append(v)
                frames[lod][i]=(x,t)
                if not x:vein[t]=i
                u=(column+.5+x*.5)*.25
                chart_v=(variant+1.-min(.999,max(.001 if column==3 else .015,t)))*.5
                if self.acacia:g.skin[i]=(u,chart_v)
                else:g.card_uv[i]=(-1.-u,1.-chart_v)
                return i
            def strip(rows,reverse=False):
                for a,b in zip(rows,rows[1:]):
                    for j in range(len(a)-1):
                        f=(a[j],a[j+1],b[j+1],b[j])
                        faces=(f,) if lod==0 else (f[:3],(f[0],f[2],f[3]))
                        for tri in faces:
                            g.face(tri[::-1] if reverse!=(flip<0) else tri,tag)
            if lod==0 and column!=3:
                # The six blades have their own rolled edges. Adjacent
                # sections share the central vein. Cut only empty corners,
                # leaving at least 17 texels for the BC7 filters at full size.
                bends=(.145,.13 if (column,variant)==(0,0) else .145,.145)
                borders=(0.,.218,.453,.675)
                for k,sign in enumerate((-1,1)):
                    for section,w in enumerate((.934,.96,.817)):
                        low,high=borders[section:section+2]
                        u=low+w*bends[section-1] if section else 0.
                        v=high+w*bends[section]
                        rows=[]
                        for j,t in enumerate((low,(low+high)*.5,high)):
                            x=.627 if section==j==0 else w
                            tip=(u,(u+v)*.5,v)[j]
                            rows.append((point(0.,t),point(sign*x,tip,section*2+k,j==1)))
                        strip(rows,k==0)
                strip([[point(x*.387,t+(.145*.387*abs(x) if j==0 else 0.))
                        for x in (-1.,0.,1.)] for j,t in enumerate((.675,.836,1.))])
                if spine.length>1.92:
                    # In a side view a leaf may turn completely edge-on.
                    # Give the petiole a shallow rib, mapped to both sides
                    # of the scanned central stalk between the leaf pairs.
                    strip([[point(k*(.029-.017*t),t,keel=k*(.038-.018*t))
                            for k in (-1,1)] for t in (0.,.246,.51,.75)])
            elif lod==0:
                strip([[point(x*w,t) for x in (-1.,-.44,0.,.44,1.)] for t,w in
                       ((0.,.481),(.24,.945),(.49,.958),(.73,.981),(1.,.937))])
            else:
                levels,breadths=sheets[lod-1]
                sides=(-1.,0.,1.) if lod==1 else (-1.,1.)
                strip([[point(x*w,t) for x in sides] for t,w in zip(levels,breadths)])

        for k,g in enumerate(self.forms):
            if not hasattr(g,"fold"):g.fold={}
            if k<3:
                next_form=self.forms[k+1]
                next_grid={(x,t):next_form.vertices[i] for i,(x,t) in frames[k+1].items()}
            for i,(x,t) in frames[k].items():
                if k==3:
                    g.fold[i]=(0.,0.,0.,k)
                    continue
                levels,breadths=sheets[k]
                row=1 if t>.48 and k<2 else 0
                a,b=levels[row:row+2]
                wa,wb=breadths[row:row+2]
                lo=(0. if x>=0. else -1.) if k==0 else -1.
                hi=(1. if x>=0. else 0.) if k==0 else 1.
                # Quads use the diagonal from bottom left to top right.
                # Follow the chart coordinates even along a tapered edge.
                h=(t-a)/(b-a)
                dl=(1.-h)*lo*wa+h*hi*wb
                v=next_grid[lo*wa,a]
                q=next_grid[hi*wb,b]
                if x>dl:
                    d=(x-dl)/(wa*(hi-lo))
                    goal=v*(1.-h-d)+next_grid[hi*wa,a]*d+q*h
                else:
                    d=(dl-x)/(wb*(hi-lo))
                    goal=v*(1.-h)+next_grid[lo*wb,b]*d+q*(h-d)
                step=goal-g.vertices[i]
                g.fold[i]=(step.x,step.z,-step.y,k)

    def fork(self,p,axis,radius,column,count=10):
        """Grow shoots around a tapered, solid twig at a lateral bud."""
        r=self.rng.uniform
        length=axis.length
        d=unit(axis)
        side=unit(d.cross(Z if abs(d.z)<.95 else X))
        up=unit(side.cross(d))
        if up.z<0.: up=-up
        kick=side*r(-.37,.37)+up*r(.31,.67)
        elbow=p+axis*.292+kick
        tip=p+axis*.628+kick*.87
        thickness=min(.196,max(.079,length*.024))
        for lod,g in enumerate(self.forms):
            # The stalk runs through the first and last leaf sockets.
            g.cable([p-d*thickness,elbow,tip+d*thickness*.63],
                    [thickness,thickness*.613,thickness*.207],38,(5,4,3,3)[lod])
        phase=r(-pi,pi)
        for k in range(count):
            angle=phase+2.39996323*k+r(-.217,.211)
            t=(k+.21)/(count-.79)
            sin_a,cos_a=sin(angle),cos(angle)
            out=unit(side*cos_a+up*(sin_a*.733))
            edge=unit(d.cross(out))
            socket=p.lerp(elbow,2.*t) if t<.5 else elbow.lerp(tip,2.*t-1.)
            swing=r(.67,.924)*(1.12-.46*t*t)*min(radius,length*.748)
            reach=length*r(.351,.618)*(1.18-.43*t)
            if k==count-1:
                swing*=.227
                reach=length*.469
            arc=out*swing+d*reach
            if self.fig:arc*=.779 if length>6.48 else .847
            roll=r(-1.09,1.09)
            arm=edge*cos(roll)+out*sin(roll)
            size=arc.length*r(.253,.341)
            bend=(Z*r(.052,.126)+out*r(-.052,.051))*arc.length
            self.shoot(socket,arc,arm,size,bend,column,self.rng.randrange(2))

    def pendant(self,p,spine,side,column):
        self.shoot(p,spine,side,spine.length*.29,Z*.22,column,self.rng.randrange(2))

    def fan(self,q,radius,ring,cluster):
        """A broad, tiered, bipinnate umbrella at each Acacia branch end."""
        r=self.rng.uniform
        for k in range(21):
            upper=k>=12
            a,b=rotate2(2.41*ring+cluster*.73+(k-12 if upper else k)*tau/(9 if upper else 12)+r(-.193,.206))
            length=radius*r(.628,1.02)*(.786 if upper else 1.)
            h=r(1.59,2.77) if upper else r(-1.37,.53)
            axis=a*length+Z*h
            roll=r(-1.14,1.16)
            side=b*cos(roll)+Z*sin(roll)
            width=axis.length*r(.247,.369)
            bend=Z*r(.59,1.23)+b*r(-.33,.32)
            self.shoot(q,axis,side,width,bend,3,self.rng.randrange(2),q)
