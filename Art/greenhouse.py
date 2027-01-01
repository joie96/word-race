"""Blender models for the existing hanging flowers and orbital greenhouse.

The independent cuts across and along the folded blades keep their tips,
radii and wind axis stable at all four distances. UV2 is the growth
coordinate for the scanned blades, and a circular chart for the eye.
"""
import random
from math import sin,cos,pi,tau,exp
from worlds import Model,O,X,Y,Z,v,rotate2,jade,leaf,green,rose,coral,gold,amber


class Blossom(Model):
    def __init__(self,lod):
        super().__init__()
        self.level=lod
        self.ground_offsets=[]
        self.stems=set()

    def choose(self,a,b,c,d):
        return (a,b,c,d)[self.level]

    def fill(self):
        missing=len(self.vertices)-len(self.ground_offsets)
        assert missing>=0
        self.ground_offsets.extend([(.5,.4)]*missing)

    def publish(self,key):
        assert len(self.ground_offsets)==len(self.vertices)
        ob=self.obj(key+("_Form"+str(self.level) if self.level else ""),True)
        # Split the last ribbon at the circumference. Vertex zero keeps
        # the same position and normal but uses 1.0 at the opposite edge.
        mesh=ob.data
        uv=mesh.uv_layers["ground"].data
        tag=mesh.uv_layers["finish"].data
        for face in mesh.polygons:
            if face.vertices[0] not in self.stems:continue
            assert all(i in self.stems for i in face.vertices)
            if len(face.vertices)>4:
                # The round end has no angular coordinate at its centre.
                # A continuous single colour prevents radial pinching.
                for j in face.loop_indices:uv[j].uv=(.5,1.4)
                continue
            seam=any(uv[j].uv.x>.75 for j in face.loop_indices)
            for j in face.loop_indices:
                if seam and uv[j].uv.x==0.:uv[j].uv.x=1.
                tag[j].uv.x=self.slots[face.index]+.625

    def wrap_stalk(self,start,points,count):
        length=[0.]
        for a,b in zip(points,points[1:]):length.append(length[-1]+(b-a).length)
        assert start==len(self.ground_offsets) and length[-1]>0.
        assert start+len(points)*count==len(self.vertices)
        self.stems.update(range(start,len(self.vertices)))
        for s in length:
            self.ground_offsets.extend((i/count,s/length[-1]) for i in range(count))

    def blade(self,slot,cuts,columns,point):
        """One double-sided sheet. Its first row is buried in the bud."""
        for j in range(cuts+1):
            t=j/cuts
            for k in range(columns+1):
                u=2.*k/columns-1.
                last=len(self.vertices)
                self.vertices.append(point(t,u))
                self.ground_offsets.append((u,t))
                if j and k:
                    self.face((last-columns-2,last-1,last,last-columns-1),slot)

    def stalk(self,points,widths,slot,count):
        rows=[]
        for j,(p,width) in enumerate(zip(points,widths)):
            t=j/(len(points)-1)
            axis=(points[min(j+1,len(points)-1)]-points[max(0,j-1)]).normalized()
            a=axis.cross(Y).normalized()
            b=axis.cross(a)
            row=[]
            for l in range(count):
                theta=tau*l/count
                wave=1.+(.071 if slot==jade else .034)*cos(7.*theta-.84*t)
                row.append(p+width*wave*(a*cos(theta)+b*sin(theta)))
            rows.append(row)
        start=len(self.vertices)
        self.rings(rows,slot)
        self.wrap_stalk(start,points,count)

    def pollen(self,pos,axis):
        # The whole face maps into the circular part of one real 4K flower
        # scan. Polar radius decreases with arc length, even up the sides.
        a=axis.cross(Y).normalized()
        b=axis.cross(a)
        profile=[(-.344,.685,1.),(.21,1.123,.915),(.64,1.301,.797),
                 (.94,1.386,.744),(1.24,1.397,.681),(1.61,1.294,.579),
                 (1.83,1.221,.524),(2.09,1.091,.452),(2.28,.938,.387),
                 (2.43,.782,.314),(2.571,.569,.228),(2.64,.313,.126),
                 (2.672,.103,.039)]
        rows=[]
        n=self.choose(48,28,16,10)
        keep=(range(13),[0,1,2,4,5,7,9,10,11,12],[0,2,4,6,8,10,12],[0,2,5,8,12])
        for j in keep[self.level]:
            h,r,t=profile[j]
            band=[]
            for k in range(n):
                theta=tau*k/n
                lobe=cos(theta*7.+.75*h)
                bead=sin(theta*13.-1.9*h)
                detail=(.034*lobe+.012*bead)*t
                top=axis*(h+(.037*lobe-.024*bead)*sin(pi*t)**2)
                band.append(pos+top+(a*cos(theta)+b*sin(theta))*(r+detail))
                self.ground_offsets.append((.5+.345*t*cos(theta),.5+.345*t*sin(theta)))
            rows.append(band)
        self.rings(rows,coral)


def orchids(g,variant):
    rr=random.Random(8417+variant)
    stem=[O,v(-.83,0.,4.),v(.49,-.19,7.42),v(1.,-.51,9.43),
          v(.85,-1.23,12.),v(.16,-1.61,14.51),v(.0,-1.76,16.)]
    count=g.choose(18,12,8,5)
    g.cable(stem,[.37,.44,.49,.5,.54,.73,.81],jade,count)
    g.wrap_stalk(0,stem,count)

    def bloom(p,up,r,phase):
        x=up.cross(Y if abs(up.y)<.98 else X).normalized()
        y=up.cross(x)
        for loop,count in [(0,6),(1,5)]:
            for i in range(count):
                theta=(i+loop*.38)*tau/count+phase
                a=x*cos(theta)+y*sin(theta)
                b=up.cross(a)
                span=r*rr.uniform(.87,1.09)*(1. if loop==0 else .7)
                depth=rr.uniform(.15,.43)
                width=rr.uniform(.26,.39)
                droop=rr.uniform(.53,.96)
                twist=rr.uniform(-.27,.27)

                def petal(t,u):
                    belly=sin(pi*t)
                    w=max(.009,sin(pi*t**1.19))**.61*width
                    lip=u*u*(.093+.027*cos(t*18.+theta))
                    h=depth*belly+.37*t+lip+twist*u*t
                    if loop==0:h-=droop*t**2.67
                    else:h+=.31*t+.16*t*t
                    height=h+(.044*exp(-u*u*19.)+.012*cos(u*13.+theta))*belly
                    rim=(.049*u*u+.026*u*sin(17.*t+theta))*belly
                    return p+span*(a*(t+.081+rim)+b*(w*u+.084*t*t)+up*height)

                g.blade(rose,g.choose(22,12,7,4),g.choose(12,8,4,2),petal)
        g.ellipsoid(p+up*r*.122,(.288*r,.313*r,.31*r),jade,g.choose(23,16,9,6),g.choose(10,7,5,3))
        for i in range(7):
            a=x*cos(tau*i/7)+y*sin(tau*i/7)
            start=p+r*(up*.17+a*.089)
            end=p+r*(up*rr.uniform(.43,.64)+a*.29)
            g.cable([start,start.lerp(end,.51)-a*r*.04,end],[r*.041,r*.026,r*.021],amber,g.choose(10,6,5,3))
            g.ellipsoid(end,(r*.068,r*.061,r*.074),gold,g.choose(14,9,6,4),g.choose(9,6,4,3))
        g.fill()

    for i in range(10):
        a,b=rotate2(i*2.37)
        p=stem[1+i//3]
        span=rr.uniform(4.5,8.2)
        w=rr.uniform(.79,1.65)
        rise=rr.uniform(3.2,6.11)

        def blade(t,u):
            width=max(.021,sin(pi*t))**.74*w
            fold=.36*abs(u)+.092*sin(4.61*t+2.*i)*u+.036*cos(17.*t+i)*u*u
            return p+a*span*t+b*width*u+Z*(rise*(t*2.-t*t)-3.4*t*t+fold*width)

        g.blade(green if i%2 else leaf,g.choose(18,11,6,4),g.choose(8,6,4,2),blade)

    def bud(p,up,r):
        x=up.cross(Y).normalized()
        y=up.cross(x)
        rows=[]
        n=g.choose(48,32,16,10)
        levels=[(-1.,.092),(-.91,.54),(-.71,.89),(-.34,1.04),(.13,1.096),
                (.53,.981),(.89,.716),(1.04,.49),(1.07,.221)]

        def radial(a):
            return x*cos(a)+y*sin(a)

        for i,(h,w) in enumerate(levels):
            rows.append([p+up*h*r+radial(a)*w*r*(.91+.114*cos(8.*a+h*.28))
                         for a in (k*tau/n for k in range(n))])
            g.ground_offsets.extend((j/n,i*.125) for j in range(n))
        g.rings(rows,jade)
        for j in range(9):
            a=radial(j*tau/9.)
            b=up.cross(a)
            length=rr.uniform(.74,1.38)

            def hook(t,u):
                w=sin(pi*(t*.97+.02))**.61
                scale=r*(.47+1.14*t-.19*t*t+.052*abs(u))
                h=r*(.93+.37*sin(t*pi)-t**1.91*length+.041*u*u+.013*cos(19.*t+j)*w*u*u)
                return p+a*scale+up*h+b*r*(w*u*.34+.126*t)

            g.blade(rose,g.choose(17,10,6,4),g.choose(8,6,4,2),hook)
        for i in range(5):
            a=radial(i*2.39)
            b=up.cross(a)
            length=r*rr.uniform(1.44,2.51)

            def plume(t,u):
                w=sin(pi*(t*.976+.014))**.65
                h=.91*r+length*(t-.073*t*t)
                bow=.13+.83*t*t+.091*u*u+.036*w*u*cos(7.*t+i)
                return p+up*h+a*r*bow+b*r*(w*u*.28+.116*t)

            g.blade(rose,g.choose(20,12,7,5),g.choose(10,6,4,2),plume)

    if variant:
        bud(stem[-1],v(.11,-.29,.944).normalized(),3.86)
        root=stem[4]
        end=root+v(4.1,-.93,2.4)
        g.cable([root,root+v(2.4,-.23,.7),end],[.37,.26,.52],jade,g.choose(14,9,7,5))
        g.fill()
        bloom(end,v(.71,-.68,.29).normalized(),2.89,.42)
    else:
        bloom(stem[-1],v(.12,-.66,.74).normalized(),5.79,.072)


def trumpets(g,variant):
    rng=random.Random(38104+variant)

    def wreath(pole,axis,size,radius,total,bend,open_,spread,phase,slot):
        x=axis.cross(Y).normalized()
        y=axis.cross(x)
        for k in range(total):
            angle=tau*k/total+phase
            out=x*cos(angle)+y*sin(angle)
            across=axis.cross(out)
            base=pole+out*radius
            length=size*rng.uniform(.872,1.16)
            width=spread*size*rng.uniform(.93,1.13)
            curl=bend*rng.uniform(.63,1.27)
            twist=rng.uniform(-.292,.31)

            def petal(t,u):
                span=max(.012,sin(pi*t**1.17))**.59
                fall=t*open_+sin(t*pi)*curl+.19*sin(4.2*t)*t
                fold=(.108*u*u+.034*exp(-19.*u*u)+.021*cos(7.*t+1.6*k))*span
                ripple=.029*sin(19.*t+2.*k)*u*u*span
                h=t*.58+fall*.55+.086*t*twist
                r=t*(.69+.077*open_)+.224*sin(pi*t)+.079*u*u*span
                point=base+out*(length*r)+across*width*(span*u+twist*t)
                return point+axis*length*(h+twist*u*t+fold+ripple)

            g.blade(slot,g.choose(21,12,7,4),g.choose(12,6,4,2),petal)

    root=[v(0.,0.,-.12),v(-.47,-.22,2.4),v(.261,-.14,4.27),v(.69,-.55,5.89),v(.61,-.87,8.04),v(.19,-.928,10.84)]
    g.stalk(root,[.98,.851,.739,.94,1.08,1.36],leaf,g.choose(24,16,10,6))
    for i,k in enumerate([2,4]):
        wreath(root[k],Z,5.2 if i else 6.7,.34,6,.785,-.75,.171,1.28*i,green)
    centre=v(.0,-1.,13.25)
    axis=v(-.12,-.127,.975).normalized()
    radius=3.25 if variant else 3.74
    stalk=[]
    widths=[]
    cuts=g.choose(19,14,9,6)
    for i in range(cuts+1):
        phase=i/cuts
        stalk.append(centre+axis*(2.*phase-1.)*radius)
        # The fleshy centre tapers into each stem. The original flat
        # end of the pod showed through the two narrow upper stalks.
        end=min(1.,16.*min(phase,1.-phase))
        widths.append(radius*(.342+.627*sin(pi*phase)**.581-.059*sin(tau*phase))*(.19+.81*end**.52))
    g.stalk(stalk,widths,jade,g.choose(42,28,15,9))
    wreath(centre-axis*(radius*.223),-axis,radius*1.72,radius*.739,7,.217,-1.62,.231,.0,rose)
    wreath(centre+axis*(radius*.461),axis,radius*1.21,radius*.67,8,.27,-1.26,.207,.28,rose)
    # Resolve the tip and its tangent identically at every distance so
    # the whole flower head stays in one place when a level changes.
    for hand in ([1,-1] if variant else [1]):
        bow=hand*(5.17 if variant else 4.06)
        tip=-2.84 if variant else -5.48
        organ=[]
        radii=[]
        steps=g.choose(31,20,12,6)
        for t in [i/steps*22./23. for i in range(steps+1)]+[1.]:
            z=radius*.69+t*(14.3 if variant else 15.26)-t**3*(1.9 if variant else 4.13)
            organ.append(centre+v(bow*(.128*t+.872*t**1.61),tip*t**2.6,z))
            radii.append((1.24-.66*sin(t*pi)+.235*cos(t*tau))*(.79 if variant else 1.))
        g.stalk(organ,radii,leaf,g.choose(24,16,10,6))
        tangent=(organ[-1]-organ[-2]).normalized()
        wreath(organ[-2],tangent,3.54 if variant else 4.43,.626,6,.341,-.512,.294,.13,rose)
        pos=organ[-1]
        g.pollen(pos,tangent)
        for j in range(3):
            d=tangent.cross(Y).normalized()
            a=d*cos(tau*j/3.)+tangent.cross(d)*sin(tau*j/3.)
            pt=pos+tangent*1.03+a*.99
            end=pt+tangent*1.36+a*.8
            g.cable([pt,pt+tangent*.88+a*.4,end],[.138,.076,.039],amber,g.choose(10,6,5,4))
            g.ellipsoid(end,(.189,.189,.189),gold,g.choose(12,8,6,4),g.choose(8,5,4,3))
            g.fill()


def cultivate():
    for grow,names in ((orchids,("Orchid","OrchidSpray")),(trumpets,("Starvine","Trumpet"))):
        for variant,key in enumerate(names):
            for level in range(4):
                flower=Blossom(level)
                grow(flower,variant)
                flower.publish(key)
