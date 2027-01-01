"""Identify drivable elements of every line in a shipped .road.
Each entry returns road indices, rather than a count inferred from a map label.
"""
from pathlib import Path
from collections import defaultdict, Counter
import json
import numpy as np
from plan import ROOT, STYLES, CLASSIC_ORDER, calendar, load, WATER
from track_study import runs, study
from race_lines import road
from steering_study import trace


def examine(folder,key,world):
    header,poses=road(folder,key)
    stock=study(folder,key,world)
    return dict(name=header['name'],features=road_features(header,poses,world),
                parts=stock['parts'],half=stock['half'],locked=stock['locked'])


def road_features(header,poses,world,positions=None):
    """Report each matching road once. Optionally keep the local metres
    of the strongest example on that road for the comparison links."""
    def locate(name,road,at,span=1.):
        if positions is not None:
            slots=positions.setdefault(name,{})
            if road not in slots or span>slots[road][1]:
                slots[road]=(max(0.,min(float(at),links[road]['length'])),float(span))
    links=header['links']
    layers=defaultdict(list)
    def mark(feature,at=None,span=1.):
        if i not in layers[feature]:layers[feature].append(i)
        if at is not None:locate(feature,i,at,span)
    def stretch(feature,select,length):
        for a,b in runs(select):
            if (b-a)*step>=length:mark(feature,(a+b-1)*.5*step,(b-a)*step)
    def reachable(root):
        seen={root}
        stack=[root]
        while stack:
            e=stack.pop()
            if e==header['last']:continue
            for other in links[e]['after']:
                if other not in seen:
                    seen.add(other)
                    stack.append(other)
        return seen
    def before_next(root,limit=175):
        stack=[(root,0.)]
        seen={}
        while stack:
            e,d=stack.pop()
            if e in seen and seen[e]<=d:continue
            seen[e]=d
            l=links[e]
            rem=d+l['length']
            if rem<=limit and not l['air'] and e!=header['last']:
                stack.extend((j,rem) for j in l['after'])
        return seen
    wheels={a for *_,exits in header['switches'] for a in exits}
    for i,(l,v) in enumerate(zip(links,poses)):
        if l['air']:continue
        L=l['length']
        step=L/(len(v)-1)
        yaw=trace(l,v)
        yaw_avg=np.interp(np.linspace(.5*step,L-.5*step,len(v)-1),np.linspace(.5,L-.5,len(yaw)),yaw)
        pitch=v[:,4]
        up=v[:,7]
        bank=np.cross(v[:,3:6],v[:,6:9])[:,1]
        width=v[:,9]
        wall=l['wall']
        if wall:
            mark('wall')
            mark('wall_left' if wall<0 else 'wall_right')
            if i in wheels:mark('wall_gate')
            for tag in ('pads','rings'):
                for s,x,j in header[tag]:
                    if j==i and x*wall>13:mark('wall_pad' if tag=='pads' else 'wall_rings',s)
            if any(links[j]['action']=='fork' and links[j]['length']<120 for j in l['after']):mark('wall_fork')
        stretch('inverted',up<-.86,100)
        stretch('ceiling',up<-.86,230)
        stretch('sideways',(abs(up)<.25)&(abs(pitch)<.42),70)
        # A full loop has a climb, a reversed deck, then a dive. Many of
        # the small classic loops spend less than 40 m near the vertical.
        # Count each reversal, including neighbours on a single link.
        turns=[]
        for a,b in runs(up<-.79):
            if (b-a)*step<18.:continue
            lead=pitch[max(0,a-round(145/step)):a]
            fall=pitch[b:b+round(145/step)]
            if np.max(lead,initial=0)>.855 and np.min(fall,initial=0)<-.855:
                turns.append((a+b-1)*.5*step)
                mark('loop',turns[-1],(b-a)*step)
        if len(turns)>1:mark('double_loop',turns[0])
        stretch('vertical',(abs(pitch)>.95),45)
        # A wall return can precede a loop on the same road. Isolate
        # the tall legs instead of using the minimum up of the whole link.
        verticals=[(a,b) for a,b in runs(abs(pitch)>.95) if (b-a)*step>43.]
        for (a,b),(c,d) in zip(verticals,verticals[1:]):
            if pitch[a]*pitch[c]>=0. or np.any(up[b:c]<-.84):continue
            mark('cliff' if np.max(abs(bank[a:d]))>.85 else 'shaft',(b+c-1)*.5*step,(d-a)*step)
        if world in WATER and world in (7,12):
            depth=WATER[world]-v[:,1]
            if depth.max()>0:mark('deep',np.argmax(depth)*step,depth.max())
            if depth.min()<0<depth.max():
                j=int(np.flatnonzero(np.diff(depth>0))[0])
                t=-depth[j]/(depth[j+1]-depth[j])
                mark('waterline',(j+t)*step)
        stretch('steep',(abs(pitch)>.33)&(abs(pitch)<.92),40)
        stretch('camber',(np.abs(bank)>.37)&(up>.55)&(abs(pitch)<.5),50)
        stretch('neck',width<7.6,42)
        stretch('narrow_lane',width<7.6,105)
        if np.ptp(width)>3.2 and width.min()<7.6:
            mark('pinch',np.argmax(abs(np.gradient(width)))*step,np.ptp(width))
        stretch('wide',width>11.5,50)
        for s,t in runs(abs(yaw)>.009):
            if t-s<30:continue
            angle=np.sum(abs(yaw[s:t]))
            if angle>2.36:mark('hairpin',(s+t)*.5*L/len(yaw),angle)
        stretch('kicker',abs(np.gradient(pitch)/step)>.009,14)
        stretch('rising_turn',(pitch[1:]>.13)&(abs(yaw_avg)>.01),55)
        stretch('diving_turn',(pitch[1:]<-.13)&(abs(yaw_avg)>.01),55)
        if L>80 and np.ptp(pitch)>.18:
            peaks=[(a,b) for a,b in runs((pitch>.115)&(up>.75)) if (b-a)*step>=12]
            for a,end in peaks:
                drop=pitch[end:end+max(2,round(75/step))]
                if np.min(drop,initial=0)<-.115:
                    mark('rise_fall',(end+np.argmin(abs(drop[:np.argmin(drop)+1])))*step)
        if l['action']=='fork':
            mark('fork')
            if len(l['after'])>2:mark('triple')
            if up[-1]<-.84:mark('upside_fork')
            if abs(bank[-1])>.42:mark('tilted_fork')
            if abs(pitch[-1])>.12:mark('sloped_fork')
            if any(a in wheels for a in l['after']):mark('gate_at_fork')
            branches=[reachable(r) for r in l['after']]
            intersection=set.intersection(*branches)
            before_meet=[k-intersection for k in branches]
            if any(any(links[j]['action']=='fork' for j in group) for group in before_meet):mark('nested')
            if any(any(links[j]['wall'] for j in group) for group in before_meet):mark('wall_choice')
            if all(any(links[j]['action']=='ramp' for j in group) for group in before_meet):mark('ramp_pair')
            if any(any(np.min(poses[j][:,7])<-.88 and not links[j]['air'] for j in group) for group in before_meet):mark('inverted_branch')
            if any(any(links[j]['action']=='ramp' and links[j]['length']+d<174 for j,d in before_next(r).items()) for r in l['after']):mark('early_ramp')
        if l['action']=='ramp':
            mark('jump')
            if width[-1]<6.6:mark('half')
            if any(links[j]['length']>155 for j in l['after']):mark('long_jump')
            if any(links[j]['length']<95 for j in l['after']):mark('short_jump')
            dest=[links[j]['after'][0] for j in l['after']]
            if len(dest)>1 and max(poses[j][0,1] for j in dest)-min(poses[j][0,1] for j in dest)>5:mark('two_levels')
            for platform in dest:
                early=before_next(platform,150)
                if any(links[j]['action']=='fork' and links[j]['length']+d<150 for j,d in early.items()):mark('land_to_fork')
                if any(links[j]['action']=='ramp' and links[j]['length']+d<150 for j,d in early.items()):mark('land_to_ramp')
        paving=l.get('paving',[])
        for n,(s,material) in enumerate(paving):
            if world not in (9,13) and (world not in (6,14) or material!=2 or world==6 and wall) and (not wall or world in (2,6)) and (material in (1,2,3) or world in (2,4,8,11) and material==8 or world==0 and material==0):
                finish=paving[n+1][0] if n+1<len(paving) else L
                mark('glass',(s+finish)/2.,finish-s)
    for origin,s,_,_,exits in header['switches']:
        i=origin
        if len(exits)>1:mark('multi_gate',s)
        if any(links[j]['begin']<=links[i]['begin'] for j in exits):mark('next_lap',s)
    for i,s,x,kind in header['markers']:mark('marker_'+str(kind),s)
    return layers


def catalogue(folder):
    routes=load()
    library=STYLES+[r.key for r in routes]
    order=CLASSIC_ORDER+[i for ids in calendar() for i in ids if i>=15]
    return {library[i]:examine(folder,library[i],i if i<15 else routes[i-15].style) for i in order}


if __name__=='__main__':
    import argparse
    parser=argparse.ArgumentParser()
    parser.add_argument('--roads',type=Path,default=ROOT/'Game/assets/roads')
    parser.add_argument('--save',type=Path)
    args=parser.parse_args()
    items=catalogue(args.roads)
    if args.save:args.save.write_text(json.dumps(items,ensure_ascii=False,indent=1),encoding='utf-8')
    for name in sorted(set(k for d in items.values() for k in d['features'])):
        a,b=([k for k,d in items.items() if name in d['features'] and (k in STYLES)==f] for f in (True,False))
        print(f'{name:17s} {len(a):2} {len(b):2}  ',*a if len(a)<8 else [])
