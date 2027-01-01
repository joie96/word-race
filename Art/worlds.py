"""Miniature scenery library. Run with Blender 4.5 in background mode.

Units are metres, Z up, +Y track forward. One mesh per reusable assembly.
A single index in the first UV channel selects a finish in the game's PBR
shader. The meshes can therefore be instanced in a single draw per family.
"""
import bpy
import sys
import math
import random
from pathlib import Path
from math import sin, cos, pi, tau
from mathutils import Vector
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from circuits import Kit,X,Y,Z,material
O=Vector((0,0,0))
directory=BASE.parent/'Game/assets/Scenery'
directory.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(63248)
SURFACE=material('Model finish',(.5,.52,.56),.25,.4)
# Material indices shared with station.gdshader.
(steel,white,black,silver,bronze,gold,cyan,red,amber,led,leaf,green,rose,bark,granite,
 soil,ice,rock,window,sand,ochre,cobalt,pearl,lime,orange,ash,lightblue,teal,
 marble,amethyst,coral,jade,carbon,royal,timber,holo,foam,sun,canvas)=range(39)

def v(x=0,y=0,z=0): return Vector((x,y,z))
def az(a): return X*cos(a)+Y*sin(a)
def rotate2(a): return (az(a),az(a+pi/2))
def rand(a=0,b=1):return rng.uniform(a,b)

class Model(Kit):
    def obj(self,name,smooth=False):
        if not self.faces:return None
        if bpy.data.objects.get(name) is not None:
            raise ValueError(f"Scenery family {name} has already been defined")
        mesh=bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],self.faces)
        mesh.materials.append(SURFACE)
        mesh.update()
        uv=mesh.uv_layers.new(name='finish')
        coords=[0.]*(2*len(mesh.loops))
        for i,p in enumerate(mesh.polygons):
            slot=self.slots[i]
            p.use_smooth=smooth if isinstance(smooth,bool) else slot in smooth
            for j in p.loop_indices:
                if slot==39:
                    u,v=self.card_uv[mesh.loops[j].vertex_index]
                    coords[2*j]=u
                    coords[2*j+1]=v
                else:
                    coords[2*j]=float(slot)+.25
                    coords[2*j+1]=.5
        uv.data.foreach_set('uv',coords)
        if hasattr(self,'skin'): self.write_grain(mesh)
        self.write_fold(mesh)
        if hasattr(self, 'ground_offsets'):
            # Second UV pair is the pivot of each rock, shared by every
            # vertex in that piece. The shader seats it on the heightfield.
            anchor=mesh.uv_layers.new(name='ground')
            coords=[]
            for loop in mesh.loops:
                x,y=self.ground_offsets[loop.vertex_index]
                coords.extend((x,1.+y))
            anchor.data.foreach_set('uv',coords)
        ob=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(ob)
        print(name,len(self.vertices),'vertices',flush=True)
        return ob
    def write_fold(self,mesh):
        """Store a signed displacement and its level for each folded shoot.

        The export rotates from Blender Z-up to the game's Y-up. The
        author already rotated the displacement in leaflets.py. Encode
        zero at byte 128 so a still socket stays still after import.
        """
        if not hasattr(self,"fold"):return
        import numpy as np
        idx=np.fromiter(self.fold.keys(),dtype=np.int32)
        values=np.array(list(self.fold.values()),dtype=np.float32)
        scale=1.4
        assert np.isfinite(values).all() and np.abs(values[:,:3]).max()<scale
        out=np.full((len(mesh.vertices),4),128./255.,dtype=np.float32)
        out[:,3]=1.
        out[idx,:3]=(128.+values[:,:3]*(127./scale))/255.
        out[idx,3]=.25*(values[:,3]+.5)
        colors=mesh.color_attributes.new(name="unfold",type="FLOAT_COLOR",domain="POINT")
        colors.data.foreach_set("color",out.ravel())
        mesh.color_attributes.active_color=colors

    def write_grain(self,mesh):
        # UV2 follows the branch all the way to its tip. Unwrap the final
        # side across the seam without splitting the smoothed normals.
        tex=mesh.uv_layers.new(name='grain')
        coords=[]
        for poly in mesh.polygons:
            sheet=[self.skin.get(i,(0.,0.)) for i in poly.vertices]
            seam=any(len(uv)==3 and uv[0]>.64*uv[2] for uv in sheet)
            for uv in sheet:
                u=uv[2] if seam and len(uv)==3 and uv[0]==0. else uv[0]
                coords.extend((u,1.-uv[1]))
        tex.data.foreach_set('uv',coords)

    def block(self,p,size,m,a=0):
        self.box(Vector(p),az(a)*size[0]/2,az(a+pi/2)*size[1]/2,Z*size[2]/2,m)
    def tube(self,a,b,r,m,n=10):
        self.disc((a+b)*.5,(b-a).normalized(),r,(b-a).length,m,n)
    def ring(self,p,r,w,m,d=None,n=36):
        self.hoop(p,X,Y,r,w,d or w,m,n)
    def lathe(self,p,profile,m,n=32,phase=0):
        self.spin(p,X,Y,profile,m,n,True,phase)
    def ellipsoid(self,p,size,m,n=16,s=8):
        def row(a):
            return [p+Vector((size[0]*cos(a)*cos(i*tau/n),size[1]*cos(a)*sin(i*tau/n),size[2]*sin(a))) for i in range(n)]
        self.rings([row((j/s-.5)*pi*.9994) for j in range(s+1)],m)
    def plate(self,coords,m):
        # station.gdshader renders the back face too. A second coincident
        # polygon has the same vertex loop and is invalid for glTF export.
        k=len(self.vertices);self.vertices.extend(coords)
        self.face([k+i for i in range(len(coords))],m)
    def rounded(self,p,w,d,h,cut,m):
        loop=[(-w+cut,-d),(w-cut,-d),(w,-d+cut),(w,d-cut),(w-cut,d),(-w+cut,d),(-w,d-cut),(-w,-d+cut)]
        loft=[[-1,.985],[-.93,1],[.93,1],[1,.985]]
        self.rings([[p+v(x*r,y*r,h*z) for x,y in loop] for z,r in loft],m)
    def taper(self,p,levels,m):
        self.rings([[p+v(x*r,y*d,z) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]] for z,r,d in levels],m)
    def cable(self,pts,r,m,n=8):
        tangent=Z
        rows=[]
        for i,p in enumerate(pts):
            axis=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
            if abs(tangent.dot(axis))>.96: tangent=X if abs(axis.x)<.86 else Y
            side=tangent.cross(axis).normalized();tangent=axis.cross(side).normalized()
            rows.append([p+(side*cos(j*tau/n)+tangent*sin(j*tau/n))*(r[i] if isinstance(r,list) else r) for j in range(n)])
        self.rings(rows,m)
    def root(self,pts,r,m,n=8):
        if not hasattr(self,'skin'):self.skin={}
        start=len(self.vertices)
        self.cable(pts,r,m,n)
        radius=sorted(r)[len(r)//2]
        span=tau*max(.34,radius)
        length=0.
        for i,p in enumerate(pts):
            if i:length+=(p-pts[i-1]).length
            for j in range(n):
                self.skin[start+n*i+j]=(span*j/n,length,span)

    def star(self,p,normal,axis,n,r1,r2,m):
        tangent=normal.cross(axis)
        pts=[p+(axis*cos(t*pi/n)+tangent*sin(t*pi/n))*(r1 if t%2 else r2) for t in range(n*2)]
        for t in range(n*2):self.plate([p,pts[t],pts[(t+1)%(2*n)]],m)

def shared():
    g=Model()
    for b in (-1,1):
        p=X*b*13.4
        g.taper(p,[(-2.,1.62,2.1),(1.2,1.52,2.1),(3.,1.22,1.6),(9.,.79,1.21),(11.3,1.2,1.22)],steel)
        g.rounded(p+Z*1.29,1.6,2.21,.13,.26,orange)
        g.rounded(p+Z*1.52,1.51,2.12,.071,.26,led)
        g.block(p+v(0,-1.69,5.02),(1.35,.41,5.89),black)
        g.block(p+v(0,-1.91,5.02),(.24,.09,5.03),cyan)
        for side in (-1,1):
            g.beam(p+v(side*.5,-1.39,3.8),p+v(side*.91,-1.49,8.64),.106,silver)
        for j in range(5):g.block(p+v(.0,-1.91,3.1+j*.74),(.69,.12,.19),silver)
        g.beam(p+Z*5.7,X*10.4*b+Z*9.5,.57,steel,Y,1.07)
        g.beam(p+v(0,-1.25,6.42),X*10.4*b+v(0,-1.25,9.5),.16,led)
        p=X*b*9.46-Z*.68
        g.block(p,(8.,5.8,1.3),black)
        g.block(p+v(0,-2.91,0),(7.7,.1,.25),orange)
    g.rounded(Z*10.14,15.78,1.58,1.85,1.05,steel)
    g.rounded(Z*10.04,14.67,1.7,1.46,1.02,black)
    g.block(v(0,-1.736,10.05),(13.28,.051,2.69),holo)
    g.block(v(0,-1.71,11.52),(29.2,.43,.126),cyan)
    g.block(v(0,-1.71,8.53),(26.8,.43,.126),orange)
    for side in (-1,1):
        for i in range(8):
            for j in range(3):
                g.block(v((7.3+i*.69)*side,-1.75,9.5+j*.65),(.692,.09,.649),silver if (i+j)%2 else carbon)
        for j in range(5):
            g.block(v(side*(1.9+j*1.06),-.28,8.24),(.89,2.,.42),steel)
            g.disc(v(side*(1.9+j*1.06),-1.42,8.25),Y,.27,.39,red if j<3 else lime,16)
    for i in range(32):
        g.block(v(i*.91-14.1,0,12.02),(.26,2.1,.051),silver)
    g.obj("StartArch")
    g=Model()
    g.block(v(0,0,-1.56),(22.5,2.14,.91),black)
    g.block(v(0,0,-2.23),(19.9,1.66,.47),steel)
    for side in [-1,1]:
        g.block(v(10.47*side,0,-.96),(1.25,2.3,.57),silver)
        g.beam(v(7.5*side,0,-1.7),v(side*1.45,0,-6.37),.37,steel,Y,.71)
        g.beam(v(7.5*side,-.86,-1.7),v(side*1.45,-.86,-6.37),.078,cyan)
    g.rounded(v(0,0,-4),2.65,2.42,1.7,.74,steel)
    g.ring(Z*-5.48,2.44,.2,orange,.39,16)
    g.obj("Brace")
    g=Model()
    g.lathe(O,[(-1,2.93),(-.98,2.66),(-.68,1.66),(-.03,1.79),(0,2.3)],steel,12)
    for j in range(6):
        a,b=rotate2(j*tau/6.)
        g.box(a*1.71-Z*.38,a*.16,b*.18,Z*.36,silver)
    g.obj("Column")
    for s in (-1,1):
        g=Model()
        g.rounded(O,2.38,.22,2.74,.19,black)
        g.rounded(v(0,-.23,0),2.18,.076,2.51,.063,carbon)
        for i in (-1,1):
            p=v(0,0,2.68*i)
            g.block(p,(4.85,.56,.14),silver)
            g.block(p-Y*.312,(3.12,.06,.085),cyan)
            p=v(i*2.35,0,0)
            g.block(p,(.17,.54,5.43),steel)
            for k in (-1,1):
                g.disc(p+Z*k*2.44-Y*.33,Y,.058,.12,silver,8)
            # Louvred LED panel, left and right versions keep supports upright.
            g.beam(v(s*1.17,-.37,0),v(-s*1.04,-.37,2.11*i),.312,lime,Y,.049)
            g.block((i*1.06,.21,-.85),(.2,.35,3.8),steel)
            g.beam(v(.0,.54,-3.38),v(i*1.61,.39,-1.47),.136,silver)
        g.block((0,.39,-1.73),(.49,.53,5.6),steel)
        g.rounded(v(0,.37,-4.19),.83,.77,.24,.13,steel)
        g.block((0,.38,-3.53),(.55,.57,.27),orange)
        g.obj("Arrow" if s==1 else "ArrowLeft")
    import fixtures
    fixtures.lamps()
    g=Model()
    g.hoop(v(0,0,1.3),X,Z,14.2,.95,.88,steel,28)
    g.hoop(v(0,-.99,1.3),X,Z,13.69,.13,.12,led,28)
    for j in range(20):
        a=j*tau/20
        b,c=X*cos(a)+Z*sin(a),Z*cos(a)-X*sin(a)
        g.box(b*14.19+Z*1.3-Y*.91,b*.38,c*1.04,Y*.13,orange if j%2 else black)
    g.obj("Iris")

def laboratory():
    g=Model()
    g.rounded(O,59.,59.,59.,4.7,black)
    for k in range(4):
        a,b=rotate2(k*pi*.5)
        for i in range(-6,7):
            for j in range(-6,7):
                slot=rng.choice([silver,pearl,marble,marble,pearl])
                p=a*59+b*i*8.46+Z*j*8.67
                d=rand(.54,1.47)
                g.box(p,a*d,b*4.17,Z*4.27,slot)
                pattern=(i*17+j*31+k*23)%17
                if pattern<4:
                    x=p+a*d-Z*3+b*2.7
                    g.box(x,a*.14,b*.89,Z*.28,black)
                    g.box(x+a*.1,a*.061,b*.53,Z*.073,amber)
                elif pattern==6:
                    for m in range(7): g.box(p+a*d+Z*(m*.37-1.11),a*.06,b*2.9,Z*.112,steel)
                elif pattern==7:
                    g.box(p+a*d,a*.4,b*2.71,Z*2.8,steel)
                    g.box(p+a*(d+.42),a*.16,b*1.99,Z*1.94,pearl)
        for j in range(2):
            g.box(a*58.04+b*(55.5+j*1.38),a*1.21,b*.29,Z*58.,steel)
            g.box(a*59.32+b*(55.5+j*1.38),a*.1,b*.091,Z*58.,cyan)
        g.box(a*58.7+Z*58.5,a*.93,b*54.,Z*.62,steel)
        g.box(a*59.6+Z*58.5,a*.12,b*53.,Z*.1,amber)
    g.obj("Vault")
    g=Model()
    g.lathe(O,[(-122,26),(-58.,22.),(-14.,16.),(8.,14.),(28.,15.2),(32.,16.8)],marble,48)
    for i in range(36):
        a,b=rotate2(tau*i/36)
        g.beam(a*22.-Z*57.,a*15.-Z*7.,.28,steel)
        g.beam(a*15.1-Z*7.,a*14.+Z*11.,.18,silver)
        for j in range(3):
            g.box(a*(14.84+.09*j)+Z*(15.1+j*2.53),a*.45,b*1.295,Z*1.268,black if (i+j)%2 else white)
        if i%3==0:
            g.beam(a*15.82+Z*26.,a*16.5+Z*37.2,.079,steel)
    for z,r,w,m in [(31.8,17.4,.51,steel),(30.,16.6,.27,red),(28.,16.3,.52,steel),(24.,15.6,.22,bronze),(12.8,15.46,.21,steel),(11.3,15.,.26,led),(-27.,18.,.21,black)]:
        g.ring(Z*z,r,w,m,n=48)
    g.ring(Z*37.,16.45,.13,silver,n=48)
    g.disc(Z*32.1,Z,14.4,1.3,carbon,48)
    for j in range(3):
        p=az(j*tau/3.)*16.
        g.beam(p+Z*32.,p+Z*39.,.133,steel)
        g.disc(p+Z*39.,Z,.41,1.36,red,8)
    g.obj("Exchanger")
    g=Model()
    for i in range(4):
        x=(i-1.5)*5.5
        h=rand(22,51)
        p=X*x
        g.disc(p+Z*h/2,Z,2.51,h,steel,16)
        for j in range(5):g.ring(p+Z*(h*(j+.85)/5),2.52,.23,silver if j%2 else bronze,.62,16)
        g.disc(p+Z*h,Z,2.54,.47,amber,16)
        g.disc(p+Z*h*1.09,Z,.66,h*.19,black,8)
        g.disc(p+Z*h*1.19,Z,.71,.17,red,8)
        for j in range(2):
            g.tube(p+v(0,-2.61,h*.8-j*4.),p+v(0,-7.-j*2,h*.8-j*4.),.48,bronze)
            g.tube(p+v(0,-7.-j*2,h*.8-j*4.),p+v(0,-7.-j*2,0),.48,silver)
    g.rounded(Z*3,15,12,4,1.2,black)
    for i in range(4):
        g.block(v(0,-11.97,1.1+i*1.3),(25,.1,.11),amber)
    # Recessed deck plating and corrugated service doors on four sides.
    for side in (-1,1):
        for j in range(2):
            a=X*side if j else Y*side
            b=a.cross(Z)
            p=a*(15.03 if j else 12.03)
            g.box(p+Z*4.97,a*.26,b*11.98,Z*.476,steel)
            g.box(p+Z*4.77,a*.29,b*11.74,Z*.126,cyan)
            for k in range(-2,3):
                station=p+b*(4.44*k)
                g.box(station+Z*1.64,a*.407,b*.35,Z*2.649,steel)
                g.box(station+Z*3.1+a*.411,a*.052,b*.153,Z*.726,amber)
                if k==2:continue
                for l in range(4):
                    g.box(station+b*2.172+Z*(.417+.78*l),a*.129,b*1.616,Z*.241,carbon if l%2 else steel)
    g.obj("Petro")
    g=Model()
    for side in [-1,1]:
        g.block(v(side*16.,0,0),(1.6,4.7,46.),steel)
        g.block(v(side*15.11,-2.27,2.),(.39,.55,19.5),cyan)
        g.beam(v(side*15.4,0,9.),v(side*8.,0,18.),1.8,silver,Y,2.3)
    g.rounded(Z*19.,18.5,2.42,2.,1.24,pearl)
    for j in range(-8,9):
        g.block(v(j*2.,-2.49,19.),(1.7,.35,1.82),black)
        g.block(v(j*2.,-2.69,18.55),(1.31,.1,.24),amber if j%2 else cyan)
    g.obj("LabBridge")

def skyports():
    # A cantilevered sky terminal and an observation spire. The lit balconies
    # are separate, projecting floors rather than a texture on a cylinder.
    for model in range(3):
        g=Model()
        n=[16,12,24][model]
        if model==0:
            g.lathe(O,[(-120,10.),(-72,11.),(-67,15.),(-29,13.),(-21,16.),(19.,11.),(25.,9.)],window,n)
            for i in range(-10,5):
                h=i*8.
                r=15.4 if h<0 else 14.1
                g.lathe(O,[(h-1.,r),(h+.8,r+.72),(h+1.6,r+.48)],pearl,n)
                g.ring(Z*(h-.66),r+.7,.11,cyan if i%4==0 else silver,.23,n)
            for i in range(8):
                a=az(i*pi/4)
                g.beam(a*17.6-Z*64.,a*16.5+Z*34.,.89,pearl)
                g.beam(a*18.57-Z*64.,a*17.48+Z*12.,.132,amber)
            g.lathe(O,[(30,18),(33,19),(38,14),(39,10),(41,8),(42,3)],pearl,n*2)
            # Pressure sill, LED maintenance strip and dark rooftop intake.
            g.lathe(O,[(23.,11.1),(26.,12.4),(30.8,13.4)],window,n*2)
            for z,r,w,b,c in [(30.13,18.3,.426,.47,steel),(30.85,18.71,.283,.113,cyan),
                    (31.77,18.86,.19,.085,carbon),(33.7,18.74,.34,.23,silver),
                    (37.9,14.4,.34,.18,steel),(39.1,10.72,.38,.175,amber),(42.17,3.8,.26,.31,carbon)]:
                g.ring(Z*z,r,w,c,b,48)
            for i in range(16):
                a,b=rotate2((i+.5)*tau/16)
                g.beam(a*18.77+Z*33.54,a*14.052+Z*38.29,.129,steel,Z,.067)
                g.box(a*17.9+Z*30.18,a*.54,b*.83,Z*.56,black)
                g.box(a*18.43+Z*30.06,a*.092,b*.627,Z*.19,led if i%2 else amber)
                # Recessed windows above the top deck.
                g.beam(a*10.74+Z*22.28,a*13.36+Z*30.28,.134,silver,Z,.262)
            for j in range(8):
                a,b=rotate2(j*pi/4.)
                g.beam(a*17.92-Z*64.,a*16.99+Z*29.,.35,steel,Z,.632)
                g.beam(a*18.58-Z*64.,a*17.61+Z*29.,.074,cyan,Z,.11)
                for k in range(-3,4):
                    p=a*(17.59-.134*k)+Z*(k*8.+1.2)
                    g.box(p,a*.958,b*1.31,Z*.54,carbon)
                    g.box(p+a*.981,a*.08,b*.847,Z*.221,amber if k==1 else silver)

        elif model==1:
            import terminal
            terminal.build()
            continue
        else:
            g.lathe(O,[(-111,7),(-19,12.),(20,14.),(31,9.),(38,7.)],window,n)
            for i in range(12):
                a=az(i*pi/6.)
                g.beam(a*8.-Z*88.,a*14.+Z*18.,.65,teal)
                g.beam(a*14.+Z*18.,a*7.+Z*38.,.65,silver)
            for i in range(15):
                h=i*7.-72.
                g.ring(Z*h,10.6+.053*(h+72.) if h<16. else 14.1,.42,gold,.17,n)
            g.ellipsoid(Z*41.,(8.,8.,8.),teal,20,10)
            g.ring(Z*41.,8.2,.25,cyan,.19,24)
        g.disc(Z*45.,Z,.4,27.,silver,10)
        g.disc(Z*58.,Z,.43,1.03,red,10)
        g.obj(["Arcology","Terminal","Citadel"][model])
    g=Model()
    g.hoop(O,X,Z,13.3,1.36,3.8,white,48)
    g.hoop(-Y*3.83,X,Z,13.65,.116,.14,cyan,48)
    g.hoop(-Y*3.84,X,Z,12.12,.117,.17,black,48)
    g.hoop(Y*3.78,X,Z,13.85,.32,.52,orange,48)
    g.disc(O,Y,2.1,5.6,steel,28)
    for i in range(5):
        d=X*cos(i*tau/5)+Z*sin(i*tau/5)
        g.beam(d*1.6+Y*2.35,d*12.+Y*2.35,.38,steel,Y,1.11)
    g.obj("Vent")
    g=Model()
    for i in range(16):
        a=i*tau/16
        points=[]
        for j in range(7):
            t=j/6.
            d=X*cos(a+t*.38)+Z*sin(a+t*.38)
            u=Y.cross(d)
            p=d*(1.9+t*9.68)-Y*.78
            w=.45+1.24*t
            points.append([p-u*w-Y*.45,p+u*w+Y*.24,p+u*w+Y*.49,p-u*w-Y*.26])
        g.rings(points,steel if i%4 else silver)
    g.lathe(O,[(-1,1.5),(1,1.5)],silver)
    g.disc(-Y*1.1,Y,2.51,2.6,white,24)
    g.disc(-Y*2.5,Y,1.41,.7,cyan,20)
    g.obj("Blades")
    g=Model()
    g.ellipsoid(O,(2.3,11,1.5),white,20,8)
    g.ellipsoid(Y*3.2+Z*.83,(1.93,6,1.12),window,20,8)
    for side in (-1,1):
        g.beam(v(1.*side,2.,0),v(11.*side,-3.,0),.34,white,Z,2.)
        g.beam(v(1.*side,-3.,0),v(3.2*side,-9.,4.),.54,white,Z,1.8)
        g.disc(v(7*side,-2,-.68),Y,1.6,6.,steel,16)
        g.disc(v(7*side,-5.1,-.68),Y,1.26,.4,cyan,16)
        g.block(v(11.*side,-3.4,.15),(.39,2.3,.65),red)
    g.obj("Shuttle")
    g=Model()
    g.lathe(O,[(-1,4.),(1,6.),(8,3.),(23,2.2)],pearl)
    g.disc(Z*24,Z,4.,5.,steel)
    p=Z*27.
    a=X;b=unitv(v(0,.62,.7846));normal=a.cross(b).normalized()
    g.spin(p,a,b,[(0,.2),(1,7),(4.5,14),(9,20)],window,36)
    for i in range(24):
        d=a*cos(i*tau/24)+b*sin(i*tau/24)
        g.tube(p+d*7.+normal*1.18,p+d*20.+normal*9.,.17,silver,6)
        if i%6==0:g.tube(p+d*19.7+normal*9.,p+normal*19.,.17,silver,7)
    for j in range(4):
        g.hoop(p+normal*(1.+j*2.72),a,b,7.+j*4.29,.21,.23,cyan if j%2 else silver,36)
    g.disc(p+normal*14.,normal,1.,9.,carbon,20)
    g.disc(p+normal*19.,normal,.87,1.12,amber,16)
    g.obj("Dish")
    g=Model()
    g.disc(O,Y,4.4,22.,pearl,24)
    for j in (-1,1):
        g.hoop(Y*j*7.,X,Z,4.3,.5,2.,bronze,24)
        g.disc(X*j*21.,X,.93,34.,steel,8)
        for i in range(5):
            p=X*j*(8.+i*7.6)
            g.box(p,X*3.7,Y*7.4,Z*.35,silver)
            for k in range(6):
                g.box(p+Y*(k*2.36-5.91),X*3.51,Y*1.11,Z*.381,cobalt)
    g.disc(-Y*11.3,Y,3.6,.68,cyan,20)
    g.obj("Orbiter")
    g=Model()
    g.hoop(O,Y,Z,36.,2.8,4.25,silver,64)
    g.hoop(O,Y,Z,32.8,.4,3.4,cyan,64)
    for j in range(10):
        d=Y*cos(tau*j/10)+Z*sin(tau*j/10)
        u=X.cross(d)
        g.beam(O,d*38.,.74,white)
        g.box(d*37.,d*5.,X*6.,u*8.,pearl)
        g.box(d*42.1,d*.4,X*5.,u*6.,window)
        g.box(d*42.6,d*.46,X*.27,u*4.,cyan)
    g.disc(O,X,11.,24.,silver)
    g.disc(O,X,9.3,26.,window)
    g.disc(O,X,6.,27.,cyan)
    g.obj("Halo")

def unitv(a):return a.normalized()

def desert():
    g=Model()
    # The outer corners span the far side of the dune. Keep the footing
    # inside the original overhang, below the lowest of the two grounds.
    g.taper(O,[(-108.,71.85,71.85),(.17,71.85,71.85)],sand)
    for i in range(14):
        z=i*4.8
        w=72.-i*4.93
        g.taper(O,[(z,w,w),(z+4.91,w-3.75,w-3.75)],sand if i%4!=3 else ochre)
        g.block(v(0,0,z+.19),(w*2+.24,w*2+.24,.38),bronze if i%3==0 else ochre)
    g.taper(O,[(67.,7.6,7.6),(77.,.05,.05)],gold)
    for k in range(4):
        a,b=rotate2(k*pi*.5)
        for j in range(15):
            h=j*4.43
            g.box(a*(72.7-h)+Z*(h+1.41),a*.92,b*3.47,Z*1.61,ochre)
            g.box(a*(73.7-h)+Z*(h+1.41),a*.22,b*.61,Z*1.61,cyan)
    g.obj("Pyramid")
    g=Model()
    g.taper(O,[(-12.,4.47,4.47),(-1.04,4.47,4.47),(-1,4.7,4.7),(1,4.7,4.7),
               (1.6,4.3,4.3),(3.6,3.8,3.8)],ochre)
    g.taper(O,[(3.,3.2,3.2),(40.,1.9,1.9)],sand)
    g.taper(O,[(40.,2.,2.),(45.2,.03,.03)],gold)
    for i in range(4):
        a,b=rotate2(i*pi*.5)
        for j in range(10):
            p=a*(3.28-j*.118)+Z*(5.2+j*3.44)
            g.box(p,a*.19,b*.99,Z*1.47,cobalt)
            g.box(p+a*.22,a*.07,b*.14,Z*1.12,gold)
            for k in range(3):g.box(p+a*.24+Z*(.67-k*.63),a*.086,b*(.22+.56*((j+k)%3)*.5),Z*.08,gold)
    g.obj("Obelisk")
    import gilding
    gilding.rebuild()
    import solstice
    solstice.build()
    import eye
    eye.build()
    g=Model()
    for side in [-1,1]:
        p=X*side*23.
        g.taper(p,[(-14.,10.,8.),(26.,7.9,5.2)],sand)
        for j in range(3):
            g.block(p+Z*(21.+j*2.76),(17.2,12.6,1.4),cobalt if j==1 else gold)
        g.lathe(p,[(26.,4.),(30.,4.),(33.,2.),(40.,.06)],gold,4,pi*.25)
        for j in range(4):
            q=p+v(-4.5+j*3.1,-7.,9.)
            g.box(q,X*.66,Y*.67,Z*7.7,ochre)
    g.rounded(Z*18.5,21.,4.51,3.85,1.6,ochre)
    for j in range(9):g.block(v(-12.+j*3,-4.7,18.5),(2.76,1.,5.),cobalt)
    g.disc(v(0,-5.,18.5),Y,4.28,.97,gold,32)
    g.disc(v(0,-5.65,18.5),Y,3.45,.38,amber,32)
    g.obj("SunGate")

def mountain():
    g=Model()
    for side in [-1,1]:
        p=X*side*15.3
        g.taper(p,[(-27.,2.5,2.9),(-2.,3.2,3.6),(3.4,2.,2.6),(12.,1.4,1.6),(19.,2.2,2.)],marble)
        g.block(p+Z*7.,(4.,4.8,1.7),black)
        g.block(p+Z*13.,(4.5,5.,.66),amber)
        for i in range(4):
            g.block(p+Z*(4+i*1.86),(4.21,5.,.21),bronze)
    g.beam(v(-18.,0,16.),v(18.,0,16.),.76,timber,Y,1.2)
    for j in range(2):
        path=[v(x,0,20.+.0063*x*x+j*.73) for x in range(-23,25,2)]
        for p,q in zip(path,path[1:]): g.beam(p,q,.52,black if j else orange,Y,2.23)
    g.block(v(0,-.8,18.),(3.3,1.81,5.62),black)
    g.disc(v(0,-1.91,18.),Y,1.46,.57,amber,18)
    g.obj("Torii")
    g=Model()
    for i in range(5):
        h=i*8.
        r=17.-i*1.95
        g.block(v(0,0,h+3.),(r*1.46,r*1.46,6.),timber)
        for j in range(4):
            a,b=rotate2(pi*j/2)
            for k in range(-2,3):
                p=a*r*.74+b*k*r*.27+Z*(3.+h)
                g.box(p,a*.13,b*.102*r,Z*1.8,amber)
                g.box(p+a*.26,a*.16,b*.115*r,Z*.11,bronze)
        g.taper(O,[(h+5.9,r,r),(h+6.61,r,r),(h+9.84,r*.42,r*.42)],black)
        for j in range(4):
            a,b=rotate2(j*pi/2.)
            g.beam((a+b)*r*.44+Z*(h+9.71),(a+b)*r+Z*(h+6.32),.47,bronze)
            g.beam((a+b)*r+Z*(h+6.32),(a+b)*r*1.12+Z*(h+8.07),.36,bronze)
    g.lathe(O,[(41.,2.6),(44.,1.),(46.,2.),(47.,1.),(52.,.09)],gold,12)
    g.obj("Temple")
    g=Model()
    g.lathe(O,[(0.,32.),(21.,26.),(47.,11.),(58.,9.)],rock,15)
    g.lathe(O,[(56.,9.2),(60.,10.),(63.,7.)],ash,15)
    for j in range(12):
        a=az(j*tau/12)
        g.cable([a*rand(5.,9.)+Z*62.,a*12.+Z*48.,a*21.+Z*32.,a*29.+Z*18.,a*34.+Z*3.],rand(.26,.64),sun,6)
    g.obj("Vulcan")

def foliage():
    def frond(g,p,angle,span,rise,fall,width,m,divisions):
        a,b=rotate2(angle)
        left=[];right=[];mid=[]
        for i in range(divisions+1):
            t=i/divisions
            q=p+a*(t*span)+Z*(rise*t*(2.-t)-fall*t*t)+b*sin(pi*t)*.31
            w=width*pow(max(0.,sin(pi*t)),.61)
            w*=.84 if (i%2 and divisions>9) else 1.
            left.append(q-b*w+Z*w*.18)
            mid.append(q+Z*.13*w)
            right.append(q+b*w+Z*.06*w)
        for i in range(divisions):
            g.plate([left[i],left[i+1],mid[i+1],mid[i]],m)
            g.plate([mid[i],mid[i+1],right[i+1],right[i]],green if m==leaf else m)
    g=Model()
    g.rounded(Z*8.,8.,8.,10.,2.,granite)
    g.rounded(Z*19.,10.,10.,2.6,1.6,ochre)
    g.rounded(Z*22.,7.6,7.6,1.9,1.5,rock)
    for side in (-1,1):
        g.rounded(v(3.6*side,-8.,11.),2.9,1.,2.6,.69,black)
        g.disc(v(3.6*side,-9.41,11.),Y,1.73,.9,teal,14)
        g.disc(v(3.6*side,-9.89,11.),Y,1.23,.22,lime,14)
        g.beam(v(.5*side,-8.6,13.),v(7.4*side,-8.6,16.),.91,granite)
        g.block(v(8.7*side,0.,10.),(2.1,7.8,9.3),gold)
    g.rounded(v(0,-8.5,8.),1.56,1.84,4.1,.4,rock)
    g.block(v(0,-8.5,2.),(13.,2.9,2.5),black)
    for j in range(6):g.block(v(j*2.-5.,-10.,2.),(1.4,.51,1.7),pearl)
    for j in range(7):frond(g,Z*23.5,j*2.44,9.,6.,4.3,1.67,green,7)
    g.obj("Idol")
    g=Model()
    for i in range(3):
        a,b=rotate2(tau*i/3.)
        p=a*5.7
        g.cable([p,p*1.6+Z*19.,p*.64+Z*29.],[2.5,1.8,1.3],rock,6)
        g.disc(p*.64+Z*29.,Z,3.1,1.6,amethyst,12)
    g.lathe(O,[(28.,5.4),(33.,9.),(41.,10.4),(46.,7.8)],marble,8)
    g.ring(Z*42.,10.6,.6,amethyst,1.,8)
    g.ellipsoid(Z*45.,(8.5,8.5,6.),jade,16,6)
    g.obj("Totem")

def sea():
    g=Model()
    g.lathe(O,[(0.,20.),(6.,16.),(8.,11.),(18.,10.),(20.,18.)],pearl,24)
    g.lathe(O,[(19.,19.),(29.,16.),(31.,14.)],window,24)
    g.ellipsoid(Z*30.,(15.,15.,11.),teal,24,10)
    for i in range(12):
        a=az(i*pi/6.)
        g.beam(a*18.+Z*19.,a*15.+Z*31.,.61,bronze)
        g.cable([a*16.+Z*8.,a*21.+Z*17.,a*21.+Z*25.],1.2,steel,8)
        g.ellipsoid(a*21.+Z*25.,(1.1,1.1,1.8),cyan,10,5)
    for h,r in [(8.,15.),(19.,19.),(30.,16.),(32.,15.),(37.,12.)]:
        g.ring(Z*h,r,.33,bronze if h<30 else cyan,.38)
    g.obj("Research")
    g=Model()
    for j in range(6):
        a,b=rotate2(j*2.39)
        p=a*rand(.7,4.62)
        h=rand(7,22.)
        g.cable([p,a*2.1+Z*h*.25,a*1.3+Z*h*.61,p+Z*h],[.37,.43,.23,.09],teal,5)
        for i in range(6):
            q=p*.62+Z*h*(i+1)/7
            g.ellipsoid(q,(1.,.92,1.7),coral if j%2 else teal,6,3)
    g.obj("Reef")
    g=Model()
    g.ellipsoid(O,(4.1,12.,3.84),gold,24,10)
    g.ellipsoid(v(0,6.,1.),(3.74,5.83,3.73),window,20,8)
    for j in [-1,1]:
        g.block(v(5.4*j,-4.,0.),(5.5,6.6,.56),bronze)
        g.disc(v(7.5*j,-5.,0.),Y,2.16,7.3,steel,16)
        g.disc(v(7.5*j,-8.7,0.),Y,1.72,.21,cyan,16)
        for k in range(4):g.disc(v(4.*j,-4.+k*2.6,.2),X,1.,.84,lightblue,12)
    g.block(v(0,-7.,3.73),(3.,3.43,5.2),steel)
    g.disc(v(0,-7.,7.),Z,.42,3.,gold,10)
    g.obj("Nautilus")
    g=Model()
    for i in range(21):
        p=v(rand(-9.,9.),rand(-9.,9.),rand(-4.,4.))
        g.ellipsoid(p,(.21,1.,.46),silver if i%3 else amber,7,3)
        g.plate([p-Y*.74,p-Y*1.35+Z*.48,p-Y*1.35-Z*.48],teal)
    g.obj("Shoal")

def industry():
    g=Model()
    # A tapered rock cutter. The teeth sweep along three interleaved flights,
    # with a relief angle behind each carbide tip and an exposed chip slot.
    def rim(y):return 10.77*max(.001,(12.23-y)/25.67)**.792
    body=[(-19.42,6.14),(-17.7,10.06),(-14.97,11.23)]
    body.extend((y,max(.116,rim(y)-.24)) for y in (-13.65,-9.,-4.,1.,5.,8.,10.,11.3,12.25))
    g.spin(O,X,-Z,body,steel,36)
    for j in range(10):
        y=-13.21+j*2.52
        r=rim(y)
        g.spin(O,X,-Z,[(y-.96,r+.1),(y-.38,r+.2),(y+.41,r-.24),(y+1.09,r-.55)],steel,32)
    for k in range(3):
        loops=[]
        for i in range(96):
            t=i/95.
            a=t*3.1*pi+k*tau/3.
            u=X*cos(a)+Z*sin(a)
            y=-13.29+t*24.96
            r=rim(y)
            p=Y*y
            loops.append([p+u*(r-.48),p+u*(r+.46),p+u*(r+.48)-Y*.66,p-Y*.76+u*(r-.46)])
        g.rings(loops,silver)
    for j in range(10):
        y=-12.77+j*2.49
        r=rim(y)
        n=max(6,int(r*2.58))
        for i in range(n):
            angle=tau*(i/n+.021*j)
            tip=X*cos(angle)+Z*sin(angle)
            side=X*sin(angle)-Z*cos(angle)
            t=(tip+side*.272+Y*.341).normalized()
            a=(side-tip*.272).normalized()
            b=t.cross(a)
            p=Y*y+tip*(r+.26)
            g.box(p,t*.615,a*.963,b*.842,black)
            g.box(p+t*.488,t*.357,a*.969,b*.792,silver)
            g.box(p+t*.866,t*.143,a*.722,b*.596,white if (i+j)%3 else silver)
    g.disc(Y*11.37,Y,1.01,2.77,silver,20)
    g.disc(Y*12.67,Y,.73,1.02,black,16)
    g.disc(-Y*15.19,Y,12.41,3.54,black,56)
    g.hoop(-Y*13.39,X,Z,11.86,.493,.26,silver,48)
    g.hoop(-Y*16.93,X,Z,11.43,.67,.39,amber,48)
    g.hoop(-Y*17.84,X,Z,10.18,.79,1.18,steel,48)
    for j in range(32):
        def p(a,y):
            return (X*cos(a)+Z*sin(a))*12.49+Y*y
        a=j*tau/32
        g.plate([p(a,-16.72),p(a+.093,-16.72),p(a+.178,-13.75),p(a+.085,-13.75)],gold)
        g.disc(p(a,-13.56)*.895,Y,.279,.86,black,6)
    g.obj("Auger")
    g=Model()
    g.rounded(O,7.7,7.7,6.4,1.42,orange)
    g.rounded(Z*1.5,7.89,7.89,3.54,1.6,window)
    g.rounded(Z*6.4,8.35,8.35,.46,1.51,silver)
    for j in range(4):
        a,b=rotate2(j*pi/2.)
        g.box(a*8.01-Z*3.27,a*.25,b*6.,Z*.25,cyan)
        g.beam(a*6.1+Z*6.,Z*13.,.37,steel)
        g.box(a*7.69,a*.49,b*.29,Z*6.,silver)
    g.rounded(-Z*6.36,8.07,8.07,.49,1.18,steel)
    g.rounded(-Z*5.29,7.95,7.95,.36,1.49,white)
    for j in range(4):
        a,b=rotate2(j*pi/2.)
        for m in (-1,1):
            g.box(a*7.89+b*m*5.94+Z*1.53,a*.267,b*.237,Z*4.12,steel)
            g.box(a*8.01+b*m*3.07+Z*1.35,a*.076,b*.096,Z*3.38,black)
            g.box(a*7.79+b*m*6.1-Z*4.04,a*.112,b*.346,Z*.63,amber)
        for k in range(4):
            g.box(a*7.75+b*(k*2.65-4.)-Z*4.21,a*.081,b*.66,Z*.09,black)
    g.block((0,0,13.),(1.63,3.47,1.26),black)
    g.disc(Z*13.+Y*.76,X,.73,1.89,silver,12)
    g.disc(Z*13.-Y*.76,X,.73,1.89,silver,12)
    g.obj("Lift")
    g=Model()
    g.disc(O,Y,12.,1.16,silver,40)
    g.disc(O,Y,3.4,1.92,steel)
    g.hoop(O,X,Z,5.4,.48,.84,orange)
    for j in range(26):
        u=X*cos(j*tau/26)+Z*sin(j*tau/26)
        b=u.cross(Y)
        p=u*12.
        g.rings([[p+Y*h-b*1.4,p+Y*h+b*1.02,p+Y*h+b*1.62+u*2.7] for h in [-.48,.48]],steel)
        g.box(u*9.3,Y*.67,b*.3,u*1.5,black)
    g.obj("Blade")
    g=Model()
    for j in range(4):
        p=v(j*3.-4.5,0,0.)
        g.disc(p,Y,1.52,25.,bark,12)
        g.disc(p,Y,1.37,25.24,timber,12)
        for i in range(3):
            g.hoop(p,X,Z,i*.42+.25,.055,12.68,ochre,12)
    g.obj("Timber")
    g=Model()
    g.ellipsoid(O,(20.,20.,19.),window,24,12)
    for i in range(7):
        a=az(i*pi/7.)
        g.hoop(O,a,Z,20.,.35,.67,white,36)
    for j in range(-2,3):
        h=6.*j
        g.ring(Z*h,math.sqrt(404-h*h),.27,cyan if j==1 else silver,.51)
    g.obj("Dome")

def export():
    sys.modules["worlds"]=sys.modules[__name__]
    from geology import quarry
    from orbit import orbit
    shared()
    quarry()
    orbit()
    import relays
    relays.build()
    laboratory()
    skyports()
    desert()
    mountain()
    foliage()
    sea()
    industry()
    # Extension modules share the very same Blender scene and material table.
    from polar import polar
    polar()
    import boring
    boring.build()
    import observatory
    observatory.build()
    import mill,wayfinding
    mill.build()
    wayfinding.build()
    import skyline
    skyline.build()
    from maritime import shipyard
    shipyard()
    from canopy import forest
    forest()
    import rainforest
    rainforest.build()
    from volcanic import rivers
    rivers()
    from undercroft import excavate
    excavate()
    import kiln
    kiln.build()
    from displays import boards
    boards()
    from necropolis import dwellings
    dwellings()
    import tidals
    tidals.build()
    import breakwater
    breakwater.build()
    import harbour
    harbour.build()
    import cubic
    cubic.build()
    import smelter
    smelter.build()
    import caldera
    caldera.build()
    import verdant
    verdant.build()
    import arboretum
    arboretum.build()
    import telemetry
    telemetry.repeaters()
    bpy.context.scene.unit_settings.system='METRIC'
    source=BASE/'Environment'/'Worlds.blend'
    source.parent.mkdir(parents=True,exist_ok=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
    result=bpy.ops.export_scene.gltf(filepath=str(directory/'Worlds.glb'),export_format='GLB',export_apply=True,export_yup=True,export_vertex_color='ACTIVE',use_visible=True,export_cameras=False,export_lights=False)
    assert 'FINISHED' in result

if __name__=='__main__':export()
