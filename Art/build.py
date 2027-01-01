import json
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector


ROOT = Path(__file__).resolve().parent
TAU = math.tau
RIGHT, FORWARD, UP = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def material(name, rgb, metal=0.0, rough=0.45, emission=0.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    inputs = mat.node_tree.nodes.get('Principled BSDF').inputs
    inputs['Base Color'].default_value = (*rgb, 1)
    inputs['Metallic'].default_value = metal
    inputs['Roughness'].default_value = rough
    inputs['Coat Weight'].default_value = coat
    if emission:
        inputs['Emission Color'].default_value = (*rgb, 1)
        inputs['Emission Strength'].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


class Geometry:
    def __init__(self):
        self.vertices = []
        self.faces = []
        self.slots = []

    def face(self, indices, slot=0):
        self.faces.append(indices)
        self.slots.append(slot)

    def box(self, center, half_x, half_y, half_z, slot=0):
        if half_x.cross(half_y).dot(half_z) < 0:
            half_x = -half_x
        base = len(self.vertices)
        for height in (-half_z, half_z):
            for lateral, depth in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                self.vertices.append(center + height + lateral * half_x + depth * half_y)
        for side in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.face([base + index for index in side], slot)

    def rings(self, rows, slot=0, caps=True):
        base = len(self.vertices)
        count = len(rows[0])
        for row in rows:
            self.vertices.extend(row)
        for level in range(len(rows) - 1):
            for side in range(count):
                first = base + level * count + side
                second = base + level * count + (side + 1) % count
                self.face((first, second, second + count, first + count), slot)
        if caps:
            self.face(list(reversed(range(base, base + count))), slot)
            self.face(list(range(len(self.vertices) - count, len(self.vertices))), slot)

    def finish(self, name, materials, smooth=False, bevel=0):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.vertices, [], self.faces)
        for mat in materials:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', self.slots)
        if smooth:
            mesh.polygons.foreach_set('use_smooth', [True] * len(self.faces))
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        if bevel:
            mod = obj.modifiers.new('Edge highlights', 'BEVEL')
            mod.width, mod.segments = bevel, 3
            mod.harden_normals = True
        return obj


def road_uv(obj, start, stride):
    mesh = obj.data
    layer = mesh.uv_layers.get('Road') or mesh.uv_layers.new(name='Road')
    for loop in mesh.loops:
        row, column = divmod(loop.vertex_index, stride)
        lateral = 0 if column < stride // 2 else 1
        layer.data[loop.index].uv = (lateral, 1 - (start + row) / 8)


def landmarks(frames, mats):
    cube = Geometry()
    pos, right, forward, up, width = frames[90]
    center = pos - right * 89 + up * 14
    cube.box(center, right * 57, forward * 57, up * 57, 1)
    for normal, tangent in ((-forward, right), (right, forward)):
        for column in range(-6, 7):
            for row in range(-6, 7):
                key = (row * 31 + column * 17) % 23
                panel = center + tangent * (column * 8.7) + up * (row * 8.7) + normal * 57
                depth = .4 + key * .046
                cube.box(panel, tangent * 4.25, -normal * depth, up * 4.25, 9 if key % 4 else 1)
                if key < 4:
                    cube.box(panel + normal * depth + up * 2.6, tangent * .26, -normal * .1, up * .45, 10)
    cube.finish('VoltVault', mats, bevel=.09)

    for index, side in ((326, -1), (349, -1), (1114, 1), (1138, 1)):
        pos, right, forward, up, width = frames[index]
        center = pos + right * side * 54
        tower = Geometry()
        def ring(radius, height):
            return [center + UP * height + radius * (RIGHT * math.cos(step * TAU / 40) + FORWARD * math.sin(step * TAU / 40)) for step in range(40)]
        tower.rings([ring(20, -95), ring(19, -8), ring(15, 1), ring(15, 18)], 4)
        for row in range(3):
            lower, upper = (ring(15, 18 + level * 2.36) for level in (row, row + 1))
            base = len(tower.vertices)
            tower.vertices.extend(lower + upper)
            for step in range(40):
                first, second = base + step, base + (step + 1) % 40
                tower.face([first, second, second + 40, first + 40], 1 if (step + row) % 2 else 6)
        tower.rings([ring(15, 25), ring(15, 30), ring(18, 32), ring(18, 33)], 2)
        tower.rings([ring(18.1, 31.8), ring(18.1, 32.1)], 8, False)
        tower.rings([ring(17, 33), ring(14, 34), ring(6, 36)], 9)
        tower.box(center + UP * 39, RIGHT * .12, FORWARD * .12, UP * 4, 2)
        tower.box(center + UP * 43, RIGHT * .32, FORWARD * .32, UP * .45, 10)
        tower.finish(f'CheckerTower_{index}', mats)

    for index, lamp in ((280, 3), (343, 5), (383, 5), (1084, 3), (1143, 5), (1182, 5)):
        pos, right, forward, up, width = frames[index]
        right = Vector((right.x, right.y, 0)).normalized()
        forward = UP.cross(right)
        gate = Geometry()
        path = [(-17, -5)]
        for side in (-1, 1):
            for step in range(13):
                angle = math.pi * .5 * (step if side < 0 else 12 - step) / 12
                path.append((side * (12 + 5 * math.cos(angle)), 23 + 5 * math.sin(angle)))
        path.append((17, -5))
        for side in (-1, 1):
            foot = pos + right * side * 17 - UP * 5
            depth = (foot.z + 80) * .5
            gate.box(foot - UP * depth, right * 1.1, forward * 1.12, UP * depth, 9)
            gate.box(foot - UP * .6, right * 1.5, forward * 1.5, UP * .7, 2)
            gate.box(foot - UP * 1.35, right * 1.45, forward * 1.45, UP * .09, lamp)
        for start, end in zip(path, path[1:]):
            first, second = [pos + right * lateral + UP * height for lateral, height in (start, end)]
            axis = (second - first) * .5
            across = axis.cross(forward).normalized()
            middle = first + axis
            gate.box(middle, across * 1.04, forward * .95, axis * 1.07, 1)
            for offset, slot in ((-.52, 8), (0, lamp)):
                gate.box(middle - forward * .98 + across * offset, across * (.075 if offset else .29), forward * .06, axis * 1.04, slot)
        gate.finish(f'FlightGate_{index}', mats)

    tunnel = Geometry()
    for index in [*range(28, 55), *range(1544, 1570)]:
        pos, right, forward, up, width = frames[index]
        tunnel.box(pos + up * 11, right * (width + 9), forward * 1.15, up * 1.3, 9)
        for side in (-1, 1):
            foot = pos + right * side * (width + 2)
            slope = (up + right * side * .44).normalized()
            lateral = slope.cross(forward)
            if lateral.dot(right) < 0:
                lateral = -lateral
            tunnel.box(foot + up * 4.6 + right * side * 2, lateral * 1.2, forward * 1.12, slope * 6, 4)
            wall = foot + up * 4.6 + right * side * .64
            tunnel.box(wall, lateral * .065, forward * .94, slope * 5.3, 12)
            for height in (-4.9, 4.9):
                tunnel.box(wall + slope * height, lateral * .21, forward * 1.12, slope * .35, 1)
            if index % 4 == 0:
                tunnel.box(wall, lateral * .19, forward * .13, slope * 5, 2)
        if index % 3 == 0:
            tunnel.box(pos + up * 9.6, right * 1.5, forward * .85, up * .15, 8)
    tunnel.finish('CubeUnderpasses', mats)

    signs = Geometry()
    for index in (581, 590, 599, 767, 775, 783, 933, 941):
        pos, right, forward, up, width = frames[index]
        direction = 1 if (frames[index + 14][0] - pos).dot(right) > 0 else -1
        center = pos - right * direction * (width + 5) + up * 4.5
        normal = (right * direction - forward).normalized()
        tangent = UP.cross(normal).normalized()
        signs.box(center, tangent * 6, normal * .32, -UP * 3.4, 1)
        signs.box(center - UP * 44, tangent * .4, normal * .4, UP * 41, 9)
        for marker in (-4, 0, 4):
            for side in (-1, 1):
                axis = UP * 1.42 - tangent * side * direction * 1.05
                signs.box(center + normal * .36 + tangent * marker + UP * side * 1.42, axis.cross(normal).normalized() * .58, normal * .065, axis, 11)
    signs.finish('BendMarkers', mats)


def track():
    samples = json.loads((ROOT / 'Tracks/route.json').read_text())
    frames = []
    for sample in samples:
        origin, right, up = (Vector(sample[start:start + 3]) for start in (1, 4, 7))
        frames.append((origin, right, up.cross(right), up, sample[0]))
    mats = [material('Basalt asphalt', (.048, .063, .088), .08, .7),
            material('Anodized graphite', (.062, .084, .12), .6, .29),
            material('Aluminium', (.48, .55, .63), .55, .34),
            material('Blue side light', (.025, .19, 1), emission=2.2),
            material('Cast concrete', (.39, .41, .41), .02, .78),
            material('Pink side light', (1, .004, .19), emission=2.2),
            material('Porcelain', (.84, .89, .94)),
            material('Observation glass', (.012, .083, .14), .5, .15),
            material('White side light', (.82, .91, 1), emission=1.6),
            material('Cube panels', (.075, .078, .097), .38, .45),
            material('Navigation amber', (1, .19, .022), emission=4),
            material('Turn indicator', (.03, 1, .011), emission=2.6),
            material('Diffuser', (.48, .46, .32), rough=.76, emission=.23)]
    landmarks(frames, mats)
    cross = [(0, 0, 0), (.04, .14, 1), (.08, .39, 2), (.14, .49, 1),
             (.15, .62, 3), (.16, .66, 1), (.17, .69, 8), (.19, .76, 1), (.5, .76, 2),
             (.55, -.85, 1), (-.1, -1.18, 1)]
    section = [(-1, offset, height, slot) for offset, height, slot in reversed(cross)]
    section += [(1, offset, height, slot) for offset, height, slot in cross]
    for start in range(0, len(frames), 100):
        road, details = Geometry(), Geometry()
        stride = len(section)
        for index in range(start, min(start + 100, len(frames)) + 1):
            pos, right, forward, up, width = frames[index % len(frames)]
            for side, offset, height, slot in section:
                road.vertices.append(pos + right * (side * (width + offset)) + up * height)
            if index == start or 303 < index <= 400 or 1107 < index <= 1198:
                continue
            base = (index - start - 1) * stride
            for column in range(stride):
                first = base + column
                second = base + (column + 1) % stride
                slot = section[column if column < stride // 2 else (column + 1) % stride][3]
                if slot == 3:
                    slot = 8 if index < 58 or index > 1550 else 5 if 400 <= index <= 550 or 1198 <= index <= 1240 else 3
                road.face((first, second, second + stride, first + stride), slot)
            if index % 4 == 0:
                for side in (-1, 1):
                    details.box(pos + right * (width + .32) * side + up * .4, right * .25, forward * .09, up * .39, 2)
                    details.box(pos + right * (width + .05) * side + up * .55, right * .04, forward * .12, up * .075, 8)
            if index % 16 == 0:
                for side in (-1, 1):
                    center = pos + right * side * (width - 3)
                    details.box(center - UP * 41, RIGHT * 1.45, FORWARD * 1.45, UP * 39.95, 2)
                    details.box(center - UP * 3, RIGHT * 1.64, FORWARD * 1.64, UP * .52, 4)
        if road.faces: road_uv(road.finish(f'Viaduct_{start}', mats), start, stride)
        if details.faces: details.finish(f'Supports_{start}', mats)
    gallery = Geometry()
    for index in range(410, 439):
        pos, right, forward, up, width = frames[index]
        ceiling = pos + up * 12
        gallery.box(ceiling, right * (width + 3), forward * 1.17, up * .85, 4)
        for side in (-1, 1):
            wall = pos + right * side * (width + 1.8)
            gallery.box(wall + up * 8.8, right * .72, forward * 1.13, up * 2.5, 4)
            gallery.box(wall + up * 6.28, right * .76, forward * 1.13, up * .12, 1)
            gallery.box(ceiling + right * side * 7 - up * .92, right * .22, forward * .91, up * .09, 8)
            if index % 4 == 2:
                gallery.box(wall + up * 3.8, right * 1.1, forward * .78, up * 6.5, 4)
                gallery.box(wall - right * side * 1.11 + up * 4, right * .04, forward * .21, up * 3.8, 5)
        if index % 4 == 2:
            gallery.box(ceiling - up * 1.3, right * (width + 2.9), forward * .68, up * .45, 2)
            gallery.box(ceiling - up * 1.78, right * width, forward * .16, up * .045, 5)
    gallery.finish('ConcreteGallery_820', mats, bevel=.065)
    for index in (0, 519):
        pos, right, forward, up, width = frames[index]
        arch = Geometry()
        for side in (-1, 1):
            foot = pos + right * (width + 1.5) * side
            for depth in (-1, 1):
                arch.box(foot + up * 4 + forward * depth, right * .52, forward * .38, up * 5.5, 2)
                arch.box(foot + up * 4 + forward * depth - right * side * .54, right * .04, forward * .2, up * 4, 3)
            arch.box(foot + up * 8.5, right * 1.1, forward * 1.6, up * 1.25, 4)
        arch.box(pos + up * 8.7, right * (width + 1), forward * .96, up * .96, 1)
        arch.box(pos + up * 7.75, right * width, forward * .98, up * .055, 3)
        for lamp in range(-8, 9):
            arch.box(pos + up * 8.7 + right * lamp * 1.12, right * .41, forward * 1, up * .29, 5 if index else 3)
        if index == 0:
            for tile in range(-10, 10):
                for row in range(2):
                    arch.box(pos + right * (tile + .5) + forward * row + up * .015, right * .5, forward * .5, up * .012, 6 if (tile + row) % 2 else 1)
        arch.finish(f'Gantry_{index}', mats, bevel=.045)
    rng = random.Random(357)
    stone = [material('Ironstone', (.32, .107, .058)), material('Ochre', (.46, .205, .096)),
             material('Shale', (.18, .079, .074)), material('Sandstone', (.55, .293, .165))]
    ground = Geometry()
    ground.box(Vector((-240, -220, -78)), RIGHT * 2400, FORWARD * 2400, UP * 2)
    ground.finish('Basin', [stone[1]])
    for start in range(0, len(frames), 160):
        rocks, industry = Geometry(), Geometry()
        for index in range(start, min(start + 160, len(frames)), 12):
            pos, right, forward, up, width = frames[index]
            horizontal = Vector((right.x, right.y, 0)).normalized()
            for side in (-1, 1):
                canyon = 1200 <= index <= 1500 or 660 <= index <= 825
                for distance in ([rng.uniform(36, 60), rng.uniform(135, 245)] if canyon else [rng.uniform(160, 285)]):
                    center = pos + horizontal * distance * side
                    radius = distance * rng.uniform(.28, .51)
                    if any((other[0].xy - center.xy).length < radius + 16 for other in frames[::5]):
                        continue
                    height = rng.uniform(12, 48) if canyon else rng.uniform(-28, 12)
                    height = max(height, -65 - pos.z)
                    if 490 < index < 720 and distance < 70: continue
                    rim = [Vector((math.cos(step * TAU / 11), math.sin(step * TAU / 11), 0)) * rng.uniform(.8, 1.1) for step in range(11)]
                    layers = []
                    for fraction, scale in ((0, 1), (.56, .96), (.69, .76), (.72, .81), (.87, .69), (.96, .66), (1, .53)):
                        level = -80 + (pos.z + height + 80) * fraction
                        layers.append([Vector((center.x, center.y, level)) + ray * radius * scale + UP * rng.uniform(-1.6, 1.6) for ray in rim])
                    for layer, slot in enumerate((2, 0, 1, 0, 1, 3)):
                        rocks.rings(layers[layer:layer + 2], slot, False)
                    rocks.face(list(range(len(rocks.vertices) - 11, len(rocks.vertices))), 3)
                if 1100 < index < 1190 and side == 1 and index % 36 == 0:
                    center = pos + horizontal * side * 22
                    height = rng.uniform(14, 42)
                    industry.box(center + UP * (height - 80) / 2, RIGHT * 4, FORWARD * 4, UP * (height + 80) / 2, 1)
                    for floor in range(6):
                        top = center + UP * (height - floor * 3.1)
                        industry.box(top, RIGHT * 5.5, FORWARD * 5.5, UP * .46, 2)
                        industry.box(top - UP * 1.6, RIGHT * 5, FORWARD * 5, UP * 1, 7)
                        industry.box(top - UP * .5, RIGHT * 5.25, FORWARD * 5.25, UP * .08, 3 if floor % 3 else 5)
                    industry.box(center + UP * (height + 4), RIGHT * .13, FORWARD * .13, UP * 4, 2)
                    industry.box(center + UP * (height + 8), RIGHT * .21, FORWARD * .21, UP * .35, 5)
        if rocks.faces: rocks.finish(f'Mesa_{start}', stone)
        if industry.faces: industry.finish(f'Refinery_{start}', mats)


def vehicle():
    mats = [material('Pacific enamel', (.012, .18, .63), .48, .2, coat=.85),
            material('Smoked canopy', (.012, .045, .074), .6, .105, coat=.9),
            material('Satin alloy', (.62, .72, .8), .78, .26),
            material('Carbon', (.014, .019, .027), .28, .4),
            material('Surf white', (.85, .94, 1), .08, .24, coat=.5),
            material('Sunburst', (1, .46, .018), .27, .25),
            material('Tail', (1, .012, .003), emission=3.5),
            material('Daylight', (.48, .87, 1), emission=4),
            material('Rubber', (.012, .013, .016), .01, .79)]

    def shell(name, profile, slot, power=.48, x_offset=0):
        def curve(value):
            return math.copysign(abs(value) ** power, value)
        geometry = Geometry()
        rings = []
        for depth, center, width, height in profile:
            rings.append([Vector((x_offset + width * curve(math.cos(step * TAU / 48)), depth,
                                  center - height * curve(math.sin(step * TAU / 48)))) for step in range(48)])
        geometry.rings(rings, slot)
        obj = geometry.finish(name, mats, smooth=True)
        mod = obj.modifiers.new('Curvature', 'SUBSURF')
        mod.levels = mod.render_levels = 2
        return obj

    shell('Shell', [(-2.28, .06, .84, .19), (-2.26, .06, .96, .24), (-2.03, .06, 1, .29),
                    (-1.4, .15, 1.015, .24), (-.94, .11, .99, .25), (-.77, .01, .94, .35),
                    (0, -.015, .92, .35), (.78, .02, .95, .34), (1.04, .15, 1, .24),
                    (1.4, .17, 1.015, .24), (1.86, .1, .985, .27), (2.18, .025, .93, .23),
                    (2.36, .02, .74, .155), (2.39, .02, .46, .13)], 0, .36)
    shell('Canopy', [(.09, .33, .74, .045), (.28, .44, .87, .27), (.56, .52, .89, .38),
                     (1.05, .56, .89, .4), (1.42, .52, .91, .36), (1.94, .36, .91, .17),
                     (2.19, .23, .7, .015)], 1, .58)
    shell('Roof', [(.23, .64, .64, .023), (.43, .853, .72, .048), (.84, .944, .71, .042),
                   (1.2, .91, .68, .04), (1.58, .766, .53, .022)], 0)
    shell('Splitter', [(1.72, -.18, .87, .047), (2.17, -.209, 1, .055), (2.46, -.19, .68, .03)], 3)
    trim = Geometry()

    def detail(center, size, slot, angle=0):
        across = RIGHT * math.cos(angle) + FORWARD * math.sin(angle)
        trim.box(Vector(center), across * size[0] / 2, UP.cross(across) * size[1] / 2, UP * size[2] / 2, slot)

    detail((0, -2.266, .065), (1.74, .092, .234), 3)
    detail((0, -2.32, .136), (1.64, .024, .031), 6)
    detail((0, -2.19, -.221), (1.86, .27, .104), 3)
    detail((0, -1.03, .352), (1.59, 2.12, .055), 3)
    for fin in range(-5, 6):
        detail((fin * .139, -2.13, -.288), (.022, .39, .122), 2)
    for side in (-1, 1):
        shell(f'Board_{side}', [(-2.15, .53, .025, .01), (-1.95, .464, .21, .046),
                                (-1.48, .45, .33, .05), (-.68, .45, .34, .05),
                                (-.22, .47, .27, .046), (.09, .56, .025, .01)], 4, .84, side * .416)
        for offset, width, slot in ((0, .085, 5), (.091, .026, 0)):
            detail((side * (.416 + offset), -1.05, .499), (width, 1.67, .013), slot)
        detail((side * .905, -1.04, .36), (.092, 2.25, .098), 2)
        detail((side * .93, 0, -.075), (.077, 1.79, .217), 2)
        detail((side * .956, 0, .066), (.042, 1.72, .052), 5)
        detail((side * .958, 0, -.267), (.068, 1.77, .094), 3)
        detail((side * .854, .45, .496), (.072, .097, .4), 0)
        detail((side * .573, 2.309, .064), (.576, .094, .064), 7, -side * .265)
        for light in range(4):
            detail((side * (.462 + light * .108), -2.322, .025), (.064, .035, .085), 6)
        for vent in range(6):
            detail((side * .975, -.51 + vent * .067, -.065), (.025, .026, .117), 3)
    trim.finish('Brightwork', mats, bevel=.012)
    for axle, width in ((1, .32), (-1, .4)):
        for side in (-1, 1):
            wheel = Geometry()

            def lathe(profile, slot):
                rows = [[Vector((depth * side, math.cos(index * TAU / 64) * radius,
                                 math.sin(index * TAU / 64) * radius)) for index in range(64)]
                        for depth, radius in profile]
                wheel.rings(rows if side > 0 else rows[::-1], slot)

            edge = width / 2
            lathe([(-edge, .36), (-edge + .025, .407), (-edge + .05, .42),
                   (edge - .05, .42), (edge - .025, .407), (edge, .36)], 8)
            lathe([(edge, .33), (edge + .014, .323), (edge + .015, .289), (edge + .002, .28)], 2)
            lathe([(edge + .003, .28), (edge + .006, .28)], 3)
            lathe([(edge + .008, .091), (edge + .04, .077)], 5)
            for spoke in range(10):
                angle = TAU * spoke / 10
                ray = FORWARD * math.cos(angle) + UP * math.sin(angle)
                wheel.box(RIGHT * side * (edge + .012) + ray * .18, RIGHT * .012, ray * .114, RIGHT.cross(ray) * .017, 2)
            name = ('Front' if axle > 0 else 'Rear') + ('Left' if side < 0 else 'Right')
            obj = wheel.finish(name, mats, bevel=.004)
            obj.location = (.88 * side, 1.36 * axle, -.27)


def save_model(path, generate):
    target = ROOT / path
    if target.exists():
        raise FileExistsError(f'Protecting existing Blender work: {target}')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    generate()
    print(path, len(bpy.context.scene.objects), 'objects')
    bpy.ops.wm.save_as_mainfile(filepath=str(target), compress=True)


if __name__ == '__main__':
    if sys.argv[-1] == 'track':
        save_model('Tracks/Challenge.blend', track)
    elif sys.argv[-1] == 'car':
        save_model('Vehicles/Reefline.blend', vehicle)