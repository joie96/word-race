"""Layered sandstone, karst, glacial shelves and jointed basalt outcrops.
Each mesh is a unit volume. Larger placements use a distance-adjusted LOD.
"""
from worlds import Model, v, X, Y, Z, O, pi, tau, sin, cos, az, rotate2
from worlds import granite, soil, rock
import random, math
from mathutils import noise
rng=random.Random(63289)
draw=rng.uniform

def mix(x,y,t):return x+(y-x)*t

def noise3(p):return noise.noise(p,noise_basis='PERLIN_ORIGINAL')

def profile(t,points):
    for (a,x),(b,y) in zip(points,points[1:]):
        if t<=b:return mix(x,y,(t-a)/(b-a))
    return points[-1][1]

def chunk(g,p,r,h,points,m,around=31,vertical=17,rough=.14,slant=.12,cut=False,fold=.0):
    direction=az(draw(0.,tau))
    center=Z*draw(4.,38.)+X*draw(-14.,14.)
    u=draw(-.68,.78)
    v=draw(.32,1.)
    jag=draw(.72,1.54)
    a0=draw(0.,tau)
    ridge=draw(0.,tau)
    tilt=slant*draw(.2,1.12)
    radial=[draw(.93,1.05) for _ in range(around)]
    layers=[]
    for j in range(vertical+1):
        t=j/vertical
        size=profile(t,points)
        ring=[]
        fault=fold*(.51*cos(j*1.53)+.61*sin(j*2.88))
        tip=t**5
        for i in range(around):
            angle=tau*i/around+a0
            d=az(angle)
            f=d+Z*t
            x=cos(angle)
            y=sin(angle)
            scallop=(abs(x)**4.2+abs(y)**4.2)**(-.127)
            if cut:scallop=(abs(x)**6+abs(y)**6)**(-.169)
            n=noise3(center+d*1.4+Z*t)
            n2=noise3(center+d*jag*3.48+Z*t*2.55)
            n3=noise3(center+f*10.73)
            k=cos(ridge+angle*4.+.72*t)
            flutes=abs(k)*.61+.84*abs(cos(ridge+angle*8.+t*.66))-.67
            radius=r*size*(.84+.16*scallop if not cut else scallop)
            radius*=max(.41,radial[i]+fault+rough*(1.71*n+.87*n2+.47*n3+flutes))
            lift=(u*x+v*y)*tip*min(size,.31)*.39
            elevation=t+lift+rough*(.094*n2+.076*n3+tip*n*.46)
            if cut:elevation=t+lift+.018*n2+tip*n*.037
            swale=sin(angle*3.4+ridge)*0. if cut else .037*sin(t*pi)
            ring.append(p+direction*((tilt*t+swale)*r)+d*radius+Z*(h*elevation))
        layers.append(ring)
    g.rings(layers,m)
    if hasattr(g,'ground_offsets'):
        g.ground_offsets.extend([(p.x,p.y)]*(len(g.vertices)-len(g.ground_offsets)))

mesa=[(0,1.04),(.159,.91),(.25,.68),(.42,.64),(.55,.67),(.59,.53),(.91,.42),(.973,.47),(1.,.37)]
tower=[(0,.94),(.28,.86),(.52,.81),(.77,.74),(.89,.59),(.95,.44),(1.,.18)]
peak=[(0,1.01),(.37,.84),(.62,.67),(.86,.47),(.95,.33),(1.,.095)]
bench=[(0,1.03),(.28,.78),(.48,.72),(.85,.67),(.93,.73),(1.,.64)]
lump=[(0,.4),(.2,.72),(.57,1.),(.78,.89),(.94,.63),(1.,.29)]

def quarry():
    for m,labels,shape in [
        (soil,['Mesa','Plateau'],mesa),(granite,['Karst','Crag'],tower),
        (rock,['Butte','Stack'],bench),(rock,['Boulder','Tor'],lump),
        (granite,['Basalt','Ridge'],peak)]:
        for alt,label in enumerate(labels):
            g=Model()
            crumbled=label in ['Boulder','Tor']
            columns=5 if label in ['Crag','Stack','Shelf','Ridge','Crust','Plateau'] else 2
            wl=.11 if crumbled else .145
            if label=='Ridge':shape=tower
            size=.78 if columns>3 else .993
            chunk(g,O,size,1.,shape,m,around=33,
                  vertical=14 if crumbled else 23,rough=.16,
                  slant=.31 if label in ['Karst','Crag'] else wl,cut=m==soil,fold=.053 if m==soil else .024)
            for i in range(columns if not crumbled else alt+1):
                d=az(i*2.39+alt*.734)
                q=d*draw(.48,.76)-Z*draw(.03,.153)
                ratio=draw(.24,.47)
                h=draw(.49,1.11) if columns>3 else draw(.27,.78)
                chunk(g,q,ratio,h,shape,m,12,10,.153,.16,False,fold=.024)
            g.obj(label,smooth=True)
    from icefield import build
    build()
    g=Model()
    g.ground_offsets=[]
    for j in range(11):
        p=v(draw(-.79,.79),draw(-.83,.83),-.15)
        u=draw(.1,.43)
        chunk(g,p,u,draw(.19,.62),lump,soil,7,4,.26,.23)
    g.obj("Scree",True)
