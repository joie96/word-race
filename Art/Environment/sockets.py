"""Check neighbouring surfaces around the 316 planted wall sockets.

The base is allowed to enter the wall. Keep the flowering heads and the
free ends of ferns outside the neighbouring rock faces. Compare each LOD
of the rocks against the envelope of the foliage, including wind.
Use --strict to check the current Orchard or --apply to
restore the approved poses onto the matching epiphytes.py layout.
"""
from pathlib import Path
import sys,json
import numpy as np
from itertools import product
from functools import lru_cache

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from rock_garden import OUTCROP,placements,detail,pack,digest,original
from epiphytes import (FERN,PARTS,HABITAT,LEVELS,DIR,WIND,validate,
                       mesh_set,head_bounds,seat)
from habitat import Habitat,library
from setting import OUT,Setting
from plant_sweep import Road


@lru_cache(None)
def solid(label,part):
    """Triangle boxes for a local, conservative broad phase."""
    mesh=library() if label=="Worlds" else detail(label)
    v,t=mesh.geometry(part)
    tri=v[t]
    return tri.min(1),tri.max(1),v,t,mesh.collider(part)


@lru_cache(None)
def guard(name):
    if name==FERN:
        # The fern is rooted at the cut. Protect the tips extending
        # out from the wall, allowing the basal rosette to touch stone.
        groups=[v[v[:,1]>v[:,1].max()*.524] for v,f,r,petals in mesh_set(name)]
        v=np.vstack(groups)
        q=v@DIR
        pad=WIND[name]@np.abs(DIR)+.006
        low,high=q.min(0)-pad,q.max(0)+pad
    else:
        v,low,high=head_bounds(name)
    box=np.array(list(product(*zip(v.min(0)-WIND[name]-.01,v.max(0)+WIND[name]+.01))))
    return box,low,high,v[0]


class Enclosure:
    def __init__(self,scene,extra_hosts=()):
        header,extra=placements(scene.key)
        records=[]
        lows=[]
        highs=[]
        for name in sorted(set(HABITAT.split())|set(extra_hosts)|OUTCROP|{"Scree","Spires","WetBank"}):
            kit="Worlds" if name in scene.items else header["kit"]
            lib=library() if kit=="Worlds" else detail(kit)
            shapes=[name+s for s in LEVELS if name+s in lib.shapes]
            if not shapes:continue
            extents=[lib.box(k) for k in shapes]
            lo=np.min([b[0] for b in extents],axis=0)
            hi=np.max([b[1] for b in extents],axis=0)
            for i,pose in enumerate(scene.items.get(name,extra.get(name,()))):
                if name in extra_hosts:pose=original(scene,name,pose)
                anchor=(lo+hi)*.5@pose[:3]+pose[3]
                extent=(hi-lo)*.5@np.abs(pose[:3])
                lows.append(anchor-extent)
                highs.append(anchor+extent)
                records.append((name,i,pose,np.linalg.inv(pose[:3]),kit,shapes))
        self.low=np.array(lows)
        self.high=np.array(highs)
        self.records=records

    def first(self,name,m):
        return self.obstacle(m,guard(name))

    def obstacle(self,m,profile):
        box,low,high,witness=profile
        world=box@m[:3]+m[3]
        ids=np.nonzero(((world.max(0)>=self.low)&(world.min(0)<=self.high)).all(1))[0]
        if not len(ids):return
        for k in ids:
            label,i,rock,inv,kit,shapes=self.records[k]
            pos=(m[3]-rock[3])@inv
            r=m[:3]@inv
            bounds=box@r+pos
            a,b=bounds.min(0),bounds.max(0)
            invr=np.linalg.inv(r)
            p=witness@r+pos
            for part in shapes:
                x,y,v,f,tree=solid(kit,part)
                ids2=np.nonzero(((a<=y)&(b>=x)).all(1))[0]
                if len(ids2):
                    faces=(v[f[ids2]]-pos)@invr@DIR
                    if ((faces.max(1)>=low)&(faces.min(1)<=high)).all(1).any():
                        return part,i,"surface"
                # A head can be entirely inside a solid, with no
                # intersecting triangles at the tested location.
                if label in OUTCROP or label=="WetBank":
                    if all(tree.ray_cast(p,r0)[3] is not None for r0 in RAYS):
                        return part,i,"inside"


RAYS=np.vstack((np.eye(3),-np.eye(3)))


def review(key,records,apply):
    scene=Setting(key,{})
    walls=Habitat(scene,HABITAT)
    field=Enclosure(scene)
    road=Road(scene)
    header,g=placements(key)
    assert header["kit"]=="Orchard" and set(records)==set(PARTS)
    total=0
    moved=0
    turned=0
    for name in PARTS:
        item=records[name]
        assert digest(g[name])==item["before" if apply else "after"],(key,name,"unexpected revision")
        for i,m in enumerate(g[name]):
            total+=1
            delta,site=seat(walls,m,name==FERN)
            assert delta<=.416,(key,name,i,delta)
            if str(i) in item["moved"]:
                q=np.asarray(item["moved"][str(i)],dtype="<f4").astype(float)
                assert np.isfinite(q).all() and np.linalg.det(q[:3])>0.
                if apply:
                    assert field.first(name,m),(key,name,i,"already clear")
                    gap,host=seat(walls,q,name==FERN)
                    assert gap<=.416 and host[2]==site[2] and np.array_equal(host[4],site[4])
                    assert np.linalg.norm(q[3]-m[3])<=13.
                    if np.array_equal(q[3],m[3]):turned+=1
                    else:moved+=1
                    g[name][i]=q
                    m=q
                    site=host
            near=road.candidates(m[3],19.*np.linalg.norm(m[1]))
            error=validate(name,m,site,near)
            assert not error,(key,name,i,error)
            obstruction=field.first(name,m)
            assert not obstruction,(key,name,i,obstruction)
        assert digest(g[name])==item["after"]
    assert total==158
    print(key,"wall plants",total,"clear, turned",turned,"moved on original host",moved,flush=True)
    return pack(header,{k:v.astype("<f4") for k,v in g.items()},b"WRD1")


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    assert args in (["--strict"],["--apply"]),"Choose --strict (read only) or --apply"
    records=json.loads((HERE/"sockets.json").read_text(encoding="utf-8"))
    apply=args==["--apply"]
    output={key:review(key,records[key],apply) for key in ("vj1","vj2")}
    if apply:
        for key,data in output.items():
            (OUT/(key+".decor")).write_bytes(data)
