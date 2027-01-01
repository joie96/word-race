"""Place the authored district weather, landmark events and cloud volumes.
Use the final banked surfaces rather than assuming a fraction of a polygon
coincides with a visible part of the track. Units are metres in engine axes.
"""
from pathlib import Path
import sys
import numpy as np
from sky_lanes import parse,ASSETS,CITY
from scenes import header
from plan import calendar,load,HERE

VOLUME={'squall':((-81,-7,215),29.,26.5),'tempest':((353,0,88),42.,32.),
        'wisps':((-90,-1,-25),31.,26.)}
UP=np.array([0.,1.,0.])
# Axial length only. The final sky circuit returns beside this storm.
STRETCH={('w10','tempest'):.80,('w10','squall'):.75}

def normalize(v):
    return v/max(1e-8,np.linalg.norm(v))

def vector(q):
    return 'Vector3('+','.join(str(round(float(x),5)) for x in q)+')'


class Survey:
    def __init__(self,key):
        h,b=parse(ASSETS/'roads'/(key+'.road'))
        self.key=key
        self.links=h['links']
        self.length=h['length']
        self.main=h['path']
        self.jumps=[i for i in self.main if self.links[i]['air']>0]
        self.forks=[i for i in self.main if self.links[i]['action']=='fork']
        self.land=header(CITY/(key+'.scape'))
        self.samples=b.reshape(-1,15)
        self.masks=[]
        self.dist=[]
        self.points=[]
        pos=0
        for row in self.links:
            n=row['count']
            self.points.append(self.samples[pos:pos+n])
            self.dist.append(np.linspace(row['begin'],row['end'],n))
            self.masks.append(np.zeros(n,dtype=bool))
            pos+=n
        self.stations=np.concatenate([self.dist[i] for i in self.main])
        self.frames=np.vstack([self.points[i] for i in self.main])
        self.ids=np.concatenate([np.full(len(self.points[i]),i) for i in self.main])
        for e,a,b,*_ in self.land['tubes']:
            self.masks[e][a:b+1]=True
        # A storm volume belongs in the open. Include both roads under the
        # same roof, but never block the same race metre on an exposed exit.
        from arcades import read
        self.rooms=read(key)['rooms']
        for room in self.rooms:
            for e,start,stop in room['intervals']:
                x=np.linspace(0,self.links[e]['length'],len(self.masks[e]))
                self.masks[e]|=(x>=start-9.)&(x<=stop+9.)
        self.closed=np.concatenate([self.masks[i] for i in self.main])
        self.placed=[]
        self.order=[]
        self.bands={}

    def inside(self,p):
        for centre,extent in self.placed:
            if np.linalg.norm(p-centre)<extent:return True
        return False

    def cloud(self,kind,goal,radius):
        # The ray-march and the glass mask share exactly the same cylinder.
        delta,w0,w1=VOLUME[kind]
        length=np.linalg.norm(delta)*STRETCH.get((self.key,kind),1.)
        best=None
        d=self.stations
        for s in np.arange(length*.55+85.,self.length-length*.55-65.,5.):
            a,c,b=np.searchsorted(d,[s-length*.5,s,s+length*.5])
            q=self.frames[a:b+1,:3]
            if self.closed[a:b+1].any() or self.frames[a:b+1,7].min()<.9:continue
            if self.inside(q[len(q)//2]):continue
            axis=normalize(q[-1]-q[0])
            if abs(axis[1])>.28:continue
            centre=(q[-1]+q[0])*.5
            t=(q-centre)@axis
            dev=q-centre-t[:,None]*axis
            centre+=(dev.min(0)+dev.max(0))*.5+UP*2.9
            # The midpoint of a curved road can lie outside the core even
            # when both ends fit the tube. Keep the driver in the core,
            # then recheck the full width of every deck against the shell.
            spot=np.array([np.interp(s,d,self.frames[:,j]) for j in range(3)])
            offset=centre-spot
            if np.linalg.norm(offset)>radius*.059:
                centre=spot+normalize(offset)*radius*.054
            # Include all lanes even when a branch crosses under the storm.
            rel=self.samples[:,:3]-centre
            dot=rel@axis
            use=(abs(dot)<length*.5+15.)&((abs(rel[:,0])<length)&(abs(rel[:,2])<length))
            z=dot[use]
            dist=np.linalg.norm(rel[use]-axis*z[:,None],axis=1)
            ri=w0+(w1-w0)*np.clip(.5+z/length,0.,1.)
            gap=dist+self.samples[use,9]+5.5-ri
            if np.any((gap>0)&(dist<ri+51.)):continue
            error=np.max(np.linalg.norm((q-centre)-t[:,None]*axis,axis=1))
            cost=abs(s-goal)+8.*error
            if best is None or cost<best[0]:best=cost,centre,axis,s,int(self.ids[c]),error
        if not best:raise ValueError((self.key,kind,goal,'no clear cloud corridor'))
        _,p,a,s,index,error=best
        print(self.key,kind,'wanted',int(goal),'at',int(s),'max centre error',round(error,1))
        return p,a,s,index

    def slot(self,kind,station,radius):
        if ':' in station:
            # Authored reveal on a particular route. Track coordinates
            # alone would push it onto a different road after a split.
            road,x,*depth=station.split(':')
            i=int(road)
            link=self.links[i]
            at=float(x)/link['length']
            assert 0<at<1,(self.key,station)
            index=round(at*(len(self.points[i])-1))
            point=self.points[i][index]
            assert not self.masks[i][index],(self.key,station,'covered')
            if depth:self.bands[(i,kind)]=float(depth[0])
            if self.key[0]=='u':
                sign=1 if kind in ('sunbreak','rays') else -1
                assert sign*(point[1]-self.land['water'])>12,(self.key,station,'depth')
            return point[:3],point[3:6],self.dist[i][index],i
        if station[0]=='j':
            i=self.jumps[int(station[1:])-1]
            # Keep the canopy flash over the ambush, off the ravine below.
            if self.key=='j09' and kind=='hunt':self.bands[(i,kind)]=43.
            j=int(.505*len(self.dist[i]))
            point=self.points[i][j]
            return point[:3],point[3:6],self.dist[i][j],i
        if station[0]=='b':
            branch=self.links[self.forks[int(station[1:])-1]]
            i=max(branch['after'],key=lambda x:self.links[x]['length'])
            fraction=np.arange(len(self.dist[i]))/(len(self.dist[i])-1)
            options=np.flatnonzero((fraction>.19)&(fraction<.81)&(~self.masks[i]))
            goal=(self.dist[i][0]+self.dist[i][-1])*.5
            samples=((self.points[i][j],self.dist[i][j],i) for j in options[::4])
        else:
            goal=float(station)*.01*self.length
            if kind in VOLUME:return self.cloud(kind,goal,radius)
            options=np.flatnonzero((self.stations>135)&(self.stations<self.length-120)&(~self.closed))
            samples=((self.frames[j],self.stations[j],self.ids[j]) for j in options[::5])
        best=None
        for point,d,i in samples:
            p=point[:3]
            if self.key[0]=='u':
                if kind in ('sunbreak','rays'):
                    if p[1]<self.land['water']+22.:continue
                elif p[1]>self.land['water']-11.:continue
            # A mirrored fork can put the chosen road upside down. Its
            # horizontal tangent is valid throughout the inverted portion.
            if abs(point[4])>.96:continue
            if (abs(point[7]) if station[0]=='b' else point[7])<.68:continue
            cost=abs(d-goal)
            for centre,extent in self.placed:
                delta=np.linalg.norm(p-centre)
                if delta<extent:cost+=4.*(extent-delta)
            if best is None or cost<best[0]:best=cost,p,point[3:6],d,int(i)
        if best is None:raise ValueError((self.key,kind,station,'no clear location'))
        return best[1:]

    def events(self,entries):
        prepared=[]
        # The locked jump and branch locations take precedence.
        for n,entry in enumerate(entries):
            k,s,r=entry.split('/')
            prepared.append((0 if k in ['hunt','tempest'] or ':' in s else 1 if k in VOLUME else 2 if s[0]=='b' else 3,n,k,s,int(r)))
        result=[]
        for _,n,k,s,r in sorted(prepared):
            p,f,d,i=self.slot(k,s,r)
            assert np.linalg.norm(f)>.9
            self.placed.append((p,r*1.14))
            result.append((d,k,r,p,normalize(f),i))
        assert sum(k in VOLUME for d,k,*_ in result)<=2
        for d,k,r,p,a,i in sorted(result):
            for d2,k2,r2,p2,a2,i2 in result:
                if d2>d and np.linalg.norm(p2-p)<.75*min(r2,r):
                    print(self.key,'check adjacent',k,k2,int(d),int(d2),int(np.linalg.norm(p2-p)))
            scale=STRETCH.get((self.key,k))
            suffix='' if scale is None else ','+str(scale)
            if (i,k) in self.bands:
                suffix=',1.,'+str(self.bands[(i,k)])
            yield f'["{k}",{vector(p)},{vector(a)},{r}.,{float(d):.2f},{i}{suffix}]'


if __name__=='__main__':
    selected={r.key for r in load() if r.uid in {i for cup in calendar() for i in cup}}
    rows={}
    for line in (HERE/'climate.txt').read_text(encoding='utf-8-sig').splitlines():
        if line.startswith('#') or not line:continue
        key,*events=line.split()
        if key not in selected:continue
        assert key not in rows
        rows[key]=list(Survey(key).events(events))
    active={n for cup in calendar() for n in cup}
    assert set(rows)=={r.key for r in load() if r.uid in active}
    text='extends RefCounted\n## Generated by Art/Tour/climate.py. Type, centre, direction, radius, lap metre, road index.\nconst EVENTS := {\n'
    for k,row in rows.items():
        text+='\t"'+k+'":[\n'+''.join('\t\t'+s+',\n' for s in row)+'\t],\n'
    dest=ASSETS.parent/'world'/'district_plan.gd'
    expected=text+'}\n'
    if '--check' in sys.argv:
        if not dest.exists() or dest.read_text(encoding='utf8')!=expected:
            raise SystemExit(f'Stale {dest.name}. Rebuild after writing roads and scenery.')
        print(dest.name, 'up to date')
    elif not dest.exists() or dest.read_text(encoding='utf8')!=expected:
        dest.write_text(expected,encoding='utf8',newline='\n')
    print(len(rows),'tracks and',sum(len(r) for r in rows.values()),'unique district events.')
