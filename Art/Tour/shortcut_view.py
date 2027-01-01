"""Build the offline selector from paired game logs and sampled driving lines."""
import argparse
import json
from itertools import product
from pathlib import Path
import numpy as np
from plan import ROOT, HERE, STYLES
from race_lines import road
from study_links import graph, plans
from test_shortcuts import measured, by_lip, verify
from test_stunt_mix import inventory

BUILD = ROOT/'Build'
ROADS = ROOT/'Game/assets/roads'
SPEEDS = [62, 85, 96]


def models():
    source = (ROOT/'Game/race/fleet.gd').read_text(encoding='utf-8-sig')
    block = source.split('const NAMES := [',1)[1].split(']',1)[0].strip().rstrip(',')
    vehicles = json.loads('['+block+']')
    assert len(vehicles) == 37
    return vehicles


def links(key, lips):
    h, frames = road(ROADS, key)
    gates = {part: row for row in h['switches'] for part in row[-1]}
    lines = h['links']
    book = graph(key, h, frames)
    prefix = 'classic/' if key in STYLES else ''

    def station(edge, distance, through=None):
        for rank, _, starts in plans(book, book['start']):
            if edge in starts and (through is None or through in starts):
                m = round(starts[edge] + distance)
                return f'TrackAtlas.html#{prefix}{key}:{rank}:m:{m}'
        if through is not None:
            return station(edge, distance)
        raise ValueError((key,edge,distance))

    for lip in sorted(lips, key=lambda a:lines[a]['begin']):
        r = lines[lip]
        # Some switches precede a pair of small approach lanes.
        entries = [lip]+[v for v in r['before'] if not lines[v]['air'] and
                        not lines[v]['action'] and r['length']+lines[v]['length'] <= 170]
        gate = next((gates[v] for v in entries if v in gates),None)
        at = station(lip,r['length']-1)
        if gate:
            edge, m, x, hold, _ = gate
            yield lip, at, station(edge,m,lip), x, hold
        else:
            yield lip, at, '', 0, 0


def simplify(points):
    """Keep curves to within 0.4 SVG units. Preserve both endpoints."""
    todo = [(0,len(points)-1)]
    keep = {0,len(points)-1}
    while todo:
        a,b = todo.pop()
        if b-a < 2:
            continue
        vector = points[b]-points[a]
        d = points[a+1:b]-points[a]
        t = np.clip(d @ vector/max(vector @ vector,1e-8),0.,1.)
        err = np.linalg.norm(d-np.outer(t, vector),axis=1)
        i = int(err.argmax())
        if err[i]>.4:
            j = a+i+1
            keep.add(j)
            todo.extend(((a,j),(j,b)))
    return 'M'+' '.join(f'{x:.1f},{y:.1f}' for x,y in points[sorted(keep)])


def line_view(direct, ramp):
    """Shared oblique projection of the two recordings, including height."""
    a, b = [np.asarray(d[0]) for d in (direct,ramp)]
    index = dict(ramp[1])
    start, jump, landing, merge = [index[k] for k in ('fork','jump','landing','merge')]
    # Short drop-offs can touch down a sample into the shared road.
    assert 0<=start<=jump<landing<=merge+1 and max(landing,merge)<len(b)
    pts = np.vstack((a,b))
    pts -= pts.mean(axis=0)
    # Choose a readable angle without scaling either road independently.
    axis = (a[-1]-a[0])[[0,2]]
    if np.linalg.norm(axis)<.33*np.linalg.norm(np.ptp(pts,axis=0)):
        axis = np.linalg.eigh(np.cov(pts[:,[0,2]].T))[1][:,-1]
        if (a[-1]-a[0])[[0,2]] @ axis < 0:
            axis = -axis
    axis /= max(np.linalg.norm(axis),1e-8)
    x = pts[:,[0,2]] @ axis
    side = pts[:,[0,2]] @ [-axis[1],axis[0]]
    options = []
    for angle in (.48,.8,1.08):
        for direction in (1,-1):
            u,v = direction*x, direction*side
            y = v*np.sin(angle)-pts[:,1]*np.cos(angle)
            p = np.column_stack((u,y))
            scale = min(514/max(1,np.ptp(u)),183/max(1,np.ptp(y)))
            p = (p-(p.min(axis=0)+p.max(axis=0))/2)*scale+[280,115]
            # Reward clear separation of the two roads, in particular the arc.
            on_a = p[:len(a):5]
            on_b = p[len(a)+start:len(a)+merge:5]
            distances = np.linalg.norm(on_b[:,None,:]-on_a[None,:,:],axis=2).min(axis=1)
            score = np.minimum(50.,distances).mean()+scale*np.ptp(y)*.045+direction*3.
            options.append((score,p))
    p = max(options,key=lambda item:item[0])[1]
    aa,bb = p[:len(a)],p[len(a):]
    assert np.isfinite(p).all()
    return [simplify(aa),simplify(bb),simplify(bb[jump:landing+1]),
            *[np.round(bb[i],1).tolist() for i in [0,jump,landing,-1]]]


def traces(files):
    result = {}
    for file in files:
        for line in file.read_text(encoding='utf-8-sig').splitlines():
            if not line.startswith('PATH '):
                continue
            key, lip, path, boost, car, v, direct, ramp = json.loads(line[5:])
            assert (car,v)==(0,85)
            branch = key,lip,path,boost
            assert branch not in result,branch
            result[branch] = line_view(direct, ramp)
    assert len(result)==180, len(result)
    return result


def detail(t):
    return [round(1e5*v) for v in [t.main,t.ramp,t.merge,t.after]]


def generate(stock, classics, extra, lines):
    verify(stock, classics, extra)
    groups=by_lip(classics|extra)
    records=[]
    for r in inventory(ROADS):
        key = r['key']
        choices = [lip for k,lip in groups if k==key]
        if not choices:continue
        for n,(lip,at,wheel,offset,hold) in enumerate(links(key,choices)):
            data=groups[key,lip]
            updated = r['original'] and any(stock[i].minimum()<0 for i,_ in data)
            group = 2 if not r['original'] else (0 if updated else 1)
            assert all((i.key,i.lip,i.path,i.burst) in lines for i,_ in data)
            variants=[]
            for burst in (0,1):
                ids=sorted({i.path for i,_ in data if i.burst==burst})
                items=[]
                for path in ids:
                    measurements={(i.car,i.speed):(i,t) for i,t in data if (i.path,i.burst)==(path,burst)}
                    readings=[]
                    for car,speed in product(range(37),SPEEDS):
                        i,t=measurements[car,speed]
                        row=detail(t)+[t.main_hits,t.ramp_hits,t.upper,t.grade]
                        if updated: row+=detail(stock[i])
                        readings.append(row)
                    items.append(dict(id=path,values=readings,map=lines.pop((key,lip,path,burst))))
                variants.append(items)
            title=r['name']+(f' · {n+1}' if len(choices)>1 else '')
            records.append(dict(name=title,key=f'{key}-{lip}',group=group,at=at,gate=wheel,
                lane='rechts' if offset>2 else 'links' if offset< -2 else 'mittig',
                hold=round(hold),variants=variants))
    assert not lines and len(records)==77
    assert [sum(t['group']==g for t in records) for g in (0,1,2)]==[12,9,56]
    assert sum(bool(t['gate']) for t in records)==68
    payload=json.dumps(dict(rows=records,cars=models()),ensure_ascii=False,separators=(',',':'))
    assert '</' not in payload
    html=(HERE/'shortcuts.html.in').read_text(encoding='utf-8').replace('@@DATA@@',payload)
    dest=BUILD/'Shortcuts-3.4.3.html'
    dest.write_text(html,encoding='utf-8',newline='\n')
    print(dest,len(html),'characters')


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ('reference','classic','tour','paths'):
        parser.add_argument('--'+name,type=Path,nargs='+',required=True)
    opt=parser.parse_args()
    generate(measured(opt.reference),measured(opt.classic),measured(opt.tour),traces(opt.paths))
