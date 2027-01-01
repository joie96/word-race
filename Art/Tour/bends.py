"""Centreline controls in local metres before the final equal-distance resampling.
The controls move the road, not the driver. End poses on forks, take-off axes
and the ballistic landing decks remain those of the original site survey.
"""
from functools import lru_cache
import numpy as np
from plan import HERE, norm, unit, smooth, arclength


@lru_cache(maxsize=1)
def read():
    result={}
    for line in (HERE/'bends.txt').read_text(encoding="utf-8-sig").splitlines():
        if not line.strip() or line.startswith("#"):continue
        code,controls=line.split('|')
        assert code not in result
        entries=result[code]={}
        for item in controls.split():
            road,a,b,style,amplitude=item.split('/')
            entries.setdefault(int(road),[]).append((float(a),float(b),style,float(amplitude)))
    return result


def outline(style,t):
    # Different entry and exit radii. Power >=3 gives a continuous match
    # in curvature as well as heading and height to the preceding lane.
    rev=style.endswith('-')
    style=style.rstrip('-')
    t=np.clip(1.-t if rev else t,0.,1.)
    def bulge(t,a,b):
        x=a/(a+b)
        return (t/x)**a*((1.-t)/(1.-x))**b
    if style=='shelf':return bulge(t,3,3)
    if style=='apex':return bulge(t,3,4.7)
    if style=='bow':return bulge(t,3.8,3.1)
    if style=='offset':return bulge(t,3,3)*(1.-2*t)*4.2
    if style=='snake':return bulge(t,3.2,3)*(1.-t*1.86)*3.54
    if style=='hook':return bulge(t,3,3.8)*(1.-t*1.54)*2.02
    raise ValueError(style)


def transport(axes,before,after):
    # Shortest rotation between the two tangents also works for an upside
    # down lane. No world-up frame choice or discontinuity on the roll.
    v=np.cross(before,after)
    turn=np.cross(v,axes)
    c=np.sum(before*after,axis=1,keepdims=True)
    return unit(axes+turn+np.cross(v,turn)/(1.+c))


def redraw(st,controls):
    old=st[:,:3]
    d=arclength(old)
    moved=old.copy()
    for a,b,shape,reach in controls:
        assert 0<=a<b<=d[-1]+.05,(a,b,d[-1])
        x=(d-a)/(b-a)
        ids=(x>0.)&(x<1.)
        assert np.count_nonzero(ids)>=9
        # A fixed transverse axis avoids a sharper radius when a small
        # curvature variation already exists on the outside of the bend.
        axis=unit(np.cross(st[ids,3:6],st[ids,6:9]).mean(axis=0))
        moved[ids]+=np.outer(outline(shape,x[ids])*reach,axis)
    before=unit(np.gradient(old,axis=0))
    after=unit(np.gradient(moved,axis=0))
    out=st.copy()
    out[:,:3]=moved
    out[:,3:6]=transport(st[:,3:6],before,after)
    out[:,6:9]=transport(st[:,6:9],before,after)
    # Preserve the endpoint frames bit for bit so either side of a join
    # can be edited independently.
    out[[0,-1]]=st[[0,-1]]
    return out


def align_ceiling(top,lower,below,new):
    """Keep the two decks in sight through the roof-to-roof passage.

    Both paths were originally surveyed at identical chainages. Their
    lateral axes point in opposite directions during the half roll, so
    share world-space motion, not signed handle lengths. Leave a small
    relative sweep so an oncoming roof does not stay exactly overhead.
    """
    assert len(top)==len(lower)
    m=arclength(top[:,:3])
    t=np.clip((np.minimum(m,m[-1]-m)-105.)/170.,0.,1.)
    fade=.86*t**3*(10.-15.*t+6.*t**2)
    shift=(below[:,:3]-lower[:,:3])-(new[:,:3]-top[:,:3])
    shift[:,1]=0.
    before=unit(np.gradient(new[:,:3],axis=0))
    new[:,:3]+=shift*fade[:,None]
    after=unit(np.gradient(new[:,:3],axis=0))
    for offset in (3,6):
        axes=new[:,offset:offset+3]
        axes[:]=transport(axes,before,after)


def apply(rb):
    sheet=read().get(rb.route.key,{})
    ceilings={k for event,k in rb.table if getattr(event,'split','')=='mirror'}
    for i in sorted(sheet):
        line=rb.lines[i]
        assert not line.get("air")
        st=np.asarray(line['stations'],float)
        new=redraw(st,sheet[i])
        if i in ceilings:
            low=np.asarray(rb.lines[i+1]['stations'],float)
            align_ceiling(st,low,redraw(low,sheet.get(i+1,())),new)
        line['stations']=new.tolist()
        # The crossing labels follow their actual material, not the old
        # section length. Control points for vertical stunts stay fixed.
        source=arclength(st[:,:3])
        target=arclength(new[:,:3])
        if i in rb.necks:
            rb.necks[i]=tuple(round(float(x),2) for x in np.interp(rb.necks[i],source,target))
        for k,(label,j,a,b) in enumerate(rb.visits):
            if i==j:
                u,v=np.interp([a,b],source,target)
                rb.visits[k]=(label,i,float(u),float(v))
