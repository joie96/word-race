"""The two volcanic chambers and the blue projections in Magma Switch.

Geometry is authored in metres, Blender Z up, +Y towards the exit. Shape the
face over a loft rather than projecting a portrait onto a billboard, so the
profile also reads as the camera travels over, under and through it.
"""
import numpy as np
from worlds import *


def portrait(g, centre, scale):
    profile=np.array([
        # height, jaw/temple radius, front-back radius, centre behind ears
        [-16.7,.34,.81,-5.7],[-16.1,2.1,3.55,-4.41],[-14.,4.49,5.77,-2.36],
        [-11.4,6.42,7.06,-.93],[-7.61,7.29,8.52,-.04],[-3.61,8.6,9.82,.77],
        [.41,8.95,10.38,.98],[3.6,9.08,10.69,.99],[7.2,9.15,10.29,.95],
        [11.3,8.77,9.85,.94],[13.46,7.87,8.82,1.05],[15.03,6.12,6.75,.97],
        [16.12,3.58,4.14,.86],[16.71,.41,.69,.76]])
    contour=[]
    n=72
    for z in np.linspace(-16.7,16.71,94):
        r,w,f=[np.interp(z,profile[:,0],p) for p in profile.T[1:]]
        row=[]
        for i in range(n):
            angle=tau*i/n
            x=r*sin(angle)
            y=f-w*cos(angle)
            if cos(angle)>.0:
                u=abs(x)
                dx=u-4.25
                def fall(offset,spread):
                    return math.exp(-(offset/spread)**2)
                def lens(a,b,c,d):
                    return fall(u-a,b)*fall(z-c,d)
                # Recessed orbital bowl, lid, peaked arch and zygomatic bone.
                brow=2.58+.74*math.sin(.79*(u-2.13))
                ridge=1.09*lens(4.,3.7,brow,1.14)-1.44*lens(4.44,2.68,.74,1.78)
                ridge+=.64*lens(4.84,2.34,-2.99,1.59)
                ridge+=.76*lens(4.32,1.84,.59-dx*dx*.1,.59)
                ridge-=.49*lens(4.32,2.13,.91-dx*dx*.18+.14*dx,.31)
                ridge+=.76*lens(4.18,1.79,-.54+.1*dx*dx,.59)
                # Nose bridge, tip, nostril wings and the hollow below.
                ridge+=1.51*lens(0.,1.24,-1.34,4.91)+1.93*lens(0.,1.26,-4.42,1.66)
                ridge+=.96*lens(1.34,.71,-4.82,.86)-.77*lens(1.04,.39,-5.26,.42)
                ridge-=.32*lens(.02,.38,-6.71,.85)
                # Cupid's bow, seam, chin pad and the crease at its sides.
                lip=-9.56-.039*u*u+.19*fall(u-.96,.68)
                ridge+=.55*lens(0.,3.71,-8.51,2.36)+.81*lens(0.,3.37,lip+.52,.51)
                ridge+=.93*lens(0.,3.09,lip-.57,.66)-.64*lens(0.,3.25,lip,.31)
                ridge-=.49*lens(1.27+.54*(-z-5.),.57,-7.41,2.57)
                ridge+=1.43*lens(0.,3.91,-13.66,1.62)
                y-=ridge*min(1.,2.2*cos(angle))
            row.append(centre+scale*v(x,y,z))
        contour.append(row)
    g.rings(contour,holo)
    for k in (-1,1):
        p=centre+scale*v(k*8.46,-.19,-2.22)
        ear=[]
        for z,r in [(-3.78,.19),(-3.28,.6),(-1.4,.86),(2.14,1.04),(3.1,.69),(3.49,.12)]:
            ear.append([p+scale*v(k*.19*z+1.24*r*cos(i*tau/15),r*1.72*sin(i*tau/15),z) for i in range(15)])
        g.rings(ear,holo)
        g.cable([p+scale*v(k*a,b,c) for a,b,c in [(1.48,-.77,1.32),(1.21,-.85,.04),(.79,-1.22,-1.66)]],scale*.33,holo)


def projections():
    g=Model()
    portrait(g,O,1.)
    g.obj("Vision",True)
    # The second projector rises out of a vent. Its shoulders spread wider
    # than the ramp, palms turned up on either side of the main jump.
    g=Model()
    portrait(g,v(0,0,45.),.661)
    body=[]
    for z,w,d,f in [(-7.,3.,3.,1.),(4.,6.,5.,1.),(11.,8.,5.46,1.),
                     (18.,9.26,6.,.4),(23.,12.4,7.,.1),(26.,13.4,7.4,0.),
                     (29.,13.61,6.95,0.),(31.,10.,5.61,.3),(33.,5.37,4.99,.61),(38.,4.8,4.2,.51)]:
        row=[]
        for i in range(40):
            a=tau*i/40
            x=w*sin(a)
            y=f-d*cos(a)
            if cos(a)>.0:
                y-=min(1.,cos(a)*3.)*math.exp(-((z-26.)*.22)**2)*math.exp(-((abs(x)-5.33)*.22)**2)
            row.append(v(x,y,z))
        body.append(row)
    g.rings(body,holo)
    for k in [-1,1]:
        g.cable([v(k*x,y,z) for x,y,z in [(8.,0.,27.4),(12.,.1,27.7),(15.3,.42,27.29),
                 (18.,.06,26.2),(21.,-.53,25.39),(23.61,-2.,24.67),(25.,-3.63,25.11),
                 (26.35,-5.43,26.84),(26.87,-7.4,29.03),(27.,-8.5,31.)]],
                [3.8,4.81,4.67,4.34,3.64,3.07,3.41,3.31,2.46,1.94],holo,20)
        g.ellipsoid(v(k*27.,-8.75,33.02),(3.,1.41,3.78),holo)
        for j in range(4):
            h=[3.09,4.,4.38,3.93][j]
            x=25.31+j*1.23
            g.cable([v(k*x,-9.,34.),v(k*(x+.21*j),-9.,35.27+h*.49),v(k*(x+.22*j),-9.78,35.27+h*.88),
                     v(k*(x+.13*j),-10.61,35.+h)],[.83,.72,.56,.27],holo)
        g.cable([v(k*25.5,-8.7,31.43),v(k*23.9,-9.41,32.46),v(k*22.75,-10.51,34.52),
                 v(k*22.63,-11.71,35.13)],[1.24,1.12,.88,.54],holo)
    g.obj("Colossus",True)


def iris():
    g=Model()
    for r,w,d,m in [(17.22,2.2,1.61,black),(16.6,1.89,1.94,steel),
                    (15.08,.41,2.04,silver),(17.96,.21,2.11,carbon),
                    (14.69,.22,2.06,cyan),(18.1,.081,2.15,cyan)]:
        g.hoop(O,X,Z,r,w,d,m,32)
    for j in range(32):
        angle=tau*(j+.5)/32
        a=X*cos(angle)+Z*sin(angle)
        b=X*-sin(angle)+Z*cos(angle)
        g.box(a*16.36,b*1.54,Y*2.08,a*.78,pearl if j%4 else steel)
        g.box(a*16.36,b*(.39 if j%4 else 1.17),Y*2.17,a*.26,cyan if j%4==0 else carbon)
        g.box(a*18.6,b*.51,Y*2.26,a*1.59,silver)
    g.obj("Throat")


def union(a,b,k):
    return np.maximum(a,b)+np.maximum(0.,k-np.abs(a-b))**2*(.25/k)


def basalt_mesh(name,xrange,yrange,zrange,field,finish,step=2.6,occlusion=None):
    """Dual grid. Each sign-changing cell has one shared vertex. The four
    cells around a cut edge form a quad. Branches join without hard seams."""
    shape=(xrange,yrange,zrange)
    axes=[np.arange(a,b,step,dtype=np.float32) for a,b in shape]
    x,y,z=np.ix_(*axes)
    sdf=field(x,y,z)
    # Oblique basalt joints, a gentler broad fold and small eroded facets.
    theta=x*.094+y*.033+z*.069
    part=y*.157-z*.061
    sdf+=np.sin(theta+np.sin(part)*1.13)*1.36
    sdf+=np.sin(y*.194+np.sin(x*.31)*.65+z*.35)*.89
    sdf+=np.cos(x*.345+np.sin(part)*.69-z*.15)*.71
    sdf+=np.cos(x*.107+y*.038-z*.56)*.49
    sdf+=np.random.default_rng(413).uniform(-.73,.73,sdf.shape).astype(np.float32)
    if name=="Bore":
        # Precisely bored through the noisy basalt instead of deforming
        # the lining itself. Keep the ledge between the stacked passages.
        lower=-48.+np.clip(y-155.,0.,27.)*.081
        upper=-8.68+.00196*(y-168.)**2
        core=16.95-np.hypot(x,np.minimum(abs(z-lower),abs(z-upper)))
        neck=np.minimum(core,np.minimum(y-148.,187.-y))
        sdf=union(sdf,neck,4.2)
    # Mask all cells lying wholly on one side of the zero surface.
    mask=sdf>0.
    near=np.zeros_like(mask,dtype=bool)
    edges=[]
    for i in range(3):
        q=np.nonzero(mask!=np.roll(mask,-1,i))
        use=(q[i]<len(axes[i])-2)
        j=(i+1)%3
        k=(i+2)%3
        for d in [j,k]:
            use&=(q[d]>0)&(q[d]<len(axes[d])-1)
        p=np.stack(q)[:,use]
        corners=[]
        for a,b in [(-1,-1),(0,-1),(0,0),(-1,0)]:
            indices=p.copy()
            indices[j]+=a
            indices[k]+=b
            near[tuple(indices)]=True
            corners.append(tuple(indices))
        edges.append((p,corners))
    count=near.sum()
    look=np.empty_like(mask,dtype=np.int32)
    look[near]=np.arange(count)
    hits=np.zeros((count,1))
    vertices=np.zeros((count,3))
    g=Model()
    for i,(p,corners) in enumerate(edges):
        point=tuple(p)
        end=p.copy()
        end[i]+=1
        t=sdf[point]/(sdf[point]-sdf[tuple(end)])
        pos=np.stack([axes[c][p[c]] for c in range(3)],axis=1)
        pos[:,i]+=t*step
        face=np.stack([look[a] for a in corners],axis=1)
        for group in face.T:
            vertices[group]+=pos
            hits[group]+=1
        reverse=mask[point]
        face[reverse]=face[reverse,::-1]
        g.faces+=face.tolist()
        g.slots+=[finish]*len(t)
    verts=vertices/hits
    g.vertices=verts.tolist()
    if occlusion is not None:g.ground_offsets=occlusion(sdf,axes,verts,step)
    g.obj(name,True)


def stone_halls():
    # Coordinates are lengths along the two main axes before conversion to
    # Godot. Entry and exit portals narrow to the width of the road. Side
    # bores clear both the low branch and the returning overhead carriageway.
    def first(x,y,z):
        top=np.interp(y,[84,119,150,175,206,254,293,319,347,371,406],
                        [34,20,11,14,32,55,70,58,27,10,9])
        base=np.interp(y,[99,161,205,238,270,294,317,348,369,407],
                         [-68,-69,-62,-55,-61,-66,-57,-35,-25,-26])
        width=np.interp(y,[80,147,172,226,268,306,330,370],
                          [17.7,17.7,20.,38.,48.,48.,39.,17.2])
        h=(top-base)*.5
        centre=top-h
        a=np.abs(x)/width
        b=np.abs(z-centre)/h
        main=(1.-(a**2.67+b**2.67)**(1./2.67))*np.minimum(h,width)
        # A pier separates the two stacked entry ways until the second jump.
        pier=np.minimum(11.04-np.abs(z+29.),(184.-y)*.39)
        main=-union(-main,pier,6.)
        f=np.interp(np.abs(x),[0,18,42,66,90,119,127],[48.5,47.,39.5,26.,14.,2.,0.])
        side=17.33-np.hypot(y-294.,np.abs(z)-f)
        air=union(main,side,9.)
        # Seat the twin entry sleeves cut by quarry.fit_sleeves in the
        # pier. The lip is milled after fracturing the rock (see below).
        roof=np.interp(y,[75,133,166,211,256,281,300,332,358,403],
                      [31,34,41,57,79,91,93,78,48,31])
        roof=roof+4.5*np.sin(y*.092+x*.069)+2.75*np.cos(y*.122-x*.056)
        width=79.+6.*np.sin(y*.066+z*.025)
        wall=((np.abs(x)/width)**3.6+(np.abs(y-257.)/145.)**5.3)**.263
        outside=(wall-1.)*83.
        cap=z-roof+.0031*x*x
        return union(union(outside,cap,13.),air,5.)

    def late(x,y,z):
        # x=0 on the jump line. The long detour (x up to 67 m) comes
        # through a side opening and winds round the back of the caldera.
        top=np.interp(y,[-95,-45,10,54,94,151,237,270,298,331],
                        [54,47,45,47,61,83,76,51,30,27])
        base=np.interp(y,[-90,3,44,114,250,302,330],[4,2,-1,-18,-21,-17,-15])
        width=np.interp(y,[-94,-30,2,43,86,116,158,228,255,301],
                        [19.,19.,23.,31.,35.,41.,51.,45.,28.,21.])
        centre=np.interp(y,[-95,4,50,91],[8.,8.,5.,0.])
        h=(top-base)*.5
        a=np.abs(x-centre)/width
        b=np.abs(z-top+h)/h
        tunnel=(1.-(a**2.4+b**2.4)**(1./2.4))*np.minimum(h,width)
        fork=19.1-np.hypot(y-98.-.9*(x-26.),z-22.)
        air=union(tunnel,np.minimum(fork,x-18.),10.)
        roof=np.interp(y,[-90,0,89,181,234,322],[58,74,96,116,91,54])
        roof=roof+5.*np.sin(y*.071+x*.119)+1.85*np.cos(y*.29-x*.076)
        left=81.+6.*np.sin(y*.094+z*.023)
        right=np.interp(y,[-78,0,100,147,190],[49.,66.,65.,48.,43.])+3.*np.sin(y*.12-z*.03)
        width=np.where(x<0.,left,right)
        wall=((np.abs(x)/width)**4.1+(np.abs(y-136.)/179.)**5.)**.242
        outer=(wall-1.)*67.
        cap=z-roof+.005*x*x
        return union(union(outer,cap,6.),air,5.)

    basalt_mesh("Bore",(-96,96),(92,425),(-121,111),first,granite)
    basalt_mesh("Sepulchre",(-100,84),(-64,341),(-108,136),late,ash,2.77)
    g=Model()
    # Flow gradient and width live on a grid rather than a single quad.
    for j in range(83):
        for i in range(26):
            g.vertices.append(v((i-12.5)*3.05,44.+j*3.,-5.67))
            if i and j:
                k=len(g.vertices)-1
                g.face([k-27,k-26,k,k-1],sun)
    g.obj("Crucible",True)


def excavate():
    projections()
    iris()
    stone_halls()
