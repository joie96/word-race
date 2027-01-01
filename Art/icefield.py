"""Broken glacial shelves, ice pinnacles, and the distant alpine skyline."""
from worlds import Model, v, X, Y, Z, O, pi, tau, sin, cos, az
from worlds import ice, granite
from mathutils import noise
import random

r=random.Random(58291)
draw=r.uniform

def power(x,p):
    return abs(x)**p*(1. if x>0. else -1.)

def serac(g,p,width,depth,height,yaw,lean,cut,tower=False,lite=False):
    # The long axes of a group belong to one ice flow. Adjacent columns
    # lean together, but break at different heights and shoulder angles.
    a=az(yaw);b=az(yaw+pi/2)
    around=8 if lite else (14 if tower else 24)
    levels=[0.,.31,.72,.90,.98,1.] if lite else [0.,.085,.27,.54,.67,.842,.926,.969,.994,1.]
    edge=draw(.15,.23)
    chisel=draw(.45,.81) if tower else draw(.29,.55)
    drift=draw(-.32,.32)
    twist=draw(-.116,.13)
    wedge=draw(-.084,.13)
    groove=[draw(.93,1.052) for _ in range(around)]
    for j in range(around//7):groove[r.randrange(around)]*=draw(.79,.92)
    waves=az(draw(0.,tau))
    rows=[]
    for j,t in enumerate(levels):
        row=[]
        shoulder=max(0.,(t-.86)/.14)
        # Chamfer the upper edge into a sloping snow shelf. The split in
        # the facing runs vertically all the way through the cross-section.
        taper=1.-(.41 if tower else .124)*t
        taper*=1.-edge*shoulder**1.7
        crown=(.41 if tower else .48) if t==1. else 1.
        for i,k in enumerate(groove):
            theta=tau*i/around
            d=power(cos(theta),chisel)
            e=power(sin(theta),chisel)
            gouge=.048*sin(theta*4.+twist*8.+t*.73)+.028*cos(theta*3.-t*1.72)
            offset=taper*(k+gouge)*crown
            u=d*offset
            w=e*offset
            dz=(cut*u+wedge*w)*t*t
            dz+=.022*(waves.x*d+waves.y*e)*sin(2.4*t)
            dz+=.15*(1.-k)*t*t*crown
            x=width*(u*1.02+twist*w*t+.046*sin(t*5.7))
            y=depth*(w-u*twist*t+drift*t)
            row.append(p+lean*t+a*x+b*y+Z*height*(t+dz))
        rows.append(row)
    g.rings(rows,ice)
    if hasattr(g,'ground_offsets'):
        g.ground_offsets.extend([(p.x,p.y)]*(len(g.vertices)-len(g.ground_offsets)))

def shards():
    for key in ['Shiver','Crust','Iceberg','Shelf']:
        g=Model()
        tower=key in ('Shiver','Crust')
        # Centre, radius, depth and relative height. Set the foot of the
        # smaller shelves deeper than the parent so no piece can hover.
        pieces={
            'Shiver':[(.0,.03,.69,.74,1.),(.6,-.19,.25,.58,.72),(-.49,-.41,.4,.32,.54),(-.37,.68,.44,.28,.64)],
            'Crust':[(.03,-.33,.79,.53,.73),(-.51,.39,.39,.49,.93),(.18,.31,.48,.56,1.),(.67,.24,.31,.45,.82),(.52,-.65,.43,.19,.59)],
            'Iceberg':[(.0,.04,.86,.81,.93),(.66,-.28,.26,.62,.75),(-.44,-.58,.51,.34,.86),(-.28,.61,.59,.28,.66)],
            'Shelf':[(.1,.22,.74,.68,.83),(-.57,-.44,.45,.54,1.),(.17,-.55,.47,.44,.79),(.62,-.48,.29,.45,.64),(-.66,.35,.32,.49,.65)]
        }[key]
        cut=draw(-.105,.096)
        lean=az(draw(0.,tau))*(.34 if tower else .106)
        for i,(x,y,w,d,h) in enumerate(pieces):
            serac(g,v(x,y,-.09),w,d,h+.09,draw(-.25,.25),lean*h,cut+draw(-.064,.061),tower,i>1)
        g.obj(key,True)
    g=Model()
    g.ground_offsets=[]
    for j in range(9):
        p=v(draw(-.71,.71),draw(-.71,.71),-.27)
        scale=draw(.078,.257)
        serac(g,p,scale,scale*draw(.61,1.27),draw(.69,1.76),draw(.1,.55),v(.26,.143),draw(-.19,.19),True,True)
    g.obj("Spires",True)

def ridgeline():
    """Swept spurs, cirques and wind-cut crests. Preserve the three
    principal silhouettes but subdivide between their old contour lines."""
    for model,k in (("Horn",0),("Col",1)):
        g=Model()
        for summit in range(3):
            off=[O,v(-.69,.06,-.12),v(.78,-.31,-.15)][summit]
            h=[1.,.86,.715][summit]*draw(.87,1.04)
            n=33 if not summit else 23
            radius=1.18 if not summit else .71
            crest=v(draw(-.52,.47),draw(-.53,.39))
            pattern=[draw(.676,1.13) for _ in range(n)]
            phase=draw(.46,2.1)
            rows=[]
            for j in range(23):
                t=j/22.
                row=[]
                for i in range(2*n):
                    theta=i*pi/n
                    a=theta+.055*t*t+.029*sin(theta*3.-t*2.7+phase)*t
                    x=az(a)
                    notch=pattern[i//2]
                    if i%2: notch=.511*(notch+pattern[(i//2+1)%n])+.073*sin(11.*theta-3.*t)
                    ph=v(x.x,x.y,t)*3.63+Z*phase
                    flow=noise.noise(ph,noise_basis="PERLIN_ORIGINAL")
                    fissure=noise.noise(ph*2.57+v(.3,1.,-.91*t),noise_basis="PERLIN_NEW")
                    groove=abs(noise.noise(ph*5.31-Z*(10.3*t),noise_basis="PERLIN_ORIGINAL"))
                    gap=sin(a*5.+t*.76+phase)
                    slope=(1.-t)**(.78 if not k else .71)+(.025 if not k else .054)
                    edge=notch+.18*gap+.53*flow+.21*fissure+.213*(groove-.38)
                    r=radius*slope*max(.201,edge)
                    z=t*h+(flow*.112+.183*(notch-.91)+fissure*.031+.034*groove)*sin(t*pi)+(.064*gap-.036*flow)*t*t
                    row.append(off+x*r+crest*(t*t)+Z*z)
                rows.append(row)
            g.rings(rows,granite)
        g.obj(model,True)


def crags():
    """Bedrock follows the contour. Split sheets, stone fans and
    projecting cornices break up the wide cut into the height field."""
    q=random.Random(920243)
    for name in ('Cirque','Schist'):
        g=Model()
        rows=7 if name=='Schist' else 5
        for slab in range(rows):
            u=2.*slab/(rows-1.)-1.
            center=v(u*.84,q.uniform(-.26,.24))
            ht=q.uniform(.62,1.19)*(1.-.26*abs(u))
            dx=q.uniform(.14,.37)
            dy=q.uniform(.36,.86)
            drift=v(.24 if name=='Schist' else -.19,q.uniform(-.24,.08))
            lean=q.uniform(-.12,.13)
            theta=q.uniform(-.32,.32)
            n=14 if name=='Cirque' else 11
            profile=[]
            for i in range(n):
                b=tau*i/n
                radius=q.uniform(.82,1.12)
                profile.append((radius*power(cos(b),.47),radius*power(sin(b),.57),q.uniform(-.13,.14)))
            bands=[]
            for j,(t,level) in enumerate([(-.19,1.12),(.25,1.13),(.44,.91),(.525,.973),(.57,.823),(.79,.84),(.943,.71),(.979,.677),(1.,.357)]):
                rim=[]
                for i,(x,y,cut) in enumerate(profile):
                    drift_z=.103*y*t+lean*x*t+.068*sin(t*4.3+i*1.35)
                    detail=1.+.055*sin(18.*t+i*3.1)
                    h=ht*(t+(cut+drift_z)*max(0.,t))
                    p=center+drift*t+level*detail*(az(theta)*x*dx+az(theta+pi/2)*y*dy)+Z*h
                    rim.append(p)
                bands.append(rim)
            g.rings(bands,granite)
        g.obj(name,True)

def massif():
    # A glacial saddle between two unequal summits. Erode the ridge along
    # strike, with steep, split couloirs facing out towards the course.
    rand=random.Random(68473)
    for k,name in enumerate(("Saddle","Massif")):
        g=Model()
        for summit in range(3):
            offset=[v(-.21,.05),v(.596,-.036,-.104),v(-.67,-.37,-.184)][summit]
            height=[.89,.688,.793][summit] if k else [.65,.921,.953][summit]
            broad=[1.208,.741,.866][summit]
            depth=[.811,.687,.583][summit]
            tip=[.19,.137,.117][summit] if k else [.107,.084,.162][summit]
            yaw=rand.uniform(-.347,.247)
            shift=v(rand.uniform(-.142,.177),rand.uniform(-.316,.171))
            n=52 if summit==0 else 31
            fracture=[rand.uniform(.814,1.129) for _ in range(n)]
            shelves=[]
            for j in range(21):
                u=j/20.
                edge=[]
                for i in range(n):
                    t=i*tau/n
                    a=t+.053*sin(3.1*u+t*4.)+.037*cos(7*t+u)
                    q=v(cos(a),sin(a),u)
                    w=noise.noise(q*3.1+Z*(7.08+summit),noise_basis="PERLIN_ORIGINAL")
                    cut=abs(noise.noise(q*6.71-Z*(4.4*u),noise_basis="PERLIN_NEW"))
                    contour=fracture[i]+w*.34+.21*(cut-.36)+.131*cos(t*5.+3.*u)
                    taper=(1.-u)**(.64 if k else .89)+tip
                    crown=1.-.81*max(.0,(u-.91)/.09)**1.39
                    taper*=crown
                    x=power(cos(a),.73)*broad
                    y=power(sin(a),.69)*depth
                    point=offset+taper*contour*(x*az(yaw)+y*az(yaw+pi/2))+u*shift
                    crest=.079*sin(2.42*x+u+summit)+.047*cos(y*6.+u*2.7)+.035*w
                    point.z+=height*u+crest*u**3+(.051*w+.036*cut)*sin(pi*u)
                    edge.append(point)
                shelves.append(edge)
            g.rings(shelves,granite)
        g.obj(name,True)

def build():
    shards()
    ridgeline()
    crags()
    massif()
