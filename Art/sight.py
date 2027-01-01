"""Camera clearance pass, after res://tests/test_sight.gd in headless Godot.

Casts from the vehicle to its actual camera. Test the deck as a single mesh
and use local-space trees for the hundreds of instances of each building.
The output is a list of metres, views and obstructing names, not images.
"""
from pathlib import Path
import numpy as np
from collections import Counter
import sys,json,struct

BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from clearance import parse,mesh,lib,RES,OUT
sys.path.insert(0,str(BASE/'Environment'))
from habitat import Library
from audit_specimens import FOLDER as ASSEMBLIES, arrangements, stream

SPECIES=arrangements()

KITS = {}

FOLDER=OUT/'Sight'
CACHE={}
# These are holograms, not opaque surfaces. The engine clips them per view.
HOLOS={'Vision','Colossus','RightGuide','LeftGuide','ScanBeam','Skull','SkyDragon','Flare','Pressure'}


def ribbon(key):
    """The full uncompressed Godot ArrayMesh. Include rail caps and
    undercarriage where they wind past or above another branch."""
    data=(FOLDER/(key+'.deck')).read_bytes()
    if data[:4]!=b'WRD1':raise RuntimeError('invalid deck for '+key)
    vertex=[];faces=[];tags=[]
    at=4
    first=0
    while at<len(data):
        e,material,n,m=struct.unpack_from('<4I',data,at)
        at+=16
        points=np.frombuffer(data,dtype='<f4',count=n*3,offset=at).reshape(n,3)
        at+=12*n
        tri=np.frombuffer(data,dtype='<i4',count=m,offset=at).reshape(-1,3)
        at+=4*m
        vertex.append(points)
        faces.append(tri+first)
        tags.append(np.full(len(tri),e+(material<<16),np.int32))
        first+=n
    assert at==len(data) and first>0
    return mesh(np.vstack(vertex),np.vstack(faces).tolist()),np.concatenate(tags)


def specimens(key, name):
    """Match the native model path in detail.gd and landscape.gd.

    These parts no longer exist in the Blender kit. Use the actual runtime
    transforms exported by test_specimens.gd, including terrain alignment.
    """
    path=ASSEMBLIES/(key+"-"+name+".poses")
    if not path.is_file():
        raise FileNotFoundError(f"{path}: run test_specimens.gd --specimen-layout")
    poses=np.fromfile(path,dtype="<f4").reshape(-1,4,3)
    assert len(poses) and np.isfinite(poses).all(),path
    model,parts,_=SPECIES[name]
    for part in parts:
        label="Specimens/"+model+"-"+part
        if label not in lib:
            lib[label]=stream(model+"-"+part)[1][0]
        yield label,poses,None


def assemblies(key, scene, data):
    """Match both the primary landscape and the modular detail rendering.
    All parts of one textured model use its common transform array. Read
    the highest-resolution GLB primitive only if a ray reaches its bounds.
    """
    cursor = 0
    for label, count in scene['table'].items():
        instances = data[cursor:cursor + count * 12].reshape(-1, 4, 3)
        cursor += count * 12
        if label in SPECIES:
            yield from specimens(key,label)
        elif label not in HOLOS:
            yield label, instances, None
    folder = RES / 'Scenery/Detail'
    for suffix in ('', '-collection'):
        info, raw = parse(folder / (key + suffix + '.decor'))
        assert info['course'] == key
        kit = info['kit']
        if kit not in KITS:
            KITS[kit] = Library(folder / (kit + '.glb'))
        library = KITS[kit]
        cursor = 0
        for model, (count, _, _, _) in info['models'].items():
            instances = raw[cursor:cursor + count * 12].reshape(-1, 4, 3)
            cursor += count * 12
            if model in SPECIES:
                yield from specimens(key,model)
                continue
            for part in info.get('finishes', {}).get(model, [model]):
                if part not in library.shapes:
                    raise ValueError(f'{key} missing {kit}/{part}')
                yield part, instances, kit
        assert cursor == len(raw)


def cast_one(path):
    name=path.stem
    suffix='.intro' if '--intro-only' in args else ('.angles' if '--steering' in args else '.rays')
    rays=np.fromfile(FOLDER/(name+suffix),dtype='<f4').reshape(-1,18 if suffix=='.angles' else 10)
    scene,data=parse(RES/'Scenery'/(name+'.scape'))
    hits=[]
    def record(i,label,index,depth):
        e,d,cam,side=rays[i,:4]
        hit=(int(e),round(float(d),1),int(cam),int(side),label,int(index),round(float(depth),2))
        if '--steering' in args:
            # Replay the exact camera and world-space target in Godot.
            hit+=tuple(float(x) for x in rays[i,4:])
        hits.append(hit)
    start=rays[:,4:7]
    end=rays[:,7:10]
    rays_from=start.tolist()
    direction=end-start
    length=np.linalg.norm(direction,axis=1)
    rays_dir=(direction/length[:,None]).tolist()
    deck,tags=ribbon(name)
    for i,origin in enumerate(rays_from):
        q,_,j,dist=deck.ray_cast(origin,rays_dir[i],length[i]+.16)
        if q is not None:
            code=int(tags[j])
            record(i,'rail' if code>>16 else 'road',code&65535,dist/length[i])
    del deck,tags
    ray_min=np.minimum(start,end)-.17
    ray_max=np.maximum(start,end)+.17
    # Assign all rays to one cell. Size includes the longest camera arm.
    mid=(start+end)*.5
    scale=52.
    ext=.56*max(length)
    tiles,groups=np.unique(np.floor(mid/scale).astype(int),axis=0,return_inverse=True)
    lo=tiles*scale-ext
    hi=(tiles+1)*scale+ext
    groups=groups.reshape(-1)
    slices=[np.flatnonzero(groups==j) for j in range(len(tiles))]
    for part,instances,kit in assemblies(name,scene,data):
        label=f'{kit}/{part}' if kit else part
        if label not in CACHE:
            if kit:
                a,b=KITS[kit].box(part)
            else:
                points,_=lib[part]
                a,b=points.min(axis=0),points.max(axis=0)
            CACHE[label]=((a+b)*.5,(b-a)*.5,None)
        centre,box,tree=CACHE[label]
        centers=centre@instances[:,:3]+instances[:,3]
        half=box@abs(instances[:,:3])
        for j,matrix in enumerate(instances):
            a=centers[j]-half[j]
            b=centers[j]+half[j]
            near=np.flatnonzero(((lo<b)&(hi>a)).all(axis=1))
            if not len(near): continue
            ids=np.concatenate([slices[k] for k in near])
            ids=ids[((ray_max[ids]>a)&(ray_min[ids]<b)).all(axis=1)]
            if not len(ids): continue
            if tree is None:
                if kit:
                    points,faces=KITS[kit].geometry(part)
                    tree=mesh(points,faces.tolist())
                else:
                    tree=mesh(*lib[part])
                CACHE[label]=(centre,box,tree)
            inv=np.linalg.inv(matrix[:3])
            rays_local=(start[ids]-matrix[3])@inv
            delta=direction[ids]@inv
            sizes=np.linalg.norm(delta,axis=1)
            for i,p,v,d in zip(ids,rays_local.tolist(),(delta/sizes[:,None]).tolist(),sizes):
                q,_,face,dist=tree.ray_cast(p,v,d*(1.+.15/length[i]))
                if q is not None:record(i,label,j,dist/d)
    info=Counter(h[4] for h in hits)
    print(name,len(rays),'sight lines,',len(hits),'intersections',dict(info),flush=True)
    return hits


args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
selected=[x for x in args if not x.startswith('--')]
counts={}
for path in sorted((RES/'roads').glob('*.road')):
    name=path.stem
    if selected and name not in selected:continue
    hits=cast_one(path)
    counts[name]=len(hits)
    suffix='.cuts' if '--intro-only' in args else ('.angles.json' if '--steering' in args else '.json')
    (FOLDER/(name+suffix)).write_text(json.dumps(sorted(hits),indent=None,separators=(',',':')))
print('Camera probes complete',sum(counts.values()),'for depth replay' if '--steering' in args else 'blocked',flush=True)
if '--strict' in args and any(counts.values()):
    raise RuntimeError('Unresolved camera obstruction')
