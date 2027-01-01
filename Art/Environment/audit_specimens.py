"""Check the real Godot tree batches and animated schools in Blender.

Read only the native instance placements emitted by test_specimens.gd and
the mesh streams from specimens.mjs. Share driving_zone with clearance.py.
Never move a road or remove an instance here.
"""
from pathlib import Path
import json
import os
import struct
import sys
import re
import collections
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT / 'Art'))
from clearance import parse, mesh, driving_zone, RES
from encounters import ENVELOPES,dive_sites
FOLDER = Path(os.environ.get("WR_KIT",ROOT / "Build/Work26/FieldTrip")) / "assemblies"


# Static bounds already include all authored levels. Pad in the hull's
# local frame for drift, roll and propeller sweep over the whole cycle.
TRAVEL = {
    "Shuttle": np.array([3.56,2.89,10.81]),
    "Orbiter": np.array([2.84,4.18,2.72]),
    "Nautilus": np.array([1.78,2.05,3.95]),
    "Lifeboat": np.array([.48,1.92,.52]),
}


def arrangements():
    text=(ROOT / "Game/world/specimens.gd").read_text(encoding="utf-8")
    entries={}
    for line in text.splitlines():
        m=re.match(r'\s*"([A-Za-z0-9]+)":\["([a-z0-9-]+)",(\[.*?\]),[\d.]+,[\d.]+,\d+,([\d.]+),',line)
        if m:
            label,name,parts,wind=m.groups()
            entries[label]=(name,json.loads(parts),float(wind))
    assert len(entries)>=15
    return entries


def stream(key):
    b=(FOLDER/(key+".wrp")).read_bytes()
    assert b[:4]==b'WRP1'
    off=8+struct.unpack_from("<I",b,4)[0]
    meta=json.loads(b[8:off])
    assert meta["key"]==key
    layers=[]
    first=0
    for part in meta["lods"]:
        n=part["vertices"]
        v=np.frombuffer(b,dtype="<f4",count=n*3,offset=off).reshape(-1,3)
        off+=n*(3+3+4+2+2+1)*4
        tri=np.frombuffer(b,dtype="<i4",count=part["indices"],offset=off).reshape(-1,3)-first
        assert tri.min()>=0 and tri.max()<n
        off+=tri.size*4
        layers.append((v,tri.tolist()))
        first+=n
    if "animation" in meta:
        info=meta["animation"]
        off+=info["width"]*info["height"]*8
    assert len(b)==off
    return np.array(meta['bounds']).reshape(2,3),layers


def bounds_triangles(a,b):
    v=np.array([[a[0],a[1],a[2]],[b[0],a[1],a[2]],[a[0],b[1],a[2]],[b[0],b[1],a[2]],
                [a[0],a[1],b[2]],[b[0],a[1],b[2]],[a[0],b[1],b[2]],[b[0],b[1],b[2]]])
    f=[(0,1,2),(2,1,3),(4,6,5),(5,6,7),(0,4,1),(4,5,1),(2,3,7),(2,7,6),
       (0,2,6),(0,6,4),(1,5,3),(5,7,3)]
    return v,f


def close_geometry(v,t):
    # Reject long runs of empty road before the exact BVH test.
    triangles=v[np.asarray(t)]
    lo,hi=triangles.min(axis=1),triangles.max(axis=1)
    width=192
    starts=np.arange(0,len(lo),width)
    first=np.minimum.reduceat(lo,starts,axis=0)
    last=np.maximum.reduceat(hi,starts,axis=0)
    def candidates(c,r):
        a,b=c-r,c+r
        match=np.flatnonzero(((last>=a)&(first<=b)).all(axis=1))
        if not len(match):return None
        ids=(starts[match,None]+np.arange(width)).ravel()
        ids=ids[ids<len(lo)]
        ids=ids[((hi[ids]>=a)&(lo[ids]<=b)).all(axis=1)]
        if not len(ids):return None
        f=triangles[ids].reshape(-1,3)
        return mesh(f,np.arange(len(f)).reshape(-1,3).tolist()),ids
    return candidates


def inspect(key,items,parts):
    head,data=parse(RES/'roads'/(key+'.road'))
    rows=data.reshape(-1,15).astype(float)
    verts,tris,links,meta=driving_zone(head,rows)
    query=close_geometry(verts,tris)
    n=0
    near=0
    hits=[]
    for path in items:
        label=path.stem.split('-',1)[1]
        name,sections,wind=parts[label]
        streams=[stream(name+'-'+s) for s in sections]
        box=streams[0][0]
        drift={"IslandMaple":1.54,"IslandBorder":2.64,"BannerFish":.95,"MoonRay":.72,"GreenTurtle":.46,"NightBells":1.72}.get(label,0.)
        extra=TRAVEL.get(label,drift or wind*1.7)
        center=box.mean(0)
        extent=(box[1]-box[0])*.5+extra
        transforms=np.fromfile(path,dtype='<f4').reshape(-1,4,3).astype(float)
        assert np.isfinite(transforms).all() and np.linalg.norm(transforms[:,3]).max()>1.
        n+=len(transforms)
        if label in ("GreenTurtle","MoonRay","BannerFish"):
            # Godot exports each pose in the world frame. Grow the box
            # over the inter-sample arc, including wing tips and bank.
            rows=np.fromfile(path.with_suffix(".swim"),dtype='<f4').reshape(-1,len(transforms),4,3)
            assert len(rows)==256 and np.allclose(rows[0],transforms,atol=.0002)
            steps=np.diff(np.r_[rows,rows[:1]],axis=0)
            corners,_=bounds_triangles(*box)
            chords=corners@steps[:,:,:3]+steps[:,:,3,None,:]
            distance=np.linalg.norm(chords,axis=-1).max()
            assert 0.<distance<2.1
            extra+=distance*.56 / np.linalg.norm(rows[:,:,:3],axis=3).min()
            transforms=rows.reshape(-1,4,3).astype(float)
            extent=(box[1]-box[0])*.5+extra
            print(key,label,len(transforms),"swept volumes, longest step",round(distance,3),flush=True)
        if label in ENVELOPES:
            radius,floor,ceiling=ENVELOPES[label]
            anchor=np.reshape(dict(dive_sites(key))[label],(4,3))
            hull,_=bounds_triangles(box[0]-drift,box[1]+drift)
            swept=hull@transforms[:,:3]+transforms[:,None,3]
            local=(swept-anchor[3])@np.linalg.inv(anchor[:3])
            assert local[:,:,1].min()>=floor and local[:,:,1].max()<=ceiling,label+" vertical envelope"
            assert np.linalg.norm(local[:,:,[0,2]],axis=2).max()<radius,label+" horizontal envelope"
        centers=center@transforms[:,:3]+transforms[:,3]
        radii=extent@np.abs(transforms[:,:3])
        env=bounds_triangles(box[0]-extra,box[1]+extra)
        # Motions use the conservative volume of the whole cycle and drift.
        # Rigid trees use the actual triangles at all authored detail levels.
        for j,(c,r) in enumerate(zip(centers,radii)):
            coarse=query(c,r)
            if coarse is None:continue
            zone,ids=coarse
            m=transforms[j]
            def touched(layer,shift=0.):
                v,t=layer
                return mesh((v+shift)@m[:3]+m[3],t).overlap(zone)
            bounds=touched(env)
            # If the road comes completely inside the box it can evade a
            # boundary-only test. Include triangles with an interior vertex.
            if not bounds:
                local=(verts[np.asarray([tris[k][0] for k in ids])]-m[3])@np.linalg.inv(m[:3])
                inside=np.flatnonzero((np.abs(local-center)<=extent).all(axis=1))
                if not len(inside):continue
                bounds=[(0,int(inside[0]))]
            near+=1
            if drift or label in TRAVEL:
                conflict=bounds
                role='clip'
            else:
                conflict=[]
                for slot,(_,layers) in zip(sections,streams):
                    for i,layer in enumerate(layers):
                        shifts=[0.]
                        if wind:
                            shifts.extend(wind*np.array([u*1.37,v*.16,w*.53])
                                          for u in (-1,1) for v in (-1,1) for w in (-1,1))
                        for delta in shifts:
                            conflict=touched(layer,delta)
                            if conflict:
                                role=f'{slot}/{i}'
                                break
                        if conflict:break
                    if conflict:break
            if conflict:
                road_id,step,band=meta[ids[conflict[0][1]]]
                road=head['links'][road_id]
                distance=(road['end']-road['begin'])*step/(road['count']-1)+road['begin']
                hits.append((label,j,role,round(distance,1),band,m[3].round(2).tolist()))
    print(key,n,'placements,',near,'nearby volumes,',len(hits),'intersections',flush=True)
    for conflict in hits[:18]:print(key,*conflict,flush=True)
    return n,len(hits)


def powder_wind(points, wave, height):
    # Same phase for every material in botany.gdshaderinc (species 6).
    if wave is None:
        return points
    x, y, z = points.T
    h = np.clip(y/height, 0., 1.)
    bend = h*(.55+.45*h)
    flow = wave+h*.41
    arm = np.minimum(.84, np.hypot(x, z)*.15)
    pulse = flow*1.527+x*.235+z*.237
    displacement = np.column_stack((
        bend*.63*np.sin(flow)+arm*.43*np.sin(pulse),
        .04*(z*np.sin(wave*.83)+x*np.cos(wave*.912)),
        bend*.37*np.cos(flow*.731)+arm*.28*np.cos(pulse)))
    return points+.14*displacement


def audit_powder():
    """Each visible powder patch must touch a twig, including the small cap."""
    from mathutils.bvhtree import BVHTree
    bounds, snow = stream('snowy-spruce-snow')
    wood_bounds, trunk = stream('snowy-spruce-trunk')
    green_bounds, leaves = stream('snowy-spruce-leaves')
    assert np.array_equal(bounds, wood_bounds) and np.array_equal(bounds, green_bounds)
    assert len(trunk) == len(leaves) == len(snow) == 3
    for level, (v, triangles) in enumerate(snow):
        patches = [1381, 518, 518][level]
        stride = 4*(3-level)
        widths=np.full(patches,stride)
        if level==2:widths[[457,511]]=8
        owner=np.repeat(np.arange(patches),widths)
        end=len(owner)
        # The same LOD cut, cell, bounds and lod_bias apply to all 3 meshes.
        assert max(map(max, triangles[:end])) < min(map(min, triangles[end:]))
        poses = [None] + [47.7937*n for n in range([192, 384, 640][level])]
        for phase in poses:
            def model(vertices, faces):
                points = powder_wind(vertices, phase, bounds[1, 1])
                return BVHTree.FromPolygons(points.tolist(), faces, all_triangles=True)

            wood = model(*trunk[min(1,level)])
            green = model(*leaves[min(1,level)])
            cap = model(v, triangles[end:])
            assert cap.overlap(wood) and cap.overlap(green), (level, phase, "cap")
            pads = model(v, triangles[:end])
            touched = {owner[i] for i, j in pads.overlap(wood)+pads.overlap(green)}
            assert len(touched) == patches, (level, phase, sorted(set(range(patches))-touched))
        print("Spruce LOD", level, patches, "patches and tip attached in", len(poses), "poses", flush=True)


def main():
    if "--powder" in sys.argv:
        audit_powder()
        return
    types=arrangements()
    groups=collections.defaultdict(list)
    for path in sorted(FOLDER.glob("*.poses")):
        key,label=path.stem.split('-',1)
        groups[key].append(path)
        if label in ("SandSlabs","GneissBank"):
            coarse=path.with_suffix(".coarse")
            assert coarse.is_file() and coarse.stat().st_size==path.stat().st_size
            groups[key].append(coarse)
    assert groups
    checks=failures=0
    for key,items in groups.items():
        n,k=inspect(key,items,types)
        checks+=n
        failures+=k
    print(checks,'instances checked on',len(groups),'courses,',failures,'intersections',flush=True)
    if failures and '--strict' in sys.argv: raise RuntimeError("Race envelope not clear")


if __name__=="__main__":
    main()
