"""Lay out closed, banked passenger routes in the actual gap between buildings.

Traffic is accounted for by the original placements but needs room to travel.
One old formation is one group of survey flights, using the same ducted fans
as the city's couriers. No fighter jets in the aerial neighbourhoods.
"""
import json, random, math, sys
from pathlib import Path
from functools import lru_cache

import numpy as np

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'Environment'))
from mesh_table import MeshTable,ASSETS
CITY=ASSETS/'Scenery'
VEHICLES=('Shuttle','FireKite','YellowCab','WindFerry','SkySurvey')
KEYS=['vc2','vc1']+['w%02d'%i for i in (4,5,6,8,9,10)]
UP=np.array([0.,1.,0.])
TAU=math.tau


def parse(path):
    with path.open('rb') as f:
        f.seek(4)
        head=json.loads(f.read(int.from_bytes(f.read(4),'little')))
        raw=np.fromfile(f,'<f4')
        # A .scape also embeds a byte mask and a heightfield. Interpret only
        # the instance matrices as numbers, leaving the rest to the terrain reader.
        if path.suffix=='.scape':raw=raw[:12*sum(head['table'].values())]
        return head,raw.astype(float)


@lru_cache(None)
def meshes(kit):
    return MeshTable(CITY/'Detail'/(kit+'.glb')) if kit else MeshTable()


def layout(key):
    for suffix in [None,'','-collection']:
        path=CITY/(key+'.scape') if suffix is None else CITY/'Detail'/(key+suffix+'.decor')
        header,raw=parse(path)
        pos=0
        for kind,n in header.get('table',header.get('models')).items():
            amount=n if suffix is None else n[0]
            vals=raw[pos:pos+12*amount].reshape(-1,4,3)
            kit='Tour' if kind in header.get('annex',[]) else header.get('kit','')
            boxes=[meshes(kit).box(k) for k in header.get('finishes',{}).get(kind,[kind])]
            box=np.vstack((np.min(boxes,axis=(0,1)),np.max(boxes,axis=(0,1))))
            if kind=='GardenIsland':
                box=np.array([[-20.,-13.,-20.],[20.,24.,20.]])
            if kind=='Blades':
                r=np.linalg.norm(abs(box).max(0))
                box[0],box[1]=-r,r
            yield kind,vals,box
            pos+=12*amount


def streets(key):
    head,raw=parse(ASSETS/'roads'/(key+'.road'))
    ribbon=raw.reshape(-1,15)
    assert len(ribbon)==sum(row['count'] for row in head['links'])
    # Every deck, side path, stunt and bank. Include chase camera and signs.
    r=ribbon[:,9:10]+9.
    a=ribbon[:,:3]
    bottom=a-r
    upper=a+r
    upper[:,1]+=7.
    starts=np.arange(0,len(a),7)
    low=[np.minimum.reduceat(bottom,starts,axis=0)]
    high=[np.maximum.reduceat(upper,starts,axis=0)]
    aircraft={}
    for name,rows,box in layout(key):
        if name in VEHICLES:
            aircraft[name]=rows
            continue
        p=box.mean(0)@rows[:,:3]+rows[:,3]
        r=(box[1]-box[0])*.5@abs(rows[:,:3])+1.8
        low.append(p-r)
        high.append(p+r)
    if key.startswith('w'):
        # A passenger lane must not pass through a high roof or a mast
        # between two inverted tracks. Split curved halls into cells.
        from arcades import read
        for _,_,p,tri in read(key,True,sweep=True)[1]:
            faces=p[tri]
            bins=np.arange(0,len(tri),144)
            low.append(np.minimum.reduceat(faces.min(1),bins,axis=0)-2.)
            high.append(np.maximum.reduceat(faces.max(1),bins,axis=0)+2.)
    return aircraft,np.vstack(low),np.vstack(high),a


@lru_cache(None)
def flight_radius(shape):
    return float(np.linalg.norm(meshes('Zephyr').geometry(shape)[0],axis=1).max())


def flight_path(lane):
    shape,cx,cy,cz,angle,along,across,lift,w,phase,sizes,*_=lane
    c,s=math.cos(angle),math.sin(angle)
    # Pad the interval by a Lipschitz bound on the centre of the hull.
    n=math.ceil(TAU*max(along,across)/4)
    t=np.arange(n)*TAU/n
    p=np.asarray((cx,cy,cz))+np.stack((c*along*np.cos(t)-s*across*np.sin(t),
                    lift*np.sin(2*t+.45),s*along*np.cos(t)+c*across*np.sin(t)),axis=1)
    radius=flight_radius(shape)*max(sizes)
    assert not len(sizes)>1 or 2*min(along,across)*math.sin(math.pi/len(sizes))>2*radius+3
    return p,radius+TAU/(2*n)*math.hypot(max(along,across),2*lift)+.1


def clear(p,pad,lo,hi):
    mask=((lo<=p.max(0)+pad)&(hi>=p.min(0)-pad)).all(1)
    if not mask.any():return True
    lower,upper=(x[mask].T for x in (lo,hi))
    hit=np.ones((len(p),len(lower[0])),bool)
    for k in (1,0,2):
        hit&=(p[:,k,None]<=upper[k]+pad)&(p[:,k,None]>=lower[k]-pad)
        if not hit.any():return True
    return False


def design(key):
    r=random.Random(74117+KEYS.index(key)*41)
    fleet,lo,hi,xyz=streets(key)
    out=[]
    km=xyz[::8]
    schedule=[]
    # Pin a distant ferry to each district skyline. A static formation becomes
    # one compact courier instead of four close silhouettes in the same spot.
    for source in ('WindFerry','SkySurvey','YellowCab','Shuttle','FireKite'):
        rows=fleet.get(source,[])
        for j in range(len(rows)):
            shape={'SkySurvey':'FireKite','Shuttle':'YellowCab'}.get(source,source)
            if source=='Shuttle' and j==0 and 'WindFerry' not in fleet:shape='WindFerry'
            scale=float(np.linalg.norm(rows[j][0]))
            if shape=='WindFerry':scale=min(.94,max(.61,scale*.79))
            elif source=='SkySurvey':scale=min(.83,max(.58,scale*.69))
            elif source=='Shuttle':scale=min(1.34,max(1.04,scale*1.15))
            else:scale=min(1.14,max(.74,scale))
            schedule.append((shape,source,rows[j,3],round(scale,3)))
    schedule.sort(key=lambda i:i[0]!='WindFerry')
    tries=0
    ext=[]
    while schedule:
        shape,source,home,scale=schedule.pop(0)
        ferry=shape=='WindFerry'
        sizes=[scale]
        family=sorted([i for i,e in enumerate(schedule) if e[1]==source],key=lambda i:np.linalg.norm(schedule[i][2]-home))
        if not ferry:
            selected=family[:r.choice([2,3,3,4])]
            for i in reversed(sorted(selected)):sizes.append(schedule.pop(i)[3])
        # Feed the nearest hub first, then nearby clear parts of the same ribbon.
        anchor=np.argmin(np.sum((km-home)**2,axis=1))
        for attempt in range(240):
            tries+=1
            distance=r.uniform(-1.,1.)*min(68.,attempt*.82)
            p=km[(anchor+int(distance))%len(km)]
            a=r.uniform(-math.pi,math.pi)
            large=r.uniform(107.,186.) if ferry else r.uniform(65.,139.)
            small=large*r.uniform(.57,.97)
            lift=r.uniform(.027,.091)*small
            offset=r.uniform(.46,1.26)*large
            elevation=r.uniform(71.,128.) if ferry else r.uniform(28.,67.)
            if attempt%4==3 and not ferry:elevation=-elevation*.92
            if attempt>28:elevation+=min(153.,(attempt-28)*1.32)
            x,y,z=p+np.array((math.cos(a)*offset,elevation,math.sin(a)*offset))
            angle=a+r.uniform(-1.32,1.32)
            speed=r.uniform(7.,11.) if ferry else (r.uniform(27.,36.) if shape=='FireKite' else r.uniform(16.,24.))
            w=speed*r.choice((-1,1))/large
            colour={'WindFerry':'fff1d2','SkySurvey':'2ee7ee','Shuttle':'557aff','FireKite':'ff7347','YellowCab':'ffbe2f'}[source]
            lane=[shape,*[round(float(k),5) for k in (x,y,z,angle,large,small,lift,w,r.uniform(0.,TAU))],sizes,colour,source]
            path,margin=flight_path(lane)
            if not clear(path,margin,lo,hi): continue
            lo=np.vstack((lo,path-margin))
            hi=np.vstack((hi,path+margin))
            ext.append(elevation)
            out.append(lane)
            break
        else:raise RuntimeError(('flight not clear',key,shape))
    print(key,len(out),'lanes',sum(len(i[10]) for i in out),'passengers',
          sum(1 for y in ext if abs(y)<75),'close lanes, max height',round(max(ext)),'trials',tries,flush=True)
    return out


if __name__=='__main__':
    dest=ASSETS.parent/'world'/'flight_plan.gd'
    text='extends RefCounted\n## Generated by Art/Tour/sky_lanes.py. Angles in radians, dimensions in metres.\nconst HUBS := {\n'
    for key in KEYS:
        lanes=design(key)
        text+='\t"'+key+'":[\n'+''.join('\t\t'+json.dumps(row,separators=(',',':'))+',\n' for row in lanes)+'\t],\n'
    expected=text+'}\n'
    if '--check' in sys.argv:
        if not dest.exists() or dest.read_text(encoding='utf8')!=expected:
            raise SystemExit(f'Stale {dest.name}. Rebuild after writing roads and scenery.')
        print(dest.name, 'up to date')
    elif not dest.exists() or dest.read_text(encoding='utf8')!=expected:
        dest.write_text(expected,encoding='utf8',newline='\n')
