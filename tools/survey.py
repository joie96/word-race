"""Development only. Measure centre lines on the user's PC reference installation.

Produce editable, quantized spline plans in the remake's coordinate system.
These plans contain no meshes, textures, game records or AI waypoints. Code for
building drivable roads from the plans lives separately in Art/roads.py.
"""
from inspection import *
from collections import defaultdict

# A wall has two navigation lines, one for each orientation of the car.
# The remake builds a continuous banked shoulder between those lines.
WALLS = dict(sp2={198:199},om1={302:6},vj2={449:456},sc2={218:216},
             ed1={154:158},ic2={305:301},om2={322:319,333:334},
             ed2={197:3,384:383},ic1={67:10},vj1={545:662})
MIRROR = np.array([-1.,1.,1.])

def series(s,i,j):
    ids=[i,j]
    while len(s.nx[j])==len(s.pr[j])==1 and j!=s.zero:
        j=s.nx[j][0]
        ids.append(j)
    return ids

def sample(d, x, t):
    return np.array([np.interp(t,d,a) for a in x.T]).T

def ease(a,b,t):
    x=np.clip((t-a)/(b-a),0.,1.)
    return x*x*(3-2*x)

def fit(s,nodes):
    p=s.p[nodes]*MIRROR
    f=unit(s.f[nodes]*MIRROR)
    v=unit(s.u[nodes]*MIRROR)
    w=np.clip(np.diff(s.l[nodes],axis=1)*.50,5.25,12.25)
    # Smooth telemetry discontinuities without cutting corners. Retain the
    # entrance and exit frames exactly at junctions, including inverted ones.
    c=np.diff(p,axis=0)
    h=length(c)
    d=np.r_[0,h.cumsum()]
    g=unit(c)
    middle=unit(g[1:]+g[:-1])
    f[1:-1]=unit(.65*f[1:-1]+.35*middle)
    dist=np.linspace(0,d[-1],max(3,int(np.ceil(d[-1]/2.0))+1))
    i=np.clip(d.searchsorted(dist,side='right')-1,0,len(h)-1)
    t=((dist-d[i])/np.maximum(.001,h[i]))[:,None]
    u=1-t
    tx=p[i]*u*u*(1+2*t)+p[i+1]*t*t*(1+2*u)+h[i,None]*(f[i]*t*u*u-f[i+1]*t*t*u)
    y=sample(d,np.hstack([v,w]),dist)
    # Symmetric fourth-order filter. The zero second moment suppresses
    # digitising noise without pulling sustained turns towards their centre.
    # Work in metres instead of depending on how dense the guides are.
    a=np.column_stack([tx,y])
    dx=dist[1]
    sigma=5.5
    if dx>0.2:
        radius=min(len(a)-1,round(3.65*sigma/dx))
        t2=(np.arange(-radius,radius+1)*dx/sigma)**2
        w0=np.exp(-.5*t2)
        moment=w0@t2
        ker=w0*(1.-t2*moment/(w0@t2**2))
        ker/=ker.sum()
        padded=np.pad(a,((radius,radius),(0,0)),mode='edge')
        blend=np.column_stack([np.convolve(x,ker,mode='valid') for x in padded.T])
        alpha=ease(0,sigma*2.7,np.minimum(dist,dist[-1]-dist))[:,None]
        a+=np.clip(blend-a,-.94,.94)*alpha
    # Store cubic control stations. Tight bends and changes in roll merit
    # more handles than the long, straight launch and return sections.
    vel=unit(np.gradient(a[:,:3],axis=0))
    vel[0]=f[0]; vel[-1]=f[-1]
    y=unit(a[:,3:6])
    measure=np.r_[0,(np.diff(dist)/35+length(np.diff(vel,axis=0))/.60+length(np.diff(y,axis=0))/.68+abs(np.diff(a[:,6]))/6).cumsum()]
    gt=np.linspace(0,measure[-1],max(2,round(measure[-1]*1.18)+1))
    t=np.interp(gt,measure,dist)
    out=sample(dist,np.column_stack([a[:,:3],vel,y,a[:,6]]),t)
    return [rounded(row) for row in out]

def rounded(row):
    return np.r_[np.round(row[:3],2), np.round(unit(row[3:6]),4),np.round(unit(row[6:9]),4),round(row[9],1)].tolist()

def plan(k):
    s=Survey(k)
    cp=next(vec(n.find('.//Pos')) for n in xml(k+'_checkpoints.xml') if n.get('Attributes')=='checkpoint2')
    s.zero=s.nearest(cp)
    # Centre the arch on the lap trigger line.
    s.p[s.zero]+=s.f[s.zero]*float((cp-s.p[s.zero]).dot(s.f[s.zero]))
    pk=np.frombuffer(read(k+'.pku'),'<f',offset=48).reshape((-1,23))[:,9:12].astype(float)
    jumps=[i for i,ns in enumerate(s.nx) if len(ns)>1 and 'TN_JUMP' in s.meta[i]]
    landings={s.nx[a][0] for i in jumps for a in s.nx[i]}
    boundaries={i for i in range(s.size) if len(s.nx[i])!=1 or len(s.pr[i])!=1} | landings | {s.zero}
    lines=[]
    stack=[s.zero]
    ids={s.zero:0}
    while stack:
        i=stack.pop(0)
        for a in s.nx[i]:
            if a==WALLS.get(k,{}).get(i): continue
            row={'a':ids[i]}
            if i in jumps:
                j=s.nx[a][0]
                delta=s.p[j]-s.p[i]
                rel=s.p[a]-s.p[i]
                q=length(rel[::2])/length(delta[::2])
                height=(rel[1]-delta[1]*q)/max(.2,4*q*(1-q))
                minimum=min(32,length(delta)*.134)
                plus='GOOD' in s.meta[a]
                # Check flight trajectory against the arc of airborne collectibles.
                dv=pk-s.p[i]
                t=dv[:,::2].dot(delta[::2])/max(1.,delta[::2].dot(delta[::2]))
                off=length(dv[:,::2]-t[:,None]*delta[::2])
                valid=(off<8)&(t>.16)&(t<.84)
                if plus and sum(valid)>=2:
                    yh=(dv[valid,1]-1.7-t[valid]*delta[1])/(4*t[valid]*(1-t[valid]))
                    if np.median(yh)>minimum: height=np.median(yh)
                height=float(np.clip(height,minimum,min(52,0.31*length(delta))))
                row['air']=round(height,1)*(1 if plus else -1)
                row['stations']=[rounded(np.r_[s.p[x]*MIRROR,s.f[x]*MIRROR,s.u[x]*MIRROR,np.clip(np.diff(s.l[x])[0]*.5,5.25,12.25)]) for x in (i,j)]
            else:
                ns=[i,a];j=a
                while j not in boundaries:
                    j=s.nx[j][0]; ns.append(j)
                if i in WALLS.get(k,{}):
                    high=series(s,i,WALLS[k][i])
                    mid=high[len(high)//2]
                    base=ns[length(s.p[ns]-s.p[mid]).argmin()]
                    side=(s.p[mid]-s.p[base])*MIRROR
                    right=unit(np.cross(s.f[base]*MIRROR,s.u[base]*MIRROR))
                    row['wall']=int(np.sign(side.dot(right)))
                row['stations']=fit(s,ns)
            if j not in ids:
                ids[j]=len(ids);stack.append(j)
            row['b']=ids[j]
            lines.append(row)
    assert boundaries==set(ids),boundaries-set(ids)
    assert sum(1 for line in lines if line.get('air',0)>0)==len(s.gaps)
    pads=[p for p in s.boost if not jumps or length(p-s.p[jumps]).min()>32]
    return dict(name=TITLES[KEYS.index(k)],lines=lines,
                boost_guides=np.round(np.array(pads)*MIRROR,1).tolist(),
                pickup_guides=np.round(pk*MIRROR,1).tolist())

if __name__=='__main__':
    target=root/'Art/Layouts'
    target.mkdir(parents=True,exist_ok=True)
    for k in KEYS:
        data=plan(k)
        print(k,data['name'],len(data['lines']),'sectors',sum(len(row['stations']) for row in data['lines']),'controls',len(data['boost_guides']),'pads')
        with (target/f'{k}.json').open('w',encoding='utf-8') as f:
            # One control per line for readable revisions.
            f.write(json.dumps(data,separators=(',',':')).replace('],[','],\n[').replace('},{','},\n{')+'\n')
