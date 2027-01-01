"""Detailed, instanced scenery for the fifteen courses. Blender 4.5, Z up.

Run with --background --factory-startup --disable-autoexec --python-exit-code 1
--python Art/Environment/atelier.py -- all (or name one or more worlds).
The racing lines and original scenery remain read-only inputs.
"""
from pathlib import Path
from math import sin, cos, pi, tau, sqrt
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import json
import random
import sys
import bpy
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from worlds import Model, X, Y, Z, O, v, az, rotate2, SURFACE
from setting import Setting, OUT, COURSES

# Ordered as in Game/world/detail.gdshader. One UV index selects both paint
# and finish. The other UV channel stores per-vertex sky visibility.
(ink, gunmetal, silver, ivory, blue, teal, amber, scarlet, gold, brass,
 glass, white_lamp, cyan_lamp, amber_lamp, red_lamp, pink, lime, purple,
 porcelain, obsidian, terracotta, sand, clay, cream, marble, turquoise,
 grass, pine, apple, jade, bark, mahogany, rose, yellow, leaf, lavender,
 glacier, aqua, snow, basalt, heat, coal, kelp, reef, orange, bud,
 lime_lamp, pink_lamp, cobalt, garnet, frost, marine, grape, indigo,
 pool, torch, magenta, celadon, darkwood, linen) = range(60)

MODELS = {}
palette_rng = random.Random(16093)


def weathered_edges(g,bands,slot,level,seed,rounding):
    """Soften chipped rock edges without changing the contour at a distance.
    Bands follow the same ledges and original corner indices at every LOD.
    """
    rings=[]
    corner=[(0.,.28,.72,1.),(0.,.5,1.),(0.,1.),(.5,)][level]
    for row,band in enumerate(bands):
        section=[]
        for i,knee in enumerate(band):
            cut=rounding*(.96+.184*sin(seed+i*6.92))
            before=knee.lerp(band[i-1],cut)
            after=knee.lerp(band[(i+1)%len(band)],cut)
            if level==3 and cut<.14:
                section.append(knee)
                continue
            for t in corner:
                point=before.lerp(knee,t).lerp(knee.lerp(after,t),t)
                section.append(point)
            if not level:
                # Small flakes break the straight ridges between corners.
                span=band[(i+1)%len(band)]-knee
                phi=seed+row*1.837+i*5.323
                normal=span.cross(Z).normalized()
                chip=.009+.037*abs(sin(phi*.722))**6
                section.append(knee+span*(.48+.051*cos(phi))-normal*chip)
        rings.append(section)
    g.rings(rings,slot)


def garden_curve(points,steps):
    """Centrally tangent cubic, passing through every original control."""
    for k in range(len(points)-1):
        a,b,c,d=points[max(0,k-1)],points[k],points[k+1],points[min(k+2,len(points)-1)]
        for j in range(steps):
            t=j/steps
            yield b+(c-a)*(.5*t)+(2*a-5*b+4*c-d)*(.5*t*t)+(3*(b-c)+d-a)*(.5*t*t*t)
    yield points[-1]


def visibility(mesh, rays=18):
    """Short ambient rays, with cosine-weighted corners shared by both faces.
    Ray length is limited in metres. A dark detail socket should not blacken a
    neighbouring roof. Generate once in studio space, shared by every copy.
    """
    tree = BVHTree.FromPolygons([p.co for p in mesh.vertices],
                               [p.vertices[:] for p in mesh.polygons], epsilon=.0001)
    array = np.zeros(len(mesh.vertices), dtype=np.float32)
    spiral = []
    for i in range(rays):
        r = sqrt((i+.5)/rays)
        a = i*2.39996323
        spiral.append((r*cos(a), r*sin(a), sqrt(1-r*r)))
    for i, vertex in enumerate(mesh.vertices):
        p, n = vertex.co, vertex.normal
        if n.length_squared < .6:
            array[i] = .83
            continue
        t = n.cross(Z if abs(n.z)<.86 else X).normalized()
        b = n.cross(t)
        start = p + n*.026
        shadow = 0.
        for x,y,z in spiral:
            _,_,_,distance = tree.ray_cast(start, t*x+b*y+n*z, 5.85)
            if distance is not None:
                shadow += (1.-distance/5.85)**2
        array[i] = max(.22, 1.-.91*shadow/rays)
    return array


class Cast(Model):
    """Build a prop out of lofts, rolled skins and cutouts in local metres."""
    def finish(self, name, size=1, mode=0, shadow=True, angle=.8, wall_depth=0.):
        if name in MODELS:
            raise ValueError("Duplicate mesh "+name)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices,[],self.faces,shade_flat=False)
        mesh.materials.append(SURFACE)
        mesh.update()
        mesh.uv_layers.new(name="Coating")
        ob = bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(ob)
        print(name,len(self.vertices),"vertices",flush=True)
        # The artist decides which bends roll into each other and which become
        # hard paint edges. No geometry modifier at run time.
        mesh.set_sharp_from_angle(angle=angle)
        mesh.update()
        if mesh.validate(verbose=True,clean_customdata=False):
            raise ValueError("Invalid surface in "+name)
        occ = visibility(mesh)
        if wall_depth>0.:
            # At the origin, the mounting surface hides half the sky.
            # Continue the contact across the UV seam and every LOD.
            depth=np.fromiter((p.co.y for p in mesh.vertices),dtype=np.float32)
            near=np.clip(1.+depth/wall_depth,0.,1.)
            # Combine both occluders above the same indirect-light floor
            # as visibility(). At full exposure contact still leaves 49%.
            occ=.22+(occ-.22)*(1.-.659*near*near*(3.-2.*near))
        idx = np.empty(len(mesh.loops),dtype=np.int32)
        mesh.loops.foreach_get("vertex_index",idx)
        coords = np.empty((len(idx),2),dtype=np.float32)
        uv = mesh.uv_layers[0].data
        lengths = np.fromiter((p.loop_total for p in mesh.polygons),dtype=np.int32)
        coords[:,0] = np.repeat(np.array(self.slots,dtype=np.float32)+.25,lengths)
        coords[:,1] = 1.-occ[idx]
        uv.foreach_set("uv",coords.ravel())
        if getattr(self,"grain_chart",False): self.write_grain(mesh)
        self.write_fold(mesh)
        mesh.calc_loop_triangles()
        points = np.empty(len(mesh.vertices)*3,np.float32)
        mesh.vertices.foreach_get("co",points)
        points = points.reshape(-1,3)[:,[0,2,1]]*[1.,1.,-1.]
        tri = np.empty(len(mesh.loop_triangles)*3,np.int32)
        mesh.loop_triangles.foreach_get("vertices",tri)
        MODELS[name] = (points,tri.reshape(-1,3),size,mode,bool(shadow))
        return ob

    def button(self, pos, a, b, radius, depth, finish, n=24):
        r,d = radius,depth
        e = min(r*.26,d*.34)
        self.spin(pos,a,b,[(-d/2,r-e),(-d/2+e,r),(d/2-e,r),(d/2,r-e)],finish,n)

    def swept(self, a, b, r, s, finish, count=12):
        direction = (b-a).normalized()
        t = direction.cross(Z if abs(direction.z)<.91 else Y).normalized()
        u = direction.cross(t)
        rows = [[p+(t*cos(tau*j/count)+u*sin(tau*j/count))*w for j in range(count)]
                for p,w in [(a,r),(b,s)]]
        self.rings(rows,finish)

    def sheet(self, rows, finish):
        """A stitched sheet with open ends, no reverse duplicate triangles."""
        start = len(self.vertices)
        w = len(rows[0])
        for i,row in enumerate(rows):
            assert len(row)==w
            self.vertices.extend(row)
            if i:
                for j in range(w-1):
                    k = start+(i-1)*w+j
                    material = finish(i-1,j) if callable(finish) else finish
                    self.face((k,k+1,k+w+1,k+w),material)

    def plaque(self, p, a, b, corners, depth, finish):
        """Raised embossed panel. Outline in the local (a,b) plane."""
        n = a.cross(b).normalized()
        area = sum(x*y1-x1*y for (x,y),(x1,y1) in zip(corners,corners[1:]+corners[:1]))
        if area<0: corners = corners[::-1]
        self.rings([[p+a*x+b*y+n*z for x,y in corners] for z in (-depth/2,depth/2)],finish)

    def fan(self, pos, a, b, w, d, rim, finish, fins=9):
        """Wide bevel, recessed radiator and curved vanes in a coloured hub."""
        n = a.cross(b).normalized()
        self.disc(pos,n,w,d,ink,28)
        self.hoop(pos+n*d*.51,a,b,w*.94,w*.105,.146,rim,28)
        self.hoop(pos+n*(d*.5+.021),a,b,w*.778,w*.021,.068,silver,28)
        for i in range(fins):
            rows = []
            for j in range(5):
                s = j/4.
                angle = tau*i/fins-.34*s*s
                row = []
                for q in (-.39, .03,.39):
                    t = angle + q*tau/fins
                    row.append(pos+n*(d*.5+.058+q*.17*s)+w*(.161+.58*s)*(a*cos(t)+b*sin(t)))
                rows.append(row)
            self.sheet(rows,gunmetal if i%2 else silver)
        self.button(pos+n*(d*.52+.06),a,b,.266*w,.35,finish,18)
        self.button(pos+n*(d*.52+.23),a,b,.146*w,.17,ink,14)

    def impeller(self,pos,a,b,w,d,rim,finish,fins,level):
        """Bell mouth, swept blades and bearing on the original fan axis.

        The static housing and vanes share one draw. UV2 is the local hub
        in the xy plane after the Blender-to-Godot axis change. A sentinel
        (0, 1) marks the central horizontal vortex on top of a stack.
        """
        axis=a.cross(b).normalized()
        assert a==X and (b==Z and abs(pos.x)>1. or b==Y and pos.x==pos.y==0.)
        pivot=(pos.x,pos.z) if b==Z else (0.,1.)
        self.grain_chart=True
        if not hasattr(self,'skin'):self.skin={}
        steps=(96,64,40,16)[level]
        # Rolled edge of the casing. Cool enamel, narrow bright return
        # and a dark throat to give the blades a readable silhouette.
        lip=[(-.47*d,.99),(-.28*d,1.016),(.392*d,1.016),
             (.49*d+.024,1.004),(.5*d+.085,.983),(.5*d+.13,.952),
             (.5*d+.148,.932),(.5*d+.148,.886),(.5*d+.113,.862),
             (.5*d+.075,.852),(.5*d+.055,.838),(.5*d+.057,.817),
             (.5*d+.071,.795),(.46*d,.781),(.11*d,.776),(.06*d,.76)]
        ids=[range(16),(0,1,2,4,6,7,9,10,12,13,14,15),(0,2,5,7,9,12,15),(0,2,7,15)][level]
        bands=[gunmetal,gunmetal,gunmetal,silver,rim,rim,rim,silver,gunmetal,ink,ink,cobalt,gunmetal,ink,ink]
        rows=[]
        for i in ids:
            height,r=lip[i]
            rows.append([pos+axis*height+w*r*(a*cos(j*tau/steps)+b*sin(j*tau/steps)) for j in range(steps+1)])
        self.sheet(rows,lambda i,j: bands[ids[i]])
        self.disc(pos-axis*(.107*d),axis,w*.793,.35*d,ink,steps)
        if level<=2:
            self.hoop(pos+axis*(d*.5+.086),a,b,w*.83,w*.008,.016,cyan_lamp,steps)
        if level<=1:
            for i in range(12):
                t=i*tau/12
                u=a*cos(t)+b*sin(t)
                edge=axis.cross(u)
                if i%3==0:
                    p=pos+axis*(d*.5+.151)+u*w*.907
                    for j in (-1,0,1):
                        self.box(p+edge*j*w*.058,u*w*.018,edge*w*.011,axis*.013,amber if finish==white_lamp else cobalt)
                else:
                    p=pos+axis*(d*.5+.148)+u*w*.908
                    self.disc(p,axis,w*.018,.034,ink,10 if not level else 6)
                    if not level:self.disc(p+axis*.018,axis,w*.012,.025,silver,6)

        first=len(self.vertices)
        stations=(15,10,6,3)[level]
        if level==0:profile=[(-.5,0.),(-.47,-.61),(-.3,-1.),(0.,-.73),(.32,-.37),(.5,-.12),(.5,.12),(.24,.56),(-.19,.86),(-.43,.71)]
        elif level==1:profile=[(-.5,0.),(-.41,-.82),(-.11,-.91),(.5,-.13),(.5,.11),(.16,.71),(-.36,.74)]
        elif level==2:profile=[(-.5,0.),(-.18,-.9),(.5,-.14),(.5,.12),(-.13,.77)]
        else:profile=[(.5,0.),(-.5,0.)]
        for i in range(fins):
            rows=[]
            for j in range(stations):
                s=j/(stations-1)
                # Chord increases outboard. Give the leading edge a rounded
                # nose and the trailing edge a much thinner section.
                sweep=tau*i/fins-.319*s*s+.04*sin(pi*s)
                width=tau/fins*(.646+.294*s)
                row=[]
                for x,y in profile:
                    t=sweep+x*width
                    r=.182+.569*s-.01*abs(x)*s
                    depth=.358*d+.047+d*(.318*x*(.46+.51*s)+.038*y-.162*x*x)
                    row.append(pos+axis*depth+w*r*(a*cos(t)+b*sin(t)))
                rows.append(row)
            metal=silver if i%3 else gunmetal
            if level==3:self.sheet(rows,metal)
            else:self.rings(rows,metal)
        head=pos+axis*(.5*d+.192)
        if level==3:
            self.disc(head-axis*(.25*d+.055),axis,w*.235,.5*d+.11,finish,steps)
            self.disc(head+axis*.031,axis,w*.143,.076,ink,12)
        else:
            self.spin(head,a,b,[(-.5*d-.108,.226*w),(-.115,.245*w),(-.046,.224*w),(.0,.189*w)],finish,steps)
            self.button(head+axis*.032,a,b,w*.145,.085,ink,steps)
        if level<=2:self.button(head+axis*.081,a,b,w*.086,.042,silver,steps//2)
        if level<=1:
            for j in range(6):
                t=tau*j/6.
                self.disc(head+axis*.016+w*.169*(a*cos(t)+b*sin(t)),axis,w*.012,.041,gunmetal,8)
        for i in range(first,len(self.vertices)):self.skin[i]=pivot

    def flame(self,p,a,b,length,fill):
        """Three swept tongues on a solid badge. Readable from either side."""
        self.plaque(p,a*length,b*length,[
            (-.52,.083),(-.137,.128),(.011,.081),(.161,.123),(.427,.039),
            (.54,-.061),(.431,-.117),(.236,-.138),(-.089,-.119),(.122,-.048),
            (-.34,-.063),(-.108,.02)],length*.006,fill)

    def arc(self,p,a,b,r1,r2,begin,end,depth,finish,n=18):
        w = a.cross(b).normalized()*depth*.5
        rows = []
        for j in range(n+1):
            t = begin+(end-begin)*j/n
            d = a*cos(t)+b*sin(t)
            # Tangent runs counter-clockwise.
            rows.append([p+d*r1+w,p+d*r2+w,p+d*r2-w,p+d*r1-w])
        self.rings(rows,finish)


def export(collection, stages, geometry_only=False):
    import importlib
    module = importlib.import_module(collection)
    MODELS.clear()
    bpy.ops.object.select_all(action="DESELECT")
    palette_rng.seed(201+sum(map(ord,collection)))
    module.model()
    for name in MODELS:
        bpy.data.objects[name].select_set(True)
    lib_name = collection.capitalize()
    base = OUT/(lib_name+".glb")
    result = bpy.ops.export_scene.gltf(
        filepath=str(base), export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_vertex_color='ACTIVE', export_cameras=False, export_lights=False, export_animations=False)
    assert "FINISHED" in result
    if geometry_only:
        print("Updated",lib_name,"geometry. All existing placements kept.",flush=True)
        return
    used = set()
    for key in stages:
        plan = Setting(key,MODELS)
        module.place(plan)
        used.update(plan.write(lib_name))
    # Each _Form mesh is imported into an index buffer on its base mesh.
    used.update(k for k in MODELS if "_Form" in k and k.split("_Form")[0] in used)
    if set(MODELS)-used:
        raise ValueError("Unused detail objects "+str(sorted(set(MODELS)-used)))
    print("KIT",lib_name,sum("_Form" not in k for k in used),"models",sum(len(m[1]) for m in MODELS.values()),"triangles",flush=True)


if __name__=="__main__":
    sys.modules["atelier"] = sys.modules[__name__]
    OUT.mkdir(exist_ok=True,parents=True)
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else ["all"]
    for collection,stages in COURSES.items():
        if collection in args or "all" in args:
            export(collection,stages,"--geometry-only" in args)
    print("Environment complete",flush=True)
