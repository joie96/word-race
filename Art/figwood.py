"""Old growth trees. Author all four meshes on a single curved skeleton.

Each bough has a transported frame. The ribs turn with the growing tip, and
the longitudinal texture chart makes a whole number of turns at the seam.
Only the offline Blender build knows the skeleton. Godot sees an ordinary
instanced mesh with one material and one index buffer per viewing distance.
"""
from math import cos, sin, tau, pi, sqrt, ceil
from random import Random
from mathutils.bvhtree import BVHTree
import numpy as np
from worlds import Model, X, Y, Z, O, v, az, rotate2, bark, jade, timber, leaf, green, rose


def frames(points, radii, steps):
    """Chord-length Hermite spline with no twist steps at a vertical tangent."""
    lines = [b-a for a,b in zip(points,points[1:])]
    lengths = [x.length for x in lines]
    assert len(points) == len(radii) and min(lengths) > .0001 and min(radii)>0.
    dirs = [x.normalized() for x in lines]
    tangents = [dirs[0]]+[(a+b).normalized() for a,b in zip(dirs,dirs[1:])]+[dirs[-1]]
    # Limit tangents on the long side of a joint. Deep foundations often
    # run 80 m vertically before turning into a 4 m exposed buttress.
    run = [lengths[0]]+[min(a,b)*1.31 for a,b in zip(lengths,lengths[1:])]+[lengths[-1]]
    a = tangents[0].cross(Y if abs(tangents[0].y)<.86 else X).normalized()
    previous = points[0]
    distance = 0.
    result = []
    for k,length in enumerate(lengths):
        start = tangents[k]*min(run[k],length)
        end = tangents[k+1]*min(run[k+1],length)
        diff = points[k+1]-points[k]
        for j in range(0 if k==0 else 1,steps+1):
            t = j/steps
            q = 1.-t
            s = t*t*(3.-2.*t)
            pos = points[k]+diff*s+(start*q-end*t)*(t*q)
            tangent = (diff*(6.*q*t)+start*(q*(1.-3.*t))+end*(t*(3.*t-2.))).normalized()
            # Minimal rotation of the previous section about the changing tangent.
            if result:
                mid = result[-1][3]+tangent
                if mid.length_squared>.01: a = a-mid*(2.*a.dot(mid)/mid.length_squared)
            b = tangent.cross(a).normalized()
            a = b.cross(tangent).normalized()
            distance += (pos-previous).length
            previous = pos
            r = radii[k]+(radii[k+1]-radii[k])*(.55*t+.45*s)
            result.append((pos,a,b,tangent,r,distance,k+t))
    return result


def ambient(ob, count):
    """Paint contact shade into the spare channel of the finish index.
    A smooth falloff in metres keeps dark slots limited to branch sockets.
    The second UV layer is reserved for the directional grain."""
    mesh = ob.data
    points = [p.co for p in mesh.vertices]
    faces = [f.vertices[:] for f in mesh.polygons]
    tree = BVHTree.FromPolygons(points,faces,epsilon=.0001)
    rays = []
    for i in range(count):
        radius = sqrt((i+.5)/count)
        angle = i*2.39996323
        rays.append((radius*cos(angle),radius*sin(angle),sqrt(1.-radius**2)))
    shade = np.ones(len(points),dtype=np.float32)
    for i,vertex in enumerate(mesh.vertices):
        n = vertex.normal
        if n.length_squared<.8: continue
        a = n.cross(Z if abs(n.z)<.86 else X).normalized()
        b = n.cross(a)
        p = points[i]+n*.034
        for x,y,z in rays:
            distance = tree.ray_cast(p,a*x+b*y+n*z,7.4)[3]
            if distance is not None:
                shade[i] -= .85*(1.-distance/7.4)**2/count
    # Filter a single adjacency ring. Respect silhouette gaps between roots.
    neighbors = np.empty(2*len(mesh.edges),np.int32)
    mesh.edges.foreach_get('vertices',neighbors)
    neighbors = neighbors.reshape(-1,2)
    d = np.bincount(neighbors.ravel(),minlength=len(shade))
    adj = np.bincount(neighbors.ravel(),weights=shade[neighbors[:,::-1]].ravel(),minlength=len(shade))
    shade = .64*shade+.36*adj/np.maximum(d,1)
    idx = np.empty(len(mesh.loops),dtype=np.int32)
    mesh.loops.foreach_get("vertex_index",idx)
    uv = mesh.uv_layers[0].data
    fields = np.empty(len(idx)*2,np.float32)
    uv.foreach_get("uv",fields)
    # Negative U identifies the folded leaf cards. Both their channels
    # are part of the silhouette cutout and have to remain untouched.
    fields[1::2] = np.where(fields[::2]>=0.,1.-shade[idx],fields[1::2])
    uv.foreach_set("uv",fields)
    mesh.update()


def suffix(i):
    return "_Form"+str(i) if i else ""


class Grove:
    def __init__(self,forms=None,seed=53):
        self.forms = forms or [Model() for _ in range(4)]
        self.rng = Random(seed)
        for g in self.forms:
            g.skin = {}

    def limb(self,points,radii,m=bark,sides=(16,10,7,5),cuts=(6,3,2,1),
             ribs=.12,twist=.26,oval=1.,axis=0.,pitch=None,knots=5):
        sections = frames(points,radii,6)
        theta = self.rng.uniform(0.,tau)
        begin = self.rng.uniform(0.,4.)
        frequency = self.rng.uniform(.77,1.31)
        # 5.4 m of bark across the texture. A tip and its parent share a
        # chart. Taper gently compresses the bark around a thinner tip.
        span = pitch or max(1,round(max(radii)*.79*tau/5.4))
        for g,n,cut in zip(self.forms,sides,cuts):
            if n==0: continue
            assert 6%cut==0
            start = len(g.vertices)
            rows = []
            for p,a,b,tangent,r,arc,z in sections[::6//cut]:
                line = []
                turn = twist*(.63*z+.51*sin(z*.94+theta))+.063*sin(z*1.78+theta)
                phase = theta+.51*sin(z*frequency+.81)+.27*z
                for j in range(n):
                    u = j/n
                    q = tau*u+turn
                    uneven = cos(3.*q+.42*phase)*.36+.19*sin(2.*q-1.42*phase)
                    # Preserve the larger asymmetry even when the small
                    # channels between folds fall under a pixel.
                    pleat = sin(knots*q-phase)
                    if n>=knots*2:
                        uneven += .52*pleat+.34*max(0.,pleat)**3
                    if n>knots*3:
                        uneven += .17*cos((knots+3)*q+phase*1.3)+.12*sin(2.*knots*q+theta-.44*z)
                    width = r*(1.+ribs*uneven)
                    h = cos(q-axis)*width
                    w = sin(q-axis)*width*oval
                    line.append(p+a*(cos(axis)*h-sin(axis)*w)+b*(sin(axis)*h+cos(axis)*w))
                    g.skin[start+len(rows)*n+j]=(span*u,arc/8.1+begin,span)
                rows.append(line)
            g.rings(rows,m)

    def root(self,points,radii,m=bark,n=8):
        """Long, ribbed bridges have a broad crown and thin grasping roots."""
        r = max(radii)
        if n>18:
            self.limb(points,radii,m,(56,32,20,13),ribs=.079,twist=.061,knots=9)
        elif r>2.7:
            self.limb(points,radii,m,(22,14,9,6),ribs=.133,twist=.159)
        elif r>.41:
            self.limb(points,radii,m,(13,9,6,5),(3,2,1,1),ribs=.137,twist=.21)
        else:
            self.limb(points,radii,m,(8,6,4,0),(2,2,1,1),ribs=.087,twist=.13,knots=3)

    def obj(self,name,smooth=True):
        for i,g in enumerate(self.forms):
            ob=g.obj(name+suffix(i),smooth)
            ambient(ob,(22,14,10,8)[i])


    def runners(self, origin, side, scale, length, clusters=True):
        """Aerial roots split vertically in pairs and eventually desiccate."""
        a = side.normalized()
        b = Z.cross(a).normalized()
        phase = self.rng.uniform(-.74,.74)
        tip = origin-Z*length+a*scale*.72+b*phase
        mid = origin-Z*(.48*length)+a*(scale*.47)-b*phase*.48
        p = origin + a*(.53*scale) - Z*(length*.16)
        self.limb([origin,p,mid,(mid+tip)*.5+b*phase*.42,tip],
                  [scale*t for t in (.37,.23,.17,.09,.014)],jade,
                  (9,6,4,0),(3,2,1,1),ribs=.09,twist=.117)
        off = b*scale*.39+a*scale*.17
        self.limb([p,p-Z*1.1+off,mid+off*.74,tip+off*.57+Z*length*.15],
                  [scale*t for t in (.12,.089,.057,.007)],bark,
                  (7,5,0,0),(3,2,1,1),ribs=.073,twist=.144)
        if clusters:
            for j in range(3):
                c = p.lerp(mid,.16+j*.39)
                r = (b*(-1 if j%2 else 1)+a*.57).normalized()
                self.blade(c,r,scale*(1.63-.23*j),.33,.217,1.12,leaf if j%2 else green,2)

    def blade(self,origin,out,length,width,rise,drop,slot,levels=3):
        side = Z.cross(out).normalized()
        tilt = self.rng.uniform(-.41,.41)
        for i,g in enumerate(self.forms[:levels]):
            steps = (6,4,2)[i]
            start = len(g.vertices)
            for k in range(steps+1):
                t = k/steps
                dist = t*(1.19-.19*t)
                center = origin+out*length*dist+Z*(length*t*(rise-drop*t))
                w = width*length*(.019+.99*sin(pi*t**1.33)**.83)
                for j in (-1,0,1):
                    pos = center+(side*j+Z*(.37*abs(j)+.63*tilt*j))*w
                    g.skin[len(g.vertices)]=(j*.5+.5,t)
                    g.vertices.append(pos)
            for k in range(steps):
                for j in (0,1):
                    v0 = start+3*k+j
                    g.face([v0,v0+3,v0+4,v0+1],slot)

    def rosette(self,center,normal,size,bloom):
        """Epiphyte rosettes sit in the sockets, not on camera-facing cards."""
        a = normal.normalized()
        b = Z.cross(a).normalized()
        for j in range(13):
            turn = j*2.39
            out = (a*(.73+.39*cos(turn))+b*(1.1*sin(turn))).normalized()
            t = j/12.
            l = size*self.rng.uniform(.91,1.34)*(1.-.53*t)
            self.blade(center,out,l,.126+.065*t,.41+2.01*t,1.16-.58*t,
                       rose if bloom and j>=10 else (green if j%3 else leaf))
        if bloom:
            p = center+a*(size*.436)+Z*size*1.57
            self.limb([center,center+Z*(size*.71)+a*(size*.27),p],
                      [size*.059,size*.117,size*.011],rose,(9,6,0,0),(3,2,1,1))

    def scar(self,center,out,size):
        """Recessed wind break: the healed rim rolls over a dull exposed end."""
        normal = out.normalized()
        a = normal.cross(Z if abs(normal.z)<.87 else X).normalized()
        b = normal.cross(a)
        for g,n in zip(self.forms,(25,14,9,0)):
            if not n:continue
            base = len(g.vertices)
            for k,(h,r) in enumerate([(-.6,1.32),(-.11,1.),(.24,.91),(.36,.75),
                                        (.27,.58),(.04,.48),(-.13,.25),(-.17,.087)]):
                for j in range(n):
                    t = tau*j/n
                    edge=(1.+.117*cos(3.*t+.34)+.067*sin(5.*t))
                    offset=a*(r*cos(t)*.84)+b*(r*sin(t)*1.13)
                    pos = center+size*(normal*(h+.12*r*sin(t*2.))+offset*edge)
                    g.skin[len(g.vertices)]=(j/n,k*.094,1.)
                    g.vertices.append(pos)
                    if k:
                        idx=base+n*(k-1)+j
                        nxt=base+n*(k-1)+(j+1)%n
                        g.face([idx,nxt,nxt+n,idx+n],bark if k<5 else timber)
            g.face(list(range(len(g.vertices)-n,len(g.vertices))),timber)


def strangler():
    g = Grove(seed=71102)
    # A single tapering heart with open windows between the falling columns.
    # The long submerged section stays wide so it meets the soil on slopes.
    g.limb([v(-1.3,1.,-103.),v(-.42,.84,-23.),v(.37,.13,-6.8),v(.06,-.07,1.3),
            v(-.64,.1,10.),v(.49,-.41,19.7),v(1.67,-.08,26.8),v(3.84,.32,33.6),
            v(4.3,.97,40.5),v(5.8,-.25,47.7),v(6.7,.67,53.42),v(6.03,1.,57.64)],
           [6.8,7.23,6.51,5.84,4.23,3.8,4.31,4.17,3.82,2.52,1.41,.27],bark,
           (56,32,18,11),ribs=.213,twist=.241,oval=.94,knots=8)
    for i in range(8):
        a,b = rotate2(i*2.399+.78)
        depth = 1.+.29*cos(i*3.74)
        sweep = b*(1.44+.67*cos(i*2.31))
        c = X*.57+Z*(19.3+4.23*sin(i*1.29))
        hip = a*(4.68+.46*sin(i*2.11))+sweep*.73+Z*(7.27+1.49*cos(i*2.71))
        knee = a*7.26+sweep+Z*1.16
        end = a*(9.42+.59*cos(i*.76))+b*.63-Z*(4.61+i*.54)
        g.limb([c+a*.97,c+a*2.71+Z*.73,hip,knee,end,end-b*2.47-a*1.22-Z*9.36,
                a*6.28-b*.77-Z*45.9,a*6.79-Z*102.1],
               [1.71,2.03,2.24*depth,2.54*depth,1.81,1.74,2.16,1.57],bark,
               (19,13,9,6),(3,2,1,1),ribs=.187,twist=.17,oval=.64,axis=i*1.11)
        # A slender secondary ridge crosses a thick shoulder, then rejoins it.
        q = hip+a*1.59
        g.limb([c,hip.lerp(c,.43)+a*1.11+b*.63,q+b*.37,
                knee+a*1.29-b*.37,end+a*.54-b*1.31,end-Z*6.2],
               [.41,.77,.6,.81,.94,.33],bark,(12,8,5,0),(3,2,1,1),ribs=.141)
    # Anchor the tips to the original canopy stations. A common wrist serves
    # several small offshoots instead of continuing each one down to the soil.
    tiers=[]
    sprays=[]
    axils=[]
    rng=Random(31075)
    for j in range(11):
        a,b=rotate2(j*2.39)
        drift=b*(1.71+1.12*sin(j*2.68))
        h=47.+3.04*sin(j*1.54)
        elbow=Z*(h-5.73)+a*6.38+X*4.61+drift
        tip=Z*h+a*12.29+X*5.12+drift*.79
        leader=Z*54.01+a*14.77+X*6.03+drift*.14
        tiers.extend(((leader,a,b),(Z*57.+a*3.1+X*6.,a,b)))
        height = 13.6+(j*7%11)*1.87
        shoulder = Z*height+a*2.54+X*(height*.209-2.69)
        notch = Z*(height+6.11)+a*(4.31+.361*sin(1.27*j))+b*sin(j)*1.71+X*(height*.22-2.)
        reach = notch.lerp(elbow,.62)+a*(1.31*sin(j*1.91))+b*1.33*cos(j*.93)
        radius = 2.43+.496*cos(j*1.76)
        g.limb([shoulder-Z*2.41-a*1.13,shoulder,notch,reach,elbow,tip-a*1.1-Z*1.56,tip,leader],
               [1.84,radius*1.06,radius,radius*.861,1.62,1.28,.92,.119],bark,
               (22,14,9,6),(6,3,2,1),ribs=.154,twist=.17,oval=.879)
        g.limb([notch-a*.831,reach-a*.38-b*.27,
                Z*45.+a*2.89+X*5.+drift*.42,Z*51.+a*4.71+X*6.,Z*57.+a*3.1+X*6.],
               [1.1,1.49,1.11,.79,.147],bark,(12,8,6,4),(3,2,1,1),ribs=.13,oval=.871)
        shoot=elbow+a*3.65-b*2.74+Z*2.21
        end=tip+a*1.08-b*4.1+Z*1.26
        g.limb([elbow-Z*2.21-a*.44,elbow-b*.84,shoot,end],
               [1.,1.16,.71,.113],bark,(13,9,6,4),(3,2,1,1),ribs=.117)
        # Develop the secondary buds along the two projecting shoulders.
        # The wood stays put across all LODs, even at the fork below a leader.
        axils.extend(((tip,a,b),(shoot,a,-b)))
        for start,k in [(tip,1.),(end,-1.)]:
            origin=start+a*3.75+b*1.92*k+Z*rng.uniform(-1.6,2.6)
            g.limb([start-a*.73,(start+origin)*.5+b*k*.31+Z*.72,origin],
                   [.52,.34,.042],bark,(9,6,4,3),(2,2,1,1),ribs=.084)
            sprays.append((origin,a,b*k))
        if j%3!=0:
            drop=rng.uniform(5.41,12.76)
            g.runners((shoot+end)*.5,a,.71,drop)
        if j in (0,1,4,5,7,9):
            old = notch.lerp(reach,.32)
            out = (a+b*.17+Z*.28).normalized()
            g.scar(old+out*(radius*.84),out,radius*.43)
        if j%2==0:
            g.rosette(reach+a*(radius*.684),a,2.89+.44*sin(j*1.17),j%4==0)
            g.runners(reach+a*(radius*.69),a,1.03,11.3+5.73*sin(j*1.91))
        # Descending fused props leave characteristic pockets of negative space.
        if j in (0,2,3,6,7,9):
            arch = notch+a*(radius*.5)+Z*2.4
            knee = a*(7.87+.85*cos(j)) + b*.76 + Z*9.46
            heel = a*7.12-b*1.42-Z*6.
            g.limb([arch,notch+a*1.93-b*.61,notch.lerp(knee,.52)+b*1.31,
                    knee,knee.lerp(heel,.64)-b*.76,heel,heel-Z*24.],
                   [1.36,1.11,.77,1.08,1.42,1.51,.79],bark,
                   (14,10,7,4),(3,2,1,1),ribs=.146,twist=.159)
            g.rosette(knee+a*.8,a,2.47,j in (0,6))
    g.obj("Strangler")
    return tiers,sprays,axils


def crown_bridge(g,points,widths,low):
    """The growing side is above the arch. The inner span stays clear,
    including on the inverted section of Jade Caldera."""
    for side in (-1,1):
        for j in range(3,len(points)-3,2):
            c = points[j]
            s = (1. if c.x>0 else -1.)
            r = widths[j]
            m = (j+side*2)%7
            out = (Y*side+X*.14*s+Z*.56).normalized()
            near = c+out*r*.85
            if (j+side)%3==0:
                g.scar(c+(out+Z*.22)*r*.86,out,r*.27)
            size = min(3.21,r*.734)*(.83+.29*cos(j*1.73+side))
            g.rosette(near,out,size,m in (1,3))
            if not low and abs(c.x)>17.:
                g.runners(c+Y*(r*.87*side),Y*side,1.08,min(6.7,max(2.84,c.z-4.)))
        # Emerging layered roots. Offset the limbs on opposite faces.
        trunk = points[3] if side<0 else points[-4]
        a = X*side
        for step in (-1,1):
            t = Y*step
            root = trunk+t*(3.46 if low else 4.93)+a*.43
            shoulder = root+t*.53+a*1.44-Z*.23
            foot = root+a*6.37+t*2.7-Z*9.71
            # On the far right the road curls behind the arch on Emerald
            # Crater. Fold the outer root back around the trunk as it drops.
            if not low and side>0 and step>0:
                root -= t*1.34
                shoulder += a*.79-t*2.35
                foot += a*1.72-t*6.28
            elbow = foot+t*.93+Z*4.92
            g.limb([trunk-a*1.34+Z*1.76,root,shoulder,elbow,
                    foot,foot-t*1.94+a*.62-Z*11.41],
                   [1.71,1.21,.73,1.21,1.73,1.04],bark,
                   (17,12,8,5),(3,2,1,1),ribs=.19,twist=.181)
            g.rosette(shoulder+t*.48,a+t*.44,1.78,False)


    # A second leader grows out of the side, twists across the span
    # and grafts into it again. The two gaps in silhouette are deliberate.
    for sign in (-1,1):
        a,b = X*sign,Y*sign
        center = len(points)//2
        scale = .94 if low else 1.36
        start = points[center-3*sign]
        fork = points[center-2*sign]+(b*2.85+Z*1.14)*scale
        knee = points[center-sign]+(b*3.93+Z*(2.27+.54*sign))*scale
        crest = points[center]+(b*2.38+Z*(3.91+.76*sign))*scale
        fall = points[center+sign]+(b*1.72+Z*2.13)*scale
        end = points[center+2*sign]
        g.limb([start,fork,knee,crest,fall,end],
               [1.32*scale,1.16*scale,.85*scale,.743*scale,.557*scale,.174*scale],
               bark,(18,12,8,5),(6,3,2,1),ribs=.164,twist=.26)
        knuckle = knee+(Z*.61-a*.71+b*.31)*scale
        snag = knuckle+(-a*1.83+b*.36+Z*.91)*scale
        g.limb([fork,knee,knuckle,snag],[.334*scale,.78*scale,.53*scale,.41*scale],
               bark,(13,9,6,4),(3,2,1,1),ribs=.134,twist=.23)
        g.scar(snag,(-a+Z*.41+b*.17).normalized(),.429*scale)
        g.rosette(fork+b*.84*scale,b+Z*.48,1.94*scale,sign==1)
        g.rosette(fork.lerp(knee,.243)+b*.78*scale,b-a*.67,1.34*scale,False)
        if not low:
            g.runners(knee+b*.6,b,.67*scale,5.69+sign*2.03)
        g.limb([knee,knee+b*.53+Z*.37,crest+b*.79-Z*.57,fall+b*1.81+Z*.33,
                end+b*2.41,end+a*2.41],
               [.24*scale,.37*scale,.43*scale,.347*scale,.46*scale,.17*scale],
               bark,(10,7,5,0),(3,2,1,1),ribs=.133,twist=.163)


def wall(g,high):
    if not high: return
    # The road sees the concave side of a weathered bank. Expose flanges
    # at staggered heights. Let fine roots weave into the rock at the base.
    for j in range(5):
        h = j*4.61-8.74
        q = Y*h
        z = 13.71+7.13*sin(j*1.71)
        p = q-X*(4.28-.11*abs(h))+Z*z
        tip = q+Y*(1.71*sin(j*2.17))-X*3.13+Z*(z+12.46)
        foot = q-X*(4.43-.084*abs(h))-Z*.1
        g.limb([tip+X*3.21+Z*9.16,tip,p+Y*.42+Z*2.14,p,
                foot.lerp(p,.42)-X*.73+Y*.47,foot,foot+X*.09-Y*1.17-Z*4.,foot+X*2.-Z*16.],
               [.36,1.08,1.32,1.21,1.64,1.73,1.36,.71],bark,
               (19,13,9,6),(6,3,2,1),ribs=.196,twist=.27,oval=.86)
        for k in (-1,1):
            c = p-X*.42+Y*1.04*k
            d = c.lerp(foot,.65)+Y*2.21*k
            g.limb([p+Z*1.69,c,d-X*.74+Z*1.12,d+Y*.91*k,
                    foot+Y*2.6*k+X*.62-Z*.91,foot+Y*2.21*k+X*1.12-Z*6.1],
                   [.39,.71,.42,.49,.61,.41],bark,
                   (11,8,5,0),(3,2,1,1),ribs=.181,twist=.19)
        turn=.76*sin(j*2.087-.53)
        g.rosette(p-X*.79,-X+Y*turn,1.97+.43*cos(j*2.119),j%3==0)
        g.runners(p-X*.82,-X,.47,6.1+.63*j)
        if j%2==1:
            g.rosette(foot-X*1.16+Z*(3.92+1.43*sin(j*1.39)),-X-Y*turn,1.41,False)
