"""Verify the placed grove against the exported meshes, including far LODs.

Run under Blender after atelier.py -- orchard. Test every prop index buffer
against the racing envelope. A mounted plant must still touch the same host
when another viewport chooses a different level for the tree or the plant.
"""
from pathlib import Path
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from habitat import Habitat, Library
from setting import COURSES, OUT, Setting, read, angle
from plant_sweep import Road, blocked, foliage_motion


HOSTS = "Strangler Loam RootArch FigArch Buttress"
HABITAT = HOSTS + " Karst Basalt Crag Butte Stack Ridge Tor WildBridge CrownVault CanopyCut"
ATTACHED = {
    "WingRoot": ("Loam",), "LoopRoot": ("Loam",), "ForkRoot": ("Loam",),
    "BracketFungus": ("Strangler","FigArch","RootArch","Buttress"),
    "Liana": tuple(HABITAT.split()), "Bromeliad": tuple(HABITAT.split()),
    "RockLily": tuple(HABITAT.split())
}


def terrace(meshes):
    """The gust shader moves a blade from its root to its free tip.
    The midrib and rolled edges of both ends must stay put at LOD changes.
    """
    for name, count in (("Sisal",17),("Calathea",12),("Banana",7)):
        previous = None
        for suffix in ("","_Form1","_Form2","_Form3"):
            label = name+suffix
            coords = meshes.table(meshes.shapes[label]["attributes"]["TEXCOORD_1"])
            xyz, _ = meshes.geometry(label)
            anchor = np.isin(coords[:,0],(-1.,0.,1.)) & np.isin(coords[:,1],(0.,1.))
            if name=="Banana":
                slot=meshes.table(meshes.shapes[label]["attributes"]["TEXCOORD_0"])[:,0]
                anchor &= slot<12.
            points = set(map(tuple,np.column_stack((xyz[anchor],coords[anchor]))))
            if len(points)!=count*6 or (previous is not None and points!=previous):
                raise ValueError(f"{label} has missing or displaced blade anchors")
            previous = points
        print(name, len(previous), "blade anchors at all four levels", flush=True)


def turn_outward(scene,road,levels,pose,orient,geometry):
    """Leave every root in place. If needed, find the smallest turn around
    the local trunk that clears the camera with the full new leaf spread."""
    sway=np.array([.524,.323,.158])
    extent=max(np.linalg.norm(part[0],axis=1).max() for part in geometry)+1.
    near=road.candidates(pose[3],extent*np.linalg.norm(pose[:3],ord=2))
    choices=[0]
    if orient:choices.extend(n*side for n in range(1,181) for side in (-1,1))
    for degrees in choices:
        current=pose.copy()
        if degrees:current[:3]=angle(np.deg2rad(degrees))@pose[:3].astype(float)
        m=current.astype(float)
        if any(blocked(near,part,m,sway) is not None for part in geometry):continue
        if not all(scene.safe("Acacia"+s,m) for s in reversed(levels)):continue
        if degrees:pose[:3]=current[:3]
        return degrees
    return None


def vine_contacts(meshes):
    """Check all 84 single blades against their stems, even in a gust."""
    from audit_footings import portions, clusters
    from mathutils.bvhtree import BVHTree
    for level in range(4):
        name = "Liana"+("_Form"+str(level) if level else "")
        data = meshes.shapes[name]
        v, tri = meshes.geometry(name)
        slots = np.floor(meshes.table(data["attributes"]["TEXCOORD_0"])[:, 0]).astype(int)
        stems = np.isin(slots[tri], [27, 29])
        assert (stems.min(1)==stems.max(1)).all()
        def pieces(p, faces):
            ids = np.unique(faces)
            return list(portions(p[ids], np.searchsorted(ids, faces)))

        wood, blades = tri[stems[:,0]], tri[~stems[:,0]]
        for k in range(13):
            p = v.astype(float)
            if k:
                # Match form 2 in grove.gdshaderinc. Every vertex uses the
                # same field, independent of its coating and branch ID.
                x, y, z = v.T
                t = (k-1)*1.473
                f = np.clip((-y-.04)/12.96, 0., 1.)
                gain = .21*f*f*(3.-2.*f)
                p[:,0] += gain*(np.sin(t+.28*y+x*.137)+.34*np.sin(t*2.15+.81*z))
                p[:,2] += gain*np.cos(t*.79+.277*x)*.71
            groups = clusters(pieces(p, wood))
            assert len(np.unique(groups))==1, (name, k, "loose stem")
            support = BVHTree.FromPolygons(p.tolist(), wood.tolist(), all_triangles=True)
            leaves = pieces(p, blades)
            assert len(leaves)==84, (name, k, len(leaves))
            for j, (_, leaf, _, _) in enumerate(leaves):
                assert support.overlap(leaf), (name, k, j, "detached blade")
        print(name, "84 attached blades across 13 poses", flush=True)


def audit(key, meshes, orient=False):
    models = {}
    scene = Setting(key, models)
    walls = Habitat(scene, HABITAT)
    info, raw = read(OUT / (key+".decor"))
    if info["course"]!=key or info["kit"]!="Orchard": raise ValueError("Wrong grove "+key)
    transforms = raw.reshape(-1,4,3).copy()
    cursor = checks = contacts = 0
    issues = []
    for name, (count, size, mode, shadow) in info["models"].items():
        poses = transforms[cursor:cursor+count]
        cursor += count
        if name not in ATTACHED and name not in ("Acacia","FigGarden"): continue
        levels = ("","_Form1","_Form2","_Form3")
        for suffix in levels:
            label = name+suffix
            vertices, faces = meshes.geometry(label)
            if not np.isfinite(vertices).all(): raise ValueError("Malformed geometry "+label)
            models[label] = vertices, faces, size, mode, shadow
            if name=="Acacia":continue
            for index, pose in enumerate(poses):
                checks += 1
                if not scene.safe(label,pose.astype(float)):
                    issues.append(("intrusion",label,index))
        if name=="Acacia":
            road=Road(scene)
            geometry=[foliage_motion(meshes,"Acacia",k,models["Acacia"+levels[k]])
                      for k in reversed(range(len(levels)))]
            for index, pose in enumerate(poses):
                checks+=len(levels)
                turn=turn_outward(scene,road,levels,pose,orient,geometry)
                if turn is None:issues.append(("intrusion",name,index))
                elif turn:print(key,name,index,"rotated",turn,"degrees")
        if name in ATTACHED:
            for index, pose in enumerate(poses):
                contacts += 1
                if not walls.mounted(name,pose,ATTACHED[name]):
                    issues.append(("detached",name,index))
                if name=="BracketFungus" and not walls.clean_bark(name,pose,ATTACHED[name]):
                    issues.append(("pierced",name,index))
        print(key, name, count, "placements,", len(levels), "levels", flush=True)
    if cursor!=len(transforms): raise ValueError("Truncated placement data "+key)
    for name in (*ATTACHED,"Acacia","FigGarden"):
        if name not in models: issues.append(("missing",name))
    print(key, checks, "clearance checks,", contacts, "mounts,", len(issues), "issues", flush=True)
    if issues: raise RuntimeError(f"{key} invalid grove placements {issues[:16]}")
    if not np.array_equal(transforms.reshape(-1),raw):
        assert orient
        path=OUT/(key+".decor")
        original=path.read_bytes()
        return path,original[:-raw.nbytes]+transforms.astype("<f4").tobytes()
    return None


if __name__=="__main__":
    terrace(Library())
    meshes = Library(OUT / "Orchard.glb")
    vine_contacts(meshes)
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    assert args in ([],["--orient"],["--strict"])
    plans=[audit(key,meshes,"--orient" in args) for key in COURSES["orchard"]]
    for path,b in filter(None,plans):path.write_bytes(b)
