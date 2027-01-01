"""Cross-link the two measured appearances of each tested road feature.
Road IDs change when a section is rebuilt. Resolve the route rank and
station from the current ribbon, including all earlier landing choices.
"""
import argparse
from functools import lru_cache
import numpy as np
from plan import ROOT, STYLES, HERE, selected_routes
from atlas import graph
from race_lines import road
from track_catalog import road_features
from test_steering import baseline

REPORT=ROOT/'Build/DrivingStudy-3.3.0.md'


def plans(book,index,rank=0,line=(),starts=(),total=0.):
    r=book['roads'][index]
    if index==book['end']:
        yield rank,line+(index,),dict(zip(line+(index,),starts+(total,)))
        return
    for j in sorted(r['to'],key=lambda x:x!=r['to'][r['main']]):
        yield from plans(book,j,rank,line+(index,),starts+(total,),total+r['m'])
        rank+=book['roads'][j]['ways']


def event(info,poses,source,feature,route,metres):
    links=info['links']
    idx=route.index(source)
    chosen=links[source]
    tail=metres[source]+chosen['length']
    ramps=chosen['action']=='ramp'
    if chosen['wall']:
        return tail-2 if feature=='wall_fork' else .5*(tail+metres[source])
    if not ramps and chosen['action']!='fork':
        raise ValueError((info['name'],source,feature))
    after=route[idx+1]
    if feature in ('short_jump','long_jump'):
        flight=links[after]['length']
        if (flight<95 if feature=='short_jump' else flight>155):
            return tail+flight*.5
        return None
    if feature in ('land_to_ramp','land_to_fork','early_ramp'):
        start=idx+(2 if ramps else 1)
        landing=metres[route[start]]
        kind='fork' if feature=='land_to_fork' else 'ramp'
        cutoff=174 if feature=='early_ramp' else 150
        for other in route[start:]:
            r=links[other]
            x=metres[other]+r['length']
            if r['air'] or x-landing>=cutoff:return None
            if r['action']==kind:return landing+min((x-landing)*.35,12.)
        return None
    if feature in ('inverted_branch','wall_choice','nested','ramp_pair'):
        # The target must still be on a specific branch. A garage wall or
        # new junction beyond the common exit is not evidence of nesting.
        @lru_cache(None)
        def reach(first):
            if first==info['last']:return {first}
            return {first}.union(*(reach(x) for x in links[first]['after']))
        joined=set.intersection(*(reach(j) for j in chosen['after']))
        for j in route[idx+1:]:
            if j in joined:break
            r=links[j]
            if feature=='wall_choice' and r['wall']:return metres[j]+r['length']*.5
            if feature=='nested' and r['action']=='fork':return metres[j]+r['length']-1
            if feature=='ramp_pair' and r['action']=='ramp':return tail-1
            if feature=='inverted_branch' and not r['air']:
                up=poses[j][:,7]
                if up.min()<-.88:
                    return metres[j]+np.argmin(up)*r['length']/(len(up)-1)
        return None
    if feature=='gate_at_fork':
        if all(after not in exits for *_,exits in info['switches']):return None
    return tail-1.


class Study:
    def __init__(self,key):
        h,p=road(ROOT/'Game/assets/roads',key)
        self.key=key
        self.classic=key in STYLES
        world=STYLES.index(key) if self.classic else h['tour']['style']
        self.places={}
        self.features=road_features(h,p,world,self.places)
        self.info=h
        self.poses=p
        self.book=graph(key,h,p)

    def link(self,name):
        points=self.places.get(name,{})
        # Longest qualifying run, then first reachable route in the atlas.
        for j in sorted(self.features[name],key=lambda j:-points.get(j,(0.,0.))[1]):
            for rank,line,starts in plans(self.book,self.book['start']):
                if j not in starts:continue
                if j in points:
                    station=starts[j]+points[j][0]
                else:
                    station=event(self.info,self.poses,j,name,line,starts)
                if station is None:continue
                metre=int(round(station))
                distance=starts[line[-1]]+self.info['links'][line[-1]]['length']
                assert 0<metre<distance,(name,self.key,metre,distance)
                at=f"{metre/1000:.2f}"
                prefix='classic/' if self.classic else ''
                return f"[{self.info['name']} · {at} km](TrackAtlas.html#{prefix}{self.key}:{rank}:m:{metre})"
        raise ValueError((self.key,name,'no matching branch'))


def make():
    old=baseline()
    all_keys=STYLES+[v.key for v in selected_routes()]
    current={key:Study(key) for key in all_keys}
    origin=set(STYLES)
    extra=set(all_keys)-origin
    covered=set()
    distinct=set()
    rows=[]
    for row in (HERE/'examples.txt').read_text(encoding="utf-8-sig").splitlines()[1:]:
        if not row.strip():continue
        if row.startswith('# '):
            rows.extend(['### '+row[2:],'',
                         '| Feature | Classic out of 15 | 3.2.1 out of 41 | 3.3.0 out of 41 | Classic example | 3.3.0 example |',
                         '| --- | ---: | ---: | ---: | --- | --- |'])
            continue
        codes,label=row.split(' | ')
        name,a,b=codes.split()
        assert a in origin and b in extra and name not in distinct
        distinct.add(name)
        covered.update((a,b))
        n=sum(name in current[k].features for k in origin)
        before=sum(name in old[k]['features'] for k in extra)
        now=sum(name in current[k].features for k in extra)
        if not before:label='**'+label+'**'
        rows.append(f'| {label} | {n} | {before} | {now} | {current[a].link(name)} | {current[b].link(name)} |')
    assert set().union(*(current[k].features for k in origin))==distinct
    assert covered==set(all_keys)
    print(len(distinct),'features,',len(distinct)*2,'matched routes on',len(covered),'circuits')
    return '\n'.join(rows).replace('|\n### ','|\n\n### ')+'\n\n'


if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--write',action='store_true')
    options=args.parse_args()
    data=REPORT.read_text(encoding='utf-8')
    start=data.index('### Route choices and gates')
    end=data.index('A half ramp occupies',start)
    table=make()
    if options.write:
        REPORT.write_text(data[:start]+table+data[end:],encoding='utf-8',newline='\n')
    else:
        assert data[start:end]==table,'Outdated route links. Run study_links.py --write after changing the calendar or track.'
