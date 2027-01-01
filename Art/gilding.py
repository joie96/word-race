"""Cast reliefs, royal statues and the two jackals above the Egyptian course.
Lengths in metres. Carvings face local -Y, the incoming side of each span.
"""
from worlds import *
from math import exp, copysign

def portrait(g,p,scale=1.,stone=False,hood=True):
    # The curved visor, lips and brow are part of the face profile. Keep the
    # sculptural normals continuous even when casting the mask in limestone.
    first=len(g.vertices)
    finish=marble if stone else gold
    def line(points,w,m,n=7):
        g.cable([v(*q) for q in points],w,m,n)
    rings=[]
    for z,w,d,o in [(-6.48,1.05,1.83,-2.36),(-6.22,2.13,3.54,-1.7),(-5.84,2.78,4.2,-1.32),
                    (-5.08,3.63,4.6,-.84),(-4.4,4.2,4.92,-.38),(-3.85,4.64,5.17,-.22),
                    (-3.38,4.89,5.41,-.04),(-2.87,5.19,5.4,.02),(-2.44,5.48,5.37,.04),
                    (-1.88,5.68,5.41,.03),(-1.21,5.87,5.5,.04),(-.49,6.12,5.52,.07),
                    (.23,6.17,5.42,.09),(.86,6.11,5.27,.1),(1.41,6.07,5.35,.04),
                    (2.12,6.24,5.58,.04),(2.67,6.16,5.53,.08),(4.33,6.23,5.35,.29),
                    (5.51,6.21,5.,.53),(6.83,5.22,4.13,.53),(7.81,2.36,2.16,.47)]:
        row=[]
        for i in range(44):
            a=tau*i/44.
            x=w*sin(a)
            y=o-d*copysign(abs(cos(a))**.61,cos(a))
            if cos(a)>.01:
                nose=exp(-(x/(.72+.57*exp(-((z+1.83)/1.07)**2)))**2)
                y-=nose*(1.85*exp(-((z+1.58)/1.16)**2)+.81*exp(-((z-.4)/1.93)**2))
                y-=.52*exp(-((abs(x)-3.36)/1.56)**2-((z+.73)/1.22)**2)
                y+=.49*exp(-((abs(x)-2.46)/1.51)**2-((z-.96)/.78)**2)
                y-=.33*exp(-((abs(x)-.85)/1.84)**2-((z+3.46)/.92)**2)
            row.append(v(x,y,z))
        rings.append(row)
    g.rings(rings,finish)
    for k in (-1,1):
        # The kohl border runs beyond each iris and folds around the temple.
        def curve(coords,width,mat):
            line([(x*k,y,z) for x,y,z in coords],width,mat)
        q=v(k*2.52,-4.78,.76)
        g.ellipsoid(q,(1.93,.75,.80),black,18,8)
        g.ellipsoid(q-v(0,.27,.03),(1.57,.574,.565),ochre if stone else bronze,18,7)
        g.disc(q-v(0,.83,0),Y,.517,.11,black,20)
        g.disc(q-v(0,.916,.02),Y,.323,.127,teal,20)
        g.disc(q-v(k*.084,.993,-.083),Y,.137,.051,cyan,12)
        curve([(.58,-5.62,.65),(1.71,-5.44,1.47),(2.65,-5.24,1.61),(3.6,-4.98,1.42),
               (4.38,-4.62,1.11),(5.16,-3.95,1.17),(6.1,-2.39,1.18)],[.081,.16,.18,.19,.24,.21,.057],black)
        curve([(.68,-5.53,2.),(1.76,-5.59,2.58),(2.79,-5.42,2.66),(3.73,-5.05,2.49),
               (4.87,-4.34,2.06),(6.15,-2.26,1.97)],[.156,.264,.296,.24,.216,.041],cobalt)
        curve([(1.19,-5.48,.21),(2.44,-5.47,.05),(3.73,-5.19,.47),(4.91,-4.1,1.08),
               (6.2,-2.03,1.16)],[.054,.148,.157,.16,.04],black)
        g.ellipsoid(v(k*1.,-5.96,-1.89),(.78,.88,.62),finish,14,7)
        g.ellipsoid(v(k*1.03,-6.49,-2.26),(.43,.29,.198),black,10,5)
        curve([(0,-5.74,-3.54),(.69,-5.81,-3.31),(1.79,-5.59,-3.46),(2.94,-5.03,-3.42)],
              [.29,.324,.239,.052],bronze)
        curve([(0,-5.78,-3.87),(1.14,-5.76,-3.81),(2.02,-5.54,-3.61),(2.74,-5.14,-3.43)],
              [.328,.27,.19,.033],bronze)
        g.ellipsoid(v(k*6.38,-.88,-.06),(1.48,1.27,2.81),finish,14,7)
        g.ellipsoid(v(k*6.94,-1.7,.35),(.68,.57,1.64),bronze,12,6)
        g.hoop(v(k*6.81,-1.73,-2.62),X,Z,1.07,.197,.16,gold,18)
    line([(-2.44,-5.37,-3.5),(-1.51,-5.9,-3.61),(0,-6.03,-3.7),(1.51,-5.9,-3.61),(2.44,-5.37,-3.5)],
         [.05,.064,.091,.064,.05],black)
    # Braided ceremonial beard with a turned tip.
    line([(0,-4.18,-5.55),(0,-5.65,-7.),(0,-6.16,-11.5),(0,-6.89,-13.66),(0,-7.76,-13.39)],
         [1.32,1.06,1.13,1.4,.86],cobalt,12)
    for j in range(9):
        z=-7.19-j*.686
        g.ring(v(0,-5.73-.104*j,z),1.031+.09*max(0,j-5),.084,gold,.12,12)
    # Pleated lapis hood. Each band follows the same flared silhouette.
    if hood:
        for k in (-1,1):
            def pleat(z):
                width=8.5+3.52*exp(-((z-3.82)/4.3)**2)-.76*max(0.,z-5.8)
                y=-3.76+.18*z
                return [v(k*x,d,z) for x,d in [(4.68,y+1.15),(.81*width,y-.33),(width,y+.26),
                     (.88*width,4.44),(3.6,6.),(2.94,3.3)]][::k]
            for j in range(20):
                z=-11.53+.99*j
                g.rings([pleat(z),pleat(z+.99)],gold if j%2==0 else cobalt,False)
            g.plate(pleat(-11.53)[::-1],gold)
            g.plate(pleat(8.27),cobalt)
    g.ellipsoid(v(0,1.38,5.53),(8.54,5.54,4.55),cobalt,22,10)
    for j in (0,1):
        line([(6.43*sin(i*pi/20.),-5.49*cos(i*pi/20.),4.19+.65*j+.32*cos(i*pi/10.)) for i in range(-10,11)],
             .31 if j else .43,gold if not j else cobalt,7)
    g.hoop(v(0,-5.9,6.44),X,Z,1.91,.197,.147,gold,24)
    g.disc(v(0,-5.91,6.44),Y,1.71,.51,bronze,24)
    g.ellipsoid(v(0,-6.19,6.44),(1.51,.56,1.51),gold,18,8)
    line([(0,-6.02,4.19),(0,-6.34,5.45),(0,-6.4,7.53),(0,-7.29,7.07)], [.29,.5,.68,.45],cobalt)
    g.ellipsoid(v(0,-7.43,6.94),(.5,.52,.46),teal,12,6)
    for i in range(first,len(g.vertices)):
        g.vertices[i]=p+scale*g.vertices[i]

def guardian():
    g=Model()
    g.rounded(O,11.44,14.24,1.54,1.84,ochre)
    g.rounded(Z*1.84,10.83,13.42,.56,1.71,sand)
    g.rounded(Z*6.6+Y*4.38,9.3,8.,5.03,.86,ochre)
    g.rounded(Z*18.6+Y*8.15,9.3,3.,8.87,.86,ochre)
    g.lathe(Z*11.,[(0,7.61),(4.,6.24),(7.,6.15),(11.,7.08),(14.,8.12),(16.,7.9),(18.,4.21),(21.,5.)],marble,18)
    for z,r,m in [(17.33,6.38,gold),(18.,6.4,cobalt),(18.46,6.41,gold),
                  (24.31,7.99,gold),(25.,8.2,teal),(25.41,8.32,gold),(26.,8.33,cobalt),(26.53,8.31,gold)]:
        g.ring(Z*z,r,.16,m,.18,18)
    for s in (-1,1):
        def limb(pts,sizes,material=marble):
            g.cable([v(x*s,y,z) for x,y,z in pts],sizes,material,12)
        limb([(3.2,0.,13.5),(3.61,-4.36,13.),(3.76,-8.6,12.79),(3.74,-8.12,10.68),(3.56,-8.,4.32)],
             [4.1,4.49,3.42,3.27,2.14])
        g.ellipsoid(v(s*3.5,-9.41,3.23),(2.52,3.79,1.64),marble)
        for j in range(4):g.ellipsoid(v(s*(1.93+j*1.09),-12.61+.28*j,3.13),(.65,1.17,.77),marble,8,4)
        g.ellipsoid(v(s*7.71,.63,24.39),(3.37,3.24,3.57),marble,12,6)
        limb([(7.71,.42,24.51),(8.39,-1.64,18.19),(5.87,-5.82,20.72),(1.47,-8.61,23.41)],
             [3.11,2.43,1.98,1.5])
        g.ellipsoid(v(1.86*s,-8.4,23.31),(1.83,1.77,1.85),marble,12,6)
        g.tube(v(.5*s,-8.49,20.7),v(8.18*s,-11.4,33.42),.46,gold)
        g.hoop(v(8.49*s,-11.4,34.61),X,Z,1.38,.36,.33,gold,16)
    portrait(g,Z*36.8,1.021,True)
    g.obj("Guardian",{gold,marble,bronze,black})

def sphinx():
    g=Model()
    g.rounded(Z*2,17.,41.,2.8,2.1,ochre)
    g.rounded(Z*4.58,16.75,40.5,.47,1.89,sand)
    g.rounded(Z*4.97,16.52,40.15,.187,1.5,gold)
    g.ellipsoid(Y*10.+Z*11.,(14.,29.,10.),marble,24,12)
    g.ellipsoid(-Y*10.+Z*17.,(12.,11.,11.),marble,20,10)
    for side in (-1,1):
        g.ellipsoid(v(9.47*side,23.4,12.62),(6.19,11.48,8.36),marble)
        g.ellipsoid(v(9.17*side,-10.,15.42),(5.94,6.52,9.78),marble)
        g.cable([v(9.26*side,-12.,16.22),v(9.25*side,-15.,8.92),v(9.31*side,-27.,8.34),
             v(9.27*side,-35.52,8.23)],[5.29,4.72,3.63,4.79],marble,14)
        for j in range(4):g.ellipsoid(v(side*(5.6+j*2.4),-36.56,7.42),(1.51,3.38,2.43),marble,12,6)
    for j in range(5):g.ring(v(0,-9.,17.27+.82*j),11.98-.113*j,.28,cobalt if j%2 else gold,.39,20)
    portrait(g,v(0,-12.1,30.64),1.22,True)
    g.obj("Sphinx",{gold,marble,bronze,black})

def mask():
    g=Model()
    g.taper(O,[(-116.,12.,11.),(-5.,10.4,9.23),(.22,10.2,9.23),(26.,9.67,8.29),(32.,9.86,8.54)],ochre)
    for z,w,h,m in [(.2,10.77,.5,sand),(1.03,10.43,.17,gold),(28.52,10.4,.55,cobalt),(29.57,10.71,.31,gold),
                    (30.63,11.03,.72,sand),(31.66,11.33,.24,gold),(32.29,11.67,.43,ochre)]:
        g.rounded(Z*z,w,w-1.11,h,.64,m)
    for k in [-1,1]:
        g.block((k*9.31,-8.91,14.75),(.45,.86,25.72),gold)
        g.block((k*9.22,-9.1,14.49),(.128,.91,25.56),teal)
        g.block((k*9.74,.19,14.56),(1.33,6.94,24.),cobalt)
        for j in range(8):
            x=k*10.47
            g.block((x,0.,4.16+j*2.94),(.13,5.52,.23),gold)
            for s in (-1,1):g.block((x,s*2.27,4.77+j*2.94),(.17,.18,1.11),gold)
    portrait(g,v(0,-7.36,18.68),.98,False,False)
    g.obj("Pharaoh",{gold,black,bronze})

def watchman():
    # The two jackals are different sizes, with the smaller one just below
    # the exit from the high bridge. The ears and muzzle are intentionally
    # angular enough to read against the sun from the edge of the road.
    g=Model()
    g.taper(O,[(-84.,11.,10.),(-17.1,10.7,9.3),(-7.2,8.24,6.81)],ochre)
    g.rounded(Z*(-16.61),11.,10.4,.74,.87,gold)
    g.rounded(Z*(-8.4),9.16,7.33,1.04,.71,cobalt)
    g.lathe(O,[(-9.,8.21),(-5.71,7.67),(-3.33,5.51),(.5,4.82)],black,18)
    for j in range(7):
        z=-8.23+j*.642
        g.ring(Z*z,8.29-.24*j-.46*max(0.,j-4),.22,teal if j%2 else gold,.225,18)
    g.ellipsoid(Y*.62+Z*1.83,(6.61,6.84,7.71),black,24,12)
    rows=[]
    for y,z,w,h in [(-14.67,-1.23,1.77,1.38),(-13.81,-1.11,2.38,1.85),(-10.74,-.99,2.63,2.37),
                    (-7.68,-.61,3.39,3.03),(-5.11,.63,4.46,4.42),(-1.41,.2,6.04,5.61),
                    (2.96,1.33,4.94,4.24)]:
        rows.append([v(w*cos(i*tau/16),y,z-h*sin(i*tau/16)) for i in range(16)])
    g.rings(rows,black)
    g.ellipsoid(v(0,-14.53,-.35),(2.18,.92,1.54),cobalt,16,6)
    for k in (-1,1):
        g.cable([v(k*x,y,z) for x,y,z in [(3.17,2.43,5.64),(4.4,1.93,9.01),(5.27,1.92,12.19),
                 (5.81,1.62,16.71),(5.84,1.41,19.28)]],[3.64,3.23,2.33,1.28,.04],black,10)
        g.cable([v(k*x,y,z) for x,y,z in [(4.11,-.74,7.96),(4.53,-1.03,9.16),(5.39,-.27,12.41),
                 (5.77,.57,16.68),(5.84,1.38,19.18)]],[1.27,1.61,1.04,.47,.02],gold,8)
        g.cable([v(k*x,y,z) for x,y,z in [(1.57,-6.11,4.93),(3.68,-5.24,5.27),(5.59,-3.18,5.05),(6.75,.93,5.41)]],
                [.31,.42,.49,.11],gold,7)
        g.ellipsoid(v(k*3.59,-5.14,3.48),(1.54,.99,.96),bronze,16,8)
        g.ellipsoid(v(k*3.7,-5.58,3.58),(1.28,.76,.53),amber,12,6)
        g.cable([v(k*x,y,z) for x,y,z in [(0.,-14.9,-1.78),(2.21,-13.68,-1.93),(2.53,-10.67,-2.14),
                (3.17,-7.41,-2.14),(5.82,-3.07,-1.34)]],[.117,.151,.22,.21,.091],gold)
    g.ellipsoid(v(0,-4.88,6.91),(1.46,1.18,1.46),gold,14,6)
    g.hoop(v(0,-5.32,7.28),X,Z,2.,.24,.34,cobalt,24)
    g.obj("Jackal",{black,bronze,gold,amber})

def rebuild():
    mask()
    guardian()
    sphinx()
    watchman()
