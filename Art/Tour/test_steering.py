"""Regression test of the actual roads and the steering telemetry.

reference_321.json contains the old per-track geometric measurements and
the STICK rows (without the key) of the five non-assisted captains. Each row
holds model, grounded samples, low/strong samples, sum of input magnitudes,
longest low run, changes, braking samples, rail contacts, misses and seconds.
The design repository can reproduce this comparison without old .road files.
"""
import argparse
import json
from pathlib import Path
import numpy as np
from plan import STYLES, HERE, ROOT
from track_catalog import catalogue
from steering_study import survey

ROADS=ROOT/'Game/assets/roads'


def readings(log):
    rows={}
    report=log.read_text(encoding="utf-8-sig")
    assert 'Stick study 280 laps, 0 failures' in report and 'ERROR:' not in report
    for line in report.splitlines():
        if line.startswith("STICK "):
            key,*measurements=json.loads(line.split(' ',1)[1])
            rows.setdefault(key,[]).append(measurements)
    return rows


def metrics(rows):
    model,n,low,firm,x,run,changes,brake,contact,miss,t=np.asarray(rows).T
    return dict(quiet=100*low.sum()/n.sum(),firm=100*firm.sum()/n.sum(),mean=100*x.sum()/n.sum(),
        longest=float(np.median(run))/15.,switches=changes.sum()*900/n.sum(),
        brakes=100*brake.sum()/n.sum(),hits=60*contact.sum()/t.sum(),misses=int(miss.sum()))


def baseline():
    return json.loads((HERE/'reference_321.json').read_text(encoding="utf-8-sig"))


def audit(before,now,catalog,readback=None):
    assert set(before)==set(now)==set(catalog)
    classic=set(STYLES)
    extra=set(now)-classic
    assert (len(classic),len(extra))==(15,41)
    for k in classic:
        for name,value in before[k].items():
            if name in now[k]:assert now[k][name]==value,(k,name)
        assert sorted(catalog[k]['features'])==before[k]['features'],k
    for k in extra:
        distance=now[k]['solid']/before[k]['solid']
        assert .91<distance<1.09,(k,distance)
        assert now[k]['long']<=before[k]['long'],k
        assert now[k]['pairs']>before[k]['pairs'],k
        assert now[k]['mean']>before[k]['mean'],k
    found=lambda courses,source:set().union(*(source[k]['features'] for k in courses))
    reference=found(classic,before)
    missing=reference-found(extra,before)
    covered=found(extra,catalog)
    assert reference<=covered,reference-covered
    print(len(classic),'unchanged classics,',len(extra),'new courses with more steering and more linked turns')
    print(len(reference),'measured properties including related tests,',len(missing),'recovered')
    print('New to the custom tracks:',', '.join(sorted(missing)))
    if readback is None:return
    assert set(readback)==set(before)
    for k in before:
        assert sorted(v[0] for v in before[k]['samples'])==sorted(v[0] for v in readback[k]),k
        assert all(len(v)==11 and 0<v[1] and np.isfinite(v).all() for v in readback[k])
        if k in classic:assert np.allclose(before[k]['samples'],readback[k],rtol=0.0001,atol=.002),k
    ref=metrics([v for k in classic for v in readback[k]])
    old=metrics([v for k in extra for v in before[k]['samples']])
    tuned=metrics([v for k in extra for v in readback[k]])
    for quantity in ref:
        print(quantity,*[round(float(r[quantity]),3) for r in (ref,old,tuned)])
    assert tuned['switches']>old['switches'] and tuned['longest']<old['longest']
    assert tuned['misses']<=old['misses']


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--log',type=Path,help='Output of test_stick_load.gd --all')
    args=parser.parse_args()
    audit(baseline(),survey(ROADS),catalogue(ROADS),readings(args.log) if args.log else None)
