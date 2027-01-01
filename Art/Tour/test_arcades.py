"""Check the packed passage triangles against the *other* roads as well.

Every road pose gets an oriented clearance box, including both trajectories
of a launch, the space between them and wall rides. Use exact separating
axes, then check the exterior of the pressure hull against spheres. The more
expensive camera sweeps are tested separately with the game and Blender.
"""
from collections import defaultdict
import argparse
import numpy as np
from plan import ROOT,norm,unit,selected_routes
import arcades
from race_lines import road


def candidates(bounds,low,high):
    # Coarse consecutive groups of poses cull whole sections first.
    lo,hi=bounds
    starts=np.arange(0,len(lo),24)
    ends=np.r_[starts[1:],len(lo)]
    a=np.minimum.reduceat(lo,starts,axis=0)
    b=np.maximum.reduceat(hi,starts,axis=0)
    select=np.flatnonzero(((a<=high.max(0))&(b>=low.min(0))).all(1))
    ll,rr=low.T.copy(),high.T.copy()
    rows=[]
    total=0
    for j in select:
        keep=np.flatnonzero((ll[0]<=b[j,0])&(rr[0]>=a[j,0])&
                            (ll[1]<=b[j,1])&(rr[1]>=a[j,1])&
                            (ll[2]<=b[j,2])&(rr[2]>=a[j,2]))
        if not len(keep):continue
        i=slice(starts[j],ends[j])
        c,d=lo[i].T.copy(),hi[i].T.copy()
        p,q=ll[:,keep],rr[:,keep]
        first,second=np.where((p[0]<=d[0,:,None])&(q[0]>=c[0,:,None])&
                              (p[1]<=d[1,:,None])&(q[1]>=c[1,:,None])&
                              (p[2]<=d[2,:,None])&(q[2]>=c[2,:,None]))
        rows.append((first+starts[j],keep[second]))
        total+=len(first)
        if total>48000:
            yield tuple(np.concatenate(z) for z in zip(*rows))
            rows=[];total=0
    if rows:yield tuple(np.concatenate(z) for z in zip(*rows))


def contact(local,half):
    # Triangle vs. axis-aligned box, coordinates in the road frame.
    idx=np.flatnonzero(((local.min(1)<=half)&(local.max(1)>=-half)).all(1))
    if not len(idx):return idx
    a,b,c=np.moveaxis(local[idx],1,0)
    h=half[idx]
    normal=np.cross(b-a,c-a)
    hit=abs((a*normal).sum(1))<=(h*abs(normal)).sum(1)+1.e-7
    for v,z,q in ((a,b,c),(b,c,a),(c,a,b)):
        axis=z-v
        v0=np.cross(axis,v)
        v1=np.cross(axis,q)
        edge=abs(axis)
        r=edge[:,[1,2,0]]*h[:,[2,0,1]]+edge[:,[2,0,1]]*h[:,[1,2,0]]
        hit&=((np.minimum(v0,v1)<=r)&(np.maximum(v0,v1)>=-r)).all(1)
    return idx[hit]


def distance2(tri):
    a,b,c=np.moveaxis(tri,1,0)
    n=unit(np.cross(b-a,c-a))
    inner=norm(n)>.5
    ds=np.full(len(n),np.inf)
    for p,q in ((a,b),(b,c),(c,a)):
        d=q-p
        inner&=(np.cross(d,-p)*n).sum(1)>=0.
        k=(-(d*p).sum(1)/np.maximum(1.e-12,(d*d).sum(1))).clip(0.,1.)
        w=p+k[:,None]*d
        ds=np.minimum(ds,(w*w).sum(1))
    return np.where(inner,(a*n).sum(1)**2,ds)


def corridors(head,survey):
    boxes=[]
    radius,travel,foot=head['wall_profile']
    for i,(road,p) in enumerate(zip(head['links'],survey)):
        right=unit(np.cross(p[:,3:6],p[:,6:9]))
        up=unit(np.cross(right,p[:,3:6]))
        axis=np.stack([right,up,p[:,3:6]],axis=2)
        width=p[:,9].copy()
        for patch in road.get('infill',()):width[int(patch[0])]+=patch[2]
        x=np.linspace(0.,road['length'],len(p))
        def add(offset,bottom,top,transverse,kind):
            mid=p[:,:3]+right*np.asarray(offset)[...,None]+up*((top+bottom)*.5)[...,None]
            dims=np.column_stack(np.broadcast_arrays(transverse,(top-bottom)*.5,2.1,width)[:3])
            boxes.append((mid,axis,dims,np.stack([x*0.+i,x,x*0.+kind],1)))
        top=np.full(len(x),8.4)
        bottom=np.full(len(x),-1.42)
        if road['air']:
            top+=2.6
            # The player can under-boost and drop away from the top arc.
            entry=head['links'][road['before'][0]]
            for other in entry['after']:
                if other==i or not head['links'][other]['air']:continue
                q=survey[other]
                level=np.interp(norm((p[:,:3]-p[0,:3])[:,::2]),norm((q[:,:3]-p[0,:3])[:,::2]),q[:,1])
                bottom=np.minimum(bottom,level-p[:,1]-1.42)
        add(0.,bottom,top,width+1.12,0)
        if road['wall']:
            lift=np.abs(p[:,10])
            length=(travel+foot)*lift
            angle=np.minimum(length/radius,np.pi*.5)
            rise=radius*(1.-np.cos(angle))+np.maximum(0.,length-radius*np.pi*.5)
            edge=width+radius*np.sin(angle)-foot*lift
            add((edge-4.1)*road['wall'],bottom,rise+4.7,6.1,1)
    centre,axis,dims,meta=map(np.concatenate,zip(*boxes))
    ext=(np.abs(axis)*dims[:,None,:]).sum(2)
    return (centre-ext,centre+ext),centre,axis,dims,meta

def probe(r,coverage=True):
    head,data=arcades.read(r.key,True,sweep=True)
    h,roads=road(ROOT/'Game/assets/roads',r.key)
    assert head['track']==r.key and abs(head['length']-h['length'])<.002
    forks=0
    for room in head['rooms']:
        if room['branch']:
            f,*arms=room['intervals']
            assert h['links'][f[0]]['action']=='fork'
            assert sorted(z[0] for z in arms)==sorted(h['links'][f[0]]['after'])
            assert min(z[2] for z in arms)>24 and f[2]-f[1]>15,(r.key,room['title'],room['intervals'])
            forks+=1
    if coverage:assert forks and len(head['rooms'])>=2,r.key
    bounds,centre,axis,dims,meta=corridors(h,roads)
    wet=h['tour'].get('pressure')
    if wet:
        import hulls
        rb=arcades.Ribbon(r)
        g=rb.build()
        sample,_=hulls.seeds(rb,g,wet)
        pos=sample[:,:3]
        radii=sample[:,3]+.96
        cloud=pos-radii[:,None],pos+radii[:,None]
    found=defaultdict(list)
    total=0
    swept=0
    for room,detail,p,faces in data:
        tri=p[faces]
        assert np.isfinite(tri).all()
        if detail>1:swept+=1
        else:total+=len(faces)
        low,high=tri.min(1),tri.max(1)
        for i,j in candidates(bounds,low,high):
            local=(tri[j]-centre[i,None,:])@axis[i]
            overlap=contact(local,dims[i])
            for road_id,metre,kind in meta[i[overlap]]:
                found[room['title'],int(road_id),'wall' if kind else 'lane'].append((metre,0.))
        if wet:
            for i,j in candidates(cloud,low,high):
                gap=np.sqrt(distance2(tri[j]-pos[i,None]))-radii[i]
                hits=gap<0.
                for part,depth in zip(sample[i[hits]],gap[hits]):
                    e=g.links[int(part[16])]
                    found[room['title'],e.id,'glass'].append((e.metric[int(part[17])],depth))
    for (name,road_id,kind),pts in found.items():
        x,d=np.array(pts).T
        print(f'{r.key} {name} {kind} {road_id} @ {x.min():.1f}..{x.max():.1f} m {len(x)}'+(f' {d.min():.2f}' if d.min()<0 else ''),flush=True)
    return np.array([len(found),len(head['rooms']),forks,len(centre),total,swept])


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('courses',nargs='*')
    args=parser.parse_args()
    total=np.zeros(6,dtype=np.int64)
    for r in selected_routes(args.courses):total+=probe(r)
    print('%d conflicts in %d passages (%d junctions), %d swept poses, %d triangles, %d motion envelopes'%tuple(total))
    raise SystemExit(1 if total[0] else 0)
