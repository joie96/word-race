"""Light bays and real silhouettes following the round tunnels.

These rings sit in the existing tube on a centre 1.35 m above the road and
use the same 12 m station spacing as world/tube.gdshaderinc. The original
elevation, banking and floor all remain untouched.
"""
from atelier import *
from setting import heading, unit

STYLE={
    0:("CloudFrame",porcelain,blue,amber,white_lamp),
    2:("CosmicFrame",gunmetal,indigo,amber,cyan_lamp),
    6:("TempleFrame",sand,indigo,gold,amber_lamp),
    7:("FrostFrame",snow,marine,teal,cyan_lamp),
}


def make(mode):
    label,trim,base,lining,light=STYLE[mode]
    g=Cast()
    # Chamfered ribs roll across the ceiling. The lower quadrants leave
    # room for the suspended approach and for the glass floor.
    n=20 if mode==0 else 14
    w=tau/n
    for j in range(-(n//4+1),n//4+1):
        a,b=X*sin(j*w)+Z*cos(j*w),X*cos(j*w)-Z*sin(j*w)
        m1,m2=j*w-w*.5,j*w+w*.5
        inner=14.37 if mode!=7 else 14.19
        inside=(inner-.243)*sin(.5*w)
        p=a*(inner*.98)
        g.plaque(O,X,Z,[(sin(t)*r,cos(t)*r) for r,t in
                 [(15.91,m1),(15.91,m2),(inner,m2-.008),(inner,m1+.008)]],
                 1.47,trim)
        g.box(p-a*.087,b*inside,a*.22,Y*.83,base)
        g.box(p-a*.39,b*inside*.81,a*.113,Y*.47,lining)
        g.box(p-a*.527,b*inside*.694,a*.11,Y*.27,
              light if mode!=6 or j%3==0 else trim)
        for side in (-1,1):
            q=p+side*b*.854*inside-a*.396
            g.box(q,b*.274,a*.195,Y*.53,trim)
            g.button(q-a*.18,b,Y,.127,.092,brass if mode==6 else silver,6)
        if mode==6 and j%2==0:
            g.plaque(p-a*.72,b,Y,[(-1.04,0.),(0.,-.63),(1.04,0.),(0.,.63)],.116,teal)
        if not j or abs(j)==n//4:
            for side in (-1,1):
                q=a*14.73+Y*1.52*side
                g.box(q,b*inside*.72,a*.72,Y*1.43,trim)
                g.box(q-a*.72,b*inside*.47,a*.21,Y*1.22,base)
                for k in (-1,0,1):
                    g.box(q-a*.981+Y*k*.727,b*inside*.33,a*.11,Y*.118,light)
    g.finish(label,1,shadow=False)


def install(s,mode):
    for k,i,j,kind in s.scene["tubes"]:
        if kind!=mode:continue
        road=s.roads[k]
        step=s.links[k]["length"]/(len(road)-1)
        end=(j-i)*step
        distances=list(np.arange(1.,end-1.,24. if mode in (0,2) else 36.))
        if distances and end-distances[-1]>14.:distances.append(end-1.)
        for d in distances:
            x=i+d/step
            first=int(x)
            r=road[first]*(1.-x+first)+road[first+1]*(x-first)
            frame=heading(unit(r[3:6]),unit(r[6:9]))
            s.put(STYLE[mode][0],r[:3]+1.35*frame[1],frame)
