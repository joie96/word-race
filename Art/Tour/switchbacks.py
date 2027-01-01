"""Tangent-matched compound bends on the World Tour control polygons.
All radii, approach lengths and passing distances are in metres.
"""
from dataclasses import dataclass
from math import sin,cos,tan,radians,atan2,pi
from pathlib import Path
import numpy as np
from plan import SCALE, unit, norm, arclength, soften, interp, smooth

@dataclass(frozen=True)
class Survey:
    bends: dict
    forks: list
    anchors: dict

def profile(bends,splits):
    turns={}
    anchors={}
    for rule in bends.split():
        if rule.startswith("@"):
            index,metre=map(int,rule[1:].split("/"))
            anchors[index]=metre
            continue
        i,form,r,gap=rule.split('/')
        turns[int(i)]=(form,int(r),int(gap))
    choices=[]
    for rule in splits.split():
        kind,size=rule.split('/')
        span,_,mark=size.partition('@')
        choices.append((kind,int(span),int(mark) if mark else None))
    return Survey(turns,choices,anchors)

def read():
    book={}
    for row in Path(__file__).with_name('switchbacks.txt').read_text('utf-8-sig').splitlines():
        if not row.strip() or row.lstrip().startswith('#'):continue
        key,bends,choices=row.split('|')
        assert key not in book
        book[key]=profile(bends,choices)
    return book

# Signed heading after each arc relative to the incoming straight.
# Reversing a sequence also reverses its entry and exit radii.
def program(form,theta,r,gap):
    if form=='sweep':return [(theta,r,0)]
    rev=form.endswith('-')
    if rev:form=form[:-1]
    if form=='elbow':steps=[(radians(142),r,gap),(theta,1.30*r,0)]
    elif form=='blade':steps=[(radians(164),r,gap),(theta,.94*r,0)]
    elif form=='return':steps=[(pi,r,gap),(theta,1.18*r,0)]
    elif form=='hook':steps=[(radians(195),r,gap),(theta,.90*r,0)]
    elif form=='switch':steps=[(pi,r,gap),(0,r*.95,round(gap*.54)),(theta,r*1.12,0)]
    elif form=='dogleg':steps=[(radians(97),r,gap),(radians(-34),r,27),(theta,r*1.2,0)]
    elif form=='snake':steps=[(radians(121),r*.94,gap),(radians(-47),r*1.1,47),(theta,r,0)]
    elif form=='screw':steps=[(theta+2*pi,r,0)]
    else:raise ValueError(form)
    if rev:
        a=[(0,0,0)]+steps
        steps=[(theta-a[i-1][0],a[i][1],a[i-1][2]) for i in range(len(steps),0,-1)]
    return steps

def bend(theta,form,r,gap):
    # Solve both tangent offsets, including a negative offset where the
    # inside of a hairpin extends beyond the control polygon.
    if abs(theta)<.015 and form=='sweep':
        return (0.,0.,np.zeros((1,2)),0.)
    assert abs(theta)>.015
    x=y=angle=length=0.
    points=[]
    for stop,radius,d in program(form,abs(theta),r,gap):
        rad=radius if stop>angle else -radius
        arc=abs(stop-angle)*radius
        phase=np.linspace(angle,stop,max(3,int(arc*.5)+1))
        px=x+rad*(np.sin(phase)-sin(angle))
        py=y-rad*(np.cos(phase)-cos(angle))
        points.append(np.column_stack((px,py)))
        x=px[-1]+d*cos(stop)
        y=py[-1]+d*sin(stop)
        length+=arc+d
        angle=stop
    b=y/sin(abs(theta))
    a=x-b*cos(theta)
    pts=np.vstack(points)
    pts[:,0]-=a
    if theta<0:pts[:,1]*=-1
    return (a,b,pts,length-a-b)

def trace(r):
    # One shared station map for item placement, launch strips, tunnels,
    # bank, cinematics and the actual racing surface.
    v=np.asarray(r.vertices,float)
    plan=v[:,[0,2]]
    count=len(plan)
    segments=np.roll(plan,-1,axis=0)-plan
    edges=norm(segments)
    direction=unit(segments)
    forward=np.roll(direction,1,axis=0)
    left=forward[:,::-1]*[-1.,1.]
    theta=np.arctan2((left*direction).sum(1),(forward*direction).sum(1))
    suite=r.survey.bends
    shapes=[]
    for i,angle in enumerate(theta):
        default=132-5*r.number+23*cos(i*2.7+r.uid*1.4)
        if abs(angle)>radians(68):default*=.78
        if abs(angle)<radians(33):default*=1.33
        shapes.append(bend(angle,*suite.get(i,('sweep',default,0))))
    for _ in range(6):
        scale=(r.size-sum(t[3] for t in shapes))/edges.sum()
        clear=edges*scale-np.array([t[1] for t in shapes])-np.roll([t[0] for t in shapes],-1)
        if min(clear)>-1e-4:break
        i=int(np.argmin(clear))
        choices=[j for j in (i,(i+1)%count) if j not in suite and abs(theta[j])>.015]
        assert choices,(r.key,'room',i)
        for j in choices:
            a=shapes[j][0]
            rad=(a+clear[i]/len(choices)-2)/tan(abs(theta[j])*.5)
            assert rad>=37,(r.key,'shrink',j)
            shapes[j]=bend(theta[j],'sweep',rad,0)
    assert min(clear)>=-.01
    nodes=[]
    arcs=[]
    total=0.
    for i,(a,b,points,_) in enumerate(shapes):
        q=points@np.stack((forward[i],left[i]))+plan[i]*scale
        nodes.append(q)
        dist=arclength(q)[-1]
        arcs.append((total,dist))
        total+=dist+max(0.,clear[i])
    loop=np.vstack((*nodes,nodes[0][0]))
    arc=arclength(loop)
    assert abs(arc[-1]-r.size)<1.5
    scale=r.size/arc[-1]
    steps=np.arange(r.size)
    xy=interp(arc*scale,loop,steps)
    xy=soften(xy,12)
    at=np.array([start+span*.5 for start,span in arcs])*scale
    heights=v[:,1]*SCALE[r.style]
    y=np.interp(steps,at,heights,period=r.size)
    y=soften(y,106)
    for i,(form,radius,amount) in suite.items():
        first,span=arcs[i]
        # Spiral tracks pass over their own entries. Linear pitch across
        # the coil, with a much longer eased descent on either approach.
        if form=='screw':
            mid=at[i]
            turn=2*pi*radius
            d=(steps-mid+r.size/2)%r.size-r.size/2
            start=span*.5
            old=y[int(mid)]
            extra=np.clip(d,-start-20,start+20)*amount/turn
            y+=(old+extra-y)*smooth(start+520,start+16,abs(d))
        elif form.startswith(('blade','return','hook','switch','snake')):
            bank=1 if (i+r.uid)%2 else -1
            d=(steps-at[i]+r.size/2)%r.size-r.size/2
            y+=bank*(9+.8*r.number)*smooth(span*.59+58,0.,abs(d))
    y=soften(y,24)
    p=np.column_stack((xy[:,0],y,xy[:,1]))
    p=np.vstack((p,p[0]))
    d=arclength(p)
    return interp(d,p,np.linspace(0,d[-1],r.size+1))
