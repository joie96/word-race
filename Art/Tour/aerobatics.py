"""Vertical ribbons with true pitch, lateral lead and a continuous local frame.

The two feet of a loop sit on opposite sides of its approach. Follow the
original plan through the transition so the manoeuvre never removes a bend.
"""
from functools import lru_cache
import numpy as np
from plan import norm, unit, smooth, HERE


@lru_cache(None)
def plans():
    layout = {}
    for line in (HERE/'aerobatics.txt').read_text('utf-8-sig').splitlines():
        if line.startswith('#') or not line.strip():
            continue
        key, *spec = line.split()
        assert len(spec) == 7, line
        layout.setdefault(key, []).append(tuple(map(int, spec)))
    return layout


def splice(st, slot, radius, height, lead, lean, approach):
    """Asymmetric ellipse on the local road plane. Distances are in metres."""
    p = st[:, :3].copy()
    f = st[:, 3:6].copy()
    up = st[:, 6:9].copy()
    dist = np.r_[0., norm(np.diff(p, axis=0)).cumsum()]
    assert approach < min(dist[slot], dist[-1]-dist[slot])
    d = dist-dist[slot]
    centre = p[slot].copy()
    front = f[slot]
    normal = up[slot]
    right = unit(np.cross(front, normal))
    assert abs(front[1]) < .34 and normal[1] > .73
    # Leave the control poses beyond either end of the run-in intact, even
    # if the previous sector has just left an air path or a split.
    x = np.maximum(0., 1.-abs(d)/approach)
    delta = lead*x*x*(3.-2.*x)
    p += np.outer(np.sign(d)*delta, right)
    f = unit(f-np.outer(lead*6.*x*(1.-x)/approach, right))
    # Preserve the player's initial road frame through a full revolution.
    n = int(np.ceil(np.pi*2*max(radius, height)/3.6))
    t = np.linspace(0., np.pi*2., n+1)
    lateral = -lead*np.cos(.5*t)+lean*(1.-np.cos(t))
    run = radius*np.sin(t)
    lift = height*(1.-np.cos(t))
    trace = centre+np.outer(run, front)+np.outer(lift, normal)+np.outer(lateral, right)
    slope = np.outer(radius*np.cos(t), front)+np.outer(height*np.sin(t), normal)
    slope += np.outer(.5*lead*np.sin(.5*t)+lean*np.sin(t), right)
    tangent = unit(slope)
    deck = unit(np.cross(right, tangent))
    # Extra half metre per side near the apex, gradually eased back to
    # the original shoulder at the bottom. No artificial steering locks.
    width = st[slot, 9]+.31*(1.-np.cos(t))
    ring = np.column_stack((trace, tangent, deck, width))
    arc = np.column_stack((p, f, up, st[:, 9]))
    merged = np.vstack((arc[:slot], ring, arc[slot+1:]))
    return merged, trace[[0, -1]]


def apply(rb):
    rb.loops = {}
    for i, *spec in plans().get(rb.route.key, []):
        assert i in rb.main and i not in rb.special and i not in rb.loops
        segment = rb.lines[i]
        points, rb.loops[i] = splice(np.asarray(segment['stations']), *spec)
        segment['stations'] = points.tolist()



# The plan reserves one full-size loop during survey. After the other
# bends are placed, replace that span with two neighbouring coils. Keep the
# incoming plane and the original midpoint. The gap is measured between
# adjacent centres, not from the very first to the very last foot.
# forward radius and half-height for both turns, pitch across the track,
# lean, entry/exit blend. Wider shoulders leave room for the second rail.
TWINS={
    'w10':((35.5,35.),(33.5,34.),31.5, 1.6,154.,162.),
    'o08':((36.,34.5),(35.,36.5),32.,-1.6,162.,157.),
    'v04':((33.5,34.),(35.,34.5),32.5, 1.,142.,163.),
    'c10':((35.,37.),(34.,35.),31.5, 1.8,139.,152.)
}


def extend(rb):
    from bends import transport
    key=rb.route.key
    rb.loop_parts={}
    if key not in TWINS:return
    first,second,spacing,lean,lead_in,lead_out=TWINS[key]
    link,feet=next(iter(rb.loops.items()))
    points=np.array(rb.lines[link]['stations'])
    arc=np.r_[0.,norm(np.diff(points[:,:3],axis=0)).cumsum()]
    a,b=[int(norm(points[:,:3]-t).argmin()) for t in feet]
    assert np.max(norm(points[[a,b],:3]-feet))<1.e-4
    centre=feet.mean(axis=0)
    offset=unit(feet[1]-feet[0])*spacing
    entry=points[a]
    u,v=entry[3:6],entry[6:9]
    w=unit(np.cross(u,v))
    width=min(entry[9],9.56)

    def approach(block,dist,run,delta):
        q=block.copy()
        fade=smooth(run,0.,dist)
        assert fade.min()==0.
        q[:,:3]+=np.outer(fade,delta)
        q[:,9]+=(width-entry[9])*fade
        before=unit(np.gradient(block[:,:3],axis=0))
        after=unit(np.gradient(q[:,:3],axis=0))
        for index in (3,6):
            q[:,index:index+3]=transport(block[:,index:index+3],before,after)
            q[[0,-1],index:index+3]=block[[0,-1],index:index+3]
        return q

    def turn(start,radius,height):
        # Both arcs meet with the same position, tangent, deck and width.
        # Let the track advance sideways mainly while the car is inverted.
        t=np.linspace(0.,2*np.pi,1+int(np.ceil(2*np.pi*max(radius,height)/2.55)))
        lift=1.-np.cos(t)
        p=start+np.outer(.5-.5*np.cos(.5*t),offset)
        p+=np.outer(radius*np.sin(t),u)+np.outer(lift,height*v+lean*w)
        f=unit(np.outer(.25*np.sin(.5*t),offset)+np.outer(radius*np.cos(t),u)
               +np.outer(np.sin(t),height*v+lean*w))
        return np.column_stack((p,f,unit(np.cross(w,f)),width+.15*lift))

    extra=offset-(feet[1]-feet[0])*.5
    intro=approach(points[:a+1],arc[a]-arc[:a+1],lead_in,-extra)
    exit=approach(points[b:],arc[b:]-arc[b],lead_out,extra)
    lead,follow=turn(centre-offset,*first),turn(centre,*second)
    new=np.vstack([intro[:-1],lead[:-1],follow[:-1],exit])
    rb.lines[link]['stations']=new.tolist()
    mid=a+len(lead)-1
    end=mid+len(follow)-1
    rb.loops[link]=new[[a,mid,end],:3].copy()

    # Retain exact station references outside the replaced span. Any
    # reference inside it follows the new arc by relative distance.
    metric=np.r_[0.,norm(np.diff(new[:,:3],axis=0)).cumsum()]
    source=np.r_[arc[:a+1],arc[b:]]
    target=np.r_[metric[:a+1],metric[end:]]
    def remap(m):return float(np.interp(m,source,target))
    if link in rb.necks:rb.necks[link]=tuple(round(remap(m),2) for m in rb.necks[link])
    rb.visits=[(name,i,remap(s),remap(z)) if i==link else (name,i,s,z) for name,i,s,z in rb.visits]


def measure(rb, graph):
    """Index by actual distance along each smoothed 3D ribbon."""
    rb.tricks = {}
    for i, feet in rb.loops.items():
        road = graph.links[i]
        marks=[int(norm(road.xyz-p).argmin()) for p in feet]
        lo,hi=marks[0],marks[-1]
        assert lo>70 and hi<road.count-70
        if len(marks)==3:
            assert rb.route.key in TWINS
            assert all(200.<road.metric[b]-road.metric[a]<242. for a,b in zip(marks,marks[1:]))
        else:
            assert len(marks)==2 and hi-lo>140
        assert np.all(norm(road.xyz[marks]-feet)<1.1)
        rb.loop_parts[i]=[(float(road.metric[a]),float(road.metric[b])) for a,b in zip(marks,marks[1:])]
        rb.tricks[i] = ('loop', float(road.metric[lo]), float(road.metric[hi]))
    for event, i in rb.table:
        if getattr(event, 'split', None) != 'mirror':
            continue
        upper = graph.links[i]
        # The lower lane can contain a further fork. Check the complete
        # through road under the inverted span, including the shared ends.
        lower = next(route for route in rb.alt if route[0]==i+1)
        ids = np.flatnonzero(upper.up[:, 1] < -.78)
        assert len(ids) >= 92 and np.all(np.diff(ids) == 1)
        rb.tricks[i] = ('mirror', float(upper.metric[ids[0]]), float(upper.metric[ids[-1]]))
        assert all(np.all(graph.links[j].up[:,1]>.70) for j in lower)
