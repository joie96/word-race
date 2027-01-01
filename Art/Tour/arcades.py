"""Course-specific passages. Run after compile_tour and before sky_lanes.
A negative first metre starts on the shared road before the specified
fork. Each branch keeps its own physical road coordinate after the split.
"""
from pathlib import Path
from dataclasses import dataclass
import argparse, json, struct, zlib
import numpy as np
from plan import ROOT,HERE,selected_routes
from ribbon import Ribbon
from arcade_mesh import Profile
from arcade_architecture import Arcade
from arcade_rock import Grotto
from arcade_footings import SiteGround
from arcade_details import equip


DEST=ROOT/'Game/assets/Scenery/Passes'
# Inward building line on either side of the centre and roof springing.
BUILT={
    'terminal':(19.,18.),'atrium':(20.,21.5),'dock':(20.8,20.),
    'quay':(27.,27.),'foundry':(19.2,17.),'mine':(18.9,16.3),
    'station':(19.6,17.4),'snowbreak':(18.7,16.9),'relay':(19.,16.8),
    'airlock':(20.,19.),'coil':(19.4,17.),'reactor':(20.,19.),
    'sun':(21.,19.),'tomb':(21.,16.),'ruins':(20.6,18.),
    'sanctuary':(21.3,17.4)
}
NATURAL={
    'mesa':(19.2,20.),'wadi':(20.6,22.),'ice':(20.6,21.),'sapphire':(19.4,19.5),
    'gorge':(20.2,22.),'roots':(19.7,19.),'rift':(19.3,21.),'basalt':(20.,22.),
    'vent':(27.,31.),'reef':(28.2,32.)
}


@dataclass
class Site:
    key:str
    road:int
    a:float
    b:float
    kind:str
    view:str
    lamp:str
    title:str
    twin:int=-1


def routes():
    result={}
    for s in (HERE/'arcades.txt').read_text('utf-8-sig').splitlines():
        if not s.strip() or s.startswith('#'):continue
        key,i,a,b,kind,view,light,title=s.split(None,7)
        assert kind in BUILT or kind in NATURAL,s
        assert view in ('none','left','right','both','sky'),s
        assert len(light)==6 and int(light,16)>0
        main,_,twin=i.partition('+')
        result.setdefault(key,[]).append(Site(key,int(main),float(a),float(b),kind,view,light,title,int(twin or '-1')))
    return result


def line(g,site):
    dims=(BUILT if site.kind in BUILT else NATURAL)[site.kind]
    # These outside shoulders carry hanging roots or split columns
    # close to a changing bank. Recess the complete formation into the wall.
    recess={('j03',0):2.7,('j10',4):1.66,('v06',8):1.55,('j09',10):3.1,
            ('v03',17):4.4,('c08',13):2.85,('c10',6):5.6}.get((site.key,site.road),0.)
    return Profile(g,site,dims[0]+recess,dims[1])


def generate(g,r,spec):
    buf=bytearray()
    headers=[]
    grade=SiteGround(r.key,g)
    for site in spec:
        path=line(g,site)
        rng=np.random.default_rng(r.seed+site.road*1931+int(1455+site.a)*7)
        model=(Arcade if site.kind in BUILT else Grotto)(path,rng)
        mesh=model.build()
        if site.kind in BUILT:equip(model)
        if grade.size:
            if site.kind in BUILT:grade.bridge(model)
            else:grade.natural(model)
        groups=mesh.encode(buf)
        intervals=[[i,round(a,2),round(b,2)] for i,a,b in path.aprons]
        headers.append(dict(title=site.title,kind=site.kind,window=site.view,glow=site.lamp,
                            stone=site.kind in NATURAL,branch=path.fork,stacked=site.twin>=0,intervals=intervals,
                            origin=mesh.ori.tolist(),groups=groups,motion=mesh.motors(),
                            shade=path.anchors.round(2).tolist(),lights=mesh.lights))
    meta=json.dumps(dict(track=r.key,length=round(g.length,3),rooms=headers,bytes=len(buf)),
                    ensure_ascii=False,separators=(',',':')).encode('utf-8')
    return b'WRA1'+struct.pack('<I',len(meta))+meta+zlib.compress(buf,3),headers


def read(key,with_mesh=False,sweep=False):
    with (DEST/(key+'.scape')).open('rb') as f:
        assert f.read(4)==b'WRA1'
        head=json.loads(f.read(struct.unpack('<I',f.read(4))[0]))
        if not with_mesh:return head
        data=zlib.decompress(f.read())
    assert len(data)==head['bytes']
    arrays=[]
    at=0
    for room in head['rooms']:
        members=[[] for drive in room['motion']] if sweep else []
        for detail,n,m in room['groups']:
            assert detail in (0,1), (room['title'],detail)
            p=np.frombuffer(data,'<f4',count=3*n,offset=at+8).reshape(-1,3)
            if sweep:
                tag=np.frombuffer(data,'<f4',count=2*n,offset=at+32+32*n)[::2]
                group=tag.astype(np.int32)//32
                assert (group>=0).all() and (group<=len(members)).all()
            at+=32+n*40
            faces=np.frombuffer(data,'<i4',count=m,offset=at).reshape(-1,3)
            at+=4*m
            arrays.append((room,detail,p+room['origin'],faces))
            if members:
                assert (group[faces]==group[faces[:,:1]]).all()
                for i,points in enumerate(members):
                    select=group==i+1
                    if select.any():points.append(p[select])
        if members:
            from arcade_motion import bounds
            arrays.extend(bounds(room,members))
    assert at==len(data)
    return head,arrays


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('courses',nargs='*')
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    roster=routes()
    DEST.mkdir(parents=True,exist_ok=True)
    total=0
    for r in selected_routes(args.courses):
        g=Ribbon(r).build()
        data,parts=generate(g,r,roster[r.key])
        p=DEST/(r.key+'.scape')
        if args.check:assert p.read_bytes()==data,r.key
        else:p.write_bytes(data)
        count=sum(j[2]//3 for part in parts for j in part['groups'])
        print(r.key,len(parts),count,'tri',len(data),'B',flush=True)
        total+=len(parts)
    print(total,'passages')
