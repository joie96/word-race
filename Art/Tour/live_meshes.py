"""Read back real Godot multi-mesh positions from test_tour_worlds --survey.

Blender validation of the high-detail replacement surfaces alongside the main
clearance pass. Sea life is tested with its swim envelope by clearance.py.
Motion support checks the extrema of large moving transport craft locally.
"""
from functools import lru_cache
from math import cos,sin,pi
import json
import struct
import numpy as np
from mathutils.bvhtree import BVHTree


@lru_cache(maxsize=80)
def model(path):
    data=path.read_bytes()
    n,m=struct.unpack_from('<II',data)
    assert n>0 and m%3==0 and len(data)==8+12*n+4*m,path
    v=np.frombuffer(data,dtype='<f4',count=3*n,offset=8).reshape(-1,3).astype(float)
    t=np.frombuffer(data,dtype='<i4',count=m,offset=8+n*12).reshape(-1,3)
    if not m:t=np.arange(n).reshape(-1,3)
    assert t.min()>=0 and t.max()<n and np.isfinite(v).all(),path
    return v,t


TRAVEL={'Shuttle':(3.1,1.67,10.68,.113),'Orbiter':(1.62,1.21,2.56,.074),
        'Nautilus':(1.31,1.54,3.76,.051),'Lifeboat':(.48,1.92,.52,.06)}


def positions(kind,m):
    yield m
    if kind not in TRAVEL:return
    dx,dy,dz,roll=TRAVEL[kind]
    # Roll and translation in local axes. Include intermediate phases
    # and additional combinations, even those occurring only rarely.
    for j in range(12):
        t=j*pi/6.
        angle=roll*cos(t)
        rot=np.array([[cos(angle),sin(angle),0.],[-sin(angle),cos(angle),0.],[0.,0.,1.]])
        for sign in (-1,1):
            delta=np.array([dx*cos(t),sign*dy,dz*sin(t)])
            yield np.vstack((rot@m[:3],m[3]+delta@m[:3]))


def verify(path,key,head,verts,tris,meta):
    info=json.loads((path/(key+'.json')).read_text())
    raw=(path/(key+'.poses')).read_bytes()
    assert sum(count for _,count in info.values())*48==len(raw)
    surface=np.asarray(verts,dtype=float)
    triangles=np.asarray(tris,dtype=np.int32)
    assert triangles.shape[0]==len(meta) and triangles.shape[1]==3
    # Group nearby surface triangles for a coarse AABB rejection before
    # calculating the triangle overlaps. A jump and its sightline share
    # the same broad phase as the road across its full width.
    batch_size=36
    cells=np.arange(0,len(triangles),batch_size)
    elements=surface[triangles]
    low=np.minimum.reduceat(elements.min(1),cells,axis=0)-.02
    high=np.maximum.reduceat(elements.max(1),cells,axis=0)+.02
    low_t=low.T.copy()
    high_t=high.T.copy()
    zone=BVHTree.FromPolygons(surface.tolist(),triangles.tolist(),all_triangles=True,epsilon=.001)
    for tag,(offset,count) in info.items():
        name=tag.split('_')[0]
        v,t=model(path/(tag+'.mesh'))
        a,b=v.min(0),v.max(0)
        center=(a+b)*.5
        r=(b-a)*.5
        delta=TRAVEL.get(name,(0.,0.,0.,0.))
        padded=r+np.asarray(delta[:3])+delta[3]*np.linalg.norm(abs(center)+r)
        rows=np.frombuffer(raw,dtype='<f4',count=count*12,offset=offset).reshape(count,4,3)
        assert np.isfinite(rows).all() and (np.linalg.det(rows[:,:3])>0.).all(),(key,tag)
        pos=center@rows[:,:3]+rows[:,3]
        extent=padded@abs(rows[:,:3])
        for index,box in enumerate(zip(pos-extent,pos+extent)):
            p,q=box
            possible=(high_t[0]>=p[0])&(high_t[1]>=p[1])&(high_t[2]>=p[2])&(low_t[0]<=q[0])&(low_t[1]<=q[1])&(low_t[2]<=q[2])
            if not np.any(possible):continue
            local=elements[np.minimum(len(elements)-1,(cells[possible,None]+np.arange(batch_size))).ravel()]
            corners=local.min(1)
            ends=local.max(1)
            m=rows[index]
            for sample,transform in enumerate(positions(name,m)):
                x=v@transform[:3]+transform[3]
                if not (((x.max(0)+.02>=corners)&(x.min(0)-.02<=ends)).all(1)).any():continue
                hits=zone.overlap(BVHTree.FromPolygons(x.tolist(),t.tolist(),all_triangles=True,epsilon=.001))
                if not hits:continue
                found={}
                for triangle,_ in hits:
                    i,j,area=meta[triangle]
                    found.setdefault((i,area),[]).append(j)
                for (i,area),records in found.items():
                    e=head['links'][i]
                    d=[round(e['begin']+float(s)/(e['count']-1)*(e['end']-e['begin']),1) for s in (min(records),max(records))]
                    yield dict(name=tag,index=index,link=i,area=area,begin=d[0],end=d[1],
                               pos=np.round(m[3].astype(float),1).tolist(),layer='Godot',sample=sample)
                break
