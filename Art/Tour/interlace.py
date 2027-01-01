"""Second visits to the same place. Insert a vertically separated road before
the final metre survey. No changes to the drivers, the air trajectories or
the graph's clock. Edge numbers are stable across the eight tour calendars.

In the control sheet each knot is given in metres along the chord, to its
right, and above its first point. Only the knots in between the two matching
stations are specified. The seam poses and deck widths are inherited.
"""
from functools import lru_cache
import numpy as np
from plan import HERE, UP, arclength, interp, norm, smooth, unit


@lru_cache(maxsize=1)
def read():
    result={}
    for line in (HERE/'interlace.txt').read_text(encoding='utf-8-sig').splitlines():
        if not line or line.startswith('#'):continue
        key,name,span,points=line.split('|')
        i,a,b=map(int,span.split())
        knots=[list(map(float,p.split(','))) for p in points.split()]
        result.setdefault(key,[]).append((name,i,a,b,knots))
    return result


def frame(first,last):
    along=unit((last[:3]-first[:3])*[1.,0.,1.])
    return np.array([along,np.cross(along,UP),UP])


def curve(knots,tangents,step):
    # A clamped cubic in chord-length space keeps both the road grade
    # and the steering tangent continuous through the authored knots.
    spans=norm(np.diff(knots,axis=0))
    assert spans.min()>3
    rates=np.diff(knots,axis=0)/spans[:,None]
    n=len(knots)
    rhs=np.empty_like(knots)
    rhs[[0,-1]]=tangents
    rhs[1:-1]=3*(spans[1:,None]*rates[:-1]+spans[:-1,None]*rates[1:])
    mat=np.eye(n)
    v=np.arange(1,n-1)
    mat[v,v]=2*(spans[1:]+spans[:-1])
    mat[v,v-1]=spans[1:]
    mat[v,v+1]=spans[:-1]
    slopes=np.linalg.solve(mat,rhs)
    d=np.r_[0.,spans.cumsum()]
    x=np.linspace(0,d[-1],1+int(np.ceil(d[-1]/step)))
    j=np.minimum(n-2,np.searchsorted(d,x,side='right')-1)
    t=((x-d[j])/spans[j])[:,None]
    u=1.-t
    return (knots[j]*(u*u*(1.+2.*t))+knots[j+1]*(t*t*(1.+2.*u))
            +spans[j,None]*u*t*(u*slopes[j]-t*slopes[j+1]))


def draw(old,points,step=3.65):
    ends=old[[0,-1]]
    p=curve(np.vstack([ends[0,:3],points,ends[1,:3]]),ends[:,3:6],step)
    d=arclength(p)
    q=d/d[-1]
    f=unit(np.gradient(p,axis=0))
    f[[0,-1]]=ends[:,3:6]
    right=unit(np.cross(f,UP))
    flat=np.cross(right,f)
    # A little camber indicates the inside of a turn. Limit both the
    # absolute angle and the rate at which it changes in a reversal.
    turn=(np.gradient(f,axis=0)*right).sum(1)/np.gradient(d)
    m=max(3,round(56./step)|1)
    win=np.hanning(m)
    bank=np.convolve(turn,win/win.sum(),mode='same')
    bank=.135*np.tanh(bank*48.)
    roll=np.arctan2(np.sum(right[[0,-1]]*ends[:,6:9],axis=1),
                    np.sum(flat[[0,-1]]*ends[:,6:9],axis=1))
    fade=smooth(0.,74.,np.minimum(d,d[-1]-d))
    bank=bank*fade+np.interp(q,[0.,1.],roll)*(1.-fade)
    surface=flat*np.cos(bank)[:,None]+right*np.sin(bank)[:,None]
    w=np.interp(q,arclength(old[:,:3])/arclength(old[:,:3])[-1],old[:,9])
    result=np.column_stack([p,f,surface,w])
    result[[0,-1]]=ends
    return result


def install(rb,design):
    name,i,a,b,knots=design
    row=rb.lines[i]
    old=np.asarray(row['stations'])
    assert not row.get('wall') and not row.get('air') and 0<=a<b<len(old)
    part=old[a:b+1]
    assert min(part[[0,-1],7])>.7
    p=part[0,:3]+np.asarray(knots)@frame(part[0],part[-1])
    arc=draw(part,p)
    rb.lines[i]['stations']=np.vstack((old[:a],arc,old[b+1:])).tolist()
    d=arclength(old[:,:3])
    start=d[a]
    end=start+arclength(arc[:,:3])[-1]
    # Later passes can reshape a different part of a winding approach.
    # Carry every previously measured interval on that road with the curve.
    def remap(s):
        if s<=start:return s
        if s>=d[b]:return s+end-d[b]
        return start+(s-start)*(end-start)/(d[b]-start)
    if i in rb.necks:
        rb.necks[i]=tuple(round(remap(s),2) for s in rb.necks[i])
    rb.visits=[(kind,j,remap(lo),remap(hi)) if j==i else (kind,j,lo,hi)
               for kind,j,lo,hi in rb.visits]
    rb.visits.append((name,i,start,end))


def apply(rb):
    rb.visits=[]
    for design in read().get(rb.route.key,()):install(rb,design)
