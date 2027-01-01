"""Vertical track with a transported deck frame.

A turn on a cliff is a real steering corner. The road normal stays pointed
out of the rock, so a car that does not steer runs against the outer rail.
Up/down shafts instead turn only in pitch. No autopilot or camera trigger.
"""
import numpy as np
from plan import UP, arclength, norm, unit, smooth

# Road, first and last survey control, straight wall metres *after*
# the entry quarter and before the hairpin, radius of both transitions.
RETURNS={
    'w05':[(16,19,46,74,45)],
    'w08':[(6,50,83,-79,42)],
    'w10':[(7,39,66,111,41)],
    'u03':[(4,19,42,93,42)],
    'u04':[(12,15,51,-99,43)],
    'u06':[(19,43,68,132,46)],
    'u10':[(16,53,84,84,42)],
    'e03':[(4,67,87,68,42)],
    'e04':[(3,22,62,107,44),(7,41,73,93,42)],
    'e07':[(2,126,155,106,45)],
    'e10':[(26,24,39,123,40)],
    's05':[(17,83,110,76,43)],
    's07':[(15,39,70,95,47)],
    's10':[(7,63,89,82,42)],
    'j03':[(4,22,56,64,43)],
    'j06':[(10,21,44,104,41)],
    'j08':[(3,39,70,76,42),(13,23,46,113,40)],
    'j10':[(9,48,70,95,44)],
    'o05':[(12,113,143,85,41)],
    'o07':[(19,29,54,-118,44)],
    'o10':[(16,36,66,79,43)],
    'v05':[(14,68,84,88,44)],
    'v06':[(10,110,142,95,42)],
    'v10':[(7,41,71,134,41)],
    'c06':[(23,51,82,106,45)],
    'c09':[(6,44,72,95,41),(23,29,43,119,40)],
    'c10':[(30,58,83,120,43)],
}

SHAFTS={
    'w09':[(15,13,49,-98,38)],
    'u05':[(0,29,61,-85,34)],
    'u10':[(20,13,50,-117,40)],
    'e07':[(1,13,57,79,44)],
    's09':[(15,13,55,72,43)],
    'j10':[(22,13,54,76,41)],
    'o07':[(8,13,49,-72,40)],
    'o09':[(11,14,54,116,41)],
    'o10':[(5,13,51,-100,41)],
    'c09':[(5,15,51,106,38)],
}

# One radius at the top, in metres. Only the matching steering turns get
# parallel, closer legs. The longer returns and straight shafts stay put.
# Select a single turn of each multi-turn sequence to vary the rhythm.
COMPACT={
    'e04':(7,26.), 'v05':(14,25.), 'e10':(26,22.5),
    'o07':(19,24.), 's10':(7,23.), 'j08':(13,23.5),
    'c09':(23,21.5), 'c10':(30,22.), 'w10':(7,24.),
    'e03':(4,24.5), 'j10':(9,22.), 'o10':(16,21.5)
}

# Lengthen selected rolls into a sustained inverted road over a landmark.
# Limits are measured in metres on the camera side of the loop.
CEILINGS={
    'u09':(15,16,596.), 'v10':(20,21,172.), 'o08':(1,2,114.),
    'o06':(15,16,428.),'c07':(5,6,317.)
}
FLAT={'v07':12,'c09':24,'o09':20,'c10':29}


def linear(start,end,up):
    forward=unit(end-start)
    t=np.linspace(0.,1.,int(np.ceil(norm(end-start)/5.))+1)
    return np.column_stack((start+np.outer(t,end-start),np.tile(np.r_[forward,up],(len(t),1))))


def arc(start,front,axis,r,span,normal=None):
    """Angle measured from the incoming tangent, in its own local frame."""
    angles=np.linspace(0.,span,int(np.ceil(r*span/3.5))+1)
    sine,cosine=np.sin(angles),np.cos(angles)
    p=start+np.outer(sine*r,front)+np.outer((1.-cosine)*r,axis)
    f=np.outer(cosine,front)+np.outer(sine,axis)
    if normal is None:
        up=np.outer(cosine,axis)-np.outer(sine,front)
        if abs(axis[1])>.98:up*=axis[1]
        elif abs(front[1])>.98:up*=-front[1]
    else:up=np.tile(normal,(len(p),1))
    return np.column_stack((p,f,up))


def vertical(st,a,b,rise,radius,reverse):
    old=st.copy()
    d=arclength(st[:,:3])
    start=st[a,:3].copy()
    end=st[b,:3].copy()
    level=unit(end*[1,0,1]-start*[1,0,1])
    half=norm((end-start)*[1.,0.,1.])*.5
    sign=np.sign(rise)
    direction=UP*sign
    along=level
    if reverse:
        assert 32.<half<102.
        along=unit(np.cross(level,UP))
        if along@st[a,3:6]<0:along*=-1
    else:assert half*2.>=radius*4.+12.,(a,b,half,radius)
    back=-along if reverse else along
    # Flatten the two transition seams while retaining any pre-existing
    # slope or camber outside the blend interval.
    for i,axis,side in [(a,along,-1.),(b,back,1.)]:
        dist=(d-d[i])*side
        window=min(100.,(d[i] if side<0 else d[-1]-d[i])-5.)
        assert window>=62.
        ids=np.where((dist>=0.)&(dist<window))[0]
        u=smooth(window,6.,dist[ids])
        target=old[i,:3]+np.outer(dist[ids]*side,axis)
        st[ids,:3]+=(target-old[ids,:3])*u[:,None]
        st[ids,6:9]=unit(old[ids,6:9]*(1.-u[:,None])+np.outer(u,UP))
        st[ids,3:6]=unit(np.gradient(st[:,:3],axis=0)[ids])
        st[i,3:6]=axis
    wing=arc(start,along,direction,radius,np.pi*.5)
    foot=arc(end,-back,direction,radius,np.pi*.5)
    h=max(start[1]*sign,end[1]*sign)+radius+abs(rise)
    tip=wing[-1,:3].copy()
    tip[1]=sign*h
    base=foot[-1,:3].copy()
    base[1]=sign*h
    climb=linear(wing[-1,:3],tip,-sign*along)
    drop=linear(base,foot[-1,:3],sign*back)
    back_arc=foot[::-1].copy()
    back_arc[:,3:6]*=-1.
    if reverse:
        top=arc(tip,direction,level,half,np.pi,-sign*along)
        pieces=[wing,climb,top,drop,back_arc]
    else:
        crown=arc(tip,direction,along,radius,np.pi*.5)
        lip=arc(base,direction,-along,radius,np.pi*.5)[::-1].copy()
        lip[:,3:6]*=-1.
        crossing=linear(crown[-1,:3],lip[0,:3],UP)
        pieces=[wing,climb,crown,crossing,lip,drop,back_arc]
    for x,y in zip(pieces,pieces[1:]):assert norm(x[-1]-y[0])<.001,(x[-1],y[0])
    new=np.vstack([part[:-1] for part in pieces]+[back_arc[-1:]])
    road=arclength(new[:,:3])
    width=st[a,9]+(st[b,9]-st[a,9])*smooth(0.,road[-1],road)
    if reverse:
        # Keep some passing room and a consistent radius at the apex.
        width=np.minimum(width,10.5+.05*abs(road-road[-1]*.5))
    return np.vstack((st[:a],np.column_stack((new,width)),st[b+1:])),(start,end)


def apply(rb):
    rb.steep={}
    rb.ceilings={}
    key=rb.route.key
    # Keep the formerly occupied footprint in the longitudinal plan.
    # Only the true full-turn sectors retain the screw icon in the guide.
    for event,i in rb.table:
        if event.kind!='q':continue
        tag=None
        if any(s[0]==i for s in SHAFTS.get(key,())):tag='z'
        if key in CEILINGS and CEILINGS[key][0]==i:tag='i'
        if FLAT.get(key)==i:tag='n'
        if not tag:continue
        event.kind=tag
        rb.special[i]=tag
        points=np.array(rb.lines[i]['stations'])
        # Undo only the former roll. Keep the underlying bank at both
        # joins, including the first cross-section of a continuing ceiling.
        ix=np.rint(np.linspace(0,event.b-event.at,len(points))).astype(int)
        bank=rb.bank[ix+event.at]
        u=ix/(event.b-event.at)
        bank=bank-event.side*2*np.pi*(u-.7*np.sin(u*2*np.pi)/(2*np.pi))
        forward=points[:,3:6]
        right=unit(np.cross(forward,UP))
        points[:,6:9]=np.cross(right,forward)*np.cos(bank[:,None])+right*np.sin(bank[:,None])
        rb.lines[i]['stations']=points.tolist()
    if key in CEILINGS:
        first,last,exit_at=CEILINGS[key]
        assert last==first+1
        d0=0.
        for i in [first,last]:
            p=np.array(rb.lines[i]['stations'])
            m=arclength(p[:,:3])
            if i==first:d0=m[-1]
            assert i!=last or exit_at<m[-1]-20.,(key,m[-1])
            duration=min(212.,(d0+exit_at)*.34)
            d=m if i==first else m+d0
            angle=np.pi*(smooth(0.,duration,d)+smooth(d0+exit_at-duration,d0+exit_at,d))
            right=np.cross(p[:,3:6],p[:,6:9])
            p[:,6:9]=p[:,6:9]*np.cos(angle[:,None])+right*np.sin(angle[:,None])
            rb.lines[i]['stations']=p.tolist()
        rb.ceilings[first]=last
    for book,reverse in [(RETURNS,True),(SHAFTS,False)]:
        for i,a,b,rise,radius in book.get(rb.route.key,[]):
            assert i in rb.main and i not in rb.steep and i not in rb.loops
            e=rb.lines[i]
            assert not e.get('wall') and not e.get('air')
            st,feet=vertical(np.array(e['stations']),a,b,rise,radius,reverse)
            e['stations']=st.tolist()
            tag=('cliff' if rise>0 else 'well') if reverse else ('lift' if rise>0 else 'dive')
            rb.steep[i]=(tag,feet)


def tighten(rb):
    """Draw the hairpin between the surveyed entry and exit quarter arcs.

    The centre and altitude of the crest stay fixed. Move BOTH legs towards
    the centre in the approach and after the exit. This preserves a long
    vertical climb and doesn't funnel the car sideways while it is turning.
    Apply after the steering study so each bend retains its own anchors.
    """
    from bends import transport
    if rb.route.key not in COMPACT:return
    i,r=COMPACT[rb.route.key]
    kind,feet=rb.steep[i]
    assert kind in ('cliff','well')
    p=np.asarray(rb.lines[i]['stations'])
    old=arclength(p[:,:3])
    a,b=[norm(p[:,:3]-t).argmin() for t in feet]
    assert norm(p[[a,b],:3]-feet).max()<.01
    sign=1 if kind=='cliff' else -1
    direction=sign*UP
    upright=p[a:b,4]*sign
    foot,entry=a+np.flatnonzero(upright>.999999)[[0,-1]]
    out,base=a+np.flatnonzero(upright<-.999999)[[0,-1]]
    span=p[out,:3]-p[entry,:3]
    level=unit(span)
    assert abs(level[1])<.001 and foot<entry<out<base
    extra=norm(span)*.5-r
    assert extra>0
    q=p.copy()
    for k,sense in ((a,1.),(b,-1.)):
        run=min(174.,(old[k] if k==a else old[-1]-old[k])-27.)
        assert run>=96.
        select=np.arange(k+1) if k==a else np.arange(k,len(p))
        f=np.maximum(0.,1.-abs(old[select]-old[k])/run)
        q[select,:3]+=np.outer(f**3*(10.-15.*f+6.*f**2)*extra*sense,level)
        inner=select[1:-1]
        before=unit(np.gradient(p[select,:3],axis=0))[1:-1]
        after=unit(np.gradient(q[select,:3],axis=0))[1:-1]
        for field in (3,6):
            q[inner,field:field+3]=transport(p[inner,field:field+3],before,after)
    q[a+1:foot+1,:3]+=level*extra
    q[base:b,:3]-=level*extra
    tip=p[entry,:3]+(level+direction)*extra
    top=arc(tip,direction,level,r,np.pi,p[entry,6:9])
    climb=linear(q[foot,:3],tip,p[foot,6:9])
    drop=linear(top[-1,:3],q[base,:3],p[base,6:9])
    crown=np.vstack((climb[:-1],top[:-1],drop))
    d=arclength(crown[:,:3])
    width=q[foot,9]+(q[base,9]-q[foot,9])*smooth(0.,d[-1],d)
    width=np.minimum(width,9.85+.023*abs(d-d[len(climb)-1]-np.pi*r*.5))
    result=np.vstack((q[:foot],np.column_stack((crown,width)),q[base+1:]))
    rb.lines[i]['stations']=result.tolist()
    rb.steep[i]=(kind,q[[a,b],:3].copy())
    metric=arclength(result[:,:3])
    new_end=foot+len(crown)-1
    source=np.r_[old[:foot+1],old[entry],old[out],old[base:]]
    target=np.r_[metric[:foot+1],metric[foot+len(climb)-1],
                 metric[new_end-len(drop)+1],metric[new_end:]]
    def remap(s):return float(np.interp(s,source,target))
    if i in rb.necks:rb.necks[i]=tuple(round(remap(m),2) for m in rb.necks[i])
    rb.visits=[(name,j,remap(s),remap(z)) if i==j else (name,j,s,z) for name,j,s,z in rb.visits]


def measure(rb,g):
    for i,(tag,feet) in rb.steep.items():
        road=g.links[i]
        a,b=[int(norm(road.xyz-p).argmin()) for p in feet]
        assert a>30 and b<road.count-30 and i not in rb.tricks
        assert np.all(norm(road.xyz[[a,b]]-feet)<1.5)
        rb.tricks[i]=(tag,road.metric[a],road.metric[b])
