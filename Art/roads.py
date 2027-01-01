"""Build the runtime road graph. Requires Python and NumPy, no original data.

Input units: 1 metre, +Y up, -Z forward. A control station specifies a point,
tangent, bank normal and half-width. Endpoints are shared by all neighbouring
splines. Air links use signed camber height (positive = long jump).
"""
from pathlib import Path
from collections import defaultdict, deque
import json, struct, math
import numpy as np
if __package__:
    from . import shortcuts,interchange,guardrails
else:
    import shortcuts,interchange,guardrails

HERE=Path(__file__).resolve().parent
DEST=HERE.parent/'Game/assets/roads'
KEYS='clng vc2 sp2 vc1 sp1 om1 vj2 sc2 ed1 ic2 om2 ed2 sc1 ic1 vj1'.split()
STEP=1.6
# A full bank rises to 33 m, ending 4.9 m outside the nominal lane edge.
WALL_RADIUS=8.2
WALL_TRAVEL=34.4
WALL_BASE=3.3
UP=np.array([0.,1.,0.])

def norm(v):
    return np.linalg.norm(v,axis=-1)
def unit(v):
    return v / np.maximum(1e-8,norm(v))[...,None]
def ease(a,b,v):
    x=np.clip((v-a)/(b-a),0.,1.)
    return x*x*(3.-2.*x)
def sample(x,y,t):
    return np.stack([np.interp(t,x,j) for j in y.T],axis=-1)
def coerce(v):
    if isinstance(v,np.integer): return int(v)
    raise TypeError(type(v))

def short_joins(lines):
    # A few forks meet the finish or a merge within a car length. Over
    # such a small interval even a small lateral offset creates a sharp
    # S. Distribute the residual about the common tangent and update the
    # adjacent ends together. Keep landing points and ramp lips fixed.
    ends=defaultdict(list)
    fixed=set()
    for line in lines:
        for key,j in [('a',0),('b',-1)]:
            ends[line[key]].append(line['stations'][j])
            if line.get('air'):fixed.add(line[key])
    for line in lines:
        a,b=line['a'],line['b']
        p,q=np.array(ends[a][0]),np.array(ends[b][0])
        delta=q[:3]-p[:3]
        if norm(delta)>=4. or a in fixed or b in fixed:continue
        axis=unit(p[3:6]+q[3:6])
        offset=(delta-axis*delta.dot(axis))*.5
        for key,sample,sign in [(a,p,1),(b,q,-1)]:
            forward=unit(.68*axis+.32*sample[3:6])
            frame=np.r_[sample[:3]+offset*sign,forward]
            for data in ends[key]:data[:6]=frame.tolist()

def lips(lines):
    short_joins(lines)
    # A navigation tangent at the end of a ramp can be the direction to the
    # next target (sometimes already below the horizon). Fit an actual lip
    # that continues the rising track. Both air links share this nose angle.
    for launch in [l for l in lines if l.get('air',0)>0]:
        j=launch['a']
        c=np.array(launch['stations'])
        direction=c[1,:3]-c[0,:3]
        direction[1]=0.
        pitch=.50
        axis=unit(unit(direction)+pitch*UP)
        normal=unit(UP-np.dot(axis,UP)*axis)
        for l in lines:
            if l['a']==j:
                l['stations'][0][3:9]=np.r_[axis,normal].tolist()
            if l['b']==j:
                l['stations'][-1][3:9]=np.r_[axis,normal].tolist()
                cs=l['stations']
                while len(cs)>2 and norm(np.array(cs[-1][:3])-cs[-2][:3])<14:
                    cs.pop(-2)

def relax(xy,f):
    # Smooth the centre in metre space across joins in the authoring spline.
    # Reflect around the tangent to preserve the shared endpoint and roll.
    if len(xy)<15: return xy
    ds=norm(np.diff(xy,axis=0)).mean()
    sigma=5.35
    m=min(len(xy)-1,round(3.65*sigma/ds))
    # A plain Gaussian clips the apex of every bend and even narrows loops.
    # Cancel its second moment so constant curvature is preserved locally.
    t2=(np.arange(-m,m+1)*ds/sigma)**2
    g=np.exp(-.5*t2)
    k=g*(1.-t2*(g@t2)/(g@t2**2))
    def mirror(a,t):
        diff=a[m:0:-1]-a[0]
        return a[0]+diff-2.*np.outer(diff.dot(t),t)
    ex=np.vstack((mirror(xy,f[0]),xy,mirror(xy[::-1],f[-1])[::-1]))
    smooth=np.column_stack([np.convolve(y,k/k.sum(),mode='valid') for y in ex.T])
    # Introduce a short transition in the first few metres of a fork.
    d=np.arange(len(xy))*ds
    for dx,t,ref,sg in [(d,f[0],xy[0],1.),(d[::-1],f[-1],xy[-1],-1.)]:
        mask=dx<min(18.9,d[-1]*.49)
        fade=(1.-ease(0.,min(18.9,d[-1]*.49),dx[mask]))[:,None]
        # Broad junctions have room for a gradual blend. At a narrow
        # fork the two guides already have nearly the same tangent.
        n=min(len(xy)-1,round(8./ds))
        vector=(smooth[n if sg>0 else -n-1]-ref)*sg
        opening=norm(unit(vector)-t)
        tension=.08+.365*ease(.38,.57,opening)
        smooth[mask]+=(ref+sg*np.outer(dx[mask],t)-smooth[mask])*fade*tension
    correction=np.interp(d,[0,d[-1]],[1.,0.])
    smooth+=np.outer(correction,xy[0]-smooth[0])+np.outer(1.-correction,xy[-1]-smooth[-1])
    return smooth

class Sector:
    def __init__(self,id,line):
        self.id=id
        self.a=line['a'];self.b=line['b']
        self.air=line.get('air',0)
        self.wall=line.get('wall',0)
        c=np.array(line['stations'])
        p=c[:,:3]
        f=unit(c[:,3:6])
        up=unit(c[:,6:9])
        widths=c[:,9]
        if self.air:
            dist=norm(p[1]-p[0])
            self.length=float(dist)
            q=np.linspace(0,1,max(4,math.ceil(dist/STEP)+1))
            self.xyz=p[0]+q[:,None]*(p[1]-p[0])
            self.xyz[:,1]+=4*abs(self.air)*q*(1-q)
            u=unit((1-q[:,None])*up[0]+q[:,None]*up[1])
            v=unit(np.gradient(self.xyz,axis=0))
            v=unit(sample(np.array([0.,1.]),f,q)*(1.-ease(0,.15,np.minimum(q,1-q))[:,None])+
                   v*ease(0,.15,np.minimum(q,1-q))[:,None])
            self.width=(1-q)*widths[0]+q*widths[1]
        else:
            spans=norm(np.diff(p,axis=0))
            assert np.min(spans)>.05
            d=np.r_[0.,spans.cumsum()]
            x=np.linspace(0,d[-1],max(8,math.ceil(d[-1]*3)))
            i=np.clip(d.searchsorted(x,side='right')-1,0,len(spans)-1)
            t=((x-d[i])/spans[i])[:,None]
            u=1-t
            # A cubic Hermite spline with tension chosen for connected arcs.
            xy=p[i]*u*u*(1+2*t)+p[i+1]*t*t*(1+2*u)+spans[i,None]*(f[i]*t*u*u-f[i+1]*t*t*u)
            xy=relax(xy,f)
            l=np.r_[0.,norm(np.diff(xy,axis=0)).cumsum()]
            self.length=float(l[-1])
            q=np.linspace(0,1,max(3,math.ceil(l[-1]/STEP)+1))
            self.xyz=sample(l,xy,q*l[-1])
            h=np.interp(q*l[-1],l,x)
            v=unit(np.gradient(self.xyz,axis=0))
            v[0]=f[0];v[-1]=f[-1]
            u=unit(sample(d,up,h))
            self.width=np.interp(h,d,widths)
        self.count=len(q)
        self.q=q
        self.forward=v
        self.right=unit(np.cross(v,u))
        self.up=unit(np.cross(self.right,v))
        # A guardrail must never fold through itself at the throat of a Y.
        if not self.air and len(q)>6:
            curvature=abs((np.gradient(v,axis=0)*self.right).sum(axis=1))*(len(q)-1)/self.length
            cap=np.maximum(5.25,.84/np.maximum(curvature,.001))
            # The inside shoulder travels only a fraction of the centre
            # distance. Taper gently so a rear wheel cannot run over a
            # narrowing verge while the front axle is already on the exit.
            for idx in np.where(cap<self.width)[0]:
                self.width=np.minimum(self.width,cap[idx]+np.abs((q-q[idx])*self.length)*.112)
        self.lift=self.wall*ease(0.,.235,np.minimum(q,1-q))
        self.hide=np.zeros([len(q),2])
        self.clip=np.zeros([len(q),2])
        self.bias=np.zeros(len(q))
        self.rails=np.ones([len(q),2])
        self.before=[]
        self.after=[]
        self.preferred=0
        self.action=''
        self.ramp=np.zeros(len(q))
        self.metric=q*self.length

    def side(self,side=1,pad=0):
        w=self.width+pad-self.clip[:,int(side>0)]
        pos=self.xyz+self.right*(side*w[:,None])
        mask=self.lift*side>0.
        if self.wall==side:
            extent=(WALL_BASE+WALL_TRAVEL)*abs(self.lift)
            angle=np.minimum(extent/WALL_RADIUS,math.pi/2)
            offset=WALL_RADIUS*np.sin(angle)-WALL_BASE*abs(self.lift)
            high=WALL_RADIUS*(1-np.cos(angle))+np.maximum(0.,extent-WALL_RADIUS*math.pi/2)
            pos+=side*self.right*offset[:,None]+self.up*high[:,None]
        return pos

    def emit(self):
        points=np.column_stack([self.xyz,self.forward,self.up,self.width,self.lift,self.rails,self.bias,self.ramp])
        return (dict(count=self.count,begin=round(self.start,5),end=round(self.end,5),
                     length=round(self.length,5),air=self.air,wall=self.wall,
                     after=[s.id for s in self.after],before=[s.id for s in self.before],
                     preferred=self.preferred,action=self.action),
                points.astype('<f4').tobytes())

class Graph:
    def __init__(self,key,plan=None):
        self.key=key
        if plan is None:plan=json.loads((HERE/'Layouts'/f'{key}.json').read_text(encoding='utf-8-sig'))
        self.name=plan['name']
        lips(plan['lines'])
        self.links=links=[Sector(i,row) for i,row in enumerate(plan['lines'])]
        ins=defaultdict(list);outs=defaultdict(list)
        for e in links:
            ins[e.b].append(e)
            outs[e.a].append(e)
        assert set(ins)==set(outs) and len(outs[0])==len(ins[0])==1
        self.ins=ins;self.outs=outs
        # Determine left-to-right order in the local road plane. Keep this
        # deterministic even for a vertical split into multiple storeys.
        for j,out in outs.items():
            first=out[0]
            keyvec=first.right[0]
            score=lambda e: float(keyvec.dot(e.xyz[round(min(.68,43/e.length)*(e.count-1))]-e.xyz[0]))
            out.sort(key=score)
            if len(out)==1: continue
            if any(e.air for e in out):
                assert len(out)==2 and sum(1 for e in out if e.air>0)==1
                out.sort(key=lambda e:-e.air)
            # Sort merges viewed from the exit.
        for j,inc in ins.items():
            r=inc[0].right[-1]
            inc.sort(key=lambda e:float(r.dot(e.xyz[-1-round(min(.66,42/e.length)*(e.count-1))]-e.xyz[-1])))
        for e in links:
            e.after=outs[e.b];e.before=ins[e.a]
            if len(e.after)>1:
                if e.after[0].air:
                    e.action='ramp'
                else:
                    e.action='fork'
                    # Default observation path. Players may choose every lane.
                    def score(v):
                        bend=math.acos(np.clip(v.forward[0].dot(v.forward[round((v.count-1)*min(.55,35/v.length))]),-1,1))
                        return np.mean(v.width[:26])-.75*bend-.00035*v.length
                    e.preferred=int(np.argmax([score(v) for v in e.after]))
                    if self.key=='sp2' or self.key=='ic1' and e.id==34: e.preferred=1
                    if self.key=='clng': e.preferred=0
                    if e.id in plan.get('prefer',{}):
                        e.preferred=next(i for i,v in enumerate(e.after) if v.id==plan['prefer'][e.id])
                    elif 'main' in plan:
                        e.preferred=next(i for i,v in enumerate(e.after) if v.id in plan['main'])
        self.first=outs[0][0];self.last=ins[0][0]
        self.path=[]
        e=self.first
        while e not in self.path:
            self.path.append(e)
            e=e.after[e.preferred]
        assert e==self.first
        self.length=sum(e.length for e in self.path)
        self.progress()
        for e in links:
            if e.action=='ramp': self.ramp(e,0.)
        self.rings=self.locate(plan['pickup_guides'],False)
        self.pads=self.locate(plan['boost_guides'],True)
        interchange.shape(self)
        self.rail_clearance()
        interchange.paving(self)

    def progress(self):
        # A common race-progress coordinate on a braided course. The objective
        # penalises squared relative stretch integrated along each path. Race
        # physics always advances in physical metres, even on a shortcut.
        end=max(self.ins)+1
        arcs=[(e.a,e.b or end,e.length) for e in self.links]
        grid=np.zeros((end+1,end+1))
        rhs=np.zeros(end+1)
        for a,b,w in arcs:
            grid[a,a]+=1/w;grid[b,b]+=1/w
            grid[a,b]-=1/w;grid[b,a]-=1/w
            rhs[a]-=1.;rhs[b]+=1.
        rhs-=self.length*grid[:,end]
        x=np.r_[0.,np.linalg.solve(grid[1:end,1:end],rhs[1:end]),self.length]
        # Ensure strict monotonicity on closely staggered junctions.
        for _ in range(500):
            worst=0.
            for a,b,w in arcs:
                miss=x[a]+.20*w-x[b]
                if miss<1e-6: continue
                worst=max(worst,miss)
                if a: x[a]-=miss if b==end else miss*.5
                if b!=end: x[b]+=miss if a==0 else miss*.5
            if worst<1e-4: break
        for e in self.links:
            e.start=float(x[e.a]);e.end=float(x[e.b or end])
            assert e.end>e.start
            e.ratio=(e.end-e.start)/e.length

    def ramp(self,e,after):
        if e.air: return
        d=e.length-e.metric+after
        e.ramp=np.maximum(e.ramp,np.clip(1.-d/33.,0,1))
        if after+e.length<33.:
            for prev in e.before: self.ramp(prev,after+e.length)

    def locate(self,points,pads):
        # Reproject the visual guides onto the remade surface. Wall markings
        # are measured along the curved cross section, not across the base.
        candidates=[]
        for e in self.links:
            if e.air<0 or (pads and e.air): continue
            def add(xyz,offset):
                candidates.append(np.column_stack([xyz,np.full(e.count,e.id),np.arange(e.count),offset]))
            add(e.xyz+e.up*(0 if pads else 1.65),np.zeros(e.count))
            if e.wall:
                for extra in np.arange(2,WALL_TRAVEL+1,2.0):
                    extent=(WALL_BASE+extra)*abs(e.lift)
                    r=WALL_RADIUS
                    ang=np.minimum(extent/r,np.pi/2)
                    dx=e.width-WALL_BASE*abs(e.lift)+r*np.sin(ang)
                    dy=r*(1-np.cos(ang))+np.maximum(0.,extent-r*np.pi/2)
                    add(e.xyz+e.up*dy[:,None]+e.right*(e.wall*dx[:,None]), e.wall*(e.width+extra*abs(e.lift)))
        mat=np.vstack(candidates)
        ans=[]
        for pt in np.array(points):
            off=mat[:,:3]-pt
            errs=(off*off).sum(axis=1)
            row=mat[errs.argmin()]
            _,_,_,eid,i,offset=row
            e=self.links[int(eid)]
            i=int(i)
            lane=float(e.right[i].dot(pt-e.xyz[i]))
            if offset:
                # The coarse samples select the road. Project continuously
                # onto its curved shoulder so the chain of rings flows
                # smoothly from the apron onto the vertical panel.
                flat=e.width[i]-WALL_BASE*abs(e.lift[i])
                height=float(e.up[i].dot(pt-e.xyz[i]))
                outside=max(0.,lane*e.wall-flat)
                angle=min(math.pi*.5,math.atan2(outside,WALL_RADIUS-height))
                lane=e.wall*(flat+WALL_RADIUS*angle+max(0.,height-WALL_RADIUS))
            if e.air: lane=max(-3.,min(3.,lane*.55))
            free=e.width[i]-(3.1 if pads else 1.6)
            lane=np.clip(lane,-free+min(0.,e.lift[i])*WALL_TRAVEL,free+max(0.,e.lift[i])*WALL_TRAVEL)
            if abs(lane)<.68: lane=0.
            # Deliberately keep a lip of road on each side of a jump ramp.
            s=e.metric[i]
            if pads:
                s=np.clip(s,min(e.length/2,5.6),max(e.length/2,e.length-5.6))
                if e.action=='ramp' and s>e.length-34:continue
            if not pads:
                # The lift of a wall or a reconstructed gap can move two
                # guides onto the same station. Keep each ring reachable.
                for _ in range(24):
                    near=any(x[2]==e.id and abs(x[0]-s)<4.0 and abs(x[1]-lane)<3.15 for x in ans)
                    if not near: break
                    s=s+4.4 if s+4.4<e.length-1. else max(1.,s-8.8)
            ans.append([s,lane,e.id])
        return sorted([[round(float(s),3),round(float(lane),2),i] for s,lane,i in ans],key=lambda t:self.links[t[2]].start+t[0]*self.links[t[2]].ratio)

    def rail_clearance(self):
        # Resolve overlaps at forks and joins in 3D. A simple XZ projection
        # removes valid guardrails under overpasses and on corkscrews.
        chunks=defaultdict(list)
        for e in self.links:
            if e.air: continue
            for i,p in enumerate(e.xyz):
                chunks[tuple(np.floor(p/20.).astype(int))].append((e.id,i))
        offsets=[(x,y,z) for x in range(-1,2) for y in range(-1,2) for z in range(-1,2)]
        cache={}
        for e in self.links:
            if e.air: continue
            for idx,side in enumerate((-1,1)):
                pos=e.side(side)
                mask=np.zeros(len(pos),dtype=bool)
                for i,(x,y,z) in enumerate(np.floor(pos/20.).astype(int)):
                    k=(x,y,z)
                    if k not in cache:
                        bucket=defaultdict(list)
                        for a,b,c in offsets:
                            for owner,t in chunks.get((x+a,y+b,z+c),[]):
                                bucket[owner].append(t)
                        cache[k]={j:np.array(ts) for j,ts in bucket.items()}
                    for owner,ts in cache[k].items():
                        if owner==e.id:continue
                        other=self.links[owner]
                        if other in e.after and e.length-e.metric[i]<16:continue
                        if other in e.before and e.metric[i]<16:continue
                        diff=pos[i]-other.xyz[ts]
                        dist=(diff*diff).sum(axis=1)
                        if dist.min()>15**2: continue
                        j=ts[dist.argmin()]
                        delta=pos[i]-other.xyz[j]
                        h=delta.dot(other.up[j])
                        if not -3.2<h<2.5: continue
                        if abs(delta.dot(other.forward[j]))>3.1:continue
                        if abs(delta.dot(other.right[j]))<other.width[j]+.94:
                            mask[i]=True
                            # Break coplanarity where branches meet.
                            if owner<e.id: e.bias[i]=.024
                            break
                if mask.any():
                    e.rails[:,idx]=ease(2.,6.,np.min(abs(e.metric[:,None]-e.metric[mask][None,:]),axis=1))
            if e.bias.max()>0.:
                e.bias=np.convolve(np.pad(e.bias,3,'edge'),np.full(7,1/7),mode='valid')
                e.bias*=ease(0,4,np.minimum(e.metric,e.length-e.metric))

    def export(self, *, paving=None, furniture=None, switches=None, tour=None, strict=False):
        rows,data=zip(*(e.emit() for e in self.links))
        plans=paving if paving is not None else json.loads((HERE/'paving.json').read_text(encoding="utf-8-sig"))[self.key]
        for sector,row in zip(self.links,rows):
            if sector.air:continue
            if np.any(sector.apron):
                row['apron']=[[i,*sector.apron[i]] for i in np.flatnonzero(sector.apron.any(axis=1))]
            if np.any(sector.clip):
                row['trim']=[[i,*sector.clip[i]] for i in np.flatnonzero(np.max(sector.clip,axis=1)>0.)]
            entries=plans[str(sector.id)]
            assert entries[0][0]==0 and all(0<=s<sector.length and (0<=style<=9 or style==10 and tour and tour["style"] in (9,13)) for s,style in entries)
            assert all(a[0]<b[0] for a,b in zip(entries,entries[1:]))
            row["paving"]=entries
        markers=furniture if furniture is not None else json.loads((HERE/'furniture.json').read_text(encoding="utf-8-sig"))[self.key]
        for i,s,x,kind in markers:
            assert 0<s<self.links[i].length and not self.links[i].air
            assert kind in (0,1)
        head=dict(name=self.name,wall_profile=[WALL_RADIUS,WALL_TRAVEL,WALL_BASE],length=round(self.length,5),first=self.first.id,
                  last=self.last.id,links=rows,path=[s.id for s in self.path],
                  rings=self.rings,pads=self.pads,switches=switches if switches is not None else shortcuts.build(self),markers=markers)
        if tour is not None:head['tour']=tour
        splices=interchange.splices(self)
        if splices:head['splices']=splices
        decks=guardrails.fit(head,b''.join(data))
        if strict:guardrails.validate(decks,head['wall_profile'])
        assert len(self.rings)==100
        metadata=json.dumps(head,separators=(',',':'),default=coerce).encode('utf-8')
        out=DEST/f'{self.key}.road'
        out.write_bytes(b'WRG2'+struct.pack('<I',len(metadata))+metadata+b''.join(data))
        bends=[norm(np.diff(e.forward,axis=0))/np.diff(e.metric) for e in self.links if not e.air]
        twist=[norm(np.diff(e.up,axis=0))/np.diff(e.metric) for e in self.links if not e.air]
        ratios=np.array([e.ratio for e in self.links])
        print(f'{self.key} {self.length/1000:4.2f} km / {sum(e.length for e in self.links)/1000:5.2f} km    '
            f'{len(self.links):2d} links   speed {ratios.min():.2f}..{ratios.max():.2f}   '
            f'max curve {np.max(np.hstack(bends)):.3f}   bank {np.max(np.hstack(twist)):.3f}   '
            f'{sum(e.air>0 for e in self.links)} jumps   {len(self.pads):2d} pads')
        return head

if __name__=='__main__':
    DEST.mkdir(parents=True,exist_ok=True)
    for k in KEYS: Graph(k).export()
