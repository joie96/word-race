"""Audit steering demand in the road's own frame. Works on any WRG2 set.
We integrate change in heading about the tyre normal, not compass bearing.
A vertical loop needs little steering. A 180° wall hairpin does need steering.
"""
import argparse,json
from pathlib import Path
import numpy as np
from plan import ROOT, STYLES, CLASSIC_ORDER, calendar, load, unit, interp
from race_lines import road
from track_study import runs


def trace(link,points):
    length=link['length']
    n=max(1,int(round(length)))
    ds=length/n
    z=interp(np.linspace(0,length,len(points)),points,np.linspace(0,length,n+1))
    f=unit(z[:,3:6])
    up=unit(z[:,6:9])
    side=unit(np.cross(f[:-1]+f[1:],up[:-1]+up[1:]))
    v=np.diff(f,axis=0)
    # Symmetric average of the two axes is second-order accurate, even
    # when the ribbon is twisting. A change of pitch contributes zero yaw.
    yaw=np.arcsin(np.clip(np.sum(v*side,axis=1),-.99,.99))/ds
    return yaw


def evaluate(h,frames):
    path=h['path']
    links=h['links']
    signal=[trace(l,p) for l,p in zip(links,frames)]
    roadmask=np.concatenate([np.full(len(signal[i]),not links[i]['air']) for i in path])
    k=np.concatenate([signal[i] for i in path])*roadmask
    def box(x):
        return np.convolve(np.pad(x,10,'wrap'),np.ones(21)/21,mode='valid')
    # 21 m sliding window, use absolute values so that a left-right
    # transition is not counted as a straight. Count runs across the line.
    intensity=box(abs(k))
    quiet=roadmask&(intensity<.0025)
    quiet_zones=runs(np.roll(quiet,-int(np.argmin(quiet))))
    spans=quiet_zones[:,1]-quiet_zones[:,0]
    ratio=lambda mask:round(float(np.sum(roadmask&mask)*100/roadmask.sum()),1)
    groups=[]
    for sign in (-1,1):
        for a,b in runs((k*sign>.0018)&roadmask):
            angle=np.degrees(sum(abs(k[a:b])))
            if angle>=17:groups.append((int(a),int(b),int(sign),round(angle)))
    groups.sort()
    linked=[(a,b) for a,b in zip(groups,groups[1:]) if b[2]!=a[2] and b[0]-a[1]<=70 and np.all(roadmask[a[1]:b[0]])]
    alt=[i for i,l in enumerate(links) if i not in path and not l['air']]
    secondary=np.concatenate([signal[i] for i in alt]) if alt else np.array([])
    return dict(name=h['name'],lap=round(h['length']),solid=int(roadmask.sum()),quiet=ratio(quiet),cruise=ratio(intensity<.004),mean=round(float(np.degrees(sum(abs(k)))*1000/roadmask.sum())),firm=ratio(intensity>.009),long=int(max(spans,default=0)),over=int(sum(spans[spans>=150])),segments=len(groups),pairs=len(linked),alt=len(secondary),altquiet=int(sum(abs(secondary)<.0025)),sweeps=groups)


def survey(folder):
    library=STYLES+[r.key for r in load()]
    order=CLASSIC_ORDER+[i for ids in calendar() for i in ids if i>=15]
    return {library[i]:evaluate(*road(folder,library[i])) for i in order}


def report(rows,list_all=False):
    for classic in (True,False):
        subset=[v for key,v in rows.items() if (key in STYLES)==classic]
        title='Highway 35' if classic else 'New circuits'
        total=sum(v['solid'] for v in subset)
        print(title,len(subset),round(total/1000,1),'km of road')
        if list_all:
            for v in subset:
                print(f"{v['name']:20} {v['lap']:5}  {v['quiet']:4} %  {v['mean']:4}°/km  {v['long']:4} m   {v['pairs']:2} pairs")
        for what in ('quiet','cruise','firm','mean','long','over','pairs','segments'):
            a=np.array([v[what] for v in subset])
            q=np.rint(np.percentile(a,[25,50,75])).astype(int)
            print(what,round(float(np.average(a,weights=[v['solid'] for v in subset])),1),q)
        print('pairs/km',round(sum(v['pairs'] for v in subset)*1000/total,2),
              'runs >=150m',round(sum(v['over'] for v in subset)*100/total,1),
              'side quiet',round(sum(v['altquiet'] for v in subset)*100/max(1,sum(v['alt'] for v in subset)),1))


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--roads',type=Path,default=ROOT/'Game/assets/roads')
    parser.add_argument('--save',type=Path)
    parser.add_argument('--list',action='store_true')
    args=parser.parse_args()
    rows=survey(args.roads)
    if args.save:args.save.write_text(json.dumps(rows,ensure_ascii=False),encoding='utf-8')
    report(rows,args.list)
