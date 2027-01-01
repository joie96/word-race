"""Audit driven geometry on all branches, including roads that aren't on the atlas centreline.

Read the compiled graph so a missed authoring tag or an unbuilt ramp cannot
masquerade as playable variety. Use step lengths, not number of samples.
Run with a second 3.0 road folder to compare the same tracks before and after.
"""
import json
from pathlib import Path
import numpy as np
from plan import ROOT, STYLES, load, calendar, WATER
from race_lines import road


def runs(flag):
    return np.flatnonzero(np.diff(np.r_[False,flag,False].astype(int))).reshape(-1,2)


def study(folder,key,world):
    h,frames=road(folder,key)
    links=h['links']
    gates={a for *_,exits in h['switches'] for a in exits}
    counts=dict(walls=0,forks=0,jumps=0,half=0,locked=0,more=0,
                climbs=0,falls=0,inverted=0,constricted=0)
    lengths=dict(solid=0.,narrow=0.,bank=0.,rapid=0.,flat=0.,upright=0.,upsidedown=0.,
                 submerged=0.,sheltered=0.)
    segments=[]
    # Distinguish a ramp choice directly off a normal deck from two
    # landing options on a full-width jump. Trace short entry links.
    for i,(l,p) in enumerate(zip(links,frames)):
        if l['air']:continue
        tag=[]
        if l['wall']:counts['walls']+=1;tag.append('L' if l['wall']<0 else 'R')
        if l['action']=='fork':
            counts['forks']+=1
            counts['more']+=int(len(l['after'])>2)
            tag.append('Y'+str(len(l['after'])))
        if l['action']=='ramp':
            counts['jumps']+=1
            narrow=p[-1,9]<6.6
            # Two parallel forks may lead onto one lip. Count that lip
            # once. Do not count a narrow landing followed by another jump.
            entries=[i]+[k for k in l['before'] if not links[k]['air']
                         and not links[k]['action'] and links[k]['length']+l['length']<=170]
            half=narrow and l['length']<=170 and any(
                links[b]['action']=='fork' for entry in entries for b in links[entry]['before'])
            locked=half and any(entry in gates for entry in entries)
            counts['half']+=int(half)
            counts['locked']+=int(locked)
            tag.append(('½!' if locked else '½') if half else 'J')
        step=l['length']/(len(p)-1)
        dist=np.full(len(p),step)
        dist[[0,-1]]*=.5
        lengths['solid']+=l['length']
        pitch=p[:,4]
        side_y=np.cross(p[:,3:6],p[:,6:9])[:,1]
        roll=np.unwrap(np.arctan2(side_y,p[:,7]))
        # Exclude deliberate loops, upside down driving and vertical turns.
        ordinary=(abs(pitch)<.42)&(p[:,7]>.64)&(abs(p[:,10])<.1)
        tests=dict(narrow=p[:,9]<7.6, bank=ordinary&(abs(side_y)>np.sin(np.radians(18))),
                   rapid=ordinary&(abs(np.gradient(roll)/step)>.0075),flat=ordinary&(abs(side_y)<.084),
                   upright=abs(pitch)>.93,upsidedown=p[:,7]<-.83)
        if world in (7,12):
            tests['submerged']=p[:,1]<WATER[world]
            for j,a,b in h.get('tour',{}).get('pressure',{}).get('runs',[]):
                if j==i:lengths['sheltered']+=b-a
        for kind,mask in tests.items():lengths[kind]+=dist[mask].sum()
        for field,sign,mask,limit in [('climbs','↑',pitch>.93,31),('falls','↓',pitch<-.93,31),
                                       ('inverted','∩',tests['upsidedown'],56),
                                       ('constricted','↦',tests['narrow'],42)]:
            for a,b in runs(mask):
                if (b-a)*step>=limit:
                    tag.append(sign+str(round((b-a)*step)))
                    counts[field]+=1
        if tag:segments.append([i,round(l['begin']),''.join(tag)])
    return dict(key=key,name=h['name'],m=round(h['length']),**counts,
                **{k:round(v,1) for k,v in lengths.items()},parts=segments)


def collect(folder,order=None):
    records=load()
    index=STYLES+[r.key for r in records]
    if order is None:order=[i for group in calendar(records) for i in group]
    return [study(folder,index[i],i if i<15 else records[i-15].style) for i in order]


def show(group,title):
    print(title,len(group))
    fields='walls forks jumps half locked more climbs falls inverted constricted'.split()
    print(' '.join(f'{k}={sum(g[k] for g in group)}' for k in fields))
    total=sum(g['solid'] for g in group)
    print(f'{round(total/1000,1)} km solids',*(f'{k} {sum(g[k] for g in group)*100/total:.2f}%' for k in
              'bank rapid narrow upright flat upsidedown'.split()))


if __name__=='__main__':
    import argparse
    parser=argparse.ArgumentParser()
    parser.add_argument('--before',type=Path)
    parser.add_argument('--save',type=Path)
    parser.add_argument('--list',nargs='*')
    args=parser.parse_args()
    groups=dict(current=collect(ROOT/'Game/assets/roads'))
    if args.before:groups['earlier']=collect(args.before)
    for name,s in groups.items():
        show([x for x in s if x['key'] in STYLES],'Classic')
        show([x for x in s if x['key'] not in STYLES],name)
        if args.list is not None:
            for x in s:
                if args.list and x['key'] not in args.list:continue
                print(x['key'],x['name'],x['m'],' '.join(f'{p[0]}:{p[2]}' for p in x['parts']))
    if args.save:args.save.write_text(json.dumps(groups,ensure_ascii=False,indent=1),encoding='utf-8')
