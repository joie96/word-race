"""Survey shipped .road centre lines at one metre intervals, independent of authoring tools."""
from pathlib import Path
import json
from statistics import median
import numpy as np
from plan import ROOT, STYLES, CLASSIC_ORDER, calendar, load, interp

def road(folder, key):
    raw=(Path(folder)/(key+'.road')).read_bytes()
    size=int.from_bytes(raw[4:8],'little')
    header=json.loads(raw[8:8+size])
    poses=np.frombuffer(raw[8+size:],'<f4').reshape(-1,15).astype(float)
    split=np.cumsum([v['count'] for v in header['links']])
    assert len(poses)==split[-1]
    return header,np.split(poses,split[:-1])

def forks(links):
    # Sum paths up to the nearest common node. A bypass can contain multiple links.
    for fork in links:
        if fork['action']!='fork':continue
        walks=[]
        for i in fork['after']:
            path={}
            length=0.
            while i not in path:
                path[i]=length
                seg=links[i]
                length+=seg['length']
                i=seg['after'][seg['preferred']]
            walks.append(path)
        common=set.intersection(*(set(walk) for walk in walks))
        joint=min(common,key=lambda i:max(walk[i] for walk in walks))
        yield sorted(walk[joint] for walk in walks)

def turns(p, arc):
    # Reproduce Course.Road.sample. In particular, a jump has a nominal
    # distance on the lap clock and a longer 3D flight path. A steeper arc
    # must not inflate the denominator in the turns-per-km comparison.
    p=np.asarray(p,dtype=float)
    m=int(round(arc[-1]))
    q=interp(arc,p,np.linspace(0,arc[-1],m,endpoint=False))
    h=np.roll(q,-6,axis=0)-np.roll(q,6,axis=0)
    az=np.arctan2(h[:,2],h[:,0])
    bend=np.angle(np.exp(1j*(np.roll(az,-1)-az)))
    # From directly overhead the rising and falling arcs of a pitch
    # loop look like two hairpins. Exclude near-vertical tangents on
    # every circuit, including the classics and older comparison builds.
    grade=np.abs(h[:,1])/np.maximum(1e-6,np.linalg.norm(h,axis=1))
    u=np.clip((np.maximum(grade,np.roll(grade,-1))-.58)/.24,0.,1.)
    bend*=1.-u*u*(3.-2.*u)
    def window(n):
        c=np.r_[0,np.cumsum(np.r_[bend,bend[:n-1]])]
        return abs(c[n:]-c[:-n])
    sweep=np.rad2deg(window(240))
    # Non-overlapping windows; a long arc must not count once per metre.
    found=[]
    cost=sweep.copy()
    ix=np.arange(m)
    while cost.max()>=110:
        k=int(cost.argmax())
        found.append((round(cost[k],2),int((k+120)%m)))
        cost[np.abs((ix-k+m//2)%m-m//2)<240]=0
    return dict(m=m,radius=round(30/max(window(30)),1),sweep=round(max(sweep),1),
                pins=int(sum(a>=150 for a,_ in found)),tight=len(found),corners=found,
                vertical=round(float(np.ptp(p[:,1])),1),turning=round(np.rad2deg(abs(bend).sum())*1000/m))

def measure(folder,key):
    h,poses=road(folder,key)
    path=[];progress=[];start=0.
    for i in h['path']:
        length=h['links'][i]['length']
        progress.append(np.linspace(start,start+length,len(poses[i]))[:-1])
        path.append(poses[i][:-1,:3])
        start+=length
    assert abs(start-h['length'])<.1, (key,start,h['length'])
    path=np.vstack([*path,path[0][0]])
    arc=np.r_[np.concatenate(progress),start]
    splits=list(forks(h['links']))
    return dict(track=key,**turns(path,arc),forks=len(splits),branches=[[round(v) for v in p] for p in splits],
        jumps=sum(v['action']=='ramp' for v in h['links']),walls=sum(v['wall']!=0 for v in h['links']))

def stats(group):
    lengths=[max(row) for t in group for row in t['branches']]
    print(len(group),'routes, median m/radius/sweep/height/deg_per_km',
        *(round(median(t[k] for t in group),1) for k in ('m','radius','sweep','vertical','turning')),
        'totals pins/routes w pins/tight/forks/jumps',
        sum(t['pins'] for t in group),sum(t['pins']!=0 for t in group),sum(t['tight'] for t in group),
        len(lengths),sum(t['jumps'] for t in group),'long side median/max',round(median(lengths)),max(lengths))

def survey_all(folder):
    library=STYLES+[r.key for r in load()]
    order=CLASSIC_ORDER+[i for ids in calendar() for i in ids if i>=15]
    return [measure(folder,library[i]) for i in order]

if __name__=='__main__':
    import sys
    group=survey_all(sys.argv[1] if len(sys.argv)>1 else ROOT/'Game/assets/roads')
    if len(sys.argv)>2:Path(sys.argv[2]).write_text(json.dumps(group,indent=2))
    stats(group[:15])
    stats(group[15:])
