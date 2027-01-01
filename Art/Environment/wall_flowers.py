"""Two wall plants and the flowers growing over the great fig arches.

The same outer lip, stem sockets and pollen orientation are used at each
mesh level. Z up, the rock is behind the rosette (positive Y).
"""
from atelier import (Cast,X,Y,Z,v,az,rotate2,tau,pi,sin,cos,
                     jade,leaf,grass,pine,cream,rose,lavender,yellow,orange,bud)
from figwood import suffix


def anther(g,tip,away,scale,level):
    # The filament enters the base of a curved, two-lobed pollen sac.
    tangent=(away*.49+Z).normalized()
    side=Z.cross(tangent).normalized()
    edge=tangent.cross(side)
    # Keep both ends of each sac even at a distance. In the last form
    # the whole pollen tip subtends only a pixel or two.
    n=(18,12,8,4)[level]
    lat=(10,6,4,3)[level]
    rings=[]
    for j in range(lat+1):
        a=(j/lat-.5)*3.042
        radius=cos(a)
        mid=tip+tangent*(.328*scale*sin(a))+edge*(.083*scale*radius)
        row=[]
        for i in range(n):
            t=tau*i/n
            body=1.-.393*abs(sin(t))**8
            col=radius*cos(t)
            q=mid+scale*(side*.241*col+edge*.169*radius*sin(t)*body)
            g.skin[len(g.vertices)+j*n+i]=(.5+.278*col,.5+.328*sin(a))
            row.append(q)
        rings.append(row)
    g.rings(rings,yellow)


def inflorescence(g,p,scale,petals,color,level,axis=Z):
    """A folded corolla and cupped sepals with individual Gazania UVs."""
    first=len(g.vertices)
    rings=(19,12,7,5)[level]
    segments=(14,8,6,4)[level]
    lily=color==lavender
    phase=.331 if color==rose else (.763 if lily else 0.)
    for i in range(petals):
        a,b=rotate2(tau*i/petals+.094*cos(i*2.39)+phase)
        radius=(2.91+.217*cos(i*4.74)+(.21 if lily and i%2 else 0.))*scale
        height=(2.36+.356*sin(i*1.73)-(.43 if lily else 0.))*scale
        width=(1.61+.083*sin(1.91*i))*(.814 if lily else 1.)*scale
        rows=[]
        for j in range(rings+1):
            t=j/rings
            ease=1.-cos(1.56*t)
            w=width*(.026+sin(pi*t**1.297)**(.681 if lily else .486))
            mid=p+a*(.076*scale+radius*ease)+Z*(height*(1.71*t-.819*t*t))
            mid+=b*(.347*scale*t*t*sin(1.74*i))
            mid-=Z*scale*(.468*t**4 if lily else .281*t**6)
            side=a*cos(t*1.28)-Z*sin(t*1.28)
            row=[]
            for h in range(segments+1):
                u=2.*h/segments-1.
                curl=.23*(1.-u*u)+.079*cos(5.1*u+2.14*i)*t
                curl+=.067*sin(1.131*i+t*11.74)*u+.038*sin(3.21*i+9.*u)*t*t
                curl+=.046*sin(8.8*u-.4*t)*t+(.128*u*t if i%2 else -.069*u)
                g.skin[len(g.vertices)+j*(segments+1)+h]=(.5+.5*u,t)
                row.append(mid+b*w*u+side*w*curl)
            rows.append(row)
        g.sheet(rows,color)
    n=petals*(7,5,3,2)[level]
    rows=[]
    profile=[(-.237,.109),(-.073,.241),(.177,.37),(.43,.58),(.61,.49),(.709,.06)]
    for k in (range(6) if level<2 else ((0,1,2,3,5) if level==2 else (0,3,5))):
        z,r=profile[k]
        row=[]
        for i in range(n):
            angle=tau*i/n
            rib=.5+.5*cos(petals*(angle-phase))
            lobe=rib**2*(.41 if k==3 else (.35 if k==4 else .018))
            q=p+az(angle)*scale*(r*(.926+.074*rib)+.61*lobe)+Z*scale*(z+lobe)
            g.skin[len(g.vertices)+len(rows)*n+i]=(i/n,(z+.237)/.946,1.)
            row.append(q)
        rows.append(row)
    g.rings(rows,bud)
    for i in range(6):
        a,b=rotate2(i*tau/6.)
        tip=p+Z*(2.643+.435*cos(i*2.39))*scale+a*(.88 if lily else .711)*scale
        stem=[p.lerp(tip,f)-a*(sin(pi*f)*scale*.173)+b*(.093*scale*sin(f*pi))
              for f in ((0.,.24,.49,.79,1.) if level<2 else (0.,.58,1.))]
        g.cable(stem,[scale*(.102-.047*j/(len(stem)-1)) for j in range(len(stem))],
                cream,(9,6,5,3)[level])
        anther(g,tip,a,scale,level)
    if axis!=Z:
        turn=Z.rotation_difference(axis.normalized())
        for j in range(first,len(g.vertices)):
            g.vertices[j]=p+turn@(g.vertices[j]-p)


def frond(g,origin,direction,length,lift,fall,width,j,slot,level):
    # Several different cambers, with the waxy central rib following the
    # whole curve to the tip. Close-up silhouettes have rolled margins.
    steps=(17,10,7,4)[level]
    across=(12,8,4,2)[level]
    span=Z.cross(direction)
    rows=[]
    for k in range(steps+1):
        t=k/steps
        e=t*t*(1.4-.4*t)
        r=width*(.043+.959*sin(pi*t**1.17)**.704)
        mid=origin+direction*(length*t)+Z*(lift*t-fall*e)+span*(.382*sin(j*1.791)*t*t)
        flow=(direction*length+Z*(lift-fall*(2.8*t-1.2*t*t))).normalized()
        normal=flow.cross(span)
        twist=(.081+.391*t)*cos(3.*t+j*1.71)
        row=[]
        for i in range(across+1):
            u=2.*i/across-1.
            fringe=1.-.047*u**4*sin(27.1*t+.993*j)*t
            width_vec=span*(u*fringe)
            curl=twist*u+.276*u*u+.091*abs(u)+.039*u*sin(17.33*t+1.91*j)
            g.skin[len(g.vertices)+k*(across+1)+i]=(.5+.5*u,t)
            row.append(mid+r*(width_vec+normal*curl-flow*(.193*u*u)))
        rows.append(row)
    g.sheet(rows,slot)


def stalk(g,origin,centre,scale,level):
    n=(12,8,6,4)[level]
    steps=(13,9,5,3)[level]
    rows=[]
    thick=[]
    for j in range(steps+1):
        t=j/steps
        bulge=sin(t*pi)
        q=origin.lerp(centre,t)-Y*(.423*bulge)-Z*(.348*bulge)
        q.x+=.216*bulge*cos(t*3.13)
        rows.append(q)
        thick.append(scale*(.378-.216*t+.076*t**7))
    g.cable(rows,thick,pine,n)


def rosette(g,level,lily):
    # A ribbed root flares against the wall and tapers into the leaf crown.
    rings=[]
    n=(30,20,12,8)[level]
    for j,(d,r) in enumerate([(1.57,.087),(.483,.667),(-.138,.893),(-.698,.671),(-1.07,.473),(-1.27,.106)]):
        row=[]
        for i in range(n):
            t=i*tau/n
            x=r*(1.+.117*sin(t*5.+.61*j))
            row.append(v(x*cos(t),d,.117-.16*d+.82*x*sin(t)))
        rings.append(row)
    g.rings(rings,pine)
    origin=v(0.,-.791,.163)
    outward=11 if lily else 13
    for i in range(outward):
        s=i/(outward-1)
        a=az(-pi+.019+(pi-.038)*s)
        outer=i%3==0
        length=3.967+.532*cos(i*2.12)-(.391 if lily else 0.)
        lift=2.587+1.43*cos(i*2.81)+(.817 if outer else .312)
        fall=3.726+1.35*sin(2.223*i) if outer else 2.337+.853*sin(i*2.871)
        width=.873+.219*cos(1.76*i)
        frond(g,origin+a*.156,a,length,lift,fall,width,i, (jade,grass,leaf)[i%3],level)
    if lily:
        cones=[(v(-.48,-3.381,2.38),1.004,6,lavender,v(.149,-.697,1.))]
    else:
        cones=[(v(-2.01,-3.267,1.861),.896,5,orange,v(-.317,-.527,1.)),
               (v(1.76,-3.099,3.55),.772,5,rose,v(.274,-.349,1.))]
    for p,r,k,c,n in cones:
        stalk(g,origin,p,r,level)
        inflorescence(g,p,r,k,c,level,n)


def wall_blooms():
    for name in ("Bromeliad","RockLily"):
        for level in range(4):
            g=Cast()
            g.grain_chart=True
            g.skin={}
            rosette(g,level,name=="RockLily")
            g.finish(name+suffix(level),1,mode=1,shadow=False,angle=1.39,wall_depth=1.721)
