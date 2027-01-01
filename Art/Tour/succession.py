"""Short links between successive decisions. All distances in survey metres.

A second take-off on a half-fork belongs to the through lane, with its own
axis and landing surface. The two trajectories of each lip meet on a straight
receiving road. The car's actual thrust still decides where it touches down.
"""
import numpy as np
from plan import arclength, norm, unit, smooth, UP
from junctions import nearest

# Sector, landing s (negative from its last joint), distance in the survey
# between take-off and landing, near/far spacing, approach and release.
# Optional alignment in degrees and metres, then gradient at the ramp foot.
LEAPS={
    'w05':[(4,-128,137,43,161,98)],
    'w08':[(4,248,106,32,130,148)],
    'w09':[(7, 329, 120, 36, 180, 138, -1, 3, -15)],
    'w10':[(4,266,135,41,108,149)],
    'u09':[(5,554,155,44,174,190)],
    'e06':[(14, 351, 112, 35, 150, 117, 18, -3, -4)],
    'e07':[(16, -145, 124, 40, 219, 119, -19, -13, -22)],
    'e10':[(0,-110,134,41,148,68,10,2,0)],
    's04':[(5, -139, 126, 37, 170, 127, 23, -2, 2)],
    's07':[(5,-141,129,39,203,99,16,0,0)],
    's09':[(0,-109,113,35,96,67,9,0,2)],
    'j09':[(20, 476, 145, 47, 170, 112, 2, 0, 12)],
    'j10':[(14, -110, 105, 34, 175, 64, -14, -20, 6, .23)],
    'o07':[(0, -144, 134, 40, 205, 96, -1, -18, -26)],
    'o10':[(17,641,145,44,151,159)],
    'v04':[(3,423,162,50,136,135)],
    'c02':[(9, -251, 106, 34, 156, 140, -2, 4, 1)],
    'c10':[(22, 481, 127, 40, 155, 181, 4, -7, 2)]
}


def deck(a,b):
    # Link two directed stations using their tangent rays. Re-sample
    # analytic derivatives, not a row of chord directions.
    delta=b[:3]-a[:3]
    distance=norm(delta)
    s=np.linspace(0.,1.,int(np.ceil(distance/5.))+1)[:,None]
    c=a[3:6]*distance*1.03
    e=b[3:6]*distance*1.03
    p=a[:3]+delta*s*s*(3-2*s)+c*s*(1-s)**2-e*s*s*(1-s)
    f=unit(delta*6*s*(1-s)+c*(1-s)*(1-3*s)-e*s*(2-3*s))
    w=s*s*(3-2*s)
    up=unit(a[6:9]*(1-w)+b[6:9]*w)
    up=np.cross(unit(np.cross(f,up)),f)
    return np.column_stack((p,f,up,a[9]*(1-w)+b[9]*w))


def uphill_bend(rows,grade):
    # Regrade the run-in without touching its plan or the take-off pose.
    # A flat foot after the climb in Raptor Rush used to unload the front
    # wheels just as the car needed lateral grip at the second apex.
    arc=arclength(rows[:,[0,2]])
    t=arc/arc[-1]
    slope=rows[0,4]/norm(rows[0,[3,5]])
    average=(rows[-1,1]-21.*grade-rows[0,1])/arc[-1]
    rows[:,1]=rows[0,1]+arc*(slope*(1-t)**2+average*t*(3-2*t)-grade*t*(1-t))
    rise=slope*(1-t)*(1-3*t)+6*average*t*(1-t)+grade*t*(3*t-2)
    f=unit(rows[:,3:6]*[1.,0.,1.])
    f[:,1]=rise
    rows[:,3:6]=unit(f)
    rows[:,6:9]=unit(np.cross(unit(np.cross(f,rows[:,6:9])),f))
    return rows


def jump(old,landing,span,spacing,lead,release,degrees=0,along=0,across=0,grade=0.):
    stations=arclength(old[:,:3])
    z=landing if landing>0. else stations[-1]+landing
    a=z-span
    li,ri=nearest(stations,a-lead),nearest(stations,z+release)
    assert a>70 and ri>li+2 and z<stations[-1]-52
    def at(m):
        return np.array([np.interp(m,stations,v) for v in old.T])
    toe=at(a)
    exit=at(z)
    axis=unit((exit[:3]-toe[:3])*[1.,0.,1.])
    # Fine alignment of an oblique jump in the local road plane. Keep
    # the distance and landing bearing identical at every boost level.
    side=np.cross(axis,UP)
    radius=norm((exit[:3]-toe[:3])*[1.,0.,1.])*.5
    center=(toe[:3]+exit[:3])*.5+axis*along+side*across
    angle=np.deg2rad(degrees)
    axis=axis*np.cos(angle)+side*np.sin(angle)
    toe[[0,2]]=(center-axis*radius)[[0,2]]
    exit[[0,2]]=(center+axis*radius)[[0,2]]
    # Allow a downhill hop, without giving a following uphill run a tall
    # step the low arc cannot clear.
    height=np.clip((exit[1]+toe[1])*.5,toe[1]-7,toe[1]+8)
    y0=max(toe[1],height-7.)
    y1=np.clip(exit[1],y0-19.,y0+13.)
    foot=toe[:3]+UP*(y0-toe[1])-axis*42.
    base=np.r_[foot,axis,UP,toe[9]]
    lift=[]
    for x in np.linspace(0.,42.,8):
        v=x/42.
        slope=v*.5+grade*(1.-v)
        f=unit(axis+UP*slope)
        y=10.5*v*v-21.*grade*(1.-v)**2
        lift.append(np.r_[foot+axis*x+UP*y,f,unit(UP-axis*slope),toe[9]])
    lip=lift[-1]
    arrival=np.r_[exit[:3]+(y1-exit[1])*UP,axis,UP,exit[9]]
    far=arrival.copy()
    far[:3]+=axis*13.
    near=arrival.copy()
    near[:3]-=axis*spacing
    length=float((arrival[:3]-lip[:3])@axis)
    assert length-spacing>63. and ri<len(old)-1
    bend=deck(old[li],base)
    if grade:bend=uphill_bend(bend,grade)
    climb=np.vstack((old[:li],bend[:-1],lift))
    after=np.vstack((deck(arrival,far)[:-1],deck(far,old[ri]),old[ri+1:]))
    return climb,after,deck(near,arrival),length


def insert(rb,i,landing,span,spacing,lead,release,*alignment):
    line=rb.lines[i]
    assert i in rb.main and not line.get('air') and not line.get('wall')
    old=np.asarray(line['stations'])
    approach,after,apron,run=jump(old,landing,span,spacing,lead,release,*alignment)
    end=line['b']
    takeoff,lower,upper=rb.node(),rb.node(),rb.node()
    line.update(b=takeoff,stations=approach.tolist())
    lip=approach[-1]
    drop=lip[1]-after[0,1]
    high=rb.append(takeoff,upper,np.stack([lip,after[0]]),alt=True,
                   air=round(max(18.,run*.17+drop*.15),2))
    low=rb.append(takeoff,lower,np.stack([lip,apron[0]]),alt=True,
                  air=-round(max(12.,(run-spacing)*.157+drop*.10),2))
    near=rb.append(lower,upper,apron,alt=True)
    tail=rb.append(upper,end,after,alt=True)
    rb.incomplete.append(near)
    rb.air_pairs.append((high,low))
    rb.main[rb.main.index(i)+1:rb.main.index(i)+1]=[high,tail]
    rb.sequences[i]=(high,low,near,tail)
    if i in rb.necks:assert rb.necks[i][1]+34.<arclength(approach[:,:3])[-1],rb.necks[i]
    assert all(j!=i or b<arclength(approach[:,:3])[-1] for kind,j,a,b in rb.visits)
    if rb.route.key=='u09':rb.extra_seals.update((high,low,near,tail))


def apply(rb):
    rb.sequences={}
    for row in LEAPS.get(rb.route.key,[]):insert(rb,*row)


def distance(rb,g,i):
    edges=[i]
    if i in rb.sequences:
        high,_,_,tail=rb.sequences[i]
        edges.extend([high,tail])
    return sum(g.links[j].length for j in edges)
