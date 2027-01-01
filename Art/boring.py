"""Excavation through Polar Towers. The travelling axis is +Y in Blender.
The two excavator faces pivot around the true centre of the passage.
"""
import random
from worlds import (Model,X,Y,Z,O,v,pi,tau,sin,cos,steel,white,black,silver,
                    bronze,gold,cyan,red,amber,led,granite,ice,rock,window,
                    pearl,orange,ash,lightblue,carbon,royal,teal,cobalt)


def spin(a):
    return Z*cos(a)+X*sin(a),X*cos(a)-Z*sin(a)


def rim(g,y,r,t,w,m,n=48):
    g.hoop(Y*y,Z,X,r,t,w,m,n)


def casing(g,sections,m,n=32,phase=0.):
    g.spin(O,Z,X,sections,m,n,False,phase)


def flank(g,a,b,section,m,n):
    g.rings([[Y*y+spin(a+(b-a)*k/n)[0]*r for y,r in section] for k in range(n+1)],m)


def formation():
    g=Model()
    seed=random.Random(631)
    # Fracture the rock in rings around a measured 144 m excavation.
    # Large broken pieces leave a scalloped edge at each open end.
    previous=None
    for j in range(31):
        y=-66.+j*15.8
        row=[]
        for i in range(32):
            a=tau*(i+seed.uniform(-.29,.29))/32
            r,t=spin(a)
            radius=69.+seed.uniform(-5.,5.)+1.6*sin(i*.81+j*.55)
            station=y+seed.uniform(-4.3,4.3)
            if j==0:
                station+=16.3-7.*cos(a)
                radius*=.84
            if j==30:station+=seed.uniform(-12.,15.)
            if j<14:radius-=7.4*max(.0,cos(a*.7)**2)*sin(j*.45)**2
            row.append(r*radius+Y*station)
        if previous:
            for i,a in enumerate(row):
                b=row[i-1]
                c=previous[i-1]
                d=previous[i]
                m=rock if j<13 else ice
                if seed.random()<.253:m=granite if j<12 else lightblue
                g.plate([a,b,c],m)
                g.plate([c,d,a],m)
        if j==0 or j==30:
            for i,a in enumerate(row):
                b=row[i-1]
                a1=a+(a-Y*a.y)*.68
                b1=b+(b-Y*b.y)*.68
                g.plate([a,b,b1,a1],granite if j==0 else ice)
        previous=row
    for j in range(128):
        r,t=spin(seed.random()*tau)
        y=seed.uniform(-31.,399.)
        radius=67.2 if y<147. else 69.8
        c=r*radius+Y*y
        if y<147. and r.x>.42 and 45.<y<102.:continue
        if 99.<y<225. or y>330.:continue
        length=seed.uniform(5.,17.)
        drift=seed.uniform(-7.,6.)
        slices=[]
        w=seed.uniform(1.34,4.89)
        for u,scale in [(-.72,.71),(0.,1.24),(.64,.59),(1.,.049)]:
            p=c-r*(u*length)+(Y*drift+t*3.55)*u
            if u<0.:p+=r*(77.6-p.dot(r))
            slices.append([p+w*scale*(t*cos(i*tau/6)+Y*sin(i*tau/6)*1.31) for i in range(6)])
        g.rings(slices,ice if y>110. or j%4 else granite)
    g.obj("FrozenCut")


def head(name,y,inner,outer,face_count):
    g=Model()
    casing(g,[(y,inner+3.),(y+1.4,inner),(y+5.,inner),(y+7.,inner+2.),
              (y+7.,outer),(y+1.,outer),(y,outer-1.),(y,inner+3.)],steel,face_count*3)
    for r in [inner+2.,inner+4.31,outer-1.,outer-4.1]:
        rim(g,y-.318,r,.62,.374,orange if r==outer-4.1 else silver,face_count*3)
    for i in range(face_count):
        a=i*tau/face_count
        b=tau/face_count
        r,t=spin(a)
        R=inner+6.6
        g.box(Y*(y-.52)+r*R,t*1.53,r*2.67,Y*.61,carbon)
        g.disc(Y*(y-1.11)+r*R,Y,.917,.71,bronze,10)
        g.disc(Y*(y-1.54)+r*R,Y,.52,.33,amber if i%4==0 else black,8)
        # Raked carbide chisel and castellated drive flange.
        middle=outer-7.5
        blade=[]
        for off,scale,skew in [(2.1,1.,0.),(-1.,1.,.2),(-2.51,.836,.46),(-4.6,.15,.61)]:
            edge=[]
            for h,u in [(-4.,-.36),(4.,-.36),(4.,.36),(-4.,.36)]:
                d=spin(a+(u*scale+skew)*b)[0]
                edge.append(d*(middle+h*scale)+Y*(y+off))
            blade.append(edge)
        g.rings(blade,silver if i%3 else pearl)
        g.box(r*(outer+1.12)+Y*(y+3.41),r*1.6,t*(outer*b*.247),Y*2.8,steel)
        g.box(r*(outer+1.28)+Y*(y+.68),r*1.37,t*(outer*b*.188),Y*.24,orange)
        if i%3==0:
            g.box(r*(inner+.63)+Y*(y+1.81),r*.82,t*1.43,Y*.94,cyan)
        for j in range(3):
            off=inner+2.+j*.87
            g.beam(r*off+Y*y+t*2.29,r*off+Y*y+t*4.06,.152,black)
    g.obj(name)


def excavator():
    g=Model()
    # Vertical bed of tool-steel blocks and the narrow throat just
    # upstream from the second takeoff. The axial profile follows the
    # charged trajectory as it rises out of the liner.
    casing(g,[(136.,28.),(137.,26.),(143.,24.),(163.,23.),
              (175.,21.9),(188.,21.9),(205.,22.2),(211.,25.7),(214.,32.),
              (214.,63.),(179.,69.),(156.,69.),(131.,63.),(123.,53.),
              (132.,52.),(134.,38.),(136.,28.)],white,16,pi/16.)
    casing(g,[(115.,68.),(116.,56.),(123.,51.),(142.,53.),(146.,70.),
              (121.,73.),(115.,68.)],steel,24,pi/24.)
    for y,r,t,w,m in [(112.,67.,1.4,1.42,white),(117.1,55.8,1.,1.3,carbon),
                      (126.,52.2,1.3,.51,bronze),(142.,24.08,1.23,1.21,black),
                      (144.,23.51,.71,.83,cyan),(158.,23.57,1.71,1.36,steel),
                      (175.,21.8,1.2,.69,silver),(178.,21.52,.62,.728,black),
                      (184.,21.61,.39,.61,led),(205.,22.,1.06,1.13,steel),
                      (210.,24.5,.51,.51,cyan),(213.,57.,2.,1.38,black),
                      (217.,62.,2.1,1.1,orange)]:
        rim(g,y,r,t,w,m,32)
    for i in range(24):
        a,b=spin(tau*i/24)
        g.beam(a*53.1+Y*124.,a*66.+Y*113.,1.36,carbon,b,1.86)
        g.beam(a*53.1+Y*122.,a*65.6+Y*110.8,.609,orange,b,.61)
        g.disc(a*63.3+Y*111.3,Y,1.54,1.76,black,12)
        g.disc(a*63.3+Y*110.3,Y,1.14,.42,cyan,12)
        if i%2==0:
            g.beam(a*20.8+Y*179.,a*20.89+Y*202.,.46,led,b,.43)
            g.beam(a*22.+Y*146.,a*21.56+Y*171.,.87,steel,b,.72)
    # A segmented line of shield plates high above the two ramps.
    for y in (237.,274.,313.,353.):
        rim(g,y,66.84,1.78,1.85,steel,36)
        rim(g,y-.18,64.99,.319,.313,cyan if y in (313.,274.) else amber,36)
    casing(g,[(338.,69.),(352.,68.),(369.,57.),(377.,54.),(383.,54.7),
              (390.,54.7),(397.,64.),(398.,72.),(344.,72.),(338.,69.)],steel,36)
    for j in range(36):
        a,b=spin(j*tau/36)
        g.beam(a*66.+Y*351.,a*55.+Y*375.,.63,carbon,b,1.43)
        g.beam(a*65.6+Y*352.,a*55.+Y*374.,.67,white,b,.72)
        g.disc(a*57.1+Y*371.,Y,1.2,2.1,black,16)
        g.disc(a*57.1+Y*369.8,Y,.879,.5,cyan,16)
    g.obj("DrillLining")


def segments():
    g=Model()
    # The outer casing opens up on the left. The road-stock carrier
    # crosses this well against the bright sky above the landing.
    for j in range(4):
        y=400.+55.6*j
        first=-.24 if j in (0,3) else .261
        last=4.36 if j==0 else 4.12
        if j==3:last,first=5.1,-.82
        flank(g,first,last,
              [(y,51.),(y+5.,49.),(y+50.,49.),(y+55.,52.),
               (y+55.,77.),(y,78.)],pearl,24)
        for q in range(8):
            a=first+(last-first)*(q+.5)/8
            f,b=spin(a)
            g.beam(f*48.3+Y*(y+4.),f*48.3+Y*(y+51.),.34,steel,b,.57)
            if q%2:g.beam(f*47.7+Y*(y+5.),f*47.7+Y*(y+18.),.37,cyan,b,.15)
        if j not in (0,3):
            # A strip of glacial rock visible through the broken shell.
            flank(g,4.14,5.24,
                  [(y,65.),(y+6.,63.),(y+51.,67.),(y+55.,72.),
                   (y+55.,106.),(y,101.)],granite,7)
        if j==0:
            casing(g,[(391.,50.),(399.,49.),(405.,50.),(405.,73.),
                      (390.,73.),(391.,50.)],steel,24)
        # Bevelled expansion joints with a striped warning lip.
        start=y+55.6
        for offset,w,r,m in [(-2.,1.32,49.8,steel),(.0,1.31,48.6,black),
                              (1.51,.59,48.1,orange),(3.1,.813,49.,silver)]:
            rim(g,start+offset,r,2.4,w,m,16)
        for k in range(16):
            a,b=spin(tau*k/16.)
            g.box(Y*start+a*48.,a*2.7,b*1.371,Y*4.49,steel)
            g.box(Y*(start-.07)+a*45.28,a*.24,b*.357,Y*3.36,led if not k%4 else amber)
            g.box(Y*(start-4.57)+a*47.9,a*1.28,b*1.02,Y*.24,orange)
    g.obj("DrillBase")


def build():
    formation()
    head("CuttingHead",122.,28.4,49.6,26)
    head("SecondHead",379.,37.8,51.8,32)
    excavator()
    segments()
