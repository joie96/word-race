"""Audit the tyre data the build will actually load.

Test the approach, runoff and length of the unavoidable ice. The other
pools must leave a continuous line, not just a sequence of gaps.
--probe exports sparse steering targets to the optional in-engine test.
"""
import argparse
from base64 import b64decode
import json
from pathlib import Path
import zlib

import numpy as np

from glaciers import BANDS, CROSSINGS, POOLS, RIDGES, ridge
from plan import ROOT, selected_routes
from race_lines import road


def audit(probe=None):
    points={}
    total=wet=0
    count=0
    width_budget=25.
    checked=set()
    for route in selected_routes():
        key=route.key
        data,frames=road(ROOT/'Game/assets/roads',key)
        fields=data['tour'].get('frost')
        assert bool(fields)==(key in BANDS)
        if not fields:continue
        stride,rate=fields['width'],fields['rate']
        span=fields['span']
        blob=zlib.decompress(b64decode(fields['deflate']))
        sheet=np.frombuffer(blob,np.uint8).reshape((fields['height'],stride))
        spans={i:(a,b) for i,a,b,row in fields['links']}
        assert spans==BANDS[key]
        for i,a,b,row in fields['links']:
            label=f'{key}/{i}'
            link=data['links'][i]
            assert (key,i) in RIDGES and (key,i) in POOLS,label
            assert link['wall']==0 and not link['air']
            assert a>=120 and b<link['length']-(205 if link['action']=='ramp' else 115)
            assert all(code!=10 for _,code in link['paving']),label
            low,high=row,row+rate*(b-a)
            field=sheet[low:high]
            assert not sheet[low-12:low].any() and not sheet[high:high+12].any()
            assert field[:rate].max()<102 and field[-rate:].max()<102
            x=((np.arange(stride)+.5)/stride-.5)*span
            s=(np.arange(len(field))+.5)/rate
            t=np.linspace(0,link['length'],len(frames[i]))
            w=np.interp(s+a,t,frames[i][:,9])[:,None]
            crown=ridge(key,i,s)[:,None]
            # Survey the actual field, including the last sample at each
            # rail. The shoulders must close in a single, irregular passage.
            paved=np.abs(x)<w
            full=(np.where(np.abs(x)<w+.05,field,255).min(axis=1)>=153)
            crossing=CROSSINGS.get((key,i))
            bounds=[]
            free=np.ones_like(s,dtype=bool)
            if crossing:
                centre,half,_,_=crossing
                checked.add((key,i))
                assert full.sum() in range(10*rate,23*rate),(label,full.sum()/rate)
                assert np.count_nonzero(np.diff(full))==2,label
                assert abs(s[full].mean()-centre)<6.,label
                free=abs(s-centre)>half+10.
                assert not full[free].any(),label
                # A measurable meander on both sides, even away from the
                # central pool. No straight hard-edged ice rectangles.
                limit=(np.abs(x)>.68*w.min())&(np.abs(x)<w.min())
                bank=(field[~free][:,limit]>=153)
                assert min(np.ptp(bank.argmax(axis=0)),np.ptp(bank[::-1].argmax(axis=0)))>=3*rate,label
                bounds=[centre-half-10.,centre+half+10.]
                assert all(edge!=i or abs(v-a-centre)>half+25 for v,u,edge in data['pads']),label
                assert all(edge!=i or abs(v-a-centre)>half+25 for edge,v,u,_ in data['markers']),label
            else:
                assert not full.any(),label
            # Outside the flooded part the contours must still leave a dry route.
            clearance=np.abs(x-crown)[((field>102)|(np.abs(x)>=w-1.))&free[:,None]].min()
            slope=np.abs(np.diff(crown[:,0])*rate).max()
            bend=np.abs(np.diff(crown[:,0],2)*rate**2).max()
            assert clearance>1.31 and slope<.17 and bend<.007,(label,clearance,slope,bend)
            width_budget=min(width_budget,2*clearance)
            for edge,v,u,_ in data['markers']:
                if edge!=i or not a-12<v<b+12:continue
                gap=np.abs(u-ridge(key,i,np.array([v-a]))[0])
                assert gap>3.,(label,'traffic marker',gap)
            for v,u,edge in data['pads']:
                if edge!=i or not a-12<v<b+12:continue
                pad=(abs(x-u)<=3.15)&(abs(s[:,None]+a-v)<5.4)
                assert not np.any(field[pad]>102),(label,'pad')
            inside=(field>=128)&paved
            dry=(~inside).all(axis=1)
            assert dry.sum()>rate*8 and np.diff(dry).sum()>=4,label
            fraction=inside.sum()/np.sum(np.abs(x)<w)
            assert .17<fraction<.41,(label,fraction)
            total+=int((np.abs(x)<w).sum())
            wet+=int(inside.sum())
            count+=len(POOLS[key,i])
            points.setdefault(route.uid,{})[i]=dict(line=RIDGES[key,i],crossing=bounds)
            print(f'{label} water {100*fraction:.1f}%, clear {2*clearance:.2f} m, max slope {slope:.3f}, full width {full.sum()/rate:.1f} m.')
    n=sum(map(len,points.values()))
    assert checked==set(CROSSINGS) and len(checked)==7
    assert n==12 and len(points)==5
    print(f'{n} sections, {count} pools, {100*wet/total:.2f}% frozen, {width_budget:.2f} m dry path outside {len(checked)} crossings')
    if probe:
        probe.parent.mkdir(parents=True,exist_ok=True)
        probe.write_text(json.dumps(points,separators=(',',':')),encoding='utf-8')


if __name__=='__main__':
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('--probe',type=Path)
    audit(args.parse_args().probe)
