"""Rebuild or export the editable Blender vinyl library.

blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Liveries/studio.py
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Liveries/studio.py -- --export
"""
from pathlib import Path
import sys
import json
import bpy
import numpy as np
from mathutils import Color

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from catalog import SERIES, editions
from drawing import Drawing
from fleet import CARS, ASSETS

LIBRARY = HERE/'Workshop.blend'
ART = ASSETS/'data/designs'
MANIFEST = ASSETS.parent/'race/design_art.gd'
SCALE = .004


def envelope(file):
    """Measure the enamel only. Wings, roll cages and wheels would skew the fit."""
    bpy.ops.wm.open_mainfile(filepath=str(HERE.parent/'Vehicles'/(file+'.blend')),load_ui=False,use_scripts=False)
    deps=bpy.context.evaluated_depsgraph_get()
    panels=[]
    for o in bpy.context.scene.objects:
        if o.type!='MESH' or o.hide_render:
            continue
        mesh=o.evaluated_get(deps).data
        if not mesh.polygons:
            continue
        mat=np.empty(len(mesh.polygons),dtype='i')
        mesh.polygons.foreach_get("material_index",mat)
        paint=[i for i,m in enumerate(mesh.materials) if m and m.name.split('.')[0] in
               ("Pearl enamel","Pacific enamel","Competition stripe","Sunburst")]
        if not paint:
            continue
        # The shader reads the same object-local coordinates, before wheel
        # motion, suspension and the conversion from Blender to Y-up.
        vs=np.empty(3*len(mesh.vertices),dtype='f')
        mesh.vertices.foreach_get("co",vs)
        mesh.calc_loop_triangles()
        tris=np.empty(3*len(mesh.loop_triangles),dtype='i')
        mesh.loop_triangles.foreach_get("vertices",tris)
        face=np.empty(len(mesh.loop_triangles),dtype='i')
        mesh.loop_triangles.foreach_get('polygon_index',face)
        idx=np.unique(tris.reshape(-1,3)[np.isin(mat[face],paint)].ravel())
        if len(idx):
            panels.append(vs.reshape(-1,3)[idx])
    x,y,z=np.vstack(panels).T
    width=max(abs(x))
    low,high=np.percentile(z[abs(x)>.78*width],[3,94])
    low=min(low,high-.61)
    return [float(v) for v in (width,y.max(),1/(y.max()-y.min()),high,1/(high-low))]


def make_workshop():
    measure={f:envelope(f) for f in dict.fromkeys(c.file for c in CARS)}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    scene=bpy.context.scene
    scene.name='World Race • Vinyl'
    scene.view_settings.view_transform='Standard'
    scene.unit_settings.system='METRIC'
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active
            view.shading.type='SOLID'
            view.shading.light='FLAT'
            view.shading.color_type='MATERIAL'
            view.overlay.show_overlays=False
            view.region_3d.view_rotation=(1,0,0,0)
            view.region_3d.view_perspective='ORTHO'
            view.region_3d.view_location=(6.75,0,0)
            view.region_3d.view_distance=14
    assert {car.number for car in CARS}==set(SERIES)
    for row,car in enumerate(CARS):
        collection=bpy.data.collections.new(f'{car.number:02d} • {car.name}')
        scene.collection.children.link(collection)
        collection['projection']=measure[car.file]
        collection['car_number']=car.number
        for slot,(motif,name,inks) in enumerate(editions(car.number),1):
            sheet=Drawing(car.number,slot)
            sheet.race_plate=motif in ('grid','rally','arrow','peak','wave','bolt','blaze','tech','retro','wing')
            getattr(sheet,motif)()
            name_id=f'{car.number:02d}.{slot} • {name}'
            mesh=bpy.data.meshes.new(name_id)
            verts=[]
            polys=[]
            for z,(ink,poly) in enumerate(sheet.faces):
                polys.append(tuple(range(len(verts),len(verts)+len(poly))))
                verts.extend([(x*SCALE,(500-y)*SCALE,z*.00024) for x,y in poly])
            mesh.from_pydata(verts,[],polys)
            for ink,rgb in enumerate(inks):
                color=Color(tuple(int(rgb[n:n+2],16)/255 for n in (0,2,4))).from_srgb_to_scene_linear()
                mat=bpy.data.materials.new(name_id+' / '+('Base','Shadow','Accent','Outline','Pearl')[ink])
                mat.diffuse_color=(*color,1)
                mesh.materials.append(mat)
            for poly,(ink,_) in zip(mesh.polygons,sheet.faces):
                poly.material_index=ink
                if poly.normal.z<0:
                    poly.flip()
            mesh.update()
            obj=bpy.data.objects.new(name_id,mesh)
            obj.location=((slot-1)*4.5,-row*4.5,0)
            obj['title']=name
            obj['edition']=slot
            obj['drawing']=motif
            collection.objects.link(obj)
    bpy.ops.wm.save_as_mainfile(filepath=str(LIBRARY),compress=True)


def hex_ink(mat):
    rgb=Color(mat.diffuse_color[:3]).from_scene_linear_to_srgb()
    return ''.join(f'{max(0,min(255,round(channel*255))):02x}' for channel in rgb)


def export():
    ART.mkdir(parents=True,exist_ok=True)
    (ART/'chips').mkdir(exist_ok=True)
    codes={c['car_number']:c for c in bpy.context.scene.collection.children}
    entries=[]
    profiles=[]
    names=set()
    for car in CARS:
        model=codes[car.number]
        profiles.append('['+', '.join(f'{v:.6f}' for v in model['projection'])+']')
        items=[]
        for slot,obj in enumerate(sorted(model.objects,key=lambda o:o['edition']),1):
            assert slot==obj['edition']
            mesh=obj.data
            inks=[hex_ink(m) for m in mesh.materials]
            name=obj['title']
            assert name not in names
            names.add(name)
            items.append('['+json.dumps(name,ensure_ascii=False)+', '+', '.join('Color("'+ink+'")' for ink in inks)+']')
            # Read back Blender geometry and materials. Artists can adjust any
            # individual panel in Edit Mode and run --export without a rebuild.
            lines=['<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="2048" viewBox="-500 0 1000 1000">']
            for face in sorted(mesh.polygons,key=lambda p:p.center.z):
                ink=inks[face.material_index]
                xy=[(mesh.vertices[i].co.x/SCALE,500-mesh.vertices[i].co.y/SCALE) for i in face.vertices]
                lines.append('<polygon fill="#'+ink+'" points="'+' '.join(f'{x:.2f},{y:.2f}' for x,y in xy)+'"/>')
            lines.append('</svg>')
            file=ART/f'{car.number:02d}-{slot}.svg'
            svg='\n'.join(lines)+'\n'
            # A small sample across the bonnet fits the garage tiles. Do
            # not load four full-resolution textures just to show a carousel.
            chip=svg.replace('width="2048" height="2048" viewBox="-500 0 1000 1000"',
                             'width="192" height="96" viewBox="-390 10 780 390"')
            for dest,source in ((file,svg),(ART/'chips'/file.name,chip)):
                if not dest.exists() or dest.read_text(encoding="utf-8")!=source:
                    dest.write_bytes(source.encode("utf-8"))
        assert len(items)==4
        entries.append('[ # '+car.name+'\n\t\t'+',\n\t\t'.join(items)+'\n\t]')
    text='''extends RefCounted
## Generated from the editable Art/Liveries/Workshop.blend. See studio.py.
## In Fleet order. Only colours live here, the full prints stream on demand.
# Half-width, nose, inverse length, shoulder height, inverse sill height.
const SHAPES := [
\t'''+',\n\t'.join(profiles)+'''
]
# Title, lacquer, secondary, highlight, outline, pearl.
const PRINTS := [
\t'''+',\n\t'.join(entries)+'\n]\n'
    MANIFEST.write_bytes(text.encode('utf-8'))
    print('EXPORTED',len(names),'unique designs on',len(codes),'cars')


if __name__=='__main__':
    if '--export' in sys.argv:
        bpy.ops.wm.open_mainfile(filepath=str(LIBRARY),load_ui=False,use_scripts=False)
    else:
        make_workshop()
    export()
