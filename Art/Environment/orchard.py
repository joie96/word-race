"""Two layers of jungle. The tree nursery in Wildwood and the sunlit
basin in Jade Caldera share climbers and fleshy understory plants, with
different high canopy silhouettes and different industrial fittings."""
from atelier import *
from habitat import Habitat
from setting import UP,unit,heading,angle


def blade(g,p,a,b,reach,lift,fall,w,outer,vein,steps=8,cut=False,coarse=False):
    """Fold about a central vein. Subtle cuts and asymmetric drooping tips
    keep the plant legible from the shadow side of the crown as well."""
    rows=[]
    for i in range(steps+1):
        t=i/steps
        s=sin(pi*t)**.736
        stem=p+a*(reach*t)+Z*(lift*t-fall*t*t)+b*(.063*reach*t*t)
        r=w*(.034+.969*s)
        row=[]
        across=(-1.,0.,1.) if coarse else (-1.,-.51,-.066,.066,.51,1.)
        for j in across:
            notch=(i+int(j+1)*2)%4==2
            fold=.381*j*j+.093*abs(j)
            tip=-a*(.27*j*j*r)*(1.-2.*t)
            u=r*j*(.53 if cut and abs(j)>.9 and notch else 1.)
            if getattr(g,"grain_chart",False):
                g.skin[len(g.vertices)+i*len(across)+len(row)]=(j*.5+.5,t)
            row.append(stem+tip+b*u+Z*r*(.17-fold+.096*sin(16.*t+j)*j))
        rows.append(row)
    g.sheet(rows,outer if coarse else lambda i,j:vein if j==2 else outer)


def petal(g,p,a,b,rise,out,w,m,c):
    rows=[]
    steps=16 if getattr(g,"flower_chart",False) else 8
    for i in range(steps+1):
        t=i/steps
        center=p+a*(out*(1.-cos(1.46*t)))+Z*(rise*(1.71*t-.819*t*t))
        width=w*(.061+sin(pi*t*t)**.64)
        across=[j/5. for j in range(-5,6)] if steps>8 else (-1.,-.57,-.081,.081,.57,1.)
        if steps>8:
            for j,f in enumerate(across):g.skin[len(g.vertices)+i*len(across)+j]=(f*.5+.5,t)
        rows.append([center+width*j*b+(a*.26-Z*.213)*(width*(1.-j*j)) for j in across])
    g.sheet(rows,m if steps>8 else lambda i,j:c if j==2 or i<3 else m)


def flower(g,p,scale,petals,color):
    for i in range(petals):
        a,b=rotate2(tau*i/petals)
        petal(g,p,a,b,(2.81+.62*sin(i*1.73))*scale,3.83*scale,1.78*scale,color,bud)
    for i in range(6):
        a=az(i*tau/6.)
        q=p+Z*(3.25+.64*cos(i*2.39))*scale+a*.81*scale
        g.swept(p,q,.17*scale,.087*scale,cream,6)
        g.ellipsoid(q,(.321*scale,.32*scale,.52*scale),yellow,7,4)


def canopy():
    rng=random.Random(7945)
    for light,name in [(True,"TreeFern"),(False,"SplitLeaf")]:
        g=Cast()
        if light:
            g.root([-Z*4.74,Z*.91,Z*4.23+X*.31,Z*6.79+X*.111],[1.41,1.14,.739,1.11],bark,8)
            for i in range(10):
                a,b=rotate2(2.39*i)
                h=Z*(6.34+.174*i)
                span=rng.uniform(6.6,11.44)
                tilt=rng.uniform(.31,1.31)
                def point(t):
                    return h+a*span*t+Z*span*(tilt*t-.79*t*t)
                g.cable([point(j/7) for j in range(8)],[.211-.024*j for j in range(8)],apple,5)
                for j in range(10):
                    f=.161+j*.084
                    p=point(f)
                    reach=(.22+sin(pi*f)**.59)*1.84
                    for sign in (-1,1):
                        t=b*sign*reach+a*rng.uniform(.69,1.24)
                        q=p+t*.51+Z*.31
                        end=p+t-Z*.361
                        w=.291*reach
                        g.sheet([[p,p+a*.064,p+a*.121],[q-a*w,q+Z*.127,q+a*w],
                                 [end-a*.13,end,end+a*.168]],
                                 (jade,pine,grass,leaf)[(i+j//4)%4])
            g.finish(name,1,mode=1)
        else:
            for i in range(12):
                a,b=rotate2(i*2.39)
                r=(i%3)*.51
                blade(g,-Z*.64,a,b,rng.uniform(2.31,5.67)-r,
                      7.38+r,.36*sqrt(i)+rng.uniform(1.97,4.36),1.69,
                      (pine,leaf,jade,grass)[i%4],apple,10,True)
            g.finish(name,0,mode=1,shadow=False)

    g=Cast()
    for i in range(17):
        a,b=rotate2(i*2.39)
        f=i/17.
        blade(g,-Z*.67,a,b,5.92-3.84*f,4.81+4.16*f,3.49-.74*f,.94,
              jade if i%2 else grass,apple,6)
    for j in range(3):
        a=az(2.39*j)
        q=a*2.613+Z*(4.84+2.74*sin(1.84*j))
        g.swept(-Z*.76,q,.31,.162,pine,6)
        flower(g,q,.92 if j==1 else .641,6,rose if j==1 else magenta)
    g.finish("FlameLily",1,mode=1)

    # The low umbrella crowns have thick collars and flared roots. Keep
    # their original endpoints: the planting map was designed around them.
    from figwood import Grove,suffix
    from leaflets import Branches
    wood=Grove([Cast() for _ in range(4)],seed=4288)
    leaflets=Branches(wood.forms,73771,"Acacia")
    wood.limb([-Z*12.,-Z*1.6,X*.47+Z*5.61,X*1.79+Z*13.,X*3.1+Z*22.,X*.71+Z*31.61],
              [3.61,3.14,2.46,2.31,1.73,1.27],darkwood,
              (32,19,10,7),ribs=.189,twist=.248,oval=.91,knots=6)
    for i in range(7):
        a,b=rotate2(i*2.39)
        base=a*2.67+b*(.91*sin(i*1.71))+Z*2.13
        wood.limb([X*1.46+Z*(7.63+i*.94),base+a*.61+Z*1.16,base+a*1.91-Z*1.23,
                   a*6.53-Z*3.17,a*6.41-Z*7.69],[1.22,1.27,1.11,.718,.32],
                  darkwood,(12,8,5,4),(3,2,1,1),oval=.62,ribs=.147)
    for i in range(9):
        a,b=rotate2(i*2.399)
        p=X*1.81+Z*rng.uniform(11.86,17.42)
        end=Z*(23.+i*1.61)+a*(12.6-.81*i)+X*1.81
        fork=p+a*3.19+Z*4.93+b*(1.07*cos(i*1.19))
        wood.limb([p-a*.347-Z*1.59,p+a*1.19,fork,end-a*1.46-Z*3.21,end],
                  [1.32,1.68,1.21,.91,.39],bark,(18,11,7,5),(6,3,2,1),ribs=.147,twist=.28)
        for k in range(3):
            q=end+b*(k-1)*3.81+a*(.23+1.84*k)
            radius=rng.uniform(3.21,6.42)
            # Keep the original sequence of fork lengths and their
            # clearances to the upper race deck.
            for _ in range(60):rng.random()
            wood.limb([end-Z*2.1,(end+q)*.5-Z*.92,q],[.53,.39,.163],
                      bark,(8,6,4,3),(2,1,1,1),ribs=.094)
            leaflets.fan(q,radius,i,k)
        if i%2==1:
            for k in (-1,1):
                # Wind down from the real outer bud. Vines previously
                # started a metre or more beyond the end of the branch.
                q=end+b*k*3.81+a*(.23+1.84*(k+1))
                drop=7.65+1.71*sin(i*1.41+k)
                wood.limb([q,q-Z*(drop*.23)+a*.49,q-Z*(drop*.67)-a*.29,
                           q-Z*drop+a*.13+b*(.47*k)],
                          [.31,.147,.118,.049],jade,(8,5,4,3),(3,2,1,1),ribs=.124)
    for level,g in enumerate(wood.forms):
        g.grain_chart=True
        g.finish("Acacia"+suffix(level),2,angle=1.28)

    g=Cast()
    # River-bed slabs share the cliff shader so moss follows the slope.
    for i in range(7):
        a,b=rotate2(i*2.39)
        p=a*rng.uniform(1.61,6.71)
        w=rng.uniform(2.7,6.1)
        h=rng.uniform(1.41,5.8)
        rim=[az(tau*j/9+.31*i)*rng.uniform(.74,1.26) for j in range(9)]
        rows=[]
        for r,z in [(.94,-13.),(1.26,-1.),(1.17,h*.21),(.874,h*.84),(.437,h)]:
            rows.append([p+v(u.x,u.y*.73,.114*u.x+.09*u.y)*w*r+Z*z for u in rim])
        g.rings(rows,basalt)
    g.finish("WetBank",1,mode=5,angle=.96)


# The low planter has a second exposed side on banking and in stacked
# turns. The viewer can see all the way down its back from the lower road.
BANK_ROOTS=("WingRoot","ForkRoot","LoopRoot")


def bank_roots():
    """Clinging fig roots that follow the undercut of the raised banks.

    These props share the forest coating and its slots. Probe the actual
    terrace at each growth node, so a change to the earthen bank does not
    strand a root in mid-air. Coordinates are Blender metres, Z up.
    """
    from habitat import library
    from figwood import Grove,suffix
    from worlds import bark as wood,jade as climber
    wall=library().collider("Loam")
    def contact(y,z,depth=0.):
        p=wall.ray_cast((38.,z,-y),(-1.,0.,0.))[0]
        if p is None: raise ValueError(f"No rear bank at {y}, {z}")
        return v(p.x+depth,y,z)
    for k,name in enumerate(BANK_ROOTS):
        g=Grove([Cast() for _ in range(4)],seed=4571+37*k)
        sign=1. if k==1 else -1.
        length=(23.3,14.4,32.6)[k]
        weight=(1.34,.83,1.14)[k]
        # The collar weaves over the lip and fans out below it. The
        # muscular ridge and the smaller twisted fingers are separate.
        a=contact(sign*2.7,-1.7,-1.38)
        b=contact(sign*1.52,-2.14,.44)
        c=contact(-sign*.32,-4.73,.11)
        d=contact(-sign*1.48,-length*.49,.36)
        e=contact(sign*1.33,-length*.79,.09)
        f=contact(sign*1.79,-length,-1.16)
        pts=[v(5.87,sign*4.18,-.34),v(8.43,sign*3.47,.24),a+Z*1.24,b,c,d,e,f]
        g.limb(pts,[weight*x for x in (.47,.72,1.13,1.28,1.67,1.41,.84,.27)],wood,
               (22,13,9,6),(6,3,2,1),ribs=.169,twist=.26,oval=.76,knots=6)
        for side in (-1,1):
            segment=contact(sign*side*3.62,-length*.31,.53)
            knuckle=contact(sign*(side*3.9-1.11),-length*.52,1.63 if k==2 else .21)
            toe=contact(sign*side*5.2,-length*(.93+.26*side),-1.11)
            start=b if side<0 else c
            g.limb([start-X*.47,start.lerp(segment,.61)+X*.8+Z*.73,segment,
                    knuckle,knuckle.lerp(toe,.42)+X*.7-Y*.63,toe],
                   [weight*r for r in (.93,1.04,.81,.74,.5,.16)],wood,
                   (13,9,6,4),(3,2,1,1),ribs=.203,twist=.177)
            g.limb([c-X*.62,c+X*1.32+Y*side*.73,
                    d+X*(2.14 if side==-1 else 1.03)+Y*side*2.26,knuckle,
                    toe.lerp(knuckle,.42)+X*.57,toe+Y*side*.89],
                   [.29,.52,.414,.462,.33,.173],climber,
                   (10,7,5,0),(3,2,1,1),ribs=.108)
            g.runners(segment+X*.36,X+Y*side*.16,.7 if side<0 else 1.21,
                      (4.72 if side<0 else 8.67)+k*1.73)
        if k!=1:
            g.rosette(b+X*weight*.72+Z*.46,X-Y*.61*sign,2.1 if k==0 else 1.83,k==2)
            g.runners(d+X*weight*.84,X,.76,9.43)
        else:
            g.rosette(c+X*.91,X+Y*.23,2.73,False)
        if k==2:g.rosette(e+X*.52,X-Y*.72,1.94,False)
        for i,form in enumerate(g.forms):
            form.grain_chart=True
            form.finish(name+suffix(i),1,angle=1.29)


def lace_banks(s):
    """Use a separate stream so changing a root leaves all plant beds intact."""
    r=random.Random(6529+(s.key=="vj2"))
    last=-1
    for m in s.anchors("Loam"):
        if r.random()<.196:
            last=-1
            continue
        i=r.choice([j for j in range(len(BANK_ROOTS)) if j!=last])
        name=BANK_ROOTS[i]
        # Keep the root inside the bank in all four render meshes. The
        # visibility of distant strokes changes, the rooting point does not.
        pose=m.copy()
        pose[3]+=pose[2]*r.uniform(-1.28,1.28)
        if not all(s.safe(name+"_Form"+str(j),pose) for j in range(1,4)):continue
        if s.attach(name,pose):last=i


def shelf_fungi():
    """A single fan-shaped bracket. The recessed cradle grows into the
    wood. Its upper lip is always attached to the same underside."""
    from figwood import suffix
    elevations=[(.08,-.79),(.28,-.681),(.48,-.55),(.78,-.31),(.91,-.188),
                (.974,-.127),(1.,-.033),(.992,.043),(.95,.094),(.922,.15),
                (.789,.188),(.737,.151),(.624,.326),(.523,.373),(.39,.536),
                (.207,.739),(.08,.836)]
    samples=[range(len(elevations)),(0,2,4,5,6,7,9,10,12,14,16),
             (0,3,5,6,8,12,16),(0,4,6,9,16)]
    # Subdivide the rolled lip close to the car. Retain the contact
    # area at the back so that the original mounting poses still work.
    for level,n in enumerate((112,64,32,18)):
        g=Cast()
        g.skin={}
        g.grain_chart=True
        rows=[]
        for row in samples[level]:
            r,h=elevations[row]
            q=[]
            for j in range(n):
                t=tau*j/n
                a,b=cos(t),sin(t)
                crest=.056*sin(3.*t+.37)+.041*cos(5.*t-.32)
                flutes=.039*cos(9.*t+.71)+.011*sin(22.*t+.51)
                radius=r*(1.+crest+r*(.65*crest+flutes)-.076*b)
                x=3.68*a*radius*(.89-.29*b)
                y=b*radius*3.19-.517*r+.263*x-.34
                # A rolled edge, bowed to catch a broad reflected highlight.
                z=.861*h+.057*x-.045*y+r*(.128*sin(4.*t)+.096*cos(7.*t)+flutes)
                # Round, soft ripples. Suppress the small ones in the far mesh.
                roll=r**2*(1.-max(b,0.)**2)
                z+=roll*(.069*sin(10.*t-1.6*r)+.034*sin(16.*t+2.17*r)) if level<=1 else 0.
                q.append(len(g.vertices))
                # The cap and pore bed are each a continuous disc.
                # Shared rim positions keep both sides registered.
                g.skin[len(g.vertices)]=(.5+.466*a*r,.5+.466*b*r)
                g.vertices.append(v(x,y,z))
            if rows:
                finish=cream if row<=5 else (linen if row<=8 else rose)
                for j in range(n):
                    g.face((rows[-1][j-1],rows[-1][j],q[j],q[j-1]),finish)
            rows.append(q)
        g.face(rows[0][::-1],cream)
        g.face(rows[-1],terracotta)
        g.finish("BracketFungus"+suffix(level),1,angle=1.19,wall_depth=2.61)


def attach_shelves(s,walls,q,normal,r,seed):
    """Trace each cap into a curved surface. Keep the rings level, even
    when a new cap has to grow round the back of the last one."""
    from setting import scale_basis
    supports=("Strangler","FigArch","RootArch","Buttress")
    rng=random.Random(seed)
    side=heading(-normal)[0]
    rise=rng.uniform(1.71,2.52)
    count=rng.randint(2,5)
    for i in range(count):
        u=(i+1)//2*(1 if i%2 else -1)
        if i==0:
            anchor,f=q,normal
        else:
            c=q+UP*(rise*u*r)+side*r*rng.uniform(-2.87,2.93)
            hit=walls.face(c+normal*4.3*r,-normal,8.6*r)
            if hit is None:continue
            anchor,n,kind=hit
            if kind not in supports:continue
            if abs(n[1])>.634 or np.dot(n,normal)<.417:continue
            f=unit(n*np.array([1.,0.,1.]))
        size=r*(.86 if i==0 else rng.uniform(.417,.841))
        scale=size*np.array([rng.uniform(.77,1.22),rng.uniform(.82,1.113),rng.uniform(.778,1.04)])
        basis=heading(-f)
        for sink in (.193,.53,.9):
            pit=anchor-f*size*sink
            pose=np.vstack((scale_basis(basis,scale),pit)).astype('<f4')
            if not walls.mounted("BracketFungus",pose,supports):continue
            if not walls.clean_bark("BracketFungus",pose,supports):continue
            s.put("BracketFungus",pit,basis,scale,1.15*size)
            break


def trailing_vines():
    """The same seven runners and 84 blades, with five traced ivy outlines.
    Growth axes, veins, curvature and attachment points persist at all levels."""
    from figwood import suffix
    from ivy import plates, rings

    def smooth(path, widths, steps):
        points, radii = [], []
        for j, p in enumerate(path[:-1]):
            q = path[j+1]
            a = (q-path[max(0, j-1)])*.41
            b = (path[min(len(path)-1, j+2)]-p)*.41
            for k in range(steps):
                f = k/steps
                points.append(p.lerp(q, f*f*(3.-2.*f)) + f*(1.-f)*(a*(1.-f)-b*f))
                radii.append(widths[j]*(1.-f)+widths[j+1]*f)
        return points+[path[-1]], radii+[widths[-1]]

    def runner(g, path, widths, material, sides):
        # The scanned fibres follow the arc, even where the vine curls around
        # its support. Keep the angular seam on the true back edge of a ring.
        first = len(g.vertices)
        g.cable(path, widths, material, sides)
        arc = [0.]
        for p,q in zip(path, path[1:]):
            arc.append(arc[-1]+(p-q).length)
        assert len(g.vertices)-first == len(path)*sides
        for j,length in enumerate(arc):
            for col in range(sides):
                g.skin[first+j*sides+col] = (col/sides, length/arc[-1], 1.)

    for level, sides in enumerate((9, 6, 5, 3)):
        rng = random.Random(142)
        scatter = random.Random(5246)
        g = Cast()
        g.grain_chart = True
        g.skin = {}
        runner(g, [Y*1.61, -Y*.41, -Y*.96-Z*.384], [.447, .53, .221], pine, sides+2)
        for i in range(7):
            x = i*1.69-5.31
            amp = rng.uniform(.31, 1.11)
            h = rng.uniform(6.7, 17.4)
            path = [v(x*.017, .144, .059), v(x*.72, -.75, -.24)]
            for j in range(13):
                f = (j + (.0 if j in (0, 12) else scatter.uniform(-.255, .255)))/12
                path.append(v(x+amp*sin(j*.64+.927*i), -1.42-.61*cos(j*.84), -h*f**1.11))
            thickness = [.148-.009*j for j in range(len(path))]
            points, radii = smooth(path, thickness, (3, 2, 1, 1)[level])
            runner(g, points, radii, jade, sides)
            if level < 2:
                twig = [p+(X*cos(j*2.29)+Y*sin(j*2.29))*(.145-.009*j) for j,p in enumerate(path)]
                runner(g, twig, [.043-.0024*j for j in range(len(twig))], pine, 5-level)
            for j, p in enumerate(path[2:-1]):
                sign = 1. if j%2 else -1.
                delta = (X*sign*rng.uniform(.49, 1.36) - Y*rng.uniform(.41, .967)
                         - Z*rng.uniform(.67, 1.69))
                roll = rng.uniform(-.292, .292)
                scale = rng.uniform(.53, .872)
                reach = scatter.uniform(.70, 1.02) * (.79 if j==11 else 1.)
                swing = scatter.uniform(-.33, .33)
                axis = (delta + swing*X).normalized()
                facing = -Y + X*(.71*sin(i+.94*j)+roll) + Z*scatter.uniform(-.17,.23)
                across = facing.cross(axis).normalized()
                side = across*cos(roll) + axis.cross(across)*sin(roll)
                crest = axis.cross(side).normalized()
                # A tip growing parallel to its branch would stay inside
                # the wood. Direct the petiole across the runner first.
                along = (path[j+3]-path[j+1]).normalized()
                start = delta.normalized()
                if along.cross(start).length < .58:
                    outward = X*sign*.84 - Y
                    across_runner = (outward-along*outward.dot(along)).normalized()
                    start = (start*.48+across_runner*.87).normalized()
                reach_stem = max(delta.length*scatter.uniform(.125, .245),
                                 (thickness[j+2]+.051)/max(.44, along.cross(start).length))
                base = p+start*reach_stem
                length = .853*delta.length*reach
                width = .637+.486*scale
                # Extend the petiole fractionally into the folded midrib.
                runner(g, [p, base+.035*axis], [.053, .030], pine, (6, 5, 4, 3)[level])
                table = (i*3+j*2+j//4)%5
                bend = scatter.uniform(.076, .174)
                finish = (grass, leaf, apple, grass, leaf)[(i*2+j*3)%5]

                def vertex(entry):
                    t, f, u, w = entry
                    ridge = (bend*sin(pi*t)-.198*abs(f)+.146*f*f-.143*t*t*t
                             + .137*sin(t*4.8+i)*f+.045*f*f*sin(j+9.*f+8.*t))
                    q = base+length*(axis*t + side*(f*width+roll*.41*t*t) + crest*ridge)
                    n = len(g.vertices)
                    g.skin[n] = (u, w)
                    g.vertices.append(q)
                    return n

                rings(g, plates()[table][level], level, finish, vertex)
        g.finish("Liana"+suffix(level), 0, mode=1, shadow=False, angle=1.46, wall_depth=1.24)


def climbers():
    from figwood import suffix
    from wall_flowers import wall_blooms,inflorescence
    wall_blooms()
    shelf_fungi()
    trailing_vines()

    for level in range(4):
        g=Cast()
        g.grain_chart=True
        g.skin={}
        # Hanging gardens on the approach side of each fig bridge. The
        # centre is open for airborne racers and their roof camera.
        for i,(x,y,z) in enumerate([(-23.,-2.,1.),(-16.,2.,14.),(-7.,1.61,18.1),
                                    (1.,-1.,17.),(11.,1.,14.8),(19.,3.,11.1),(23.,4.,4.)]):
            p=v(x,y,z)
            for k in (-1,1):
                a,b=rotate2(k*1.04-pi*.5)
                blade(g,p-Y*2.93,a,b,6.41,4.21,6.57,2.37,grass,leaf,9,True,level>=2)
                blade(g,p-Y*2.93,-a,b,4.82,5.61,3.21,1.94,jade,apple,(12,8,5,3)[level],coarse=level>=2)
            if i%2:
                q=p-Y*6.37+Z*.49
                g.cable([p,p-Y*3.13+Z*.361,q],[.567,.496,.217],jade,(10,8,5,3)[level])
                inflorescence(g,q,.91,6,magenta,level)
        g.finish("FigGarden"+suffix(level),1,shadow=False,angle=1.36)


def fieldwork():
    g=Cast()
    # Jungle portal with two stepped layers of ribs, a deep purple core
    # and gold pods like the moulded orange details in the original.
    for k in (-1,1):
        a=k*X
        q=a*17.53-Y*4.46
        g.plaque(q,a,Z,[(-1.43,-2.31),(3.46,-3.41),(4.31,7.52),
                       (2.43,11.86),(-1.14,9.81)],2.03,indigo)
        for j in range(3):
            p=q+Z*(1.71+3.46*j)-Y*1.14+a
            g.button(p,X,Z,1.71,.89,silver,16)
            g.button(p-Y*.61,X,Z,1.337,.61,ink,16)
            g.hoop(p-Y*.99,X,Z,.973,.174,.149,pink_lamp if j==1 else gold,16)
            g.button(p-Y*1.09,X,Z,.553,.457,glass,12)
        g.cable([q+a*2.41+Z*2.6,q+a*5.41+Z*5.41,
                 q+a*4.21+Z*11.41,a*11.6+Z*20.31-Y*4.55,Z*26.43-Y*4.55],.641,teal,10)
        g.cable([q+Z*9.41,a*12.23+Z*15.61-Y*4.69,Z*23.41-Y*4.69],.52,indigo,9)
        for i in range(4):
            q=a*(4.41+3.31*i)+Z*(22.27-2.36*i)-Y*5.14
            g.box(q,a*1.329-Z*.951,Z*.846+a*.617,Y*.49,ivory)
            g.box(q-Y*.619,a*.87-Z*.61,Z*.381+a*.27,Y*.181,amber if i%2 else teal)
    q=Z*23.61-Y*6.21
    g.button(q,X,Z,3.36,3.61,indigo)
    g.button(q-Y*2.07,X,Z,2.91,.73,teal)
    g.hoop(q-Y*2.56,X,Z,2.43,.167,.218,cyan_lamp,24)
    g.star(q-Y*2.68,-Y,Z,7,2.21,.69,cream)
    g.finish("PodGate",1)

    g=Cast()
    # Rain collector above the round canopy observatories. The ribs and
    # hanging nozzles are visible against both pink sky and shady forest.
    for i in range(10):
        a,b=rotate2(i*tau/10)
        g.cable([a*1.21+Z*55.41,a*6.91+Z*54.3,a*13.9+Z*50.91,
                 a*17.17+Z*44.81,a*18.31+Z*41.42],.467,teal,9)
        p=a*18.91+Z*39.78
        g.swept(p-Z*2.13,p+Z*2.61,1.39,.69,amber,10)
        g.button(p-Z*2.19,X,Y,1.36,.441,cyan_lamp,10)
        g.beam(a*14.64+Z*39.16,p,.31,gunmetal)
        g.plaque(O,a,Z,[(14.31,21.2),(19.31,23.46),(21.64,28.93),
                 (16.71,31.43),(13.5,31.12)],3.91,cobalt)
        g.button(a*20.83+Z*27.43,b,Z,2.07,1.61,teal,12)
        g.button(a*21.817+Z*27.43,b,Z,1.571,.716,gold,12)
        g.button(a*22.31+Z*27.43,b,Z,1.21,.31,glass,12)
        for j in range(4):
            u,vv=rotate2(i*tau/10+j*1.88)
            blade(g,a*17.74+Z*30.6,u,vv,4.83,6.71,3.41,1.61,grass if j%2 else leaf,apple,6)
    g.button(Z*56.,X,Y,4.91,1.93,silver,20)
    g.button(Z*57.41,X,Y,3.71,1.37,pink_lamp,20)
    g.swept(Z*58.,Z*66.,1.64,.34,teal,10)
    g.button(Z*66.41,X,Y,.74,.91,red_lamp,10)
    g.finish("RainCollector",2)

    g=Cast()
    # The safety shroud goes around the driven end, behind the free blade.
    # Its hoses return down the side of the timber conveyor.
    g.arc(Y*15.,X,Z,6.43,7.77,-.44,pi+.44,14.46,indigo,30)
    for h in [7.77,14.52,22.17]:
        g.arc(Y*h,X,Z,6.62,8.13,-.51,pi+.51,1.31,amber,28)
    for j in range(13):
        t=-.42+j*.331
        a=X*cos(t)+Z*sin(t)
        b=Y.cross(a)
        g.button(Y*7.07+a*7.46,b,a,.341,.23,gunmetal,8)
        g.box(Y*11.41+a*7.87,b*.41,a*.17,Y*2.39,teal)
        g.box(Y*18.31+a*7.87,b*.41,a*.17,Y*2.39,silver)
    for sign in (-1,1):
        a=X*sign
        g.plaque(Y*16.,a,Z,[(4.,-4.),(7.,-4.),(9.66,1.),(7.,3.),(4.,2.)],9.,teal)
        g.fan(a*7.+Y*11.28-Z*.77,X,Z,2.11,1.16,gold,silver,7)
        for j in range(2):
            q=Y*(16.+j*3.86)+a*8.46
            g.cable([q,q+a*2.49-Z*2.13,q+a*3.13-Z*7.,q+a*2.31-Z*11.76,
                     q-a*3.43-Z*17.],.591 if j else .81,amber if j else scarlet,10)
            g.swept(q-Z*4.21,q-Z*10.71,1.,1.,silver,10)
            g.button(q-Z*8.61,X,Y,1.171,.613,amber_lamp,10)
            g.beam(q-Z*10.71,q-a*4.19-Z*12.,.81,gunmetal)
    g.finish("RipHousing",1)

    g=Cast()
    g.grain_chart=g.flower_chart=True
    g.skin={}
    # A bright, scalloped lip frames a hanging garden from the inside
    # of the greenhouse. Its longest leaves curl down as we spiral up.
    q=-X*7.37-Z*3.14
    g.lathe(q,[(-6.14,1.26),(-5.41,2.81),(-1.41,5.61),(.27,5.96)],teal,20)
    g.ring(q+Z*.16,5.97,.41,silver,.791,20)
    g.ring(q+Z*.62,6.27,.271,cyan_lamp,.176,20)
    g.ring(q-Z*4.31,3.54,.241,amber,.316,20)
    for sign in (-1,1):
        a=Y*sign
        g.cable([Z*5.+a*4.73,-X*5.+Z*4.69+a*4.346,q+a*4.31-Z*2.41],.54,ivory,7)
        g.button(q+a*4.91-Z*2.21,Z,X,1.43,.93,amber,12)
        g.button(q+a*5.45-Z*2.21,Z,X,.93,.49,gold,10)
    for i in range(15):
        a,b=rotate2(i*2.399)
        blade(g,q+a*1.41,a,b,8.41-(i%3)*1.61,6.46+sin(i*4.13)*3.11,
              3.17+(9.84 if i%2 else 1.4),1.87,(pine,jade,grass)[i%3],apple,13)
    for i in range(3):
        q1=q-X*1.21+az(i*tau/3.)*3.19+Z*(7.13 if i==0 else 4.81)
        g.swept(q,q1,.53,.213,jade,8)
        flower(g,q1,.97 if i==0 else .76,6,magenta if i==0 else rose)
    g.finish("GreenhousePot",1)

    g=Cast()
    g.grain_chart=g.flower_chart=True
    g.skin={}
    # Use the wings of the white arches as cantilevers for two garden
    # balconies. Their shape echoes the seed pods over the track.
    for sign in (-1,1):
        a=X*sign
        q=a*26.73-Y*11.48+Z*19.89
        g.lathe(q,[(-8.,1.43),(-6.37,5.61),(-1.,8.17),(.73,8.43)],indigo,24)
        g.ring(q,8.41,.63,cream,.79,24)
        g.ring(q-Z*.43,8.97,.291,amber_lamp,.21,24)
        g.ring(q-Z*4.19,7.01,.473,teal,.347,24)
        for j in [-1,1]:
            p=q+X*3.56*j-Z*4.
            g.beam(p,p+Y*8.-Z*8.31,1.21,teal)
            g.button(p+X*1.18*j,Z,Y,2.21,.86,gold,14)
            g.button(p+X*1.67*j,Z,Y,1.31,.39,amber,14)
        for j in range(23):
            u,b=rotate2(j*2.399)
            blade(g,q+u*3.71,u,b,10.48-sin(j)*1.87,8.16,4.31+(11.74 if j%2 else .21),
                  2.37,grass if j%3 else leaf,jade,13,True)
        p=q-Y*1.81+Z*9.41
        g.swept(q,p,.86,.46,pine,9)
        flower(g,p,1.96,8,orange)
    g.finish("SkyGarden",2)


def grow_bed():
    # The long planting channel consists of overlapping cups. Working on
    # their exposed lips, rather than a full extra ring, leaves the seam
    # between consecutive sections clean in the banked rainforest turns.
    g=Cast()
    g.grain_chart=True
    g.skin={}
    for side in (-1,1):
        a,b=X*side,Y*side
        for t in (Z*.738,Z*.981):
            g.arc(t,a,b,6.476,6.892,-.531,.531,.149,silver,16)
        g.arc(Z*.849,a,b,6.511,6.963,-.56,.56,.14,mahogany,16)
        for k in (-1,0,1):
            t=.365*k
            r=a*cos(t)+b*sin(t)
            q=b*cos(t)-a*sin(t)
            g.plaque(O,r,Z,[(6.85,-.71),(7.22,-.664),(7.465,.438),(6.943,1.26),
                            (6.138,1.68),(5.84,1.31),(6.73,.249)],.476,gunmetal)
            g.plaque(O,r,Z,[(7.16,-.359),(7.447,-.35),(7.57,.412),(7.02,1.32),
                             (6.66,1.279),(7.25,.331)],.271,brass if k==0 else ivory)
            g.button(r*7.433+Z*.301,q,Z,.212,.281,ink,10)
            g.button(r*7.607+Z*.301,q,Z,.123,.114,amber_lamp,8)
            g.swept(r*6.415+Z*1.41,r*6.19+Z*1.82,.19,.219,teal,8)
            g.button(r*6.191+Z*1.843,r,q,.141,.04,cyan_lamp,8)
        for k in (-1,1):
            mid=k*.179
            g.arc(Z*1.117,a,b,6.41,6.769,mid-.134,mid+.134,.361,teal,6)
            g.arc(Z*1.182,a,b,6.768,6.788,mid-.112,mid+.112,.071,ivory,6)
            for i in range(6):
                t=mid-.081+i*.031
                r=a*cos(t)+b*sin(t)
                q=b*cos(t)-a*sin(t)
                p=r*6.798+Z*1.039
                g.box(p,r*.027,q*.047,Z*.061+q*.029,ink)
        for j in range(15):
            t=-.588+j*.084+.019*sin(2.4*j)
            r=a*cos(t)+b*sin(t)
            q=b*cos(t)-a*sin(t)
            spread=.434+.137*cos(j*6.91)
            shoot=r*5.713+Z*1.573
            leaf_axis=(r+.47*q*cos(1.47*j)).normalized()
            leaf_side=Z.cross(leaf_axis)
            blade(g,shoot,leaf_axis,leaf_side,1.72+spread,2.44+spread,2.73+spread*.44,spread,
                  jade if j%3 else grass,leaf,5)
            blade(g,shoot+q*.381,r,q,1.18,.97+spread*1.7,.634,.265,leaf,apple,4)
    g.finish("GrowBed",1,shadow=False,angle=1.28)


def ginger():
    """Large folded leaves and smaller colourful clusters for the spiral."""
    # Folds on the central rib and deep lateral splits distinguish these
    # from the smoother Calathea that forms most of the planting.
    for cool in (False,True):
        g=Cast()
        rng=random.Random(9386+int(cool))
        for i in range(7):
            a,b=rotate2(2.39996*i)
            scale=1.-i*.068
            root=a*.183-Z*.41
            stalk=root+a*.431+Z*rng.uniform(.964,1.591)
            g.swept(root,stalk,.134,.069,grass,7)
            blade(g,stalk,a,b,(2.27+.25*i)*(.84 if cool else 1.),
                  6.81*scale,2.1-.597*scale,.666*scale,kelp if cool else leaf,apple,10,i%3!=0)
        # A bract curls around the stalk near its base. The last rows
        # unfold outwards, grading from deep carmine to warm yellow.
        for j in range(2):
            a,b=rotate2(1.742+pi*j)
            height=(4.86-j*1.537)*(.82 if cool else 1.)
            root=a*.247-Z*.32
            top=root+Z*height+a*(.52+j*.39)
            neck=top+Z*1.912+a*.421
            g.cable([root,root+a*.317+Z*1.61,top,neck],[.147,.091,.153,.031],jade,9)
            for k in range(10):
                u,w=rotate2(2.39996*k+1.43*j)
                f=k/10.
                r=.537*(1.-f*.596)
                c=top.lerp(neck,f)
                layers=[]
                for l in range(7):
                    t=l/6.
                    span=r*(.21+sin(pi*t)**.635)
                    center=c+Z*(t*.886)+u*r*(.213+1.439*t*t+.445*sin(pi*t))
                    layers.append([center+span*(w*h-u*h*h*.484)+Z*.087*h*h
                                   for h in (-1.,-.57,0.,.57,1.)])
                edge=lavender if cool else (bud if k<6 else yellow)
                core=magenta if cool else rose
                g.sheet(layers,lambda i,h: edge if i>=4 or (i>=2 and h in (0,3)) else core)
            g.ellipsoid(neck,(.127,.124,.296),yellow,9,6)
        g.finish("ShellGinger" if cool else "FlameGinger",0,mode=1)


def terrace(s):
    if s.key!="vj1":return
    bed=Habitat(s,"GroveBelt")
    rng=random.Random(1276)
    for side in (-1,1):
        for d in np.arange(789. if side<0 else 783.,1172. if side<0 else 1112.,11.37):
            if rng.random()<.14:continue
            p,b,width=s.at(d+rng.uniform(-2.39,2.39),8)
            # A downward ray from the banked deck seats each stem on the
            # actual rolled surface. The two trays have different lengths.
            q=p+side*b[0]*(width+rng.uniform(3.13,7.27))
            contact=bed.face(q+b[1]*1.73,-b[1],3.17)
            if contact is None or contact[1]@b[1]<.53:continue
            hue="ShellGinger" if rng.random()<.327 else "FlameGinger"
            size=rng.uniform(.58,.993) if side>0 else rng.uniform(.72,1.237)
            s.put(hue,contact[0]-b[1]*.157,angle(rng.random()*tau)@b,size)


def model():
    ginger()
    grow_bed()
    canopy()
    climbers()
    fieldwork()
    bank_roots()


def place(s):
    terrace(s)
    lace_banks(s)
    emerald=s.key=="vj2"
    rng=s.rng
    for parent,part in [("ShalePort","PodGate"),("FigArch","FigGarden"),
                        ("CanopyTower","RainCollector"),("ChevronWall","SkyGarden"),
                        ("SawMotor","RipHousing")]:
        for m in s.anchors(parent):s.attach(part,m)
    for m in s.anchors("Nursery"):
        for j in range(1,48,2):
            t=j*tau/48.
            s.attach("GreenhousePot",m,(123.*cos(t),123.*sin(t),83.),turn=t)
    for m in s.anchors("Planter"):
        s.attach("GrowBed",m)
        if rng.random()<.23:
            s.attach("FlameLily",m,(0.,0.,2.61),rng.uniform(.53,.827),rng.random()*tau)

    # Build small, coherent groups instead of covering every surface.
    rocks="Karst Basalt Crag Butte Stack Ridge Tor WildBridge CrownVault CanopyCut"
    env=Habitat(s,rocks)
    for q,n,kind,p,m,w,d in env.verge(7.23,4.,98.):
        if q[1]<s.water-.27 or abs(p[1]-q[1])>119. or n[1]<.41:continue
        dist=s.distance(q)
        if dist<12.4:continue
        spin=rng.uniform(-pi,pi)
        r=rng.uniform(.73,1.51)
        group=rng.random()
        if group<.21:
            if env.supported(q,3.37*r,6.91*r):
                s.put("WetBank",q-UP*.71,env.incline(n,spin,.57),r,4.97*r)
        elif dist>35. and group<(.53 if emerald else .69):
            if n[1]>.58 and env.supported(q,1.87*r,4.21*r):
                s.put("Acacia",q-UP*1.73,env.incline(n,spin,.21),r,8.41*r)
        elif n[1]>.61:
            name="TreeFern" if dist>22. and group<.73 else ("SplitLeaf" if group<.91 else "FlameLily")
            s.put(name,q-UP*.39,env.incline(n,spin,.54),r,3.61*r)
    # At eye level these plants are seen more often in profile. Face the
    # petals away from the support and plant their stems inside its skin.
    walls=Habitat(s,rocks+" Strangler Loam RootArch FigArch Buttress")
    for d in range(5,int(s.length),9):
        p,m,w=s.at(d)
        axis=unit(m[0]*np.array([1.,0.,1.]))
        for side in (-1,1):
            hit=walls.face(p+UP*rng.uniform(-6.,31.),axis*side,71.)
            if hit is None:continue
            q,n,kind=hit
            if abs(n[1])>.68 or q[1]<s.water+1. or s.distance(q)<w+3.46:continue
            f=unit(n*np.array([1.,0.,1.]))
            r=rng.uniform(.72,1.52)
            k=rng.random()
            if q[1]>p[1]+11. and k<.49:
                name="Liana"
            elif kind in ("Strangler","FigArch","RootArch","Buttress") and k<.61:
                attach_shelves(s,walls,q,f,r,187*d+side+int(emerald))
                continue
            else:
                name="Bromeliad"
            s.put(name,q-f*.41*r,heading(-f),r,3.21*r)
