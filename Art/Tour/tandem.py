"""Two consecutive, independently drivable half ramps.

A Y can be ridden on the ground, over the side lane with a short landing
or over the same lane with the long landing. Each pair joins on a flat
stretch before the driver must choose again. Three pairs have a second,
independent wheel on that connecting straight. Both lanes can reach it.
"""
import numpy as np
from plan import UP, Event, arclength, norm, smooth, unit
from split_ramps import stations


def axis_pose(p,v,w):
    return np.r_[p,v,UP,w]


def cubic(a,b,u,v,t):
    length=norm(b-a)
    q=t[:,None]
    return a+(b-a)*q*q*(3.-2.*q)+length*q*(1.-q)*((1.-q)*u-q*v)


def parts(a,b,side,run,rise,swing,dip,yaw):
    """Survey both drivable branches. Positive swing is away from the ramp."""
    start,end=a[:3],b[:3]
    front=unit(a[3:6]*[1.,0.,1.])
    last=unit(b[3:6]*[1.,0.,1.])
    across=side*np.cross(front,UP)
    out=side*np.cross(last,UP)
    length=norm((end-start)*[1.,0.,1.])
    chord=unit((end-start)*[1.,0.,1.])
    normal=side*np.cross(chord,UP)
    approach=105.
    gap=43.
    high=10.4
    line=front*np.cos(yaw)+across*np.sin(yaw)
    tip=start+front*34.+across*5.75+line*(approach-34.)
    far=tip+UP*rise+line*run
    near=far-line*gap
    lip=axis_pose(tip+UP*high,line,5.48)
    top=axis_pose(far,line,9.95)
    knee=axis_pose(near,line,9.95)
    x=np.linspace(0.,approach,36)
    blend=np.minimum(x/68.,1.)
    along=68.*blend**3*(1.-.5*blend)+np.maximum(x-68.,0.)
    p=start+np.outer(x,front)+np.outer(along,line-front)
    p+=np.outer(smooth(0.,65.,x)*5.75,across)
    p[:,1]+=high*np.maximum(0.,1.-(approach-x)/40.)**2
    ramp=stations(p,a[9]+(5.48-a[9])*smooth(0.,62.,x),[front,unit(line+UP*(high/20.))],[UP,unit(UP-line*(high/20.))])

    # The first portion behind each touchdown is flat. Blend the grade out
    # *before* converging onto the other deck, even on a steep descent.
    tail=norm(end-far)
    x=np.linspace(0.,tail,2+round(tail/3.6))
    t=x/tail
    p=cubic(far,end,line,last,t)
    p+=np.outer(8.*smooth(0.,76.,tail-x)*smooth(0.,.77,t),out)
    p[:,1]=far[1]+(end[1]-far[1])*smooth(10.,tail-47.,x)
    catch=stations(p,9.95+(b[9]-9.95)*smooth(.18,.95,t),[line,b[3:6]],[UP,b[6:9]])

    # An offset mid-section leaves room to pass on the outside lane.
    x=np.linspace(0.,length,2+round(length/3.6))
    t=x/length
    p=cubic(start,end,front,last,t)
    p-=np.outer(8.*smooth(0.,64.,x)*smooth(.66,.09,t),across)
    p-=np.outer(9.*smooth(0.,74.,length-x)*smooth(.36,.90,t),out)
    arc=smooth(39.,length*.50,x)*smooth(38.,length*.50,length-x)
    p-=np.outer(arc*swing,normal)
    p[:,1]=start[1]+(end[1]-start[1])*smooth(71.,length-68.,x)-dip*arc
    w=a[9]+(b[9]-a[9])*smooth(0.,1.,t)
    w+=(6.78-w)*smooth(0.,65.,x)*smooth(169.,91.,x)
    ground=stations(p,w,[a[3:6],b[3:6]],[a[6:9],b[6:9]])
    return ground,ramp,np.array([lip,top]),np.array([lip,knee]),np.array([knee,top]),catch


def middle(a,b,u,z,h,turn,flat):
    along=unit((b[:3]-a[:3])*[1.,0.,1.])
    right=np.cross(along,UP)
    v=along*np.cos(turn)+right*np.sin(turn)
    mid=(1.-u)*a[:3]+u*b[:3]+right*z+UP*h
    w=.5*(a[9]+b[9])
    return np.array([axis_pose(mid+v*x,v,w) for x in np.linspace(-flat*.5,flat*.5,2+round(flat/5.))])


SECOND_WHEELS={'w05','c09','v10'}


def include(rb,phase,args,begin,end,order,entry,alt,connectors):
    """Add the independent fork. Keep all previously published road IDs."""
    apex,foot,deck=[rb.node() for _ in range(3)]
    run,rise=args[1:3]
    outer=rb.append(begin,end,phase[0],alt=True)
    lane=rb.append(begin,apex,phase[1],alt=True)
    high=rb.append(apex,deck,phase[2],air=round(max(20.,run*.168+(10.4-rise)*.20),2),alt=True)
    low=rb.append(apex,foot,phase[3],air=-round(max(13.,(run-43.)*.157+(10.4-rise)*.14),2),alt=True)
    apron=rb.append(foot,deck,phase[4],alt=True)
    tail=rb.append(deck,end,phase[5],alt=True)
    before,after=connectors
    rb.main[order:order]=[*before,outer,*after]
    control='B' if rb.route.key in SECOND_WHEELS else 'b'
    if control=='B':rb.gated.append((lane,args[0]))
    rb.table.insert(entry,(Event(control,0,0,0,args[0],len(rb.table)),outer))
    rb.alt.insert(alt,[lane,high,tail])
    rb.halves[lane]=[high,low,apron,tail]
    rb.air_pairs.append((high,low))
    rb.incomplete.append(apron)
    rb.special.update({outer:control,lane:'half',tail:'catch'})


def install(rb,i,junction,first,second):
    ground=rb.lines[i]
    start,end=np.asarray(ground['stations'])[[0,-1]]
    stem=middle(start,end,*junction)
    phase1=parts(start,stem[0],*first)
    phase2=parts(stem[-1],end,*second)
    merge,split=rb.node(),rb.node()
    exit_node=ground['b']
    flat=rb.append(merge,split,stem,alt=True)
    for index,data in zip((i,i+1,*rb.halves[i+1]),phase1,strict=True):
        rb.lines[index]['stations']=data.tolist()
    high,low,_,tail=rb.halves[i+1]
    rb.lines[i]['b']=rb.lines[tail]['b']=merge
    run,rise=first[1:3]
    rb.lines[high]['air']=round(max(20.,run*.168+(10.4-rise)*.20),2)
    rb.lines[low]['air']=-round(max(13.,(run-43.)*.157+(10.4-rise)*.14),2)
    entry=next(k for k,(_,road) in enumerate(rb.table) if road==i)
    assert rb.table[entry][0].side==first[0]
    alt=next(k for k,row in enumerate(rb.alt) if row[0]==i+1)
    include(rb,phase2,second,split,exit_node,rb.main.index(i)+1,entry+1,alt+1,([flat],[]))


def aurora(rb):
    # The ice lies on the long landing of the existing fork. Keep it
    # completely intact and build the second approach high above the city.
    from interlace import frame, draw
    road=rb.lines[16]
    old=np.asarray(road['stations'])
    basis=frame(old[0],old[-1])
    origin=old[0,:3]
    def pose(p,yaw):
        return axis_pose(origin+np.asarray(p)@basis,np.array([np.cos(yaw),np.sin(yaw),0.])@basis,old[-1,9])
    k=116
    a=pose([161.,472.,99.],-.64)
    b=pose([330.,88.,68.],-1.08)
    args=(-1,137,-22,50,2,.62)
    cap=origin+np.array([[111.,129.,112.],[108.,229.,125.],[28.,324.,128.],
                         [21.,412.,121.],[91.,474.,111.]])@basis
    neck=draw(np.stack([old[k],a]),cap)
    ribbon=np.vstack([old[:k],neck])
    through=draw(np.stack([b,old[-1]]),np.empty((0,3)))
    stages=parts(a,b,*args)
    fork,merge=rb.node(),rb.node()
    approach=rb.append(merge,road['b'],through,alt=True)
    road.update(stations=ribbon.tolist(),b=fork)
    entry=next(k for k,(_,i) in enumerate(rb.table) if i==17)
    alt=next(k for k,row in enumerate(rb.alt) if row[0]==18)
    include(rb,stages,args,fork,merge,rb.main.index(17),entry,alt,([],[approach]))


# First fork, centre of the connecting straight (fraction, offset, rise,
# yaw and length), then side, flight, climb, outside bow, dip, and nose
# angle for each of the two decisions. Distances in m, angles in radians.
PAIRS={
    'w05':(5,(0.505,-137,1,-0.149,121),(1,138,8,80,9,-0.035),(1,122,0,71,4,0.62)),
    'w08':(19,(0.485,199,-7,-0.001,92),(-1,130,-13,63,17,0.138),(-1,128,-8,45,6,0.516)),
    'u05':(10,(0.5,-61,13,-0.051,88),(-1,123,24,84,-2,0.568),(1,123,16,61,3,0.33)),
    's07':(3,(0.513,-42,10,0.222,131),(1,137,-10,69,-4,0.341),(-1,131,-14,64,-11,0.038)),
    'j08':(1,(0.505,-179,9,-0.088,95),(1,132,24,51,22,0.41),(1,123,16,69,11,0.62)),
    'j10':(19,(0.477,195,-15,0.101,129),(-1,137,-22,84,-1,0.029),(-1,142,-8,83,13,0.576)),
    'o07':(5,(0.463,-203,1,-0.156,91),(1,122,24,50,-4,0.229),(1,134,24,64,21,0.62)),
    'v10':(13,(0.474,-208,-11,-0.296,136),(1,122,-22,80,12,0.62),(1,122,-15,68,-23,0.62)),
    'c09':(17,(0.542,-203,12,0.046,96),(1,116,24,79,-21,0.011),(1,119,21,66,1,0.616)),
}


def apply(rb):
    site=PAIRS.get(rb.route.key)
    if site:install(rb,*site)
    if rb.route.key=='e07':aurora(rb)
    # Keep both new landing aprons wide. The original pinch point
    # moves onto the outside bend of the second split.
    from causeways import narrow
    narrow(rb,{'j10':[(42,186,329,6.83)],
               'o07':[(27,178,269,6.85)],
               'v10':[(45,176,302,6.71)]}.get(rb.route.key,()))
