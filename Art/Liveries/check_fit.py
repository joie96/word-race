"""Audit the saved Blender add-ons against the original chassis, not a box.
Run with Blender in background mode. The nominal tyre check samples vertices
and polygon centres. The mount check ignores details under 50 mm (fasteners).
"""
from pathlib import Path
from math import sin, cos
import sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from fleet import CARS
from sampling import Shell


def inspect_tires(car, vertices, faces):
    axles = car.axles
    centers = [sum((vertices[i] for i in f), Vector()) / len(f) for f in faces]
    x, y, z = np.array(vertices + centers).T
    for axle, r, track, width, yaw in (
        (axles.front_axle, axles.front_radius, axles.front_half_track, axles.front_width,
         (-.36, -.18, 0., .18, .36)),
        (-axles.rear_axle, axles.rear_radius, axles.rear_half_track, axles.rear_width, (0.,)),
    ):
        for sign in (-1, 1):
            dx, dy = x - track * sign, y - axle
            for angle in yaw:
                along = dx * sin(angle) + dy * cos(angle)
                side = abs(dx * cos(angle) - dy * sin(angle))
                # Rounded shoulder of the standard tread. Allow 3 mm for sampling.
                overlap = np.minimum(width * .5 - side, r - np.hypot(along, z - r))
                worst = np.max(overlap - .52 * np.maximum(0., side - width * .5 + .056))
                if worst > .003:
                    yield f"wheel at x={track*sign:.3f}, y={axle:.3f}, yaw={angle}, overlap {1000*worst:.1f} mm"


def inspect_mounts(car, vertices, faces):
    # A brace, foot, end plate and wing may be separate mesh islands.
    # Join islands in contact, then test for a path back to the body.
    parent = list(range(len(vertices)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for face in faces:
        for i in face[1:]:
            parent[find(i)] = find(face[0])
    mesh = BVHTree.FromPolygons(vertices, faces, epsilon=.002)
    for i, j in mesh.overlap(mesh):
        parent[find(faces[i][0])] = find(faces[j][0])
    anchored = {find(faces[i][0]) for i, j in mesh.overlap(car.cast)}
    if not anchored:
        yield 'no mount touches the body'
    loose = {}
    for i, vertex in enumerate(vertices):
        group = find(i)
        if group not in anchored:
            loose.setdefault(group, []).append(vertex)
    for group in loose.values():
        points = np.array(group)
        span = np.ptp(points, axis=0)
        if max(span) >= .05:
            yield f"unattached at {points.mean(axis=0).round(3)}, size {span.round(3)}"


def check():
    bpy.ops.wm.open_mainfile(filepath=str(HERE/'Bodyshop.blend'), load_ui=False, use_scripts=False)
    # Loading a vehicle closes the preceding file. Keep independent mesh data.
    kits = {}
    for obj in bpy.context.scene.objects:
        if not obj.name.startswith('Kit'):
            continue
        matrix = obj.matrix_world.to_3x3()  # Discard only the gallery translation.
        kits[obj.name] = ([matrix @ v.co for v in obj.data.vertices],
                          [tuple(f.vertices) for f in obj.data.polygons])
    findings = []
    for spec in CARS:
        car = Shell(spec)
        for slot in (2, 3, 4):
            name = f"Kit{spec.number:02d}_{slot}"
            vertices, faces = kits.pop(name)
            for vertex in vertices:
                vertex.z -= car.ground
            for inspect in (inspect_tires, inspect_mounts):
                findings.extend(f"{name} {spec.name}: {issue}" for issue in inspect(car, vertices, faces))
    if kits:
        raise ValueError(f'Unexpected bodywork {list(kits)}')
    if findings:
        raise ValueError('\n'.join(findings))
    print(f'FIT OK {3*len(CARS)} kits, five steering samples and mounting checks on both sides')


if __name__ == '__main__':
    check()
