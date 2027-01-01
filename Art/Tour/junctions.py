"""Cross-sections at changing gradients and choices inside choices.

These are metre controls on the final 3D survey. They affect the rails, AI,
distance and collision surface equally. No per-car steering or camera scripts.
"""
import numpy as np
from plan import arclength, norm, unit, smooth, UP
from bends import transport

# First road of junction, grade and cant at the decision in degrees.
# Use the same transform for *all* arms, including the centre fork.
THROATS={
    'w05':(10,9,0),    'w09':(17,-10,-14),
    'u05':(3,-9,4),    'u06':(7,8,0),
    'e10':(10,10,9),
    's03':(3,8,0),     's10':(5,-9,-28),
    'j03':(8,-9,0),    'j04':(6,9,0),   'j09':(10,-9,12),
    'o06':(17,-9,0),    'o07':(15,-9,0), 'o08':(21,8,28),
    'o10':(24,9,-14),
    'v04':(11,10,0),   'v05':(5,9,-27), 'v07':(5,-9,0),
    'c06':(15,-8,0),   'c07':(17,9,0),  'c08':(13,-9,0),
    'c10':(5,0,29)
}

# Longer upright runs on a fixed deck. The transition ends *before* a Y,
# where the road resumes a shallow tilt. They never roll past the vertical.
FLANKS={
    'e06':(4,462,92,-1), 'j09':(9,448,100,1), 'o08':(20,491,130,1),
    'v05':(4,510,118,-1), 'c07':(16,445,93,1)
}


def rotate(v,axis,theta):
    # Rodrigues with independent attenuation on each control.
    c,s=np.cos(theta)[:,None],np.sin(theta)[:,None]
    return v*c+np.cross(axis,v)*s+np.outer(v@axis,axis)*(1.-c)


def refit(rb,i,st):
    line=rb.lines[i]
    before=arclength(np.asarray(line['stations'])[:,:3])
    after=arclength(st[:,:3])
    if i in rb.necks:
        rb.necks[i]=tuple(round(float(x),2) for x in np.interp(rb.necks[i],before,after))
    for n,(name,j,a,b) in enumerate(rb.visits):
        if j==i:
            t,u=np.interp([a,b],before,after)
            rb.visits[n]=(name,i,float(t),float(u))
    line['stations']=st.tolist()


def junction(rb,first,pitch,cant):
    parent=rb.main[rb.main.index(first)-1]
    near=rb.lines[parent]
    end=near['b']
    arms=[j for j,v in enumerate(rb.lines) if v['a']==end]
    assert len(arms)>1 and not near.get('wall') and not near.get('air')
    pose=np.array(near['stations'][-1])
    center=pose[:3]
    f=unit(pose[3:6])
    r=unit(np.cross(f,pose[6:9]))
    for j in [parent]+arms:
        old=np.asarray(rb.lines[j]['stations'])
        s=arclength(old[:,:3])
        d=s[-1]-s if j==parent else s
        extent=min(187. if j==parent else 205.,s[-1]-9.)
        assert extent>124.
        weight=smooth(extent,32. if j==parent else 70.,d)
        def local(v):
            roll=rotate(v,f,weight*np.deg2rad(cant))
            return rotate(roll,r,weight*np.deg2rad(pitch))
        st=old.copy()
        p=old[:,:3]-center
        st[:,:3]=center+local(p)
        # Match the tangent of the fading deformation, preserving the
        # exact shared frame of all arms around the nose of the Y.
        before=local(unit(np.gradient(p,axis=0)))
        after=unit(np.gradient(st[:,:3],axis=0))
        for col in (3,6):
            st[:,col:col+3]=transport(local(old[:,col:col+3]),before,after)
        st[0 if j==parent else -1]=old[0 if j==parent else -1]
        refit(rb,j,st)


def flank(rb,i,extent,hold,side):
    line=rb.lines[i]
    p=np.asarray(line['stations'])
    s=arclength(p[:,:3])
    assert extent<s[-1]-16 and not line.get('air') and not line.get('wall')
    f=p[:,3:6]
    right=unit(np.cross(f,UP))
    vertical=np.cross(right,f)
    normal=p[:,6:9]
    d=s-(s[-1]-extent)
    weight=smooth(0.,151.,d)*smooth(302.+hold,151.+hold,d)
    current=np.arctan2(np.sum(normal*right,axis=1),np.sum(normal*vertical,axis=1))
    roll=current+(side*np.pi*.5-current)*weight
    p[:,6:9]=vertical*np.cos(roll)[:,None]+right*np.sin(roll)[:,None]
    line['stations']=p.tolist()


def nearest(d,s):
    return int(np.argmin(abs(d-s)))


def reshape_strip(st,reach,height,rate=125.):
    # A branch should be safe to approach on either side at the nose.
    # Shape in local right vectors sampled on a broader scale than the
    # steering corrections, then transport the road frame to the new line.
    d=arclength(st[:,:3])
    p=st[:,:3]
    v=np.cross(st[:,3:6],st[:,6:9])
    n=unit(np.exp(-((d[:,None]-d)/61.)**2)@v)
    blend=np.clip(np.minimum(d,d[-1]-d)/rate,0.,1.)
    blend=blend**3*(10+blend*(-15+6*blend))
    rise=smooth(80.,d[-1]*.48,d)*smooth(d[-1]-80.,d[-1]*.55,d)
    q=st.copy()
    q[:,:3]=p+n*blend[:,None]*reach+np.outer(rise,UP*height)
    q[:,9]+=(9.5-q[:,9])*blend
    before=unit(np.gradient(p,axis=0))
    after=unit(np.gradient(q[:,:3],axis=0))
    q[:,3:6]=transport(st[:,3:6],before,after)
    q[:,6:9]=transport(st[:,6:9],before,after)
    q[[0,-1]]=st[[0,-1]]
    return q

# Parent, local cut, offset right, change of level and speciality. A nested
# divide lives wholly on the side road. The unbroken lane remains the
# shortest option. Longer detours give a ring wall, a jump or a high line.
FORKS={
    'w09':(18,161,546,48,15,'high'),
    'w10':(16,249,627,-48,-16,'inverse'),
    'u10':(23,283,804,48,15,'ceiling'),
    'e10':(11,235,747,58,15,'wall'),
    's10':(6,177,748,58,15,'crest'),
    'j09':(11,235,650,-34,-12,'wall'),
    'o09':(14,322,770,58,15,'wall'),
    'v07':(6,322,691,58,15,'wall'),
    'c07':(18,235,636,-34,-12,'wall'),
    'c10':(6,264,756,-48,-12,'wall'),
    # Here the second decision follows a landing. Commit to it in the
    # air or on the short apron before the inside divider rises.
    'u09':(30,123,491,-30,-12,'channel'),
    'v03':(17,112,419,-30,-12,'channel'),
    's09':(29,112,497,55,15,'wall'),
    'o10':(41,123,463,44,15,'high'),
    'c08':(35,104,398,30,15,'high')
}


def tilt(st,phase):
    side=np.cross(st[:,3:6],st[:,6:9])
    st[:,6:9]=st[:,6:9]*np.cos(phase)[:,None]+side*np.sin(phase)[:,None]


def nested(rb,i,a,b,reach,height,kind):
    item=rb.lines[i]
    end=item['b']
    route=next(row for row in rb.alt if row[-1]==i)
    assert i not in rb.main and not any(l[1]==i for l in rb.visits)
    old=np.asarray(item['stations'])
    t=arclength(old[:,:3])
    start,stop=nearest(t,a),nearest(t,b)
    prefix=old[:start+1].copy()
    tail=old[stop:].copy()
    chord=old[start:stop+1].copy()
    detour=reshape_strip(chord,reach,height,min(156.,abs(reach)*1.41+75))
    d=arclength(detour[:,:3])
    if kind=='ceiling':
        roll=np.pi*(smooth(81.,d[-1]*.408,d)+smooth(d[-1]*.599,d[-1]-81.,d))
        tilt(detour,roll)
    if kind=='inverse':
        s=arclength(prefix[:,:3])
        tilt(prefix,np.pi*smooth(95.,s[-1]-11.,s))
        tilt(chord,np.full(len(chord),np.pi))
        tilt(detour,np.full(len(detour),np.pi))
        tilt(tail,np.pi*(1.+smooth(16.,t[-1]-t[stop]-90.,t[stop:]-t[stop])))
    first=rb.node()
    last=rb.node()
    item.update(b=first,stations=prefix.tolist())
    direct=rb.append(first,last,chord,alt=True)
    # Keep both ends of a choice flat across its width. Only the part
    # after the two dividers have risen may have a curved wall.
    if kind=='wall':
        left=nearest(d,94.)
        right=nearest(d,d[-1]-94.)
        lo,hi=rb.node(),rb.node()
        side=rb.append(first,lo,detour[:left+1],alt=True)
        wall=rb.append(lo,hi,detour[left:right+1],alt=True,wall=int(np.sign(reach)))
        exit=rb.append(hi,last,detour[right:],alt=True)
        assert d[right]-d[left]>179.
        scenic=[side,wall,exit]
    else:
        side=rb.append(first,last,detour,alt=True)
        scenic=[side]
    suffix=rb.append(last,end,tail,alt=True)
    if i in rb.necks:
        x,y=rb.necks.pop(i)
        assert x>t[start]+32 and y<t[stop]-32,(rb.route.key,x-t[start],y-t[start])
        rb.necks[direct]=(round(x-t[start],2),round(y-t[start],2))
    route.extend([direct,suffix])
    rb.branches[i]=(direct,scenic,suffix)
    rb.prefer[i]=side
    if kind=='inverse':rb.inverted.extend([direct,side])
    if kind=='ceiling':rb.special[side]='gallery'
    if rb.route.key in ('u09','u10'):
        # The cut is entirely underwater on both sides.
        # Both new lanes are downstream of that gasket.
        rb.extra_seals.update([direct,*scenic,suffix])

def lightning_deck(rb):
    # A short S over the lower highway. Both lanes of the second fork
    # must clear that highway and return to it after the divider ends.
    from interlace import frame, draw
    road=rb.lines[35]
    st=np.asarray(road['stations'])
    dx,dy,dz=st[-1,:3]-st[0,:3]
    length=norm(np.array([dx,0.,dz]))
    align=[[74.,-18.,8.],[143.,-10.44,23.],[238.,10.,dy+6.],
           [length-148.,3.,dy+6.],[length-74.,-11.97,dy+1.]]
    knots=st[0,:3]+np.asarray(align)@frame(st[0],st[-1])
    road['stations']=draw(st,knots).tolist()


def apply(rb):
    key=rb.route.key
    if key=='c08':lightning_deck(rb)
    if key in THROATS:junction(rb,*THROATS[key])
    if key in FLANKS:flank(rb,*FLANKS[key])
    rb.branches={}
    rb.prefer={}
    rb.extra_seals=set()
    if key in FORKS:nested(rb,*FORKS[key])
