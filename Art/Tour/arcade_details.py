"""Visible equipment in the different environments along a route.

Work in the local bay of a building, not at a fixed distance from the
centre of the race. A widening fork moves its outer walls and any equipment
with it. The basic fitting and the close-up parts are batched separately
into the building skin. No additional draw per blade, gear or cable car.
"""
import numpy as np
from plan import UP,unit
from arcade_architecture import IRON, PLATE, PAINT, TRIM, LAMP, WINDOW, VENT, CARVING

# Additional finishes in arcade.gdshader
INDICATOR,ENAMEL,HOT,QUARTZ=range(15,19)
TURN=2.*np.pi


def lathe(mesh,centre,normal,x,profile,coat,n=24,level=0,tone=1.,start=0.,span=TURN):
    """Turning with bevelled profile (radius, offset along normal).
    The U coordinate goes around the perimeter, even for an open arc.
    """
    t=np.linspace(start,start+span,n+1)
    y=np.cross(normal,x)
    v=np.outer(np.cos(t),x)+np.outer(np.sin(t),y)
    radius,z=np.array(profile).T
    grid=centre+np.outer(z,normal)[:,None]+radius[:,None,None]*v[None]
    u=t/TURN if coat in (INDICATOR,HOT) else t*radius.mean()
    w=np.r_[0.,np.hypot(np.diff(radius),np.diff(z)).cumsum()]
    mesh.strip(grid,coat,tone,level,uv=np.stack(np.meshgrid(u,w),axis=-1))


def hoop(mesh,p,n,v,r,thick,depth,coat,level=0,count=28):
    a,b=r-thick,r
    d=depth*.5
    k=min(thick*.19,d*.45,.09)
    profile=[(a,-d+k),(a,d-k),(a+k,d),(b-k,d),(b,d-k),(b,-d+k),(b-k,-d),(a+k,-d),(a,-d+k)]
    lathe(mesh,p,n,v,profile,coat,count,level)


def boss(mesh,p,n,v,r,h,coat,count=16,level=0):
    lathe(mesh,p,n,v,[(r*.88,-h*.5),(r,-h*.36),(r,h*.29),
                       (r*.85,h*.5),(0.,h*.5)],coat,count,level)


def rotor(mesh,p,n,x,r,mode):
    """A turbine, pressure hatch or mill wheel, viewed along its axis."""
    y=np.cross(n,x)
    fan=mode=='fan'
    valve=mode=='hatch'
    gear=mode=='mill'
    outer=TRIM if valve else PLATE
    # Solid nacelle that goes all the way back into the structure.
    lathe(mesh,p,n,x,[(.86*r,-2.36),(r,-1.27),(.99*r,-.41),
                       (.94*r,-.18),(.77*r,-.24),(.64*r,-1.14),(0.,-1.14)],IRON,32)
    hoop(mesh,p,n,x,r,.108*r,.54,outer)
    hoop(mesh,p+n*.22,n,x,r*.913,r*.042,.19,PAINT)
    if not fan:
        boss(mesh,p-n*.66,n,x,.76*r,.5,VENT if gear else PLATE,24)
    if fan or gear:
        seq=len(mesh.motion)
        rate=(2.81+.14*(seq%5)) if fan else (.65+.061*(seq%4))
        mesh.drive(mode,p,n,rate if seq%2 else -rate)
    if gear:
        hoop(mesh,p+n*.3,n,x,.746*r,.19*r,.8,IRON,count=24 if r<3. else 36)
        hoop(mesh,p+n*.68,n,x,.697*r,.076*r,.17,TRIM,1,24)
    if valve:
        hoop(mesh,p+n*.54,n,x,r*.53,r*.094,.44,PAINT)
        hoop(mesh,p+n*.04,n,x,r*.78,r*.13,.54,IRON,1)
    count=13 if fan else 6 if valve else 8
    for j in range(count):
        a=j*TURN/count
        d=np.cos(a)*x+np.sin(a)*y
        u=np.cross(n,d)
        if fan:
            # Rounded, twisted vanes. The leading tips sink into the casing.
            along=np.linspace(.13,.84,7)[:,None]
            depth=np.linspace(-.5,.5,5)[None,:]
            bend=a+.64*along+depth*(.41-.19*along)
            v=np.cos(bend)[:,:,None]*x+np.sin(bend)[:,:,None]*y
            z=(.02-.27*along)+depth*(.25-.12*along)+.029*np.sin(depth*3.+1.)
            arr=p+r*(v*along[:,:,None]+z[:,:,None]*n)
            mesh.strip(arr,TRIM,.94)
        else:
            c=p+n*(.51 if valve else .27)
            mesh.bar(c,c+d*r*(.51 if valve else .63),.146*r,.31 if valve else .51,
                     PAINT if valve else TRIM,n)
            bolt=c+d*r*.836+n*.035
            boss(mesh,bolt,n,x,r*.047,.23,TRIM,8,1)
        if gear:
            for i in [0.,1.]:
                da=a+i*np.pi/8.
                dir2=x*np.cos(da)+y*np.sin(da)
                start=p+n*.41
                mesh.bar(start+dir2*r*.69,start+dir2*r*.814,r*.136,.64,IRON,n,1.,1)
    boss(mesh,p+n*.24,n,x,.226*r,1.14,TRIM if not valve else IRON)
    boss(mesh,p+n*.85,n,x,.142*r,.28,PAINT,12)
    if fan:
        boss(mesh,p+n*1.04,n,x,.072*r,.19,LAMP,12,1)
    mesh.stop()
    for i in range(3 if gear else 4):
        angle=i*TURN/(3 if gear else 4)
        lathe(mesh,p,n,x,[(r*.928,.3),(r*.972,.3)],
              HOT if gear else INDICATOR,10,0,1.,angle,.93 if gear else .85)


def sun(mesh,centre,out,x,maize=False):
    """Carved solar symbol with inlaid centre. The two cultures use
    different surrounds, lengths and colours of feathers.
    """
    y=np.cross(out,x)
    c=centre+out*.05
    boss(mesh,c,out,x,2.54,.99,IRON if not maize else CARVING,8 if maize else 28)
    hoop(mesh,c+out*.46,out,x,2.48,.46,.54,TRIM,0,8 if maize else 28)
    hoop(mesh,c+out*.76,out,x,2.27,.086,.14,LAMP,1,8 if maize else 28)
    lathe(mesh,c,out,x,[(1.94,.39),(1.72,.8),(1.52,1.12),(.85,1.42),(0.,1.51)],
          QUARTZ if maize else PAINT,8 if maize else 24)
    for side in (-1,1):
        for slot in range(7):
            a=side*(2.45+1.53*slot)
            v=centre+x*a+UP*(.34+slot*.068)
            tip=v+x*side*(.8+slot*.02)+UP*(-2.6+.289*slot)
            mesh.bar(v,tip,1.28,.47,TRIM if slot%2==0 else PAINT,out,1.,1)
            mesh.bar(v+out*.26,(v+tip)*.5+out*.26,.54,.11,CARVING,out,1.,1)
        inner=c+x*side*1.86+UP*.54
        mesh.bar(inner,inner+x*side*12.28+UP*.82,.71,.76,TRIM)
        mesh.bar(inner+UP*.61,inner+x*side*13.8+UP*1.88,.5,.5,PAINT)
    # A thin raised rim casts a real shadow on the carving.
    for a in np.linspace(.08,TURN+.08,16,endpoint=False):
        d=x*np.cos(a)+y*np.sin(a)
        mesh.bar(c+d*1.56+out*1.12,c+d*1.89+out*.8,.103,.155,TRIM,out,1.,1)


def double_cable(mesh,line,side,a,b):
    # The rail tucks under the truss, offset toward the shoulder.
    # Split the curve at real hanger points so the rollers touch the rail.
    anchors=np.linspace(a,b,2+round((b-a)/31.))
    path=line.path(anchors,side,-side*3.59,1.,-3.49)
    for j,c in enumerate(path):
        p,r,w,h=line.section(anchors[j])
        mesh.bar(c+UP*.12,c+UP*3.01,.26,.38,IRON,r)
        mesh.bar(c+UP*.08,c+UP*.38,.55,1.16,TRIM,r,1.,1)
        if j==0:continue
        origin=path[j-1]
        f=unit((c-origin)*[1.,0.,1.])
        for offset in (-.41,.41):
            shift=np.cross(f,UP)*offset
            mesh.bar(origin+shift,c+shift,.149,.174,IRON)
    return path


def gondola(mesh,top,f,freight=False):
    # Cableway cabins have a continuous wrap-around smoked screen. Cargo
    # pods have armoured end doors, loading bands and sunken corrugations.
    x=unit(np.cross(f,UP))
    centre=top-UP*(4.48 if freight else 4.82)
    w=1.94 if freight else 1.87
    d=4.2 if freight else 2.67
    if freight:
        mesh.bar(centre-f*d,centre+f*d,2.*w,3.8,PLATE)
        for side in (-1,1):
            face=centre+side*f*d
            mesh.bar(face-f*side*.11,face+f*side*.15,2*w-.28,3.27,VENT)
            for s in (-1,1):
                lock=face+s*x*1.27+f*side*.16
                mesh.bar(lock-UP*1.7,lock+UP*1.7,.23,.22,TRIM,x,1.,1)
                mesh.bar(lock+.72*UP,lock+UP*1.45,.31,.3,LAMP,x,1.,1)
            for j in range(9):
                point=centre+x*side*(w+.032)+f*(j-4)*.69
                mesh.bar(point-UP*1.39,point+UP*1.39,.21,.18,IRON,x,.88,1)
    else:
        def body(levels,coat):
            corners=np.array([[-.72,-1],[.72,-1],[1,-.72],[1,.72],[.72,1],[-.72,1],[-1,.72],[-1,-.72],[-.72,-1]])
            ring=np.outer(corners[:,0]*w,x)+np.outer(corners[:,1]*d,f)
            elevation,scale=np.array(levels).T
            grid=centre+np.outer(elevation,UP)[:,None]+ring[None]*scale[:,None,None]
            for i in range(8):mesh.strip(grid[:,i:i+2],coat)
        body([(-2.01,0.),(-2.01,.81),(-1.69,.99),(-.54,1.01),(-.38,.99)],ENAMEL)
        body([(-.38,.99),(-.16,1.),(1.37,.942)],WINDOW)
        body([(1.37,.942),(1.48,1.),(1.65,1.),(1.92,.893),(1.92,0.)],ENAMEL)
        body([(-1.56,1.),(-1.37,1.02)],TRIM)
        for side in (-1.,1.):
            for j in (-.71,0.,.71):
                v=centre+f*d*j+side*x*w
                mesh.bar(v-UP*.58,v+UP*1.49-side*.115*x,.125,.146,IRON,x,1.,1)
            v=centre+side*f*d-UP*.89
            mesh.bar(v-x*.92,v+x*.92,.17,.13,LAMP)
    for along in (-1.,1.):
        a=top+f*along*d*.58
        mesh.bar(a-f*.54,a+f*.54,1.31,.45,IRON)
        foot=centre+f*along*d*.72
        mesh.bar(a,foot+UP*1.69,.38,.45,TRIM,x)
        if freight:
            mesh.bar(foot+UP*1.91,foot+UP*2.15,4.14,.63,PAINT,f)
            for sign in (-1,1):
                anchor=foot+x*sign*(w-.02)
                mesh.bar(anchor-UP*1.98,anchor+UP*2.11,.63,.36,PAINT,x)
                mesh.bar(anchor-UP*1.75,anchor-UP*.75,.67,.41,TRIM,x,1.,1)

def cable_bay(arcade,side,freight):
    line,mesh=arcade.line,arcade.mesh
    # Leave room for supporting piers, including the raised second deck.
    if line.length<74. or line.spec.twin>=0:return
    # A branch may sweep upward at full bank just after the points.
    # End the loading rail on the straight part of the overhead beam.
    end=min(9.,line.b-6.) if line.fork else line.b-6.
    if end-line.a<34.:return
    path=double_cable(mesh,line,side,line.a+6.,end)
    skip=3 if line.length>168. else 2
    for j in range(1,len(path),skip):
        a,b=path[j-1:j+1]
        # A carriage stays on one straight chord of the rail. Reserve
        # space for the ends of the cabin on both sides of each hanger.
        travel=min(9.2,.475*np.linalg.norm(b-a)-(4.86 if freight else 3.28))
        if travel>.9:
            mesh.drive('rail',unit(b-a)*travel,unit(b-a),-.31 if freight else -.42)
        gondola(mesh,a*.48+b*.52,unit((b-a)*[1.,0.,1.]),freight)
        mesh.stop()


def wheel_bay(arcade,mode,side):
    line,mesh=arcade.line,arcade.mesh
    walled=mode in ('hatch','mill')
    high=arcade.kind in ('terminal','atrium','dock')
    rib=line.grid(21.5 if high else 17.6 if mode!='mill' else 15.8)
    for i in range(1,len(rib),4 if high else 3):
        t=(rib[i-1]+rib[i])*.5
        p,r,w,h=line.section(t)
        if line.fork and t>18.:continue
        f=np.cross(UP,r)
        sign=side if walled or i%2 else -side
        n=-r*sign
        radius={'hatch':5.4,'mill':3.93,'fan':4.59}[mode]
        y={'hatch':10.2,'mill':7.21,'fan':7.58}[mode]
        # At open windows, keep the back of the casing on a cradle.
        v=p-n*(w-(2.31 if walled else .83))+UP*y
        if arcade.exposed(sign):
            for k in (-1.,1.):
                a=p-n*(w-.2)+k*radius*.57*f
                mesh.bar(a+UP*1.65,a+UP*(h-3.1),.85,.94,IRON,r)
            mesh.bar(v-f*radius,v+f*radius,1.63,.66,TRIM)
        rotor(mesh,v,n,UP,radius,mode)


def system(arcade,side,style):
    # A model of the local star system along the gallery wall, generator
    # rings in a dynamo chamber, or hot glass above the induction line.
    line,mesh=arcade.line,arcade.mesh
    power=style=='coil'
    solar=style=='sun'
    bays=line.grid((15.8 if arcade.kind in ('coil','reactor') else 22.) if not solar else 21.5)
    start=(1 if power else max(1,len(bays)//4))
    every=4 if power else 6
    for i in range(start,len(bays),every):
        t=(bays[i]+bays[i-1])*.5
        if line.fork and t>19.:continue
        p,r,w,h=line.section(t)
        f=np.cross(UP,r)
        sign=side if not power or (i//every)%2==0 else -side
        n=-sign*r
        root=p+sign*r*(w-.1)
        if power:
            base=5.1
            top=min(13.15,.84*h)
            x=root+n*1.94
            foot=x+UP*(base-2.67)
            mesh.bar(foot-UP*1.66,foot+UP*1.18,3.8,5.64,IRON,n)
            for k in (-1.,1.):
                a=root+k*f*2.7
                mesh.bar(a+UP*1.2,a+UP*(top+1.23),.63,1.31,TRIM,n)
            lathe(mesh,x,UP,f,[(.94,base-1.42),(.91,base),(.73,top-.69),
                                 (1.11,top+.32)],HOT if arcade.kind=='reactor' else INDICATOR,20)
            for k in (base-.77,top-.19):
                hoop(mesh,x+UP*k,UP,f,2.52,1.83,.91,IRON)
                hoop(mesh,x+UP*(k+.38),UP,f,2.44,1.12,.31,PAINT,1,18)
                hoop(mesh,x+UP*(k-.51),UP,f,1.86,.97,.29,TRIM,1,18)
            for k in range(3):
                y=base+.56+(top-base-2.06)*k*.5
                hoop(mesh,x+UP*y,UP,f,1.86,.53,.42,TRIM,0,20)
                lathe(mesh,x+UP*y,UP,f,[(1.873,-.08),(1.873,.08)],INDICATOR,20,1)
        else:
            c=root+UP*7.42+n*1.89
            axis=unit(UP+f*.42+n*.18)
            other=unit(np.cross(axis,n))
            boss(mesh,c-n*2.86,n,UP,2.46,4.35,IRON,24)
            # Convex sphere, lit core, two tilted orbital planes.
            t=np.linspace(-np.pi*.5,np.pi*.5,11)
            lathe(mesh,c,axis,other,np.stack([2.28*np.cos(t),2.28*np.sin(t)],1),
                  HOT if solar else QUARTZ,24)
            for k in range(2):
                d=unit(n+(-1 if k else 1)*UP*.51+f*(.36 if k else -.35))
                x=unit(np.cross(UP,d))
                radius=4.18+k*1.28
                hoop(mesh,c,d,x,radius,.27,.25,PAINT if k==0 else TRIM,0,36)
                lathe(mesh,c,d,x,[(radius+.02,-.074),(radius+.02,.074)],INDICATOR,36,1)
                pt=c+(-1. if k else 1.)*x*(radius-.14)
                mesh.drive('orbit',c,d,-.65 if k else 1.07)
                size=.60 if k else .55
                lathe(mesh,pt,d,x,np.stack([size*np.cos(t),size*np.sin(t)],1),TRIM,12)
                mesh.stop()


def garden(arcade):
    """Leaves grow downward from the planted cornice instead of floating
    over the middle of the road. Only the fine vines use the second layer.
    """
    from arcade_rock import Grotto
    line,mesh=arcade.line,arcade.mesh
    rng=arcade.rand
    for i,s in enumerate(line.grid(18.86)[1:-1:2]):
        p,r,w,h=line.section(s)
        f=np.cross(UP,r)
        side=1. if i%2 else -1.
        a=p+UP*(h-.06)+side*r*(w-2.38)
        for k in range(3):
            y=rng.uniform(3.21,8.92)
            t=np.linspace(0,1,10)[:,None]
            cord=a-t*UP*y-side*r*np.sin(t*7.+k)*.25+f*((k-1)*1.12+.32*np.cos(t*7.+k))
            phi=np.linspace(0.,TURN,6)[:,None]
            grid=cord[:,None]+(np.sin(phi)*f+np.cos(phi)*r)[None]*(.15-t*.069)[:,:,None]
            mesh.strip(grid,PLATE,.52,1)
            if k!=1:
                Grotto.foliage(arcade,cord[-1],rng.uniform(1.59,2.95),-r*side,f,side)
        Grotto.foliage(arcade,a-UP*.83,4.15,-r*side,f,side)


def equip(arcade):
    """Furnish by role. Reserve most windows, especially in open galleries."""
    line=arcade.line
    site=line.spec
    key=site.key
    kind=site.kind
    # Prefer the blind wall. Keep the principal view free.
    side=-1 if site.view=='right' else 1 if site.view=='left' else (1 if site.road%2 else -1)
    if kind in ('ruins','sanctuary'):garden(arcade)
    elif key[0]=='e':
        if kind in ('station','terminal') or site.title in ('Ridge Gallery','Pier','Emergency Station','Avalanche Shelter'):
            cable_bay(arcade,side,False)
        else:wheel_bay(arcade,'fan',side)
    elif kind=='quay':wheel_bay(arcade,'hatch',side)
    elif kind=='dock' or site.title=='Freight Yard':
        if site.twin>=0:wheel_bay(arcade,'fan',side)
        else:cable_bay(arcade,side,True)
    elif kind in ('mine','foundry'):
        wheel_bay(arcade,'mill',side)
    elif kind in ('coil','reactor') or key[0]=='c' and kind=='relay':
        system(arcade,side,'coil')
    elif key[0]=='o' and kind in ('relay','atrium'):
        system(arcade,side,'sun' if kind=='atrium' else 'orbital')
    elif kind in ('station','terminal') or site.title in ('Weather Station','Plasma Arc','Traffic Control'):
        wheel_bay(arcade,'fan',side)