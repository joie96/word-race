"""Measure scenery intrusion into the road and chase camera in untransformed track GLBs."""
from pathlib import Path
import numpy as np
from collections import defaultdict
import json
import struct

BASE = Path(__file__).resolve().parents[1]
def meshes(name):
    with (BASE/('Game/assets/Tracks/'+name+'.glb')).open('rb') as f:
        f.seek(12)
        length, tag = struct.unpack('<I4s', f.read(8))
        data = json.loads(f.read(length))
        f.read(8)
        blob = f.read()
    def read(idx):
        item=data['accessors'][idx]
        view=data['bufferViews'][item['bufferView']]
        fmt={5126:'<f4',5125:'<u4',5123:'<u2'}[item['componentType']]
        return np.frombuffer(blob,fmt,item['count']*(3 if item['type']=='VEC3' else 1),view.get('byteOffset',0)+item.get('byteOffset',0))
    for obj in data['meshes']:
        for primitive in obj['primitives']:
            pts=read(primitive['attributes']['POSITION']).reshape(-1,3)
            yield obj['name'],pts[read(primitive['indices']).reshape(-1,3)]

def survey(name, route):
    samples=json.loads((BASE/'Art/Tracks'/(route+'.json')).read_text())
    main=np.array(samples if route=='route' else samples['main'])
    length = 3173.0168 if route=='route' else samples['length']
    at=np.arange(len(main))*length/len(main)
    if route=='satellite':
        fork=np.array(samples['alt'])
        at=np.r_[at,fork[:,-1]*length/len(main)]
        main=np.vstack((main,fork[:,:-1]))
    def xyz(v):return v[:,[0,2,1]]*[1,1,-1]
    center=xyz(main[:,1:4])
    left=xyz(main[:,4:7])
    up=xyz(main[:,7:10])
    fwd=np.cross(up,left)
    hits=defaultdict(set)
    # Spatial bins for all of the player/camera segments, then a batched triangle test.
    cells=defaultdict(list)
    for i,origin in enumerate(center):
        cells[tuple(np.floor(origin/24).astype(int))].append(i)
    for key,tri in meshes(name):
        # Deck, underside and moving fan meshes aren't stationary scenery.
        if key.startswith(('Viaduct','Bridge','Spur','Basin','Supports_','Fasteners','TurbineRotor')): continue
        lo=np.floor((tri.min(axis=(0,1))-23)/24)
        hi=np.floor((tri.max(axis=(0,1))+23)/24)
        target=[i for v in cells if all(a<=b<=c for a,b,c in zip(lo,v,hi)) for i in cells[v]]
        if not target:continue
        b0,b1=tri.min(axis=1)-17,tri.max(axis=1)+17
        for start in range(0,len(target),140):
            ids=np.array(target[start:start+140])
            points=center[ids]
            rows,t=np.nonzero(np.all((points[:,None,:]>=b0)&(points[:,None,:]<=b1),axis=2))
            if not len(t):continue
            checks=ids[rows]
            face=tri[t]
            a,b,c=face[:,0],face[:,1]-face[:,0],face[:,2]-face[:,0]
            axis=np.cross(b,c)
            dot=lambda x,y:(x*y).sum(axis=1)
            for lane in (-.88,0,.88):
                pos=center[checks]+left[checks]*main[checks,0:1]*lane
                sight=up[checks]*3.65-fwd[checks]*11
                origin=pos+up[checks]*.83
                for ray in (sight,up[checks]*4.3):
                    r=origin-a
                    denom=dot(ray,axis)
                    denom=np.where(np.abs(denom)<1.e-7,np.nan,denom)
                    u=dot(np.cross(r,c),ray)/denom
                    v=dot(np.cross(b,r),ray)/denom
                    dist=-dot(r,axis)/denom
                    found=checks[(u>=0)&(v>=0)&(u+v<=1)&(dist>0)&(dist<1)]
                    if len(found): hits[key,lane].update(np.rint(at[found]).astype(int).tolist())
    print(name,len(main),'cross sections /',len(hits),'obstruction groups')
    for k,v in sorted(hits.items()):
        print(k,len(v),min(v),max(v),sorted(v)[:14])
    return bool(hits)

if __name__=='__main__':
    pairs=[('NimbusRise','cloud'),('Satellite','satellite'),('Challenge','route'),('BasinWorks','route')]
    raise SystemExit(sum(survey(*entry) for entry in pairs))
