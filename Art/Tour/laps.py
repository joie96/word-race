"""Create the self-contained telemetry comparison used by the race atlas.

Each pass is recorded by test_stick_load.gd --all --telemetry=<absolute directory>.
Keep the previous released comparison as the baseline if the old pack is gone.
No pictures, network, installed web server, playback re-simulation or game save needed.
"""
import base64
import argparse
import json
import re
from pathlib import Path
import numpy as np
from plan import CLASSIC, STYLES, HERE, OUT, ROOT, load, championships, families
from test_steering import baseline, readings

PAGE = OUT/'SteeringComparison-3.3.0.html'
FLEET = (0, 1, 16, 22, 28)
SAMPLE = np.dtype([('pos', '<i2', (3,)), ('stick', 'u1'), ('flags', '<u2')])
BEGIN='<script id="readings" type="application/json">'


def summarize(path, row):
    t = np.fromfile(path, dtype='<f4').reshape((-1,10))
    model, ground, low, hard, total, pause, changes, brakes, rails, misses, duration = row
    assert np.isfinite(t).all() and abs(len(t)-duration*15)<1.02, path
    airborne=t[:,7].astype(int)
    down=airborne==0
    turn=t[:,4]
    speed=t[:,6]
    braking=(t[:,5]>.03)&down
    contact=np.diff(t[:,8],prepend=0)>0
    weak=(np.abs(turn)<.16)&down
    # Longest continuous interval, not a series of unrelated calm samples.
    cuts=np.diff(np.r_[False, weak, False].astype(int))
    starts=np.flatnonzero(cuts==1)
    spans=np.flatnonzero(cuts==-1)-starts
    assert len(starts)>0 and max(spans)==pause, path
    assert (down.sum(),weak.sum(),braking.sum(),(down&(np.abs(turn)>=.35)).sum())==(ground,low,brakes,hard), path
    assert np.max(np.abs(t[:,:3]))<4095 and min(speed)>-64 and max(speed)<950, path
    # Signed percentages use truncation to preserve the strict 16 and 35% edges.
    stick=np.trunc(turn.astype(float)*100+np.sign(turn)*1e-5).astype(int)
    assert np.array_equal((np.abs(stick)<16)&down, weak), path
    assert np.array_equal((np.abs(stick)>=35)&down, (np.abs(turn)>=.35)&down), path
    # Q3 positions are the player's pose (including takeoff, bank and roll).
    packed=np.zeros(len(t),dtype=SAMPLE)
    packed['pos']=np.rint(t[:,:3]*8)
    packed['stick']=np.where(down,stick+100,200+airborne)
    packed['flags']=(np.rint(speed).astype(int)+64) | (braking.astype(int)<<10) | (contact.astype(int)<<11)
    assert packed.itemsize==9
    return {'trace':base64.b64encode(packed.tobytes()).decode('ascii'),
            'stats':[ground,low,hard,brakes,changes,rails,misses,round(duration,5)],
            'rest':[int(starts[spans.argmax()]),pause]}


def laps(folder, table):
    screens={}
    for key,rows in table.items():
        by_id={row[0]:row for row in rows}
        assert sorted(by_id)==list(FLEET)
        screens[key]=[summarize(folder/f'{key}_{i}.lap',by_id[i]) for i in FLEET]
    return screens


def quiet_runs(label, laps):
    """Report low-steering episodes >=3 seconds from the portable traces."""
    grounded=long_time=events=0
    lengths=[]
    for group in laps:
        for record in group:
            trace=np.frombuffer(base64.b64decode(record['trace']),dtype=SAMPLE)
            u=trace['stick']
            grounded+=int((u<=200).sum())
            # Values above 200 denote airborne/missed states.
            cuts=np.diff(np.r_[False,(u>84)&(u<116),False].astype(int))
            widths=np.flatnonzero(cuts==-1)-np.flatnonzero(cuts==1)
            assert max(widths)==record['rest'][1]
            sustained=widths[widths>=45]
            long_time+=int(sustained.sum())
            events+=len(sustained)
            start,duration=record['rest']
            pts=trace['pos'][start:start+duration+1].astype(float)/8.
            lengths.append(np.linalg.norm(np.diff(pts,axis=0),axis=1).sum())
    print(label,events,'stretches >=3 s, %.2f%% of road time,'%(100*long_time/grounded),
          'median distance of longest pause: %.1f m'%np.median(lengths))


def generate(current, old=None, previous=PAGE, out=PAGE):
    past=baseline()
    a=readings(current.with_suffix('.log'))
    if old:
        b=readings(old.with_suffix('.log'))
        assert set(b)==set(a)
        for k,r in b.items():
            assert np.allclose(past[k]['samples'],r,rtol=0.00001,atol=.002),k
        ref=laps(old,b)
    else:
        blob=previous.read_text('utf8').split(BEGIN)[1].split('</script>')[0]
        stored=json.loads(blob)
        # The previous page stores the 15 identical reference laps once.
        # Bring them back for verification before dropping the duplicates.
        ref=stored['old']
        assert set(ref)==set(past)-set(STYLES)
        ref.update({k:stored['now'][k] for k in STYLES})
    present=laps(current,a)
    for k in STYLES:
        assert ref[k]==present[k],k
        del ref[k] # No duplicate samples of the unchanged originals.
    quiet_runs("Highway 35",[present[k] for k in STYLES])
    quiet_runs("Previous",ref.values())
    quiet_runs("Current",[present[k] for k in ref])
    names={**dict(zip(STYLES,CLASSIC)),**{r.key:r.name for r in load()}}
    fn=families()
    titles=(ROOT/'Game/race/fleet.gd').read_text('utf8').split('const NAMES := ')[1].split(']')[0]
    cars=json.loads(titles+']')
    cups=[[s.name,s.keys] for s in championships()]
    keys=[k for _,group in cups for k in group]
    assert set(keys)==set(past)==set(present) and len(ref)==41 and len(keys)==56
    pairs={k:next(x for x in keys if x not in STYLES and fn[k]==fn[x]) for k in STYLES}
    pairs.update({'sc1':'u06','ic2':'v10','sc2':'u09','clng':'c10','vc2':'w05','ed2':'s04'})
    data=dict(cups=cups, classics=STYLES, names={k:names[k] for k in keys},
              pairs=pairs, cars=[cars[i] for i in FLEET], old=ref, now=present)
    template=(HERE/'laps.html.in').read_text('utf8')
    assert template.count('%%DATA%%')==1 and BEGIN in template
    js=json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')
    assert '</script>' not in js
    out.write_text(template.replace('%%DATA%%',js),encoding='utf8')
    total=sum(len(r['trace'])*3//4//9 for side in [present,ref] for grid in side.values() for r in grid)
    print(out.name,len(ref),'before +',len(present),'after,',total,'samples,',out.stat().st_size,'bytes')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('current',type=Path)
    p.add_argument('--before',type=Path)
    p.add_argument('--reuse',type=Path,default=PAGE)
    p.add_argument('--out',type=Path,default=PAGE)
    a=p.parse_args()
    generate(a.current,a.before,a.reuse,a.out)
