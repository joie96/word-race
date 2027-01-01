"""Embed selected matching gameplay frames in a single offline comparison.
JPGs are embedded verbatim. Excludes reserve layouts and unpaired cameras.
"""
from pathlib import Path
import argparse
import base64
import json
import re
from PIL import Image
from plan import OUT,HERE,STYLES,CLASSIC,load,calendar

LAB=OUT/'Review320'
CASES=[
    ('s01',125,'The winged sun disk and the first temple terrace stand among the palms.'),
    ('w03',125,'Turbines have blue housings. Green islands float across the approach.'),
    ('u01',125,'Red and white navigation markers on the right of the glass road mark the harbor entrance before the dive.'),
    ('u02',1214,'Lit walkways surround the glass research stations. Coral grows on rocky ledges.'),
    ('e01',125,'The climb passes through a new steel portal. The machine house stands among ice spires on the left slope.'),
    ('j01',125,'Ferns and smaller plants grow among large flowers on the root banks.'),
    ('j10',4582,'Flowers and massive trunks crowd the edge of the road at the gallery exit.'),
    ('o01',125,'Segmented light rings line the airlocks. A model planet turns on the right beyond the first gate.'),
    ('v03',125,'Basalt changes color and glowing cracks reveal the heat of the smelter.'),
    ('c01',125,'The lab has a lit passage with the facility’s torches beyond it.'),
]


# Standalone reference images use the same car and lens on a different road.
# Keep them separate from the pixel-aligned pairs.
REFERENCES={
    's01':('ed2',125,'Blue and gold statues stand out against pale sandstone beside the turn.'),
    'w03':('vc2',125,'The road turns to glass before the turbine. The city is visible below the clouds between the towers.'),
    'u01':('sc2',125,'Harbor towers stand beside the track before the dive. Platforms loom in the haze beyond.'),
    'u02':('sc2',1020,'Corals line the underwater glass track. Blue station lights are visible all the way to the fork.'),
    'e01':('ic2',125,'Pipes span the ramp. Machinery stands among ice spires and snowy spruces beyond it.'),
    'j01':('vj2',3200,'The banked turn cuts through the trees. Ferns cover the ground between the trunks.'),
    'j10':('vj1',125,'A thick branch arches over the bend. Part of the station rises above the treetops.'),
    'o01':('sp1',125,'Asteroids float beyond the lit passage. Lights reflect on the road.'),
    'v03':('om2',3250,'Glowing cracks in the cliff are visible through the steelwork on the left.'),
    'c01':('clng',125,'Colored cables run along the cube wall. Rock towers stand across the road.'),
}


def frames(label,library):
    rows={}
    views={}
    path=LAB/f'environments-{label}.gpu'
    for line in path.read_text('utf-8-sig').splitlines():
        if line.startswith('RAY '):
            _,key,payload=line.split(' ',2)
            assert key not in views
            views[key]=json.loads(payload)
            assert len(views[key])==13
        elif line.startswith(label+'-check-'):
            name=line.split()[0]
            m=re.fullmatch(label+r'-check-(\d+)-0-(\d+)\.jpg',name)
            assert m,name
            key=library[int(m[1])]+'-'+m[2]
            assert key not in rows,key
            rows[key]=LAB/name
    assert views and set(rows)==set(views)
    return rows,views


def jpg(path):
    with Image.open(path) as im:
        assert im.format=='JPEG' and im.size==(1536,864),path
        im.verify()
    return 'data:image/jpeg;base64,'+base64.b64encode(path.read_bytes()).decode('ascii')


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--output',type=Path,default=LAB/'environments.html')
    output=parser.parse_args().output
    routes=load()
    library=STYLES+[r.key for r in routes]
    live={library[i]:(n,j) for n,ids in enumerate(calendar(routes),1) for j,i in enumerate(ids,1)}
    old,a=frames('before',library)
    new,b=frames('after',library)
    assert a.keys()==b.keys()
    assert {key.split('-')[0] for key in a}==set(live)
    for key in a:
        assert max(abs(x-y) for x,y in zip(a[key],b[key]))<.0001,key
        for path in (old[key],new[key]):
            with Image.open(path) as im:
                assert im.format=='JPEG' and im.size==(1536,864),path
                im.verify()
    listing=[]
    lookup={r.key:r for r in routes}
    for key,distance,desc in CASES:
        frame=f'{key}-{distance}'
        r=lookup[key]
        cup,rank=live[key]
        assert cup==r.cup.number
        previous=jpg(old[frame])
        current=jpg(new[frame])
        assert previous!=current
        ref,m,hint=REFERENCES[key]
        assert ref in STYLES and live[ref][0]==cup
        i=STYLES.index(ref)
        pic=new.get(f'{ref}-{m}',LAB/f'study-check-{i}-0-{m}.jpg')
        classic=dict(key=ref,name=CLASSIC[i],distance=m,photo=jpg(pic),text=hint)
        listing.append(dict(key=key,distance=distance,cup=r.cup.name,rank=rank,name=r.name,classic=classic,
                            text=desc,paint=r.cup.color,before=previous,after=current))
    assert len({c['cup'] for c in listing})==8
    assert len({c['key'] for c in listing})==len(listing)
    markup=(HERE/'showcase.html.in').read_text('utf8')
    assert markup.count('/*CRAFT*/')==1
    markup=markup.replace('/*CRAFT*/',json.dumps(listing,ensure_ascii=False,separators=(',',':')).replace('</','<\\/'))
    output.write_text(markup,encoding='utf8',newline='\n')
    print(f'{len(a)} matched cameras at 1536 x 864, {len(listing)} image pairs with classics, {output.stat().st_size} bytes, 0 failures')


if __name__=='__main__':main()
