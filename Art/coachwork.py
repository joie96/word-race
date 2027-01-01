"""Small-series die-cast construction tools. +Y front, local Z=0 at contact.
The handmade body and window sections are in garage.py. The only required inputs
are the repo's Python source and Blender. None of the comparison files are loaded.
"""
from pathlib import Path
import math,sys
from math import sin,cos,pi,tau,sqrt
import bpy
from mathutils import Vector
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from circuits import Kit,X,Y,Z,material
from fleet import ASSETS,CARS
from dimensions import station,calibrate
import cars

P,G,A,B,W,S,T,L,R,D,H,M,E=range(13)
SIDES=(-1,1)
O=Vector((0,0,0))

def v(x,y,z):
    return Vector((x,y,z))

def lin(h):
    x=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return [c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4 for c in x]

def power(t,p):
    return math.copysign(abs(t)**p,t)

def interpolate(rows,t):
    """Cubic with monotone slopes, so close control points can form crisp edges."""
    if t<=rows[0][0]:return rows[0][1:]
    if t>=rows[-1][0]:return rows[-1][1:]
    i=next(i for i in range(len(rows)-1) if rows[i+1][0]>=t)
    a,b=rows[i],rows[i+1]
    d=b[0]-a[0]
    f=(t-a[0])/d
    def ix(j):
        m=(b[j]-a[j])/d
        def slope(n):
            if n==0 or n==len(rows)-1:return m
            c,k=rows[n-1],rows[n+1]
            r=(rows[n][j]-c[j])/(rows[n][0]-c[0])
            s=(k[j]-rows[n][j])/(k[0]-rows[n][0])
            return 2*r*s/(r+s) if r*s>0 else 0
        return (a[j]+(b[j]-a[j])*(3-2*f)*f*f+
                d*f*(1-f)*((1-f)*slope(i)-f*slope(i+1)))
    return tuple(ix(j) for j in range(1,len(a)))

def sample(rows,step=.062):
    assert all(r[0]<n[0] for r,n in zip(rows,rows[1:])),rows
    for r,n in zip(rows,rows[1:]):
        count=max(1,math.ceil((n[0]-r[0])/step))
        for j in range(count):
            t=r[0]+(n[0]-r[0])*j/count
            yield t,*interpolate(rows,t)
    yield tuple(rows[-1])

def pipe(g,points,r,slot,n=12,cap=True):
    """Parallel transport around an exhaust bend, with no twist on verticals."""
    points=[Vector(q) for q in points]
    rows=[]
    a=None
    for i,p in enumerate(points):
        tangent=(points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
        if a is None:
            a=tangent.cross(Z if abs(tangent.z)<.88 else X).normalized()
        a=(a-tangent*tangent.dot(a)).normalized()
        b=tangent.cross(a)
        rows.append([p+r*(cos(j*tau/n)*a+sin(j*tau/n)*b) for j in range(n)])
    g.rings(rows,slot,cap)

def pod(g,rows,mat,expo=.63,seg=24):
    """Freestanding nose, fairing, plenum, fender or tapered sill.
    Each station is (fore/aft, centre X, centre height, half width, half height).
    """
    rings=[]
    for y,x,z,w,h in sample(rows,.065):
        rings.append([v(x+w*power(cos(i*tau/seg),expo),y,z-h*power(sin(i*tau/seg),expo)) for i in range(seg)])
    g.rings(rings,mat)

class Car:
    def __init__(self,number):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.spec=c=next(c for c in CARS if c.number==number)
        self.no=number
        self.n,self.r=c.nose,c.tail
        cars.model=0
        self.mats=cars.palette()
        self.mats.append(material('Race blade',lin(c.stripe),.37,.215,coat=.71))
        for mat,color in ((self.mats[P],c.paint),(self.mats[S],c.stripe),(self.mats[G],c.canopy)):
            rgb=lin(color)
            mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*rgb,1)
            mat.diffuse_color=(*rgb,1)
        self.trim=Kit()
        self.shaped=Kit()
        self.cut=Kit()
        self.hard=Kit()
        self.windows=Kit()
        self.wide=1.
        self.truck=number in [2,22,25,27]
        self.open=number in [18,26,30,31]
        self.single=number in [5,18,19,20,21,22,26,30,31,32,34]
        self.axles=[]
        self.profile=[]
        for rear in [False,True]:
            y=c.axle*(-1 if rear else 1)
            radius=c.rear if rear else c.front
            halfbase,w=station(c,rear)
            self.axles.append((y,radius,halfbase,w))
        self.printed=False

    def box(self,x,y,z,w,l,h,s,roll=0):
        cars.solid(self.trim,(x,y,z),(w,l,h),s,roll)
    def tube(self,pts,r=.038,s=A,n=12):
        pipe(self.shaped,pts,r,s,n)
    def beam(self,a,b,s=3,width=.032,depth=None,ref=Z):
        self.trim.beam(Vector(a),Vector(b),width,s,ref,depth)
    def oval(self,rows,s=P,expo=.62,seg=24):
        pod(self.shaped,rows,s,expo,seg)
    def disk(self,p,axis,r,h,s,n=18):
        self.hard.disc(Vector(p),axis,r,h,s,n)
    def ring(self,p,axis,r,w,s,n=24):
        a=axis.cross(Z if abs(axis.dot(Z))<.94 else X).normalized()
        self.hard.hoop(Vector(p),a,axis.cross(a),r,w,w,s,n)
    def tyre(self,side,rear):
        """Lathed tyre with a machined lip, floating rotor, caliper and five bolts."""
        from alloys import wheel, brake
        y,r,x,w=self.axles[rear]
        pos=v(x*side,y,r)
        e=w*.5
        g=Kit()
        a=X*side
        def lathe(profile,s,caps=False,n=48):
            g.spin(O,Y*side,Z,[(z,r*q) for z,q in profile],s,n,caps)
        lathe([(-e,.69),(-e+.006,.858),(-e+.024,.948),(-e+.061,1),
               (e-.055,1),(e-.024,.953),(e-.008,.91),(e-.004,.831),
               (e-.006,.817),(e,.805),(e,.784),(e-.007,.759),(e-.007,.698)],R)
        for i in range(3 if self.truck else 2):
            q=(i-(1 if self.truck else .5))*e*.73
            lathe([(q-.009,.99),(q-.009,1.005),(q+.009,1.005),(q+.009,.99)],R)
        if self.truck:
            for j in range(36):
                ray=Y*cos(tau*j/36)+Z*sin(tau*j/36)
                for k in SIDES:
                    g.box(ray*(r*.978)+a*e*.57*k,a*(e*.374)+a.cross(ray)*.024*k,ray*.018,a.cross(ray)*.024,R)
        name=('Rear' if rear else 'Front')+('Right' if side>0 else 'Left')
        tire=wheel(g,self.mats,name,self.no,self.spec.spokes,r,e,side)
        tire.location=pos
        self.disk(pos-a*(e+.039),X,r*.714,.067,D)
        self.disk(pos-a*(e+.146),X,.099,.465,A)
        # Upper and lower wishbones, joint, coil-over and stationary caliper.
        pivot=pos-a*(e+.051)
        for k in SIDES:
            for z in (-.106,.094):
                self.beam(pivot+Z*z,v(side*.19,y+.248*k,r+z+.028),D,.026,.037)
        self.disk(pivot,Z,.063,.34,A)
        self.disk(pivot-a*.075+Z*.105,Z,.049,.35,D)
        for i in range(6):
            self.ring(pivot-a*.075+Z*(.022+.046*i),Z,.064,.012,S,12)
        brake(self.hard,pos,side,r,e)
    def body(self,rows,arch='both',s=P,square=.5):
        """Fold the skin around the tyres and turn it under to form a wheel well.
        Sections specify y, half beam, shoulder height and sill height.
        """
        self.profile=rows
        self.wide=max(r[1] for r in rows)
        ribs=[]
        for y,w,top,lo in sample(rows,.05):
            archz=lo
            lower=lo
            for i,(a,r,x,d) in enumerate(self.axles):
                if arch=='none' or (arch=='rear' and i==0) or (arch=='front' and i==1):continue
                dist=abs(y-a)
                Rr=r+.064
                if dist<Rr+.022:
                    foot=r+sqrt(max(.0,Rr*Rr-dist*dist))
                    fade=min(1.,(Rr+.022-dist)/.046)
                    archz=max(archz,lo+(foot-lo)*fade)
            rim=max(top,archz+.081)
            lip=min(.137,(rim-archz)*.25)
            high=.48 if self.open else .54
            f=min(high,w*.73)
            radius=min(.152*square,(rim-archz)*.26)
            side=[(w*.44,top-.009),(w*.735,.36*top+.64*rim-.014),
                  (w-.073,rim-.019),(w-.019,rim-radius*.56-.018),
                  (w,rim-radius-.026),(w-.002,archz+lip),
                  (w-.015,archz+.022),(w-.059,archz+.004),
                  (f+.06,archz),(f,archz-.01),(f-.022,lower+.056),(f-.057,lower+.012)]
            sec=[(0,top)]+side+[(0,lower)]+[(-x,z) for x,z in reversed(side)]
            ribs.append([v(x,y,z) for x,z in sec])
        self.shaped.rings(ribs,s)
        # Stamped steel floor and exhaust heat shields.
        self.box(0,0,.202,.93 if self.open else 1.21,self.spec.axle*2+.38,.122,B)
        for i in SIDES:
            self.tube([(i*.26,-self.spec.axle-.23,.16),(i*.27,-.92,.152),(i*.3,.85,.152),(i*.16,self.spec.axle,.17)],.042,D)
        for y in [-1.12,-.64,0,.64,1.12]:self.box(0,y,.145,.822,.054,.04,D)
        for rear,(a,r,x,d) in enumerate(self.axles):
            if arch=='none' or (arch=='rear' and not rear) or (arch=='front' and rear):continue
            for i in SIDES:
                ring=[]
                for j in range(37):
                    angle=pi*j/36
                    y=a+cos(angle)*(r+.054)
                    w=interpolate(rows,y)[0]
                    lip=max(w-.003,x+d*.5+.019)
                    z=r+sin(angle)*(r+.055)
                    ring.append([v(i*q,y+cos(angle)*u,z+sin(angle)*u) for q,u in [
                        (w-.08,.007),(lip-.033,.012),(lip-.006,.007),
                        (lip,-.006),(lip-.003,-.028),(lip-.03,-.034),(w-.11,-.03),(w-.11,.004)]])
                self.shaped.rings([row if i<0 else row[::-1] for row in ring],B if self.truck else s)
                self.tube([row[4] for row in ring],.008,D,6)

    def cab(self,rows,power=.52,s=P,trim=True,roof=.74,mirror=True):
        """Compound screen with pillars, inset roof panel, beads and bucket seats.
        Stations: y, half beam, shoulder height, crown.
        """
        # Extend the glass into a rolled end rather than exposing the flat
        # end-cap of a truncated section, especially on the bubble canopies.
        rows=rows[:]
        for end,d in ((0,-1),(-1,1)):
            y,width,z,h=rows[end]
            shoulder=interpolate(self.profile,y)[1]
            if h-shoulder<.045 or self.truck and d<0:continue
            u=y+d*min(.156,max(.061,(h-shoulder)*.84))
            h1=interpolate(self.profile,u)[1]-.02
            edge=(u,min(width*.804,interpolate(self.profile,u)[0]*.91),min(z,h1-.061),h1)
            if d<0:rows.insert(0,edge)
            else:rows.append(edge)
        glass=[(y,0,(z+h)*.5,w,(h-z)*.5) for y,w,z,h in rows]
        pod(self.windows,glass,G,power,40)
        yy=self.spec.roof
        w,low,top=interpolate(rows,yy)
        def screen(y,side,angle):
            q,t,h=interpolate(rows,y)
            sinus=math.copysign(abs(sin(angle))**power,angle)
            return v(side*q*(cos(angle)**power),y,(t+h+(h-t)*sinus)*.5)
        if roof:
            seq=[]
            for j in range(19):
                k=j/9-1
                y=min(rows[-1][0]-.018,max(rows[0][0]+.018,yy+k*roof*.5))
                if seq and y<=seq[-1][0].y:continue
                q,t,h=interpolate(rows,y)
                fraction=(cos(.648)**power)*(1.-.149*abs(k)**6)
                crown=.034-.021*abs(k)**7
                band=[]
                for a in range(-10,11):
                    r=fraction*a/10
                    z=(h+t)*.5+(h-t)*.5*(1.-abs(r)**(2./power))**(power*.5)
                    band.append(v(r*q,y,z+crown*(1.-.262*(a/10)**8)))
                seq.append(band+[p-Z*(crown+.021) for p in band[::-1]])
            self.shaped.rings(seq,s)
        for side in SIDES:
            if trim:
                for d in SIDES:
                    p=[]
                    for j in range(15):
                        a=yy+(.315 if d>0 else -.33)*roof
                        b=rows[-1][0]-.041 if d>0 else rows[0][0]+.041
                        f=j/14
                        y=a*(1-f)+b*f
                        q,t,h=interpolate(rows,y)
                        ang=.72-.71*f
                        p.append(screen(y,side,ang)+Z*(.009+.009*(1-f)))
                    self.tube(p,.03 if power>.45 else .044,s)
                    self.tube([k-X*(.024*side) for k in p],.013,B,8)
                if self.no in (2,4,6,11,14,23,24,25,27,29,33,35):
                    # Keep the B pillar tight against the compound curve.
                    pillar=[]
                    for j in range(21):
                        f=j/20
                        y=yy-roof*(.115+.149*f)
                        angle=-math.asin(.34**(1/power))*(1-f)+.695*f
                        pillar.append(screen(y,side,angle)+X*side*.006)
                    self.tube(pillar,.027 if power>.43 else .037,B)
                    self.tube([k-Y*.019 for k in pillar],.011,D,8)
                # Lower window gasket.
                pts=[]
                for y,a,q,h in sample(rows,.115):
                    r=.32
                    pts.append((side*(a*(1.-r**(2/power))**(.5*power)+.001),y,q+.34*(h-q)))
                self.tube(pts,.021,B,10)
            if mirror:
                y=yy+.461
                q,z,h=interpolate(rows,y)
                dx=min(.96,q*.99)
                z+=(h-z)*.35
                self.beam((side*(dx-.08),y,z),(side*(dx+.187),y,z+.101),D,.023)
                self.oval([(y-.052,side*(dx+.173),z+.11,.108,.056),(y+.004,side*(dx+.173),z+.12,.121,.064),(y+.16,side*(dx+.184),z+.115,.048,.024)],s,.49,16)
                self.box(side*(dx+.17),y-.059,z+.11,.177,.015,.082,A,-side*.146)
        from cockpit import insert
        insert(self,rows,yy)

    def plate(self,x=None,w=.484):
        y=-.255
        width=interpolate(self.profile,y)[0]
        if x is None:x=width+.021
        for i in SIDES:
            if self.open:
                # Attach both ends of a nearly flush number board to the side
                # spars and keep its print separate from the curved cowling.
                self.trim.box(v(i*(x-.036),y*i,self.spec.side),X*.043,Y*(w*.5),Z*w*.371-Y*i*.078,13)
                for k in SIDES:
                    p=v(i*(x-.014),y*i+k*w*.37,self.spec.side)
                    self.disk(p-X*(.102*i),X,.029,.204,D,16)
        self.printed=True

    def number_bezel(self,x,station,span,reach,offset=0.):
        """Recessed die-cut enamel on a cast lip, pitched to the 12° lettering.

        Where a door crosses a duct, keep its whole numeral on one face.
        The locating pins run from the body through the flange, clear of ink.
        """
        for i in SIDES:
            p=v(i*x,station-i*offset,self.spec.side)
            outward=X*i
            along=Y*i
            def casting(scale,depth,thickness,mat):
                # Die corners are clipped before the edge fillet is applied.
                w,h,q=.674*span*scale,.426*span*scale,.102*span*scale
                contour=[(-w+q,-h),(w-q,-h),(w,-h+q),(w,h-q),
                         (w-q,h),(-w+q,h),(-w,h-q),(-w,-h+q)]
                self.trim.rings([[p+along*(u+.224*t)+Z*t+outward*d for u,t in contour]
                                 for d in (depth-thickness,depth)],mat)
            casting(1.088,-.023,.048,B)
            casting(1.046,-.009,.024,A)
            casting(1.,.006,.022,13)
            for k in SIDES:
                seat=p+along*(k*.594*span)
                self.disk(seat-outward*(reach*.5),outward,.033,reach,D,20)
                self.disk(seat+outward*.007,outward,.017,.007,A,24)
                self.disk(seat+outward*.011,outward,.009,.002,B,6)
        self.printed=True

    def sills(self,slot=B,sill=.319,rib=True,width=None):
        for i in SIDES:
            y=self.spec.axle-max(self.spec.front,self.spec.rear)-.092
            dx=width or interpolate(self.profile,.0)[0]
            vals=[(-y,i*(dx-.036),sill+.043,.095,.113),(-y*.86,i*dx,sill,.082,.093),(.43*y,i*(dx+.015),sill-.011,.072,.076),(.92*y,i*dx,sill,.081,.09),(y,i*(dx-.015),sill+.047,.054,.084)]
            self.oval(vals,slot,.411,16)
            if rib:
                self.tube([(x+i*w,y,z-.03) for y,x,z,w,h in vals],.014,A,8)
            if self.no in (2,4,6,7,11,13,14,16,23,24,25,27,29,33,35):
                a=-.69
                dx,z,b=interpolate(self.profile,a)
                self.box(i*(dx+.01),a,z-.142,.023,.175,.038,A if slot!=A else B)
                # Recessed shut line.
                curve=[]
                for y in [-.825,-.79,-.755]:
                    w,top,lo=interpolate(self.profile,y)
                    curve.append((i*w,y,top-.128 if y<-.8 else (top+lo)*.5 if y<-.77 else lo+.071))
                self.tube(curve,.008,D,6)
    def lamps(self,style='blade',x=.704,z=.574,y=None):
        from projectors import headlights
        headlights(self,style,x,z,self.n if y is None else y)
    def tail_lamps(self):
        from lampwork import optical
        optical(self)
    def diffuser(self,z=.285,w=.921,slot=D):
        from lampwork import bumper
        bumper(self,z,w,slot)
    def exhaust(self):
        from lampwork import exhaust
        exhaust(self)
    def grille(self,z=.407,w=.441,h=.213,s=D,chrome=False):
        from projectors import radiator
        radiator(self,z,w,h,s,chrome)
    def spoiler(self,base,height,x=1.054,y=None,style=0,paint=P):
        if y is None:y=-self.r+.167
        for i in SIDES:
            self.beam((i*x*.515,y+.21,base),(i*x*.69,y,height-.021),D,.047,.044)
            if style!=2:
                self.trim.box(v(i*x,y+.032,height-.012),X*.023,Y*.217+Z*.023,Z*(.166 if style==1 else .091),paint)
                self.box(i*(x+.025),y,height,.009,.231,.031,S)
            self.box(i*.52*x,y+.188,base+.023,.118,.181,.039,A)
        self.oval([(y-.157,0,height+.052,x,.026),(y-.084,0,height+.026,x,.046),(y+.045,0,height,x,.055),(y+.214,0,height+.007,x,.013)],paint,.25)
        self.box(0,y-.167,height+.051,x*1.76,.033,.034,S)
        self.box(0,y-.19,height+.047,x*.62,.022,.021,T)
        if style==1:self.box(0,y+.045,height+.149,x*2,.24,.062,S)
    def running(self,face='blade',front_z=.511,width=.702,dam=True):
        self.lamps(face,width,front_z)
        self.tail_lamps()
        self.grille(max(.31,front_z-.113),max(.25,width-.26),min(.238,front_z-.18))
        if dam:
            self.oval([(self.n-.46,0,.226,1,.051),(self.n-.135,0,.214,.985,.054),(self.n+.079,0,.237,.864,.033)],B,.28)
        self.diffuser()
        self.sills()
    def vents(self,x,y,z,n=5,s=D,small=False):
        for i in SIDES:
            for j in range(n):
                self.box(i*x,y+.069*j,z-.009*j,.203 if small else .29,.037,.026,s,-i*.17)
    def belts(self,x,y,z,r=.102):
        for j in range(2):
            q=v(x,y,z+.23*j)
            h=r*(1-j*.238)
            self.disk(q,Y,h,.146,B,24)
            self.disk(q+Y*.076,Y,h*.87,.034,A)
            self.disk(q+Y*.103,Y,h*.39,.024,D,8)
            for i in range(6):
                a=tau*i/6
                self.disk(q+Y*.094+(X*cos(a)+Z*sin(a))*h*.59,Y,.01,.015,H,8)
        for i in SIDES:
            self.beam((x+i*r,y+.023,z),(x+i*r*.762,y+.023,z+.23),B,.009,.042,Y)
    def motor(self,x,y,z,scale=1.,count=4,top='scoop',pipes=True,color=A):
        """V8/V12 and a blow-through intake. z is the height of the heads."""
        q=v(x,y,z)
        k=scale
        l=.216*count*k
        def pos(a,b,c):return q+v(a*k,b*k,c*k)
        self.box(x,y,z-.166*k,.54*k,l,.478*k,D)
        self.box(x,y,z+.063*k,.634*k,l+.046,.098*k,color)
        for side in SIDES:
            self.box(x+.309*k*side,y,z+.042*k,.154*k,l,.19*k,color)
            for j in range(count):
                d=(j-(count-1)*.5)*.216
                p=pos(side*.331,d,.067)
                self.disk(p,Z,.073*k,.183*k,D)
                self.disk(p+Z*.099*k,Z,.048*k,.031*k,H,8)
                self.disk(p+X*side*.088*k,X,.041*k,.177*k,A)
                if pipes:
                    self.tube([pos(i*side,b,h) for i,b,h in [(.29,d,-.071),(.481,d,-.083),(.541,d,-.155),(.594,d-.052,-.312),(.624,d-.142,-.372),(.66,d-.411,-.372)]],.048*k,A,12)
            for j in range(3):
                self.box(x+side*(.258+.042*j)*k,y,z+.158*k,.016*k,l+.008,.014*k,A)
        if top=='scoop':
            self.box(x,y,z+.19*k,.38*k,l*.87,.154*k,A)
            for j in range(6):
                self.box(x,y+(.5-j/5)*l*.76,z+.271*k,.341*k,.041*k,.028*k,D)
            pod(self.shaped,[(y-.34*k,x,z+.242*k,.14*k,.029*k),(y-.028*k,x,z+.333*k,.229*k,.113*k),(y+.409*k,x,z+.357*k,.242*k,.121*k)],A,.42)
            self.box(x,y+.411*k,z+.354*k,.401*k,.028*k,.162*k,B)
            for i in (-1,0,1):
                p=pos(i*.126,.427,.354)
                self.ring(p,Y,.056*k,.008*k,A,14)
                self.disk(p,Y,.043*k,.01*k,S)
            self.belts(x,y+l*.5+.068,z-.016*k,.097*k)
        if top=='stacks':
            for i in SIDES:
                for j in range(count):
                    p=pos(.148*i,(j-(count-1)*.5)*.216,.199)
                    self.disk(p,Z,.082*k,.241*k,A)
                    self.ring(p+Z*.121*k,Z,.083*k,.01*k,color)
                    self.disk(p+Z*.126*k,Z,.069*k,.008*k,B)
        if top=='finned':
            self.box(x,y,z+.184*k,.478*k,l,.144*k,color)
            for j in range(-4,5):
                self.box(x+j*.049*k,y,z+.27*k,.023*k,l-.044,.029*k,D)
    def finish(self):
        if not self.printed:self.plate()
        self.exhaust()
        for side in SIDES:
            for rear in [False,True]:self.tyre(side,rear)
        self.shaped.finish('Pressed panels',self.mats,True)
        self.windows.finish('Glazing',self.mats,True)
        self.hard.finish('Running gear',self.mats)
        o=self.trim.finish('Brightwork',self.mats,bevel=.009)
        o.modifiers[0].segments=2
        calibrate(self.spec)
        bpy.context.scene.unit_settings.system='METRIC'
        car=self.spec.file
        source=BASE/'Vehicles'/(car+'.blend')
        if source.exists() and '--replace' not in sys.argv:raise FileExistsError(source)
        bpy.context.preferences.filepaths.save_version=0
        bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
        dst=ASSETS/'Vehicles'/(car+'.glb')
        rc=bpy.ops.export_scene.gltf(filepath=str(dst),export_format='GLB',export_apply=True,export_yup=True,use_visible=True,export_cameras=False,export_lights=False)
        assert 'FINISHED' in rc
        print('Built',car,dst.stat().st_size)
