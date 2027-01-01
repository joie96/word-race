"""Plant existing wall sockets with bromeliads, shaded lilies and ferns.

Run --fit once on the original Orchard placements. --strict validates
the mounted plants without needing that original file. Each replacement
keeps its host and slot. Roots unsupported at lower LODs can slide a short
distance along the same surface. Blender reads the GLB and native WRP meshes
used by the game. No plant or road layout is generated here.
"""
from pathlib import Path
import numpy as np
import sys,math,json,struct,random
from collections import Counter
from functools import lru_cache
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from habitat import Habitat,library,Library,CELLS
from setting import Setting,unit,angle,UP,OUT,read
from audit_grove import HABITAT
from audit_specimens import stream
from audit_footings import portions,clusters
from plant_sweep import Road,blocked,DIR

def rows(key):
    data,raw=read(OUT/(key+".decor"))
    off=0
    groups={}
    for name,(n,*_) in data["models"].items():
        groups[name]=raw[off:off+n*12].reshape(-1,4,3).astype(float)
        off+=n*12
    assert off==len(raw)
    return data,groups

def seat(hab,m,fern=False):
    """The wall sockets in orchard.place are recessed .41 local units."""
    axis=m[1 if fern else 2]
    pt=m[3]+axis*.41
    best=float('inf')
    result=None
    for part,frame,inv,lo,hi,_ in hab.cells.get(tuple(np.floor(pt[[0,2]]/CELLS).astype(int)),()):
        if (pt<lo-.51).any() or (pt>hi+.51).any():continue
        point,normal,i,dist=library().collider(part).find_nearest((pt-frame[3])@inv)
        if point is None:continue
        p=np.asarray(point)@frame[:3]+frame[3]
        err=np.linalg.norm(pt-p)
        if err>=best:continue
        n=unit(inv@normal)
        if n@axis<0:n=-n
        best=err
        result=(p,n,part,i,frame,inv)
    return best,result

@lru_cache(maxsize=6)
def lights(part):
    s=library()
    shape=s.shapes[part]
    if "TEXCOORD_1" not in shape["attributes"]:return None
    return s.table(shape["attributes"]["TEXCOORD_1"])[s.table(shape["indices"])].mean(1)

BLOOM="Bromeliad"
LILY="RockLily"
FERN="WallFern"
PARTS=(BLOOM,LILY,FERN)
SHADE=("CrownVault","WildBridge","CanopyCut")
LEVELS=("","_Form1","_Form2","_Form3")
# Maximum local displacements of the two shaders before pose scaling.
WIND={BLOOM:np.array([.242,.0,.098]),LILY:np.array([.242,.0,.098]),
      FERN:np.array([.136,.016,.053])}


def subset(v,faces):
    ids,tri=np.unique(faces,return_inverse=True)
    return v[ids].astype(float),tri.reshape(-1,3).astype(int)


def fern_roots(v,tri):
    """Prove that every separate cluster is held by an unmoving root."""
    portions_=list(portions(v,tri))
    groups=clusters(portions_)
    # A vertex cannot occur in more than one component after welding.
    lut={tuple(p):g for (points,*_),g in zip(portions_,groups) for p in points}
    group=np.array([lut[tuple(p)] for p in v[tri[:,0]]])
    still=v[tri,1].max(1)<1.59
    return [subset(v,tri[(group==i)&still]) for i in np.unique(groups)]


@lru_cache(None)
def mesh_set(name):
    if name==FERN:
        src=stream("harts-tongue-fern-leaves")[1]
    else:
        kit=Library(OUT/"Orchard.glb")
        src=[kit.geometry(name+s) for s in LEVELS]
    shapes=[]
    for i,(v,f) in enumerate(src):
        f=np.asarray(f,dtype=int)
        if name==FERN:
            roots=fern_roots(v,f)
            petals=None
        else:
            targets=kit.shapes[name+LEVELS[i]]["attributes"]
            uv=kit.table(targets["TEXCOORD_0"])
            slots=np.floor(uv[f[:,0],0]).astype(int)
            assert len(np.unique(clusters(list(portions(v,f)))))==1
            roots=[subset(v,f[(slots==27)&(v[f,1].max(1)<.04)])]
            petals=subset(v,f[np.isin(slots,[23,32,33,35,44])])
        shapes.append((v.astype(float),f,roots,petals))
    return shapes


def hosts(part):
    return [part+s for s in reversed(LEVELS) if part+s in library().shapes]


def anchored(name,pose,site):
    _,_,part,_,frame,inv=site
    local=pose[:3]@inv
    p=(pose[3]-frame[3])@inv
    trees=[library().collider(label) for label in hosts(part)]
    for _,_,roots,_ in reversed(mesh_set(name)):
        for v,f in roots:
            root=BVHTree.FromPolygons((v@local+p).tolist(),f.tolist(),all_triangles=True)
            if not all(root.overlap(host) for host in trees):
                return False
    return True


@lru_cache(None)
def head_bounds(name):
    # Bound a single flower by a convex polytope at all LODs, including wind.
    vertices=[shape[3][0] for shape in mesh_set(name)]
    p=np.vstack(vertices)
    q=p@DIR
    margin=WIND[name]@np.abs(DIR)+.006
    return p,q.min(0)-margin,q.max(0)+margin


@lru_cache(None)
def surface(label):
    return library().geometry(label)


def embedded(name,pose,site):
    """Anthers, filaments and petals stay in front of their host."""
    if name==FERN:return False
    _,_,part,_,frame,inv=site
    at=(pose[3]-frame[3])@inv
    axes=pose[:3]@inv
    p,lower,upper=head_bounds(name)
    span=WIND[name]@np.abs(axes)
    aligned=p@axes+at
    lo,hi=aligned.min(0)-span,aligned.max(0)+span
    tr=np.linalg.inv(axes)
    for label in hosts(part):
        x,f=surface(label)
        a,b=faces_box(label)
        ids=np.nonzero(((a<=hi)&(b>=lo)).all(1))[0]
        if len(ids):
            faces=(x[f[ids]]-at)@tr@DIR
            if ((faces.max(1)>=lower)&(faces.min(1)<=upper)).all(1).any():return True
    return False


@lru_cache(None)
def faces_box(label):
    v,t=surface(label)
    return v[t].min(1),v[t].max(1)

def options(m,site,prior,rng):
    # A plant against a shaded wall needs little direct sun. Warm twin
    # blooms are kept for clearings, with spaced colour in the tunnels.
    _,n,part,face,_,_=site
    light=float(lights(part)[face][0]) if part in SHADE else .76
    scores={BLOOM:.11+.73*light,LILY:.55,FERN:.81-.63*light}
    for species,other in prior:
        dist=np.linalg.norm(other[3]-m[3])
        if dist<38.:
            scores[species]-=(1.-dist/40.)*(1.17 if species!=FERN else .39)
            if species==BLOOM and part in SHADE:scores[BLOOM]-=.95
    for species in PARTS:scores[species]+=rng.uniform(-.476,.476)
    if light<.32:scores[BLOOM]-=1.39
    for name in sorted(PARTS,key=lambda k:-scores[k]):
        if name==FERN:
            tilt=unit(n+.132*UP)
            right=unit(np.cross(UP,tilt))
            start=np.array([right,tilt,np.cross(right,tilt)])
            spin=rng.uniform(-math.pi,math.pi)
            for rotation in (0.,2.1,-2.1,1.05,-1.05):
                yield name,angle(spin+rotation)@start
        else:
            front=n.copy()
            front[1]*=.87 if front[1]<0. else .34
            front=unit(front)
            right=unit(np.cross(UP,front))
            start=np.array([right,np.cross(front,right),front])
            roll=rng.uniform(-.22,.22)
            turn=rng.uniform(-.22,.22)
            for yaw,r in ((turn,roll),(0.,0.),(.269,-.176),(-.269,.176)):
                c,s=math.cos(r),math.sin(r)
                yield name,angle(yaw)@np.array([[c,s,0.],[-s,c,0.],[0.,0.,1.]])@start


def crease(site,m):
    """Some branches are narrower than the socket in the last LOD.
    Search nearby bark on this same tree, preferring the nearest point.
    """
    p,n,part,_,frame,inv=site
    size=np.linalg.norm(m[1])
    right=unit(np.cross(UP,n))
    up=np.cross(n,right)
    host=library().collider(part)
    for r in (.0,.19,.39,.69,1.14,1.68,2.38,3.35,4.4,6.1):
        for j in range(10 if r else 1):
            t=2.4*j+r
            q=p+size*r*(math.cos(t)*right+math.sin(t)*up)
            point,normal,i,dist=host.find_nearest((q-frame[3])@inv)
            if point is None:continue
            base=np.asarray(point)@frame[:3]+frame[3]
            normal=unit(inv@normal)
            if normal@n<0.:normal=-normal
            if normal@n<.39 or abs(normal[1])>.797:continue
            yield base,normal,part,i,frame,inv


def candidates(m,site,prior,rng):
    for name,basis in options(m,site,prior,rng):
        yield name,basis,m[3]
    for base in crease(site,m):
        p,n=base[:2]
        for name,basis in options(m,base,prior,rng):
            yield name,basis,p-n*np.linalg.norm(m[1])*(.384 if name==FERN else .324)


def validate(name,m,site,near):
    if not anchored(name,m,site):return "root"
    if embedded(name,m,site):return "flower"
    if len(near):
        for shape in mesh_set(name):
            if blocked(near,shape,m,WIND[name]) is not None:return "road"
    return ""


def lay_out(key,fit):
    scene=Setting(key,{})
    wall=Habitat(scene,HABITAT)
    road=Road(scene)
    header,g=rows(key)
    assert header["kit"]=="Orchard"
    path=OUT/(key+".decor")
    assert len(g[BLOOM])>0
    existing=[(name,m) for name in PARTS for m in g.get(name,())]
    assert len(existing)==158
    if not fit:assert all(len(g[x])>0 for x in PARTS)
    if fit:assert FERN not in g and LILY not in g, "Already planted"
    rng=random.Random("Wall gardens "+key)
    accepted=[]
    misses=[]
    problems=Counter()
    sites=Counter()
    for j,(kind,m) in enumerate(existing):
        size=np.linalg.norm(m[1])
        err,site=seat(wall,m,kind==FERN)
        if err>(.001 if fit else .416):
            misses.append((j,kind,"site",err))
            continue
        near=road.candidates(m[3],19.*size)
        patterns=candidates(m,site,accepted,rng) if fit else [(kind,None,m[3])]
        for name,basis,where in patterns:
            pose=m.copy()
            if fit:
                pose[:3]=(basis*size).astype('<f4')
                pose[3]=where.astype('<f4')
                assert np.linalg.det(pose[:3])>0.
            error=validate(name,pose,site,near)
            if not error and fit:
                delta,again=seat(wall,pose,name==FERN)
                if delta>.416 or again[2]!=site[2] or not np.array_equal(again[4],site[4]):error="socket"
            if error:
                problems[error]+=1
                continue
            accepted.append((name,pose))
            if site[2] in SHADE:sites[name]+=1
            break
        else:misses.append((j,site[2],error))
    print(key,len(accepted),"placements",dict(Counter(n for n,_ in accepted)),
          "cave",dict(sites),"rejected orientations",dict(problems),"unseated",len(misses),misses[:9],flush=True)
    if misses:return None
    if not fit:return True
    drift=np.array([np.linalg.norm(m[3]-y[3]) for (_,m),y in zip(accepted,g[BLOOM])])
    print(key,"sockets moved along same host",int((drift>0.).sum()),"furthest",round(drift.max(),3),flush=True)
    for species in PARTS:
        poses=[pose for name,pose in accepted if name==species]
        assert len(poses)>0
        g[species]=np.asarray(poses)
        header["models"][species]=[len(poses),1,1,species==FERN]
    raw=json.dumps(header,separators=(',',':')).encode()
    return path,b"WRD1"+struct.pack("<I",len(raw))+raw+b''.join(
        np.asarray(g[name],'<f4').tobytes() for name in header["models"])


if __name__=="__main__":
    args=set(sys.argv[sys.argv.index("--")+1:]) if "--" in sys.argv else set()
    assert args in ({"--fit"},{"--strict"},{"--dry"},set())
    result=[lay_out(key,bool(args & {"--fit","--dry"})) for key in ("vj1","vj2")]
    if not all(result):raise ValueError("Check plant mounts above")
    if "--fit" in args:
        for path,raw in result:path.write_bytes(raw)
