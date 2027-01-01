"""Sample mounting surfaces in the final, calibrated Blender coordinate system."""
from pathlib import Path
import math
import sys
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0,str(ROOT/'Art'))
from fleet import CARS
from dimensions import ROLLING
V = Vector


class Shell:
    def __init__(self, spec):
        self.spec = spec
        self.axles = dims = ROLLING[spec.number]
        bpy.ops.wm.open_mainfile(filepath=str(ROOT/'Art/Vehicles'/(spec.file+'.blend')),load_ui=False,use_scripts=False)
        graph = bpy.context.evaluated_depsgraph_get()
        verts, faces = [], []
        self.ground = bpy.data.objects['RearRight'].matrix_world.translation.z - dims.rear_radius
        for obj in bpy.context.scene.objects:
            if obj.type!='MESH' or obj.hide_render or obj.name in {'FrontRight','RearRight','FrontLeft','RearLeft'}:
                continue
            ev = obj.evaluated_get(graph)
            shift = ev.matrix_world.copy()
            shift.translation.z -= self.ground
            m = ev.data
            start = len(verts)
            verts.extend(shift @ v.co for v in m.vertices)
            faces.extend(tuple(start+x for x in f.vertices) for f in m.polygons)
        self.cast = BVHTree.FromPolygons(verts,faces)
        self.tail = -min(v.y for v in verts)
        self.front = max(v.y for v in verts)
        self.width = max(abs(v.x) for v in verts)
        self.top = max(v.z for v in verts)

    def z(self,x,y,below=False):
        z,dz = (-1,1) if below else (4,-1)
        p = self.cast.ray_cast(V((x,y,z)),V((0,0,dz)),6)[0]
        return p.z if p else None

    def side(self,y,z):
        p = self.cast.ray_cast(V((4,y,z)),V((-1,0,0)),5)[0]
        return p.x if p and p.x>0 else None

    def length(self,x,z,back=False):
        k = -1 if back else 1
        p = self.cast.ray_cast(V((x,k*5,z)),V((0,-k,0)),7)[0]
        return k*p.y if p else None
