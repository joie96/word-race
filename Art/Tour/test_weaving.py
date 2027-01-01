"""Audit the topology that a player actually drives in the eight cups.

Use the same binary data as the game. A crossing of two optional arms is a
nice sight, but it does not count towards the same-lap requirement. A visit
to a room on one level is not a second visit on another level by default.
"""
import argparse
import json
from collections import Counter
from pathlib import Path
import numpy as np
from plan import ROOT,selected_routes
from race_lines import road
from weave_check import passages
import arcades
import crossovers

DUAL={'w06':(12,24),'u06':(7,8),'e06':(5,6),'s04':(6,18),
      'j04':(11,17),'o06':(6,27),'v05':(5,6),'c08':(13,14)}
PAIRS={'w05','w08','u05','e07','s07','j08','j10','o07','v10','c09'}


def jump_pairs(key,info,frames):
    edges=info['links']
    ys=sorted(info['tour'].get('half',[]),key=lambda t:edges[t[0]]['begin'])
    gates={e for row in info['switches'] for e in row[-1]}
    for ramp,long_air,short_air,catch,tail in ys:
        # Short launch and long launch land on the same road, and it
        # must still be possible to stay on the ground through the Y.
        e=edges[ramp]
        fork=edges[e['before'][0]]
        assert fork['action']=='fork' and len(fork['after'])>=2
        assert set(e['after'])=={long_air,short_air}
        assert edges[short_air]['after']==[catch] and edges[catch]['after']==[tail]
        assert edges[long_air]['after']==[tail] and edges[long_air]['air']>0
        assert edges[short_air]['air']<0
        assert frames[ramp][-1,9]<6.6
    for a,b in zip(ys,ys[1:]):
        if edges[a[-1]]['after']!=edges[b[0]]['before']:continue
        bridge=edges[edges[a[-1]]['after'][0]]
        assert 80.<bridge['length']<141.,bridge
        # Borealis Bay puts the free jump first. Three pairs have two
        # independent locks. The six remaining pairs have a free second lip.
        twice=key in {"w05","c09","v10"}
        assert (a[0] in gates)==(key!="e07"),(key,a,gates)
        assert (b[0] in gates)==(twice or key=="e07"),(key,b,gates)
        if b[0] in gates:
            pick,=[row for row in info['switches'] if b[0] in row[-1]]
            # Both landings and the normal road must have access to it.
            assert pick[0]==edges[b[0]]['before'][0] and pick[-1]==[b[0]],pick
            # The physical barrier is beyond this fork. The in-game test
            # also measures the remaining drive using the moulded divider.
            assert pick[1]>50. and bridge['length']-pick[1]>=30.,pick
            assert 4.5<=abs(pick[2])<=frames[pick[0]][:,9].min()-2.8,pick
        yield bridge['length']


def side_trip(key,info,frames,rooms):
    first,second=DUAL[key]
    edges=info['links']
    # The short route may itself start with a split ramp and landing.
    assert first in info['path'] and second not in info['path']
    assert edges[first]['after']==edges[second]['after']
    assert abs(edges[first]['end']-edges[second]['end'])<.1
    assert min(edges[i]['length'] for i in [first,second])>900.
    # Check that the two arms are actually far apart for part of the trip,
    # even if they cross twice and emerge side by side.
    xyz=np.array([frames[i][np.round(np.linspace(0,len(frames[i])-1,81)).astype(int),:3] for i in [first,second]])
    separation=np.linalg.norm(xyz[0]-xyz[1],axis=1)
    assert np.percentile(separation,65)>74.,(key,max(separation))
    styles=[]
    for i in (first,second):
        found={room['kind'] for room in rooms if not room['branch'] and
               any(j==i and b-a>=102. for j,a,b in room['intervals'])}
        # The sunny treetop road stays in the open for its whole length.
        styles.append(found if found else {'open'})
    assert styles[0] and styles[1] and styles[0]!=styles[1],(key,styles)


def observed_zones(key, path, starts, solid_below, rooms, spans):
    # Gather only centres actually passed. A volume on a neighbouring deck
    # or a gallery unique to the alternative route must not be credited.
    positions = [starts[idx]+p[t] for p in solid_below
                 if p['top'] in starts and p['bottom'] in starts
                 for idx,t in [(p['top'],'deck'),(p['bottom'],'floor')]]
    sections = [(starts[j]+a,starts[j]+b,label) for j in path for label,a,b in spans[j]]
    inside = {int(tag[1:]) for a,b,tag in sections if tag.startswith('#')}
    climate = {tag for a,b,tag in sections if not tag.startswith('#')}
    assert len(climate)>=2 and len(inside)>=2, (key,path,inside,climate)
    assert any(rooms[i]['branch'] for i in inside),(key,'no fork under cover',path)
    gap = min(max(a-c,c-b,0.) for c in positions for a,b,_ in sections)
    # At least one crossing must coincide with the change or be close to
    # its edge. Measure along the chosen arm, not through the scene in 3D.
    assert gap<=120.,(key,'unrelated setting and crossing',gap,path)
    return gap


def read_coverage(log):
    if not log:return {}
    data={}
    for line in log.read_text(encoding="utf-8-sig").splitlines():
        if line.startswith("DRIVING_SPANS "):
            _,key,payload=line.split(' ',2)
            assert key not in data,key
            data[key]=json.loads(payload)
    assert set(data)=={r.key for r in selected_routes()},'run test_districts.gd with --coverage'
    return data


def separate_ribbons(key,info,frames):
    """The neighbouring arm at an apron is allowed to share the pavement.

    Farther around the lap, reject any pair within the seven-metre broad
    phase used by Impact.airborne. Include near-parallel and vertical
    stretches that do not yield a transverse crossing in the atlas. Test
    the road baked into the game, including both nominal flight ribbons,
    not the variable elevation of a car doing a stunt.
    """
    blocks=[]
    for link,p in zip(info['links'],frames,strict=True):
        along=np.linspace(link['begin'],link['end'],len(p))
        # A sphere around the chord covers both full cross sections and
        # their interpolation, even on a steep or inverted bank.
        mid=(p[:-1,:3]+p[1:,:3])*.5
        radius=np.maximum(p[1:,9],p[:-1,9])+np.linalg.norm(mid-p[:-1,:3],axis=1)
        segments=np.column_stack((mid,radius,(along[1:]+along[:-1])*.5,np.diff(along)*.5))
        n=len(segments)
        blocks.append(segments[np.minimum(np.arange(((n+15)//16)*16),n-1).reshape(-1,16)])
    boxes=np.concatenate(blocks)
    centre=boxes[:,:,0:3].mean(axis=1)
    radius=(np.linalg.norm(boxes[:,:,:3]-centre[:,None,:],axis=2)+boxes[:,:,3]).max(axis=1)
    distance=boxes[:,:,4].mean(axis=1)
    reach=(np.abs(boxes[:,:,4]-distance[:,None])+boxes[:,:,5]).max(axis=1)
    lap=info['length']

    def lap_gap(a,b):
        d=np.abs(a-b)
        return np.minimum(d,lap-d)

    # Discard nearby stations, including the wrap at the start line.
    # A loop or a lift may return to the same XZ on the same road link.
    d=lap_gap(distance[:,None],distance[None,:])+reach[:,None]+reach[None,:]
    gap=centre[:,None,:]-centre[None,:,:]
    nearby=np.einsum('ijk,ijk->ij',gap,gap)<(radius[:,None]+radius[None,:]+7.)**2
    i,j=np.where(np.triu(nearby & (d>=90.)))
    if not len(i):return
    a,b=boxes[i,:,None,:],boxes[j,None,:,:]
    possible=lap_gap(a[...,4],b[...,4])+a[...,5]+b[...,5]>=90.
    gap=np.linalg.norm(a[...,:3]-b[...,:3],axis=-1)-a[...,3]-b[...,3]
    if np.any(possible & (gap<7.)):
        k,u,v=np.argwhere(possible & (gap<7.))[0]
        raise AssertionError((key,'inspect road separation at',a[k,u,0,4],b[k,0,v,4],gap[k,u,v]))


def passages_on_every_route(key,info,rooms,solid_below,coverage,gaps):
    """Include the turns and short landings left out by a main-line survey.

    Test a room once even when both legs traverse the same gallery. Require
    two different kinds of passages, a stretch in the open between them
    and a real floor-to-floor crossing available in that same lap.
    """
    finish=info['path'][-1]
    crossings=[(p['top'],p['bottom']) for p in solid_below if not p['jump']]
    links=info['links']

    def drive(path):
        last=path[-1]
        if last==finish:
            yield path
            return
        assert links[last]['after'],(key,'dead end',path)
        for j in links[last]['after']:
            assert j not in path,(key,'cycle',path,j)
            yield from drive(path+[j])

    count=0
    for path in drive([info['path'][0]]):
        count+=1
        starts={}
        metre=0.
        for j in path:
            starts[j]=metre
            metre+=links[j]['length']
        assert any(a in starts and b in starts for a,b in crossings),(key,'misses every deck',path)
        visits=[]
        for room in rooms:
            spans=sorted((starts[j]+a,starts[j]+b) for j,a,b in room['intervals'] if j in starts)
            # One stacked room may be visited twice, far apart in the lap.
            if not spans:continue
            u,v=spans[0]
            for a,b in spans[1:]:
                if a>v+1.:
                    visits.append((u,v,room['kind'],room['branch']))
                    u,v=a,b
                else:
                    v=max(b,v)
            visits.append((u,v,room['kind'],room['branch']))
        assert any(v[3] for v in visits),(key,'no sheltered junction',path)
        assert len({v[2] for v in visits})>=2,(key,'repeated setting',path)
        visits.sort()
        assert any(b[0]-a[1]>=49. and b[2]!=a[2] for a,b in zip(visits,visits[1:])),(key,'no clear gap',path)
        if coverage:
            gaps.append(observed_zones(key,path,starts,solid_below,rooms,coverage[key]))
    return count


def audit(log=None):
    coverage=read_coverage(log)
    gaps=[]
    counts=Counter()
    pairs={}
    twins=crossovers.read()
    for r in selected_routes():
        key=r.key
        info,frames=road(ROOT/'Game/assets/roads',key)
        rooms=arcades.read(key)['rooms']
        assert all(room['intervals'] for room in rooms)
        assert any(not room['branch'] for room in rooms),key
        junctions=[room for room in rooms if room['branch']]
        assert junctions,key
        for room in junctions:
            prior,start,stop=room['intervals'][0]
            prev=info['links'][prior]
            assert prev['action']=='fork' and stop-start>18.,(key,room['title'],stop-start)
            assert set(prev['after'])=={i for i,a,b in room['intervals'][1:]}
            assert min(b for i,a,b in room['intervals'][1:])>21.,(key,room['title'])
        # Real intersections on the main path, including an airborne
        # upper line. The lower line must be road, not open air.
        separate_ribbons(key,info,frames)
        all_passes=passages(info,frames)
        same=[p for p in all_passes if p['continuous']]
        solid_below=[p for p in same if info['links'][p['bottom']]['air']==0]
        counts['routes']+=passages_on_every_route(key,info,rooms,solid_below,coverage,gaps)
        main=[p for p in solid_below if p['top'] in info['path'] and p['bottom'] in info['path']]
        deck=[p for p in main if not p['jump']]
        assert deck,(key,'no solid road over another part of the main path')
        if key in twins:
            a=twins[key][0]
            assert any({p['top'],p['bottom']}=={a,a+1} and not p['continuous'] for p in all_passes),key
        if key in DUAL:side_trip(key,info,frames,rooms)
        for length in jump_pairs(key,info,frames):
            assert key not in pairs,key
            pairs[key]=length
        by_air={p['top'] for p in solid_below if p['jump']}
        over_past={p['top'] for p in solid_below if p['jump'] and p['points'][0]>p['points'][1]}
        counts.update(courses=1,rooms=len(rooms),indoor_Y=len(junctions),stacked=sum(room['stacked'] for room in rooms),
                      main=len(main),main_decks=len(deck),together=len(same),road_below=len(solid_below),jump=len(by_air),
                      jump_maps=bool(by_air),earlier=len(over_past),half=len(info['tour'].get('half',[])))
    if coverage:
        assert len(gaps)==counts["routes"]
        print("Driving height: %d routes, %d routes with a crossing in a region, largest gap %.2f m" %
              (len(gaps),sum(g==0. for g in gaps),max(gaps)))
    print(dict(counts))
    print(len(pairs),'pairs,',round(min(pairs.values()),2),'to',round(max(pairs.values()),2),'m between choices')
    assert set(pairs)==PAIRS
    assert counts['courses']==41 and counts['jump_maps']>=23 and counts['earlier']>=21
    assert counts['stacked']>=8 and counts['half']>=56
    assert counts['main_decks']>=112 and counts['indoor_Y']>=76 and counts['routes']>=6966
    print(len(twins),'exchanged exits,',len(DUAL),'long splits. All main paths cross themselves.')


if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--districts',type=Path,help="Log from test_districts.gd --coverage")
    audit(args.parse_args().districts)
