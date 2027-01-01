"""Deck-width changes and route choices measured from physical survey controls."""
import numpy as np
from plan import UP, Event, smooth, unit, norm, arclength, interp


def deck(st, axis, offset, rise, width, reverse=False):
    """Same planes and tangents through the two shared aprons."""
    p=st[:,:3]+offset[:,None]*axis+np.outer(rise,UP)
    front=unit(np.gradient(p,axis=0))
    up=unit(np.cross(np.cross(front,UP),front))*(-1 if reverse else 1)
    result=np.column_stack((p,front,up,width))
    result[[0,-1]]=st[[0,-1]]
    return result


def undertow(rb):
    # The half roll on the way out of the basin leads to a choice while
    # looking down into the sky. Both roads are upside down for the entire
    # split. They meet again before entering the glass of the second dive.
    lead=rb.lines[15]
    end=rb.lines[16]
    a,b=map(lambda x:np.asarray(x['stations']),[lead,end])
    i,j=[abs(arclength(row[:,:3])-x).argmin() for row,x in [(a,232.),(b,161.)]]
    lead['stations']=a[:i+1].tolist()
    end['stations']=b[j:].tolist()
    span=np.vstack([a[i:-1],b[:j+1]])
    x=arclength(span[:,:3])
    d=np.linspace(0.,x[-1],1+int(x[-1]/3.))
    st=interp(x,span,d)
    assert st[:,7].max()<-.96
    axis=unit(np.cross(st[-1,:3]-st[0,:3],-UP))
    t=np.minimum(d,d[-1]-d)
    transverse=unit(np.cross(st[:,3:6],-UP))
    weight=smooth(27.,138.,t)[:,None]
    axis=unit(transverse*(1.-weight)+axis*weight)
    reach=smooth(0.,129.,t)
    target=st[:,9]+(7.85-st[:,9])*smooth(0.,78.,t)
    outer=deck(st,axis,24.*reach,8.*smooth(92.,157.,t),target+.98*reach,True)
    inner=deck(st,axis,-19.*reach,-6.*smooth(92.,157.,t),target-.86*reach,True)
    source=lead['b']
    merge=rb.node()
    end['a']=merge
    main=rb.append(source,merge,outer,alt=True)
    alt=rb.append(source,merge,inner,alt=True)
    rb.main.insert(rb.main.index(16),main)
    pos=next(i for i,(_,k) in enumerate(rb.table) if k==15)+1
    n=sum(ev.kind in 'bhB' for ev,_ in rb.table[:pos])
    ev=Event('b',0,0,int(x[-1]),-1,len(rb.table))
    ev.split='undertow'
    rb.table.insert(pos,(ev,main))
    rb.alt.insert(n,[alt])
    rb.special[main]='b'
    rb.special[alt]='undertow'
    rb.inverted=[main,alt]


# A third, separate deck through the gap between two different heights.
# Leave the wide outer road, the thermal/ice or canyon cut, and a narrow
# route for a driver willing to give up manoeuvring room to collect rings.
# Main sector, central arch height, lane half width.
TRIPLE={
    'e04':(1,9.,7.35),
    's05':(10,18.,7.05),
    'j08':(14,32.,6.86),
    'o08':(21,-31.,6.80),
    'v07':(19,18.,7.16),
    'c07':(12,9.,6.98)
}


def gallery(rb,i,height,half):
    a,b=rb.lines[i],rb.lines[i+1]
    assert a['a']==b['a'] and a['b']==b['b'] and rb.special[i]=='b'
    outer,short=[np.asarray(z['stations']) for z in (a,b)]
    assert outer.shape==short.shape
    axis=unit(np.cross(outer[-1,:3]-outer[0,:3],UP))
    st=(outer+short)*.5
    d=arclength(st[:,:3])
    near=np.minimum(d,d[-1]-d)
    # Open three lanes *before* separating their elevations. A narrow
    # middle deck shouldn't pinch out under the side of another bridge.
    for row,line,sign in [(outer,a,-1.),(short,b,1.)]:
        flare=(11. if i!=10 else 4.)*smooth(0.,88.,near)*smooth(220.,116.,near)
        normal=unit(np.cross(st[:,3:6],UP))
        p=row[:,:3]+normal*(sign*flare)[:,None]
        delta=unit(np.gradient(p,axis=0))
        row[1:-1,:3]=p[1:-1]
        row[1:-1,3:6]=delta[1:-1]
        row[1:-1,6:9]=unit(np.cross(np.cross(delta,row[:,6:9]),delta))[1:-1]
        line['stations']=row.tolist()
    span=smooth(0.,126.,near)
    rise=smooth(107.,min(283.,.49*d[-1]),near)
    arch=height*rise
    width=st[:,9]+(half-st[:,9])*span
    mid=deck(st,axis,np.zeros(len(d)),arch,width)
    k=rb.append(a['a'],a['b'],mid,alt=True)
    rb.thirds[i]=k
    rb.special[k]='gallery'


# Sector, full constriction measured in local metres between tapers,
# half width. Keep exits generous on jumps, wall runs and icy corners.
# The two speeds on an open section should be able to trade places before
# reaching the next bottleneck. A few courses deliberately stay broad.
NARROW={
    'w04':[(10,216,323,7.36)],
    'w05':[(4,355,538,7.18)],
    'w06':[(4,241,358,7.12),(11,707,809,7.04)],
    'w08':[(21,157,243,6.94)],
    'w09':[(19,489,760,6.91),(18,202,353,7.20)],
    'w10':[(16,290,526,6.74),(21,195,267,7.12)],
    'u03':[(13,368,499,7.32)],
    'u04':[(12,968,1141,7.08)],
    'u05':[(2,192,287,6.95),(12,1041,1186,7.17)],
    'u06':[(8,216,382,7.18)],
    'u09':[(30,205,345,6.91),(19,316,435,7.24)],
    'u10':[(7,247,444,6.70),(29,198,337,7.02)],
    'e03':[(12,245,331,7.36)],
    'e05':[(7,159,236,7.04)],
    'e06':[(4,675,824,6.92),(21,188,298,7.08)],
    'e07':[(16,296,393,6.82)],
    'e10':[(11,381,554,6.71),(12,492,575,6.98)],
    's03':[(2,149,259,7.32)],
    's04':[(12,196,326,7.14)],
    's05':[(17,275,382,7.12)],
    's07':[(5,207,369,6.83),(19,217,311,7.18)],
    's09':[(8,148,259,6.94),(19,367,578,7.13)],
    's10':[(0,323,516,6.78),(14,198,299,7.08)],
    'j03':[(14,185,305,7.34)],
    'j04':[(8,146,265,7.27)],
    'j06':[(2,283,403,7.13),(4,261,534,6.90)],
    'j08':[(23,321,462,6.83)],
    'j09':[(11,303,466,6.9),(28,295,542,7.04)],
    'j10':[(23,169,286,6.96)],
    'o05':[(4,239,384,7.21)],
    'o06':[(0,319,448,7.13),(18,193,304,6.96)],
    'o08':[(20,229,391,7.06)],
    'o09':[(20,80,318,6.68),(24,244,381,7.16)],
    'o10':[(25,192,298,6.74),(41,176,314,6.87)],
    'v03':[(4,286,411,7.16)],
    'v04':[(13,145,220,7.04)],
    'v05':[(0,306,416,7.19),(6,299,471,6.95)],
    'v06':[(0,419,578,6.83)],
    'v07':[(12,86,320,6.63)],
    'v10':[(26,150,289,7.08)],
    'c02':[(0,478,664,7.19)],
    'c05':[(11,205,324,7.11),(8,247,518,7.22)],
    'c06':[(12,189,281,6.96)],
    'c07':[(16,203,336,7.25)],
    'c08':[(14,214,363,6.89),(31,277,518,7.01)],
    'c09':[(24,93,322,6.62),(8,274,456,7.11)],
    'c10':[(29,88,327,6.59),(7,197,378,7.15)]
}


def apply(rb):
    rb.inverted=[]
    rb.thirds={}
    if rb.route.key=='u09':undertow(rb)
    if rb.route.key in TRIPLE:gallery(rb,*TRIPLE[rb.route.key])
    rb.necks={}
    narrow(rb,NARROW.get(rb.route.key,()))


def narrow(rb,sections):
    for i,a,b,half in sections:
        row=rb.lines[i]
        assert not row.get('wall',0) and not row.get('air',0)
        p=np.asarray(row['stations'])
        d=arclength(p[:,:3])
        assert a>=76 and a+65<=b<=d[-1]-76,(rb.route.key,i,d[-1])
        factor=smooth(a-72.,a,d)*smooth(b+72.,b,d)
        p[:,9]+=(half-p[:,9])*factor
        row['stations']=p.tolist()
        rb.necks[i]=(a,b)
