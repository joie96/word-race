"""Audit small plants at roadsides, in wall sockets and on station decks.

Use Blender with --strict to check all plantings or --apply once to restore
approved poses to the original collection layouts. Road, terrain and building
geometry are read-only. The short plantings may straddle a rock face but must
keep a foot in the ground and the tips clear at both terrain resolutions.
"""
from pathlib import Path
import sys,json
import numpy as np
from collections import Counter
from functools import lru_cache
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from rock_garden import placements,pack,detail,RockField,digest,original
from habitat import library
from setting import Setting,OUT
from plant_sweep import DIR,blocked,Road
from sockets import Enclosure
from itertools import product

GARDEN=("SpearFern","CurledFern","PrayerPlant","RoundLeaf","LaceLeaf")
BEDS=("CapeBud","CapeGold","Spruce","QuiverTree")
PADDING=np.array([.114,.002,.075])
SPOTS="ed1 ed2 ic1 ic2 om1 sp1 sp2 vj1 vj2".split()
LEVELS=("","_Form1","_Form2","_Form3")


@lru_cache(None)
def geometry(name):
    kit=detail("Collection")
    out=[]
    for suffix in ("A","B"):
        for lod in LEVELS:
            tag=name+suffix+lod
            if tag in kit.shapes:
                v,t=kit.geometry(tag)
                out.append((v.astype(float),t))
    return out


@lru_cache(None)
def samples(name):
    layers=geometry(name)
    verts=np.vstack([v for v,t in layers])
    top=verts[:,1].max()
    # Protect the upper foliage, which can extend sideways even when
    # a plant faces directly away from the wall.
    crowns=[]
    for v,t in layers:
        q=v[v[:,1]>=.428*top]
        if len(q):
            ix=np.linspace(0,len(q)-1,min(len(q),159),dtype=int)
            projection=q@DIR
            crowns.append(q[np.unique(np.r_[ix,np.argmin(projection,axis=0),np.argmax(projection,axis=0)])])
    foot=verts[verts[:,1]<min(.17,.18*top)]
    return np.vstack(crowns),foot[np.linspace(0,len(foot)-1,min(len(foot),37),dtype=int)],float(top)


def planter(s,name,m):
    if s.key not in ("sp1","sp2","vj1","vj2") or name not in GARDEN:return
    pots=s.anchors("Planter")
    if not len(pots):return
    ids=np.argsort(np.linalg.norm(pots[:,3]-m[3],axis=1))[:4]
    for i in ids:
        base=pots[i]
        inv=np.linalg.inv(base[:3])
        root=(m[3]-base[3])@inv
        if abs(root[1]-1.785)>.16:continue
        if abs(np.linalg.norm(root[::2])-5.38)>.17:continue
        return i,base,inv


@lru_cache(None)
def solid_wood(tag,wind):
    """The root must touch bark. A neighbouring leaf can disappear
    on a change of detail or move independently in a gust."""
    lib=library()
    v,t=lib.geometry(tag)
    coords=lib.table(lib.shapes[tag]["attributes"]["TEXCOORD_0"])[t[:,0],0]
    wood=t[(coords>=13.)&(coords<14.)]
    assert len(wood)
    if wind:
        v=v.astype(float)
        # Match the two extrema of leaf_motion.gdshaderinc for a 30 m tree.
        a=np.clip((v[:,1]/30.-.08)/.87,0.,1.)
        v[:,0]+=wind*(1.62*.0085*30.)*a*a*(3.-2.*a)
    return BVHTree.FromPolygons(v.tolist(),wood.tolist(),all_triangles=True)


@lru_cache(None)
def roots(name,gusts):
    # The five small, single-mesh plants have one root set each.
    assert len(geometry(name))==1
    v,t=geometry(name)[0]
    triangles=t[v[t,1].min(1)<v[:,1].max()*.269]
    indices,faces=np.unique(triangles,return_inverse=True)
    basal=v[indices].astype(float)
    a=np.clip((basal[:,1]-.04)/1.72,0.,1.)
    amp=a*a*(3.-2.*a)
    poses=[basal]
    if gusts:
        for x,z in product((-.113,.113),(-.074,.074)):
            poses.append(basal+amp[:,None]*np.array([x,0.,z]))
    return poses,faces.reshape(-1,3).tolist()


def strike(name,m,part,host,inv):
    offset=(m[3]-host[3])@inv
    basis=m[:3]@inv
    moving=part in ("RainTree","Kapok")
    poses,faces=roots(name,part!='Planter')
    count=0
    contact=0
    for v in poses:
        stem=BVHTree.FromPolygons((v@basis+offset).tolist(),faces,all_triangles=True)
        for suffix in LEVELS:
            if part+suffix not in library().shapes:continue
            for turn in ((0,-1,1) if moving else (0,)):
                count+=1
                b=solid_wood(part+suffix,turn) if moving else library().collider(part+suffix)
                if not b.overlap(stem):return contact,count
                contact+=1
    return contact,count

def clearance(road,name,m):
    radius=13. if name in BEDS[2:] else 6.
    candidates=road.candidates(m[3],radius*np.linalg.norm(m[:3],ord=2))
    if not len(candidates):return True
    return all(blocked(candidates,level,m,PADDING) is None for level in reversed(geometry(name)))


@lru_cache(None)
def body(name):
    v=geometry(name)[0][0]
    p=v[v[:,1]>=.519*v[:,1].max()]
    bounds=np.array(list(product(*zip(p.min(0)-PADDING,p.max(0)+PADDING))))
    margin=PADDING@np.abs(DIR)+.004
    q=p@DIR
    return bounds,q.min(0)-margin,q.max(0)+margin,p[0]


def safe_tree(road,cliff,name,m,site):
    if cliff.obstacle(m,body(name)):return "foliage"
    hits,count=strike(name,m,*site[2:])
    if not count or hits!=count:return "root"
    if not clearance(road,name,m):return "road"
    return ""


OVERHANGS=("CrownVault","WildBridge","CanopyCut")


class Terrace(RockField):
    """Include the tops of the hollow jungle bridges when they support
    a plant. A plant at the foot of the arch must still use the ground."""
    def __init__(self,s,banks=0):
        super().__init__(s,lod=banks,bank=True)
        self.roofs=[]
        for part in OVERHANGS:
            for pose in s.anchors(part):
                box=library().box(part)
                center=box.mean(0)@pose[:3]+pose[3]
                extent=(box[1]-box[0])*.5@np.abs(pose[:3])
                self.roofs.append((part,pose,np.linalg.inv(pose[:3]),center-extent,center+extent))
    def shell(self,at):
        for part,pose,inv,lo,hi in self.roofs:
            if (at<lo-2.).any() or (at>hi+2.).any():continue
            tree=library().collider(part)
            root=at.copy()
            root[1]=hi[1]+1.
            point,n,_,_=tree.ray_cast((root-pose[3])@inv,-inv[1])
            if point is None:continue
            y=(np.asarray(point)@pose[:3]+pose[3])[1]
            if abs(y-at[1])<=1.62:return part,pose,inv,tree,hi[1]+1.
    def soil(self,points,shell,support=False):
        depth=self.depths(points,support=support)[0]
        if shell is None:return depth
        part,pose,inv,tree,start=shell
        top=points.copy()
        top[:,1]=start
        pairs=[tree.ray_cast(q,-inv[1])[3] for q in (top-pose[3])@inv]
        surface=np.array([v if v is not None else 1.e5 for v in pairs])
        return np.minimum(depth,points[:,1]-start+surface/np.linalg.norm(inv[1]))

HEIGHTS={"CapeBud":.66,"CapeGold":.665,"Spruce":.587,"QuiverTree":.656}


def planting(field,name,m):
    """Minimum support depth and exposed area across both ground meshes.

    Only demand clear upper foliage. A tree can sit partly against a bank
    and a rosette can nestle into the litter along its lower edge.
    """
    leaves,roots,h=samples(name)
    p=leaves@m[:3]+m[3]
    b=roots@m[:3]+m[3]
    shell=field.shell(m[3])
    base=field.soil(b,shell,support=True).min()
    cover=field.soil(p,shell)
    tip=cover[leaves[:,1]>=h*HEIGHTS.get(name,.652)]
    return float(base),float((cover<0.).mean()),float((tip<0.).mean())


def passes(g):
    return g[0]<=-.003 and g[1]<=.254 and g[2]<=.083


def verify(key,records,apply):
    s=Setting(key,{})
    header,g=placements(key,"-collection")
    assert header["kit"]=="Collection"
    assert set(records)==set(g)&set(GARDEN+BEDS)
    fields=[Terrace(s,i) for i in range(4)] if s.land.n else []
    walls=Enclosure(s,("RainTree","Kapok")) if key.startswith("vj") else None
    tally=Counter()
    road=Road(s)
    for name,row in records.items():
        poses=g[name]
        assert digest(poses)==row["before" if apply else "after"],(key,name,"wrong plant revision")
        for i,m in enumerate(poses):
            replacement=row["moved"].get(str(i))
            if apply and replacement is not None:
                pose=np.asarray(replacement,dtype="<f4").astype(float)
                assert np.isfinite(pose).all() and np.linalg.det(pose[:3])>1.e-6
                radius=24.
                if str(i) in row["hosts"]:
                    tag,host=row["hosts"][str(i)]
                    if tag in ("RainTree","Kapok"):
                        # Some original bases were on leaf tips more than 50 m
                        # above the ground. Keep them on the supporting tree.
                        base=original(s,tag,s.items[tag][host])
                        radius=min(48.,max(radius,m[3,1]-base[3,1]+.01))
                assert np.linalg.norm(m[3]-pose[3])<=radius,(key,name,i,"excessive relocation")
                assert not planter(s,name,m)
                poses[i]=pose
                m=pose
                tally["adjusted"]+=1
            if str(i) in row["hosts"]:
                part,j=row["hosts"][str(i)]
                frame=original(s,part,s.items[part][j])
                site=(None,None,part,frame,np.linalg.inv(frame[:3]))
                failure=safe_tree(road,walls,name,m,site)
                assert not failure,(key,name,i,part,j,failure)
                tally["bark"]+=1
                continue
            pot=planter(s,name,m)
            if pot:
                a,b=strike(name,m,"Planter",*pot[1:])
                assert a==b and a>0,(key,name,i,pot[0])
                tally["pot"]+=1
            else:
                assert fields,(key,name,i,"no support")
                for lod,field in enumerate(fields):
                    touch=planting(field,name,m)
                    assert passes(touch),(key,name,i,lod,touch)
                tally["soil"]+=1
            assert clearance(road,name,m),(key,name,i,"road")
        assert digest(poses)==row["after"],(key,name,"pose mismatch")
    print(key,"verge",dict(tally),flush=True)
    return pack(header,{k:v.astype("<f4") for k,v in g.items()},b"WRD1"),tally


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    assert args in (["--strict"],["--apply"]),"Choose --strict (read only) or --apply"
    records=json.loads((HERE/"verge.json").read_text(encoding="utf-8"))
    assert set(records)==set(SPOTS)
    apply=args==["--apply"]
    output={}
    stats=Counter()
    for key in SPOTS:
        data,tally=verify(key,records[key],apply)
        stats.update(tally)
        if apply and tally["adjusted"]:output[OUT/(key+"-collection.decor")]=data
    assert (stats["pot"],stats["bark"],stats["soil"])==(297,103,2173),stats
    print("Verified 2573 plants",dict(stats),flush=True)
    for path,raw in output.items():path.write_bytes(raw)
