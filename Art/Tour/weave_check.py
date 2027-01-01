"""Count genuine, separated crossings from the actual exported driving lines."""
from pathlib import Path
import numpy as np
from plan import ROOT, STYLES, selected_routes, norm, unit
from race_lines import road


def cross(a,b):
    return a[...,0]*b[...,1]-a[...,1]*b[...,0]


def passages(header,frames):
    """Only transverse intersections in plan, not overlap at a fork or a coil.
    Return each pair with local metres, progress, elevation and actual position.
    Use a 2D hash to avoid considering every pair of 1.6 m road segments.
    """
    segments=[]
    for i,(link,frame) in enumerate(zip(header['links'],frames)):
        if link['air']<0:continue
        stride=4
        idx=np.unique(np.r_[np.arange(0,len(frame),stride),len(frame)-1])
        q=idx/(len(frame)-1)
        pose=np.column_stack((frame[idx,:3],link['length']*q,link['begin']+(link['end']-link['begin'])*q,np.full(len(idx),i)))
        segments.append(np.stack([pose[:-1],pose[1:]],axis=1))
    v=np.concatenate(segments)
    xz=v[:,:,[0,2]]
    lo,hi=np.floor(xz.min(1)/20).astype(int),np.floor(xz.max(1)/20).astype(int)
    bins={}
    for m,((a,b),(c,d)) in enumerate(zip(lo,hi)):
        for x in range(a,c+1):
            for z in range(b,d+1):bins.setdefault((x,z),[]).append(m)
    it=[(a,b) for group in bins.values() for j,b in enumerate(group) for a in group[:j] if b>a+1]
    if not it:return []
    i,j=np.array(it).T
    u=xz[:,1]-xz[:,0]
    den=cross(u[i],u[j])
    r=xz[j,0]-xz[i,0]
    with np.errstate(divide='ignore',invalid='ignore'):
        ci=cross(r,u[j])/den
        cj=cross(r,u[i])/den
    # A vertical ascent has no valid plan direction, even when floating
    # point noise makes its projection wander back and forth on the spot.
    grade=norm(u)>.77*norm(v[:,1,:3]-v[:,0,:3])
    sel=(ci>=0)&(cj>=0)&(ci<1)&(cj<1)&grade[i]&grade[j]&(abs(den)>.30*norm(u[i])*norm(u[j]))
    found={}
    for a,b,la,lb in zip(i[sel],j[sel],ci[sel],cj[sel]):
        p,t=[v[n,0]+ratio*(v[n,1]-v[n,0]) for n,ratio in ((a,la),(b,lb))]
        if abs(p[1]-t[1])<18:continue
        delta=abs(p[4]-t[4])
        dx=min(delta,header['length']-delta)
        sameway=dx>135.
        # Routes with different progress can still be mutually exclusive.
        a1,b1=sorted((p,t),key=lambda col:col[4])
        if sameway and int(a1[5])!=int(b1[5]):
            todo=[int(a1[5])]
            seen=set()
            while todo:
                e=todo.pop()
                if e in seen:continue
                seen.add(e)
                if e==header['last']:continue
                todo.extend(header['links'][e]['after'])
            sameway=int(b1[5]) in seen
        over,under=sorted([p,t],key=lambda col:-col[1])
        upper,lower=int(over[5]),int(under[5])
        air=header['links'][upper]['air']>0
        row=dict(top=upper,bottom=lower,deck=round(over[3],2),floor=round(under[3],2),
                 head=round(over[1]-under[1],1),jump=air,continuous=bool(sameway),
                 gap=round(dx,2),angle=float(round(np.degrees(np.arccos(abs(unit(u[a])@unit(u[b])))),1)),
                 centre=[round(float(p[k]),2) for k in (0,2)],
                 points=[round(over[4],2),round(under[4],2)])
        if any(norm(np.subtract(x['centre'],row['centre']))<12. and
               max(abs(np.subtract(x['points'],row['points'])))<24. for x in found.values()):continue
        found[upper,lower,round(over[3]),round(under[3])]=row
    return list(found.values())


def inspect_all(folder,keys):
    total=[0]*4
    for key in keys:
        found=passages(*road(folder,key))
        own=[p for p in found if p['continuous']]
        total[0]+=len(found)
        total[1]+=len(own)
        total[2]+=bool(own)
        total[3]+=sum(p['jump'] for p in own)
        print(key,*(str(p['top'])+('^' if p['jump'] else '>')+str(p['bottom'])+('' if p['continuous'] else 'b') for p in found))
    print(len(keys), 'tracks,',total[0],'crossings,',total[1],'on the same lap on',total[2],'tracks,',total[3],'by air')


if __name__=='__main__':
    import sys
    folder=Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'Game/assets/roads'
    if len(sys.argv)>2:inspect_all(folder,sys.argv[2:])
    else:
        inspect_all(folder,STYLES)
        inspect_all(folder,[r.key for r in selected_routes()])
