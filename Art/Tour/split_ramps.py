"""Short launch lanes cut into one side of a fork. Keep the two decks
coplanar until the new rail starts. A miss reaches a real catch apron.
"""
import numpy as np
from plan import smooth, norm, unit, interp, arclength, UP

# Outer road, wheel (*) or always open, flight length, landing change.
# These are authoring edge numbers, independent of cup order.
SITES = {
    'w04':[(11,False,144,12)], 'w05':[(5,True,166,8)], 'w06':[(12,True,143,-8)],
    'w08':[(7,True,127,11),(19,True,157,-9)],'w09':[(7,True,133,2)],
    'w10':[(5,True,146,11),(24,True,171,-6)],
    'u03':[(7,True,146,11)],'u04':[(8,True,149,-5)],'u05':[(10,True,158,10)],
    'u06':[(17,True,136,9)],'u09':[(5,True,138,-10)],'u10':[(8,True,134,3),(17,True,160,14)],
    'e03':[(5,True,144,10)],'e05':[(5,True,132,7)],'e06':[(14,True,133,2)],
    'e07':[(17,True,151,-7)],'e10':[(7,True,143,10)],
    's03':[(8,False,143,15)],'s04':[(6,True,156,-4)],'s05':[(5,True,143,4)],
    's07':[(3,True,156,12),(13,True,159,8)],'s09':[(17,True,162,4)],
    's10':[(29,True,143,0)],
    'j03':[(5,True,142,7)],'j04':[(11,True,161,-8)],'j06':[(15,False,129,3)],
    'j08':[(1,True,144,3)],'j09':[(20,True,140,4)],'j10':[(7,True,139,3),(19,True,166,14)],
    'o05':[(5,False,135,18)],'o06':[(6,True,147,10)],'o07':[(5,True,148,5)],
    'o08':[(7,True,153,-6)],'o09':[(22,True,150,-11)],
    'o10':[(12,True,136,11),(17,True,167,12)],
    'v03':[(7,True,146,7)],'v04':[(3,True,162,2)],'v05':[(15,True,137,0)],
    'v06':[(17,True,141,1)],'v10':[(5,True,132,7),(13,True,163,-6)],
    'c02':[(7,False,143,4)],'c05':[(16,True,138,10)],'c06':[(6,True,141,11)],
    'c08':[(1,True,160,18),(25,True,139,6)],'c09':[(17,True,142,12)],
    'c10':[(22,True,151,-12)]
}


# Spacing in metres between the two touchdown points. On a descending
# side road a short arc originally spent nearly two seconds in the air
# for under 80 road metres. Carry the flight farther down the catch deck.
APRONS = {
    'c08':{26:31}, 'e03':{6:28}, 'e07':{26:30}, 'e10':{8:31},
    'j08':{2:30,31:32}, 'o09':{23:28}, 'o10':{13:31},
    's07':{4:30,14:28,32:28}, 'u05':{24:31}, 'v10':{6:31},
    'w05':{6:30,23:32}, 'w08':{20:29}, 'w10':{6:28}
}

# Place the plate on the flat deck, before a crest can lift the tyres.
# A powered jump clears the plate and lands farther along the same road.
LANDING_PADS={'o09':(23,), 's07':(14,32), 'v10':(6,), 'e03':(6,),
              'w08':(20,), 'j08':(2,)}


def fit_aprons(rb):
    # The second ramp in a pair is built later than the initial fork.
    # Derive its nose from the final two poses to keep all seams exact.
    for lip,gap in APRONS.get(rb.route.key,{}).items():
        upper,lower,apron,deck=rb.halves[lip]
        p=np.asarray(rb.lines[upper]['stations'])
        run=norm((p[-1,:3]-p[0,:3])*[1,0,1.])
        drop=p[0,1]-p[-1,1]
        assert run>gap+72 and gap>=27.
        foot=p[-1].copy()
        foot[:3]-=gap*foot[3:6]
        rb.lines[lower]['stations']=[p[0].tolist(),foot.tolist()]
        rb.lines[apron]['stations']=[foot.tolist(),p[-1].tolist()]
        rb.lines[lower]['air']=-round(max(13.,(run-gap)*.157+drop*.14),2)


def stations(p,w,tangent,up,bank=None):
    f=unit(np.gradient(p,axis=0))
    f[[0,-1]]=tangent
    right=unit(np.cross(f,UP))
    deck=unit(np.cross(right,f))
    if bank is not None:
        deck=deck*np.cos(bank)[:,None]+right*np.sin(bank)[:,None]
    deck[[0,-1]]=up
    return np.column_stack((p,f,deck,w))


def convert(rb,event,outer,index,closed,run,delta):
    lead=rb.lines[index]
    cut=np.asarray(lead['stations'])
    old=arclength(cut[:,:3])
    start=cut[0,:3]
    front=unit(cut[0,3:6]*[1.,0.,1.])
    side=unit(np.cross(front,UP))*event.side
    width=cut[0,9]
    # The first 60-70 m are a Y. The outside edge of each lane hardly
    # moves until it is clear which side of the chequered nose we are on.
    approach=105+((rb.route.uid*5+index*3)%4)*5
    gap=43+rb.route.uid%3*4
    apex=10.4
    shoulder=5.75
    left=34.
    end=approach+run
    bend=interp(old,cut[:,:3],min(end+24.,old[-1]-78.))-start-front*left-side*shoulder
    yaw=np.clip(np.arctan2(bend@side,bend@front),-.11,.67)
    # Aim across the chord before the second fork. Extending the old
    # launch tangent here put its outside lane beyond the through road.
    yaw={('v03',8):-.51,('c08',2):.235}.get((rb.route.key,index),yaw)
    axis=front*np.cos(yaw)+side*np.sin(yaw)
    tip=start+left*front+side*shoulder+axis*(approach-left)
    coords=np.linspace(0.,approach,round(approach/3)+1)
    # Integrate a smooth heading change about the moving divider.
    u=np.minimum(coords/(left*2.),1.)
    offset=left*2.*u**3*(1.-u*.5)+np.maximum(0.,coords-2.*left)
    p=start+np.outer(coords,front)+np.outer(offset,axis-front)
    p+=np.outer(smooth(0.,65.,coords)*shoulder,side)
    p[:,1]+=apex*np.maximum(0.,1.-(approach-coords)/40.)**2
    w=width+(5.48-width)*smooth(0.,62.,coords)
    ramp=stations(p,w,[front,unit(axis+UP*(apex/20.))],[UP,unit(UP-axis*(apex/20.))])
    # Make the neighbouring ground route a separate road with its own
    # narrowing and a small passing bay beneath the raised deck.
    ground=np.asarray(rb.lines[outer]['stations'])
    d=arclength(ground[:,:3])
    target=start+np.outer(d,front)-np.outer(7.5*smooth(0.,64.,d),side)
    mix=1.-smooth(56.,174.,d)
    # Retain sharp departures which already offer sufficient clearance.
    move=np.maximum(0.,(ground[:,:3]-target)@side)
    ground[:,:3]-=np.outer(move*mix,side)
    ground[:,1]+=(start[1]-ground[:,1])*(1.-smooth(78.,182.,d))
    ground[:,9]+=(6.76-ground[:,9])*smooth(0.,62.,d)*(1.-smooth(104.,185.,d))
    # Keep a recognisable valley on the through road. An open ramp over
    # the inside of a bend should cut off the whole apex, not add a kink.
    arc={('v03',7):53.,('c08',1):-45.,('c10',22):46.}.get((rb.route.key,outer))
    if arc:
        across=unit(np.cross(ground[-1,:3]-start,UP))*event.side
        lobe=smooth(87.,d[-1]*.42,d)*smooth(d[-1]-94.,d[-1]*.50,d)
        ground[:,:3]-=np.outer(lobe*arc,across)
    f=unit(np.gradient(ground[:,:3],axis=0))
    ground[1:-1,3:6]=f[1:-1]
    normal=unit(np.cross(np.cross(f,ground[:,6:9]),f))
    ground[1:-1,6:9]=normal[1:-1]
    rb.lines[outer]['stations']=ground.tolist()

    # Each landing sits on the same axis. Do not bend the car in the air.
    lip=np.r_[tip+UP*apex,axis,UP,5.48]
    land=tip+UP*delta
    top=np.r_[land+axis*run,axis,UP,9.95]
    foot=np.r_[land+axis*(run-gap),axis,UP,9.95]
    # Blend back to the original shortcut only behind the landing apron.
    # Preserve the last 80 m when possible so both merges share one plane.
    step=old[-1]-end
    d=np.linspace(end,old[-1],1+round(step/4.5))
    st=interp(old,cut,d)
    aim=top[:3]+np.outer(d-end,axis)
    x=smooth(end+12.,min(end+192.,old[-1]-35.),d)
    tail=aim+(st[:,:3]-aim)*x[:,None]
    # When a branch originally climbed to a much higher bridge, take
    # more room to regain its height. Keep the approach to the join level.
    h=smooth(end+8.,min(end+264.,old[-1]-81.),d)
    if step<240. or rb.route.key=='c10':
        # Match the common exit plane well before the first shared rail.
        h=smooth(end+7.,old[-1]-79.,d)
        tail[:,1]=top[1]+(cut[-1,1]-top[1])*h
    else:
        tail[:,1]=top[1]+(st[:,1]-top[1])*h
    widths=9.95+(st[:,9]-9.95)*x
    camber=np.arctan2((np.cross(st[:,3:6],st[:,6:9]))[:,1],st[:,7])
    catch=stations(tail,widths,[axis,cut[-1,3:6]],[UP,cut[-1,6:9]],camber*x)
    takeoff,upper,lower=rb.node(),rb.node(),rb.node()
    join=lead['b']
    lead.update(b=takeoff,stations=ramp.tolist())
    high=rb.append(takeoff,upper,np.vstack((lip,top)),alt=True,air=round(max(20.,run*.168+(apex-delta)*.20),2))
    low=rb.append(takeoff,lower,np.vstack((lip,foot)),alt=True,air=-round(max(13.,(run-gap)*.157+(apex-delta)*.14),2))
    apron=rb.append(lower,upper,np.vstack((foot,top)),alt=True)
    deck=rb.append(upper,join,catch,alt=True)
    rb.incomplete.append(apron)
    rb.air_pairs.append((high,low))
    rb.special[index]='half'
    rb.special[deck]='catch'
    rb.halves[index]=[high,low,apron,deck]
    rb.alt[rb.alt.index([index])]=[index,high,deck]
    if closed and event.kind=='b':
        event.kind='B'
        rb.gated.append((index,event.side))
    assert event.kind==('B' if closed else 'b')
    rb.special[outer]=event.kind


def apply(rb):
    rb.halves={}
    for outer,closed,run,delta in SITES.get(rb.route.key,[]):
        e=next(e for e,j in rb.table if j==outer)
        assert e.kind in 'bB' and e.split!='mirror'
        convert(rb,e,outer,outer+1,closed,run,delta)
    rb.gated.sort(key=lambda l:l[0])
