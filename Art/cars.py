"""Independent, editable miniature vehicle models. Blender coordinates +Y front."""
from pathlib import Path
import math
from math import sin, cos, tau, pi
import sys
import bpy
from mathutils import Vector
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from circuits import Kit, X, Y, Z, material

def palette():
    paint = [(0.007,.14,.56),(.205,.012,.48),(.75,.018,.009),(.86,.32,.005)][model]
    accent = [(.99,.48,.012),(.29,.92,.035),(.99,.65,.085),(.1,.13,.16)][model]
    return [
        material('Pearl enamel',paint,.52,.225,coat=.88),
        material('Canopy',(.016,.052,.086),.56,.105,coat=1),
        material('Machined alloy',(.65,.7,.76),.87,.245),
        material('Carbon',(.012,.017,.024),.32,.37),
        material('Ceramic white',(.9,.95,1),.23,.29,coat=.4),
        material('Competition stripe',accent,.35,.27,coat=.68),
        material('Tail',(1,.004,.002),emission=2.7),
        material('Daylight',(.54,.87,1),emission=3.1),
        material('Rubber',(.011,.013,.017),.02,.72),
        material('Titanium',(.16,.18,.22),.7,.34),
        material('Bronze',(.43,.21,.062),.6,.38),
        material('Marker',(1,.34,.02),emission=1.6),
        material('Induction',(.006,.43,.98),.17,.23,.95)
    ]

def solid(g,p,size,mat,rot=0):
    a=X*cos(rot)+Y*sin(rot)
    g.box(Vector(p),a*(size[0]/2),Z.cross(a)*(size[1]/2),Z*(size[2]/2),mat)

def badge(parts,y,z):
    """Polished surround, gasket and UV-mapped racing identification plaque."""
    solid(parts,(0,y+.024,z),(.493,.045,.147),3)
    solid(parts,(0,y-.003,z),(.477,.018,.131),2)
    face=Kit()
    face.vertices=[Vector((x,y-.013,z+h)) for x,h in
                   [(-.229,-.058),(.229,-.058),(.229,.058),(-.229,.058)]]
    face.face([0,1,2,3])
    mesh=face.finish('Series number',[material('Number tab',(.024,.037,.051),.55,.29)]).data
    uv=mesh.uv_layers.new(name='Screenprint')
    for loop in mesh.loops:
        uv.data[loop.index].uv=((0,0),(1,0),(1,1),(0,1))[loop.vertex_index]
    for i in [-1,1]:
        p=Vector((.212*i,y-.015,z))
        parts.disc(p,Y,.012,.007,9,12)
        parts.disc(p-Y*.004,Y,.006,.003,2,6)

def shell(name, profile, slot, power=.46, x=0, smooth=2):
    # A lofted superellipse section. Variable exponents give a flatter sill than roof.
    g=Kit()
    def f(t):
        return math.copysign(abs(t)**power,t)
    g.rings([[Vector((x+w*f(cos(i*pi/20)),y,z-h*f(sin(i*pi/20)))) for i in range(40)]
              for y,z,w,h in profile],slot)
    o=g.finish(name,mats,True)
    if smooth:
        mod=o.modifiers.new('Body surfacing','SUBSURF')
        mod.levels=mod.render_levels=smooth
    return o

def fender(side,center,radius,span):
    """Single rolled lip instead of separate tread-like blocks."""
    paint=3 if model==3 else 0
    strips=[(-span,.082),(span-.056,.082),(span-.023,.076),(span,.057),(span,.025),(span-.012,.018),(-span,.018)]
    g=Kit()
    for j in range(41):
        angle=-.14+j*(pi+.28)/40
        radial=Y*cos(angle)+Z*sin(angle)
        base=len(g.vertices)
        g.vertices.extend(center+X*side*d+radial*(radius+dr) for d,dr in strips)
        if not j:continue
        for i in range(len(strips)-1):
            v=base+i
            a=[v-7,v-6,v+1,v]
            g.face(a[::-1] if side>0 else a,9 if i==4 and model==3 else paint)
    g.finish('RolledArch',mats,True)

def wheels():
    from alloys import wheel, brake
    from dimensions import station
    from fleet import CARS
    for back in (False,True):
        radius=wheel_r if back else front_r
        half_track,width=station(CARS[model],back)
        edge=width/2
        y=axle[back]
        for side in (-1,1):
            g=Kit()
            # Outer tyre shoulder, sidewall, tread blocks and retaining ribs
            def bore(steps,s,caps=True,n=56):
                g.spin(Vector(),Y,Z,[(side*d,radius*r) for d,r in (steps if side==1 else steps[::-1])],s,n,caps)
            bore([(-edge,.73),(-edge+.017,.91),(-edge+.042,.98),(-edge+.069,1),(edge-.069,1),(edge-.042,.98),(edge-.017,.91),(edge,.761),(edge-.021,.704)],8,False)
            for rad in (.795,.9):
                bore([(edge-.015,rad+.015),(edge-.006,rad),(edge-.012,rad-.015)],8,False)
            for groove in (-.62,-.23,.23,.62):
                x=edge*groove
                bore([(x-.014,.997),(x-.011,1.008),(x+.011,1.008),(x+.014,.997)],8,False)
            for i in range(48):
                v=Y*cos(i*tau/48)+Z*sin(i*tau/48)
                sidewall=X.cross(v)
                for k in (-1,1):
                    q=X*edge*.68*k+v*radius*.987
                    g.box(q,X*edge*.266+sidewall*.018*k,v*(.042 if model==3 else .008),sidewall*.017,8)
            name=('Rear' if back else 'Front')+('Left' if side<0 else 'Right')
            obj=wheel(g,mats,name,[1,8,17,28][model],[5,7,5,8][model],radius,edge,side)
            obj.location=(half_track*side,y,radius-wheel_r-(.27 if model==0 else 0.))
            center=Vector(obj.location)
            brake(trim,center,side,radius,edge)
            trim.disc(center-X*side*edge,X,.11,.44,9)
            trim.beam(center-X*side*edge,Vector((0,y,-.211 if model==0 else .07)),.047,2)
            trim.disc(center-X*side*(edge+.05),X,radius*.81,.05,3)
            # Arched wings and inner wheel wells
            if model not in (1,2) or not back:
                fender(side,center,radius,edge+(.046 if model==0 else .028))

def interior(y,top):
    for side in (-1,1):
        p=Vector((.32*side,y,.173 if model==2 else .25))
        trim.box(p,X*.24,Y*.29,Z*.065,3)
        trim.box(p-Y*.22+Z*.19,X*.237,Y*.074-Z*.023,Z*.24+Y*.05,3)
        trim.box(p-Y*.2+Z*.44,X*.145,Y*.093,Z*.094,3)
        trim.box(p-Y*.122+Z*.24,X*.135,Y*.013,Z*.21,5)
        for k in (-1,1):
            trim.box(p+X*.209*k,X*.026,Y*.24,Z*.11,9)
        q=p+Y*.47+Z*.23
        trim.box(q,X*.24,Y*.1,Z*.096,3)
        trim.box(q-Y*.108,X*.134,Y*.018,Z*.053,12)
        if side==-1:
            trim.hoop(q-Y*.14,X,Z,.149,.015,.022,3,20)
            trim.disc(q-Y*.1,Y,.053,.165,9)
            for i in (-1,0,1):
                trim.beam(q-Y*.14,q-Y*.14+X*.14*i-Z*.132*(1-abs(i)),.012,2)
        # A two-bend stay follows the local waistline. The dark recess in
        # the pod and polished face are separate pieces.
        from coachwork import pod,pipe
        z=(.509,.558,.5,.882)[model]
        dy=y+.401
        pipe(trim,[(side*.71,dy+.037,z-.11),(side*.885,dy+.038,z-.082),
            (side*1.014,dy+.053,z+.017)],.023,9)
        pod(trim,[(dy-.061,side*1.042,z+.047,.114,.056),(dy-.022,side*1.045,z+.052,.123,.062),
             (dy+.057,side*1.041,z+.044,.103,.057),(dy+.132,side*1.046,z+.035,.036,.014)],0,.59,16)
        pod(trim,[(dy-.068,side*1.042,z+.047,.099,.048),(dy-.056,side*1.041,z+.051,.112,.053)],3,.64,16)
        pod(trim,[(dy-.077,side*1.042,z+.047,.091,.039),(dy-.065,side*1.043,z+.048,.094,.043)],2,.64,16)
    solid(trim,(0,y+.49,.39),(1.4,.28,.19),3)
    solid(trim,(0,y,.26),(.17,.68,.135),9)

def twin():
    from bigblock import build
    build(trim,mats,shell,solid,badge,interior)

def sling():
    from midships import sling as midengine
    midengine(trim,mats,solid,badge,interior,shell)

def truck():
    from desert_truck import build as assemble
    assemble(sys.modules[__name__])

def surf():
    from surf import build as assemble
    assemble(sys.modules[__name__])

def number_plates():
    if model in (1,2,3):
        # These have either a vented sill or a single printed door.
        return
    # Slightly raised die-cut panels keep print away from pipes and compound curves.
    x=(.947,1.074,1.046,1.107)[model]
    span=(1.64,1.76,1.76,1.87)[model]
    height=(.032,.224,.113,.337)[model]
    mats.append(material('Race blade',(.027,.032,.048),.39,.245,coat=.71))
    for side in (-1,1):
        p=Vector((side*(x-.009),-side*span*.162,height))
        trim.box(p,X*.009,Y*span*.138,(Z-Y*side*.222)*span*.101,13)
        for k in (-1,1):
            t=p+Y*span*.112*k
            trim.disc(t-X*side*.128,X,.029,.251,9,16)
            trim.disc(t+X*side*.014,X,.013,.008,2,8)

def build(index):
    global trim,mats,model,front_r,wheel_r,axle
    model=index
    bpy.ops.wm.read_factory_settings(use_empty=True)
    trim=Kit()
    mats=palette()
    wheel_r=[.42,.516,.468,.54][model]
    front_r=[.42,.412,.404,.54][model]
    axle=[(1.36,-1.36),(1.58,-1.617),(1.55,-1.564),(1.47,-1.47)][model]
    name=['ReeflineGT','Snapfire','DoubleBarrel','TonBreaker'][model]
    [surf,sling,twin,truck][model]()
    number_plates()
    if index!=1:
        from coachwork import pipe
        from projectors import headlights,radiator
        from types import SimpleNamespace
        no,style,x,z,y={0:(1,'blade',.612,.176,2.28),
             2:(17,'hook',.596,.252,2.451),3:(28,'twin',.748,.505,2.206)}[index]
        cups=Kit()
        optics=Kit()
        cast=SimpleNamespace(no=no,n=y,shaped=cups,hard=optics,
           tube=lambda points,r,m,n:pipe(cups,points,r,m,n),
           box=lambda x,y,z,w,l,h,m:solid(trim,(x,y,z),(w,l,h),m),
           disk=lambda p,a,r,h,m,k:optics.disc(Vector(p),a,r,h,m,k))
        headlights(cast,style,x,z,y)
        if index==0:radiator(cast,-.019,.289,.118,9,False)
        if index==3:radiator(cast,.438,.52,.371,2,True)
        cups.finish('Light housings',mats,True)
        optics.finish('Lamp bowls',mats)
    wheels()
    if index==1:
        solid(trim,(0,.27,-.206),(1.322,2.52,.118),3)
        shell('Front lip',[(1.542,-.171,.87,.051),(2.03,-.182,1.022,.076),(2.323,-.192,.886,.051),(2.406,-.136,.583,.033)],3,.32,smooth=1)
    obj=trim.finish('Coachwork',mats,bevel=.008)
    obj.modifiers[0].segments=2
    from fleet import CARS
    from dimensions import calibrate
    calibrate(CARS[model])
    bpy.context.scene.unit_settings.system='METRIC'
    source=BASE/'Vehicles'/(name+'.blend')
    if source.exists() and '--replace' not in sys.argv:
        raise FileExistsError(source)
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
    out=BASE.parent/'Game/assets/Vehicles'/(name+'.glb')
    result=bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',export_apply=True,export_yup=True,use_visible=True,export_cameras=False,export_lights=False)
    assert 'FINISHED' in result
    print(name,out.stat().st_size)

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for idx in [int(a) for a in args if a.isdecimal()] or range(4):
        build(idx)
