"""Blender workshop for removable support brackets, aero, lamps and alloy wheels.
blender -b --factory-startup --python-exit-code 1 --python Art/Liveries/bodywork.py
Run with '-- --export' to re-export hand edits to Bodyshop.blend.
"""
from pathlib import Path
import json
import re
import math
import sys
import bpy
import numpy as np
from mathutils import Vector

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
OUT=ROOT/'Game/assets/data/designs'
sys.path[:0]=[str(HERE),str(ROOT/'Art')]
from fleet import CARS
from dimensions import ROLLING
from sampling import Shell
from hardware import PARTS
from fabrication import Coach
from inserts import Casting
from build import material

COLORS = (("Carbon",(.01,.012,.021)), ("Machined",(.11,.14,.18)), ("Bright",(.64,.71,.79)),
          ("Paint",(.04,.25,.71)), ("Accent",(1.,.345,.012)), ("Bronze",(.58,.255,.073)),
          ("Lens",(.85,.96,1.)), ("Rear",(1.,.015,.002)), ("Port",(.004,.006,.009)),
          ("Spot",(1.,.355,.016)))
NAMES = dict(wing='Rear wing', duck='Rear spoiler', fins='Tail fins', dam='Front splitter',
             sill='Side skirts', guard='Bull bar', diffuser='Rear diffuser',
             scoop='Hood scoop', lights='Auxiliary lights', pipes='Side exhaust',
             gills='Side vents', louvers='Hood vents', sliders='Running boards', rollbar='Roll bar',
             endplates='Wing endplates', airbox='Intake housing')


def framing(spec, attachments):
    # For every point, bound its complete circle of rotation against each
    # edge of the safe rectangle in the 1280x720 layout. Use ONE camera per
    # casting for all five seats on the turntable. No zoom pumping in motion.
    dims = ROLLING[spec.number]
    ground = bpy.data.objects['RearRight'].matrix_world.translation.z-dims.rear_radius
    graph = bpy.context.evaluated_depsgraph_get()
    samples=[np.array(g.vertices) for g in attachments]
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH' or obj.hide_render: continue
        ev=obj.evaluated_get(graph)
        xyz=np.empty(3*len(ev.data.vertices),dtype='f')
        ev.data.vertices.foreach_get("co",xyz)
        matrix=np.array(ev.matrix_world)
        matrix[2,3]-=ground
        samples.append(xyz.reshape(-1,3) @ matrix[:3,:3].T + matrix[:3,3])
    x,y,h=np.vstack(samples).T
    r=np.hypot(x,y)
    pitch=math.atan(1.41/7.)
    s,c=math.sin(pitch),math.cos(pitch)
    slope=math.tan(math.radians(43.5*.5))
    a,b=-.198*slope*16/9,.954*slope*16/9
    u,d=.394*slope,.444*slope
    left=np.max(r*math.hypot(1.,a*c)-a*s*h)
    right=np.max(r*math.hypot(1.,b*c)+b*s*h)
    high=np.max((s+c/u)*h+abs(c-s/u)*r)
    low=np.max((s-c/d)*h+(c+s/d)*r)
    center=(high-low)/(c/u+c/d)
    distance=max(math.hypot(7.,1.41),high-(s+c/u)*center,(right+left)/(b-a)-center*s)
    offset=((a+b)*(distance+center*s)+(left-right))*.5
    return [round(float(n),5) for n in (distance,center,offset)]


def coachworks():
    # Build each part in isolation. Nothing gets linked to a source .blend.
    ready = []
    for c in CARS:
        s = Shell(c)
        kits=PARTS[c.number]
        assert len(kits)==len({combo[0] for combo in kits})==3
        for k, spec in enumerate(kits,2):
            types={piece[0] for piece in spec[1:]}
            assert len(types)==len(spec)-1 and (1<=len(types)<=2 if k<4 else len(types)>=3)
            g = Coach(s)
            for name,*args in spec[1:]:
                getattr(g,name)(*args)
            low = min(v.z for v in g.vertices)
            high = max(v.z for v in g.vertices)
            margin = max(abs(v.x) for v in g.vertices)-s.width
            aft = max(-v.y for v in g.vertices)-s.tail
            fore = max(v.y for v in g.vertices)-s.front
            print('FIT', c.number,k, c.name, 'ground %.3f top %.3f dx %.3f dy %.3f %.3f'%(low,high,margin,aft,fore))
            assert low>.054 and high<s.top+.72 and max(margin,aft,fore)<.45,(c.name,spec)
            ready.append((c,k,g))
        attachments=[x[2] for x in ready[-3:]]
        camera=framing(c,attachments)
        for g in attachments:
            g.camera=camera
            for v in g.vertices:v.z+=s.ground
    return ready


def group(name):
    col=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def part_names():
    """Recognize stock labels saved by the original German workshop."""
    catalog=(ROOT/'Game/i18n/german.gd').read_text(encoding='utf-8')
    translations={}
    for name in NAMES.values():
        entry=re.search(r'^\s*"'+re.escape(name)+r'":\s*("[^"]+")',catalog,re.MULTILINE)
        if entry:
            translations[json.loads(entry.group(1))]=name
    return translations


def item(tool, key, mats, collection, rim=-1, label=''):
    assert all(math.isfinite(x) for v in tool.vertices for x in v)
    # Polish round tubing and wheel faces while retaining crisp panel
    # breaks, bolt heads, seams and the horizontal cut of every aerofoil.
    obj=tool.finish(key,mats,smooth=True)
    obj.data.set_sharp_from_angle(angle=math.radians(32.))
    obj.data.update()
    obj['rim']=rim
    obj['label']=label
    obj.data.name=key
    collection.objects.link(obj)
    bpy.context.scene.collection.objects.unlink(obj)
    if obj.data.validate(verbose=True):raise ValueError(key)
    return obj


def create():
    ready = coachworks()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    mats = [material(n,rgb,.68 if i in (1,2,5) else .21,.25) for i,(n,rgb) in enumerate(COLORS)]
    for car,id,tool in ready:
        if id==2:col=group('%02d %s'%(car.number,car.name))
        combo=PARTS[car.number][id-2]
        desc=' & '.join(NAMES[part[0]] for part in combo[1:])
        ob=item(tool,'Kit%02d_%d'%(car.number,id),mats,col,combo[0],desc)
        ob['camera']=tool.camera
        ob.location.xy=((car.number%6)*9.4+(id-2)*3.02,(car.number//6)*6.8)
    col = group('Alloy wheel castings')
    for idx in range(8):
        ob=item(Casting(idx),'Insert%d'%idx,mats,col)
        ob.location.xy=(-4.,idx*3.1)
    bpy.context.scene.unit_settings.system='METRIC'
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE/'Bodyshop.blend'),compress=True)


def export():
    objects = list(bpy.context.scene.objects)
    # Use one opaque surface per part. Flat, face-local material codes
    # survive tangent splitting, glTF import, and the automatic mesh LODs.
    ink = material('Coachwork',(.34,.41,.53))
    for ob in objects:
        ob.location=Vector()
        data = ob.data
        channel=data.uv_layers.new(name='Surface')
        uv=np.full((len(data.loops),2),.5,dtype='f')
        for face in data.polygons:
            uv[face.loop_start:face.loop_start+face.loop_total,0]=(face.material_index+.5)*.1
        channel.data.foreach_set('uv',uv.ravel())
        data.materials.clear()
        data.materials.append(ink)
        data.update()
    lines = ['extends RefCounted','## Compiled from Art/Liveries/Bodyshop.blend.','const INSERTS := [']
    labels=[]
    names=part_names()
    views=[]
    frames=[]
    rear={'duck','diffuser','fins','wing','endplates'}
    for c in CARS:
        fits = [bpy.data.objects['Kit%02d_%d'%(c.number,id)] for id in (2,3,4)]
        lines.append('\t[%s], # %s'%(', '.join(str(f['rim']) for f in fits),c.name))
        descriptions=[' & '.join(names.get(p,p) for p in f['label'].split(' & ')) for f in fits]
        labels.append('\t'+json.dumps(descriptions,ensure_ascii=False)+',')
        angles=[]
        for combo in PARTS[c.number]:
            fields={part[0] for part in combo[1:]}
            if 'airbox' in fields:angle=2.284
            elif 'rollbar' in fields:angle=.96
            elif 'lights' in fields and 'guard' in fields:angle=2.353
            elif 'wing' in fields and 'louvers' in fields:angle=2.263
            elif 'diffuser' in fields:angle=.838
            elif fields & rear:angle=.99
            elif fields & {'sliders','gills'}:angle=2.025
            elif 'pipes' in fields:angle=1.317
            elif 'guard' in fields or 'lights' in fields:angle=2.411
            else:angle=2.220
            angles.append(angle)
        frames.append('\tVector3'+str(tuple(fits[0]['camera']))+', # '+c.name)
        views.append('\t'+str(angles)+',')
        assert len(set(f['rim'] for f in fits))==3
    lines+= [']','const PARTS := [',*labels,']','const VIEWS := [',*views,']','const FRAMES := [',*frames,']','']
    (ROOT/'Game/race/design_parts.gd').write_text('\n'.join(lines),encoding='utf-8',newline='\n')
    OUT.mkdir(exist_ok=True,parents=True)
    rc=bpy.ops.export_scene.gltf(filepath=str(OUT/'Bodywork.glb'),export_format='GLB',export_apply=True,
           export_yup=True,use_visible=True,export_cameras=False,export_lights=False,export_animations=False)
    assert 'FINISHED' in rc
    print('EXPORTED',len(objects),'parts')


if __name__=='__main__':
    if '--export' in sys.argv:
        bpy.ops.wm.open_mainfile(filepath=str(HERE/'Bodyshop.blend'),load_ui=False,use_scripts=False)
    else:create()
    export()
