"""Audit the hanging gardens on the five Cirrus Heights portals.

Blender in background, --strict for a read-only test. --fit seats the
original garden rows clear of display hardware and runs the same test
before updating their transforms. The route and buildings are immutable.
"""
from pathlib import Path
import math,sys,struct
from collections import defaultdict
from functools import lru_cache
import numpy as np
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from setting import ASSETS,Setting,angle
from habitat import library
from audit_footings import portions,clusters
from plant_sweep import Road,blocked


def layers(label):
    lib=library()
    return [n for n in [label]+[label+"_Form"+str(i) for i in range(1,4)] if n in lib.shapes]


def piece(v,f):
    edges,remap=np.unique(f,return_inverse=True)
    return BVHTree.FromPolygons(v[edges].tolist(),remap.reshape(-1,3).tolist(),all_triangles=True)


def trace(label):
    lib=library()
    v,f=lib.geometry(label)
    maps=lib.shapes[label]["attributes"]
    code=lib.table(maps["TEXCOORD_0"])[:,0].astype(int)
    uv=lib.table(maps["TEXCOORD_1"])
    slot=code[f[:,0]]
    leaf=f[slot==10]
    stems=f[(slot==11)&(uv[f[:,0],0]<-.5)]
    install=f[(slot==11)&(v[f].mean(1)[:,2]>17.85)&(uv[f[:,0],0]>=-.5)]
    print("IVY SIGNS",label,len(leaf),len(stems),len(install),np.round(uv[leaf].min((0,1)),4),np.round(uv[leaf].max((0,1)),4),flush=True)
    all_faces=np.vstack([leaf,stems,install])
    used,dest=np.unique(all_faces,return_inverse=True)
    islands=list(portions(v[used],dest.reshape(-1,3)))
    groups=clusters(islands)
    print("IVY CONNECT",label,"pieces",len(islands),"islands",len(np.unique(groups)),flush=True)
    # The slot value and photograph must be continuous over a full leaf.
    u=uv[leaf,0]
    assert np.all(np.floor(u[:,1:])==np.floor(u[:,:1]))
    assert set(map(int,np.unique(np.floor(u))))==set(range(8))
    assert len(islands)==62+496*2+1 and len(np.unique(groups))==1
    assert (uv[stems,0]<-.5).all() and (uv[leaf,1]<.0).all()
    # Housing and the two video panels are shared by all four forms.
    assert (slot==35).sum()==4
    return v[(code!=10)&(uv[:,0]>=-.5)]




def sway(name):
    # Bounds from leaf_motion.gdshaderinc. Amplitude is evaluated in
    # local mesh space before the separate instance and roof transforms.
    return np.array([.428,.323,.151])


@lru_cache(None)
def meshes(name):
    return [library().geometry(k) for k in layers(name)]


@lru_cache(None)
def vertices(name):
    return np.vstack([v for v,f in meshes(name)]).astype(float)


def portal_rows(s):
    groups=defaultdict(lambda:defaultdict(list))
    for name in ("Bush","Palm","Canopy","Kapok","RainTree"):
        for i,m in enumerate(s.anchors(name)):
            for j,host in enumerate(s.anchors("Marina")):
                q=(m[3]-host[3])@np.linalg.inv(host[:3])
                if abs(q[0])>23. or not 15.92<q[1]<18.24 or abs(q[2])>15.4:continue
                column=round(q[0]/7.) if abs(q[0])<17. else int(3*np.sign(q[0]))
                groups[j,column][tuple(m[3])].append((name,i))
                break
            else:raise ValueError((name,i,"lost roof"))
    plots={}
    for (j,x),plants in groups.items():
        anchor=s.items["Marina"][j]
        assert len(plants)==4
        for row,root in enumerate(sorted(plants,key=lambda r:-np.dot(r,anchor[2]))):
            plots[j,x,row]=plants[root]
    assert len(plots)==140 and sum(map(len,plots.values()))==175
    return plots


@lru_cache(None)
def extremes(name):
    # Lower estimate, then verify the chosen orientation against every vertex.
    v=vertices(name)
    a=np.arange(128)*math.tau/128.
    d=np.stack((np.sin(a),a*0.,np.cos(a)))
    return v[np.unique(np.argmax(v@d,axis=0))]


def overhang(name,b,inv,full=False):
    projected=b@inv[:,2]
    leaf=vertices(name) if full else extremes(name)
    return (leaf@projected).max()+sway(name)@np.abs(projected)


def pose_turn(name,m,inv,q):
    score,chosen=np.inf,None
    for degree in (0,8,-8,17,-17,27,-27,42,-42,66,-66,90,-90,120,-120,156,-156,180):
        mat=angle(math.radians(degree))@m[:3]
        reach=overhang(name,mat,inv)
        loss=max(.0,q[2]+reach-14.71)+abs(degree)*.0123
        if loss<score:
            chosen=mat
            score=loss
            if score<.001:break
    return chosen


def metal():
    lib=library()
    v,f=lib.geometry("Marina")
    code=lib.table(lib.shapes["Marina"]["attributes"]["TEXCOORD_0"])[:,0].astype(int)
    uv=lib.table(lib.shapes["Marina"]["attributes"]["TEXCOORD_1"])
    slot=code[f[:,0]]
    tri=v[f]
    rigid=(slot!=10)&(uv[f[:,0],0]>-.5)
    bracket=(tri[:,:,1].max(1)>18.44)|((tri[:,:,2].min(1)>16.65)&(tri[:,:,1].max(1)>16.7))
    return tri[rigid&bracket]


@lru_cache(None)
def brace_limits():
    from plant_sweep import DIR
    # The portal's four angled braces project farther back than the signs.
    t=metal()@DIR
    return np.stack((t.min(1),t.max(1)),axis=1)


def clear_of_signs(name,m,host,inv):
    local=np.vstack((m[:3]@inv,(m[3]-host[3])@inv))
    near=brace_limits()
    reach=overhang(name,m[:3],inv,True)+local[3,2]
    if reach>14.74:return False
    if reach<near[:,0,2].min():return True
    return all(blocked(near,level,local,sway(name)) is None for level in reversed(meshes(name)))


def adjust(s,plots):
    count=0
    far=0.
    for j,host in enumerate(s.anchors("Marina")):
        inv=np.linalg.inv(host[:3])
        for x in range(-3,4):
            previous=None
            for row in range(4):
                units=plots[j,x,row]
                assert len(units) in (1,2)
                root=s.items["Bush"][units[0][1]][3]
                q=(root-host[3])@inv
                z=q[2]
                if previous is not None:z=min(z,previous-3.59)
                for name,i in units:
                    m=s.items[name][i]
                    assert np.allclose(root,m[3])
                    z=min(z,14.73-overhang(name,pose_turn(name,m,inv,q),inv,True))
                for delta in np.arange(0.,13.,.231):
                    positions=[]
                    final=z-delta
                    if final<(-6.78 if q[1]>17. else -14.7):break
                    for name,i in units:
                        raw=s.items[name][i]
                        m=raw.copy()
                        m[3]=(root+(final-q[2])*host[2]).astype("<f4")
                        for deg in (0,8,-8,17,-17,27,-27,42,-42,66,-66,90,-90,120,-120,156,-156,180):
                            m[:3]=(angle(math.radians(deg))@raw[:3]).astype("<f4")
                            if final+overhang(name,m[:3],inv)>14.74:continue
                            if clear_of_signs(name,m,host,inv):
                                positions.append((name,i,m))
                                break
                        else:break
                    if len(positions)==len(units):break
                assert len(positions)==len(units),(j,x,row,q,z,final)
                previous=final
                far=max(far,q[2]-final)
                for name,i,m in positions:
                    if not np.array_equal(m,s.items[name][i]):
                        s.items[name][i]=m
                        count+=1
    print("GARDEN RETAINED",len(plots),"plots",count,"adjusted poses, max shift",round(far,2),flush=True)

def validate(s):
    lib=library()
    plots=portal_rows(s)
    rigid=[trace(k) for k in layers('Marina')]
    assert all(np.array_equal(rigid[0],x) for x in rigid[1:])
    road=Road(s)
    checks=0
    min_gap=np.inf
    for (j,x,row),units in plots.items():
        host=s.items["Marina"][j]
        inv=np.linalg.inv(host[:3])
        for name,i in units:
            m=s.items[name][i].astype(float)
            q=(m[3]-host[3])@inv
            assert clear_of_signs(name,m,host,inv),(name,i,'braces')
            gap=15.05-q[2]-overhang(name,m[:3],inv,True)
            min_gap=min(gap,min_gap)
            for v,f in meshes(name):
                local=(v@m[:3]+m[3]-host[3])@inv
                base=piece(local,f[v[f,1].min(1)<2.13])
                for label in layers("Marina"):
                    assert lib.collider(label).overlap(base),(label,name,i,'unsupported')
                    checks+=1
                side=road.candidates(m[3],np.linalg.norm(v,axis=1).max()*np.linalg.norm(m[:3],ord=2)+2.)
                assert blocked(side,(v,f),m,sway(name)) is None,(name,i,"road")
    print("GARDEN",len(plots),checks,"plant/roof combinations, front margin",round(min_gap,3),flush=True)
    assert checks==2800 and min_gap>.31


def main():
    s=Setting("vc1",{})
    assert not s.land.n
    path=ASSETS/"Scenery/vc1.scape"
    src=path.read_bytes()
    if "--fit" in sys.argv:adjust(s,portal_rows(s))
    validate(s)
    if "--fit" not in sys.argv:return
    # Patch only plant matrices. Preserve the serialized header and any
    # metadata after the table byte for byte.
    output=bytearray(src)
    offset=8+struct.unpack_from("<I",src,4)[0]
    for name,n in s.scene["table"].items():
        size=48*n
        if name in ("Bush","Palm","Canopy","Kapok","RainTree"):
            data=s.items[name].astype("<f4").tobytes()
            assert len(data)==size
            output[offset:offset+size]=data
        offset+=size
    assert src==path.read_bytes() and len(src)==len(output)
    if src!=output:path.write_bytes(output)


if __name__=="__main__":main()
