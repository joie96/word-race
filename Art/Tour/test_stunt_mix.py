"""Count physical features, including alternate routes, from the shipped ribbons.

Positive curvature into the local track normal makes a loop. A vertical
hairpin instead turns about that normal, with the right axis pointing up
or down at its apex. A climb with a flat bridge between shafts, a roll
and a pair of aerial landing choices are deliberately separate features.
"""
import argparse
import csv
from pathlib import Path
import numpy as np
from plan import ROOT, STYLES, CLASSIC_ORDER, calendar, load
from race_lines import road
from track_study import runs, study
from turn_pads import EXITS


def coils(p, ds):
    forward = p[:, 3:6].astype(float)
    up = p[:, 6:9]
    pitch = (np.gradient(forward, axis=0)*up).sum(axis=1)/ds
    for a, b in runs(pitch > .009):
        angle = np.degrees(pitch[a:b].sum())*ds
        # The blend into and out of some classic loops is below the
        # curvature threshold. Count complete revolutions as one module.
        if angle < 270:
            continue
        n = round(angle/360)
        assert n in (1, 2) and abs(angle-n*360) < 45, angle
        radius = np.median(1/pitch[a:b])
        marks = np.linspace(a, b-1, n+1).round().astype(int)
        spacing = np.linalg.norm(np.diff(p[marks, :3], axis=0), axis=1)
        yield n, radius, min(spacing), max(spacing), a*ds, b*ds


def crowns(p, ds):
    forward = p[:, 3:6].astype(float)
    y = forward[:, 1]
    side = np.cross(forward, p[:, 6:9])
    arms = [(a,b) for a,b in runs(abs(y) > .95) if (b-a)*ds > 43.]
    turn = np.abs(np.sum(np.gradient(forward, axis=0)*side, axis=1))/ds
    for (a,e),(b,z) in zip(arms,arms[1:]):
        if y[a]*y[b] >= 0. or b <= e:
            continue
        apex = e+int(np.argmin(abs(y[e:b])))
        if abs(side[apex,1]) <= .85 or p[e:b,7].min() <= -.84:
            continue
        m = max(1, int(round(7./ds)))
        radius = 1/max(.0001, np.median(turn[apex-m:apex+m+1]))
        yield radius, apex*ds


def check_hairpin(h, j, p, ds, r, apex, classic):
    """Measure from the frame, independent of generator stunt markers."""
    # The classic turns crest a climb. For a dip, the climbing arm
    # follows the bend and the direction in this test reverses.
    arc = np.pi*.5*r
    direction = -1 if p[round((apex-arc)/ds), 4] > 0 else 1
    pads = [(s,x) for s,x,i in h["pads"] if i == j]
    pair = sorted((s,x) for s,x in pads
                  if abs(x) < .01 and 30 < direction*(s-apex)-arc < 215)
    info = h['name'], j, round(apex), pair
    assert len(pair) == 2, info
    gap = pair[1][0]-pair[0][0]
    if classic:
        assert direction < 0 and 68 <= gap <= 80, info
        return
    assert 62 <= gap <= 95, info
    assert max(p[round(s/ds),4] for s,_ in pair) > .78, info
    bend = [(s,x) for s,x in pads if abs(s-apex) < arc]
    if r < 30:
        assert not bend, info
    else:
        side = np.cross(p[round(apex/ds),3:6], p[round(apex/ds),6:9])[1]
        assert len(bend)==1, info
        s,x = bend[0]
        assert .74*r < s-apex < arc and .5 < direction*side*x < 2., info
    for s,x in pair + bend:
        check_clear(h, j, s, x)


def check_clear(h, j, s, x):
    info = h['name'], j, s
    assert not h['links'][j]['air'] and 6 < s < h['links'][j]['length']-6, info
    assert all(abs(s-v)>=6.65 or abs(x-y)>=4.4 for v,y,i in h['rings'] if i==j), info
    assert all(abs(s-v)>=60 for v,y,i in h['pads'] if i==j and s!=v), info
    # Full run-out in front of barriers. A single cone on the opposite
    # side can be closer if the entire boosted lane still clears it.
    for i,v,y,heavy in h['markers']:
        if i!=j or abs(v-s)>=42:
            continue
        assert not heavy and abs(v-s)>=20 and abs(y-x)>=6.5, info
    assert all(abs(s-v)>=45 for i,v,*_ in h['switches'] if i==j), info


def flat_turns(h, j, p, ds):
    """Unwrap yaw once, counting only sustained turns on upright decks."""
    f = p[:,3:6].astype(float)
    side = np.cross(f,p[:,6:9])
    turn = np.sum(np.gradient(f,axis=0)*side,axis=1)/ds
    yaw = np.unwrap(np.arctan2(f[:,2], f[:,0]))
    level = (np.abs(f[:,1]) < .45) & (p[:,7] > .68)
    count = 0
    for hand in (-1, 1):
        for a,b in runs(level & (hand*turn > .0045)):
            angle = abs(np.degrees(yaw[b-1]-yaw[a]))
            if not 166 <= angle <= 194:
                continue
            # Include the run-out onto a straight.
            # A strip on a distant approach doesn't cover the turn.
            assert any(a*ds < s <= b*ds+16 for s,_,i in h['pads'] if j==i), (h['name'],j,a*ds)
            count += 1
    return count


def check_exits(h, key):
    # The extra hand-placed fields must be in the actual set loaded by
    # the game. A compiler-only test would miss stale .road exports.
    for j,s,x in EXITS.get(key, ()):
        assert h['pads'].count([s,x,j]) == 1, (key,j,s)
        check_clear(h, j, s, x)


def route_margins(header, frames):
    """Compare every landing and every lane, including the inner fork.

    Road.length measures the chord between launch and touchdown. Integrate
    the vertical excursion too so that a high trajectory can't hide a
    detour. The driver test independently measures elapsed time.
    """
    links = header['links']
    tour = header['tour']
    divisions = {r[0]:r[3] for r in tour.get('nested',())}
    bridges = {r[0]:r[4] for r in tour.get('series',())}
    t = (np.arange(512)+.5)/512.

    def length(edge):
        cfg = links[edge]
        if not cfg['air']:
            return cfg['length']
        dx,dy,dz = frames[edge][-1,:3]-frames[edge][0,:3]
        up = dy+4.*abs(cfg['air'])*(1.-2.*t)
        return float(np.hypot(np.hypot(dx,dz),up).mean())

    def routes(edge, goal, trail=()):
        if edge==goal:
            yield sum(map(length,trail))
            return
        assert edge not in trail and len(trail)<16, (header['name'],trail)
        for exit in links[edge]['after']:
            yield from routes(exit,goal,trail+(edge,))

    for lip,high,low,apron,tail in tour.get('half',()):
        parent, = links[lip]['before']
        through, = [j for j in links[parent]['after'] if j!=lip]
        merge, = links[divisions.get(tail,tail)]['after']
        assert links[bridges.get(through,through)]['after']==[merge]
        street = list(routes(through, merge))
        jumps = list(routes(lip, merge))
        assert len(jumps)==(4 if tail in divisions else 2)
        assert len(street)==(2 if through in bridges else 1)
        saving = min(street)-max(jumps)
        assert saving>0.,(header['name'],lip,street,jumps)
        yield lip,saving,len(jumps)//2


def inventory(folder):
    routes = load()
    extras = [i for row in calendar(routes) for i in row if i>=15]
    assert len(set(extras)) == len(extras)
    for i in CLASSIC_ORDER+extras:
        key = STYLES[i] if i<15 else routes[i-15].key
        style = i if i<15 else routes[i-15].style
        h, frames = road(folder, key)
        tags = study(folder,key,style)
        row = dict(key=key, name=h["name"], original=i<15, single=[], twin=[],
                   spacing=[], tight=[], wide=[], flat=0, half=tags["half"], locked=tags["locked"])
        for j,(link,p) in enumerate(zip(h["links"],frames)):
            if link["air"]: continue
            ds = link["length"]/(len(p)-1)
            if i>=15 and link["length"]>=55.:
                row["flat"]+=flat_turns(h,j,p,ds)
            for n,r,low,high,a,b in coils(p,ds):
                row["single" if n==1 else "twin"].append(round(float(r),1))
                if n==2:
                    row["spacing"].extend([round(float(low),1),round(float(high),1)])
            for radius,at in crowns(p,ds):
                check_hairpin(h,j,p,ds,radius,at,i<15)
                row["tight" if radius<=28. else "wide"].append(round(float(radius),1))
        if i>=15:
            check_exits(h,key)
            row["margins"]=list(route_margins(h,frames))
        else: row["margins"]=[]
        yield row


def verify(rows):
    results = []
    for classic,goal in ((True,(15,6,2,6,0,21,25)), (False,(41,12,4,12,13,47,56))):
        group = [r for r in rows if r['original']==classic]
        single,twin,spacing,tight,wide = (
            [v for r in group for v in r[field]]
            for field in ('single','twin','spacing','tight','wide'))
        locks = sum(r['locked'] for r in group)
        ramps = sum(r['half'] for r in group)
        counts = len(group),len(single),len(twin),len(tight),len(wide),locks,ramps
        print("Classic" if classic else "New", counts, "radii", [min(twin),max(twin)],
              "spacing", [min(spacing),max(spacing)],"crowns",[min(tight),max(tight)])
        assert counts==goal, (counts,goal)
        assert all(31<=r<=38 for r in twin)
        assert all(16<=r<=27 for r in tight)
        if not classic:
            assert min(single)>46. and min(wide)>33.
            assert min(spacing)>30. and max(spacing)<35.
        results.append((len(twin)/len(single),locks/ramps))
    flat=sum(r["flat"] for r in rows)
    assert flat==53, flat
    print(f"Turbo strips checked on 6 classic and 25 new vertical hairpins, {flat} near-level turns")
    gaps=[g for r in rows for g in r['margins']]
    assert len(gaps)==56 and sum(g[2] for g in gaps)==61
    savings=[v for _,v,_ in gaps]
    print(f"56 half ramps, 61 exits, including arc {min(savings):.2f} to {max(savings):.2f} m shorter")
    assert results[0][0]==results[1][0]
    assert abs(results[0][1]-results[1][1])<.001
    print(len(rows), "circuits, 0 failures")


if __name__=='__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--csv',type=Path)
    opts = args.parse_args()
    rows = list(inventory(ROOT/'Game/assets/roads'))
    verify(rows)
    if opts.csv:
        with opts.csv.open('w',newline='',encoding='utf-8-sig') as dst:
            writer = csv.DictWriter(dst,fieldnames=list(rows[0]),delimiter=';')
            writer.writeheader()
            writer.writerows(rows)
