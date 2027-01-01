from ribbon import Ribbon
from plan import *
import roads, succession, steep

def inspect(rb,g):
    r=rb.route
    errors=[]
    for i,link in enumerate(g.links):
        for after in link.after:
            gap=norm(link.xyz[-1]-after.xyz[0])
            if gap>.024 or link.forward[-1]@after.forward[0]<.999 or link.up[-1]@after.up[0]<.999:
                errors.append(f'E{i} to E{after.id} discontinuity ({gap:.3f} m)')
        if link.air:continue
        curvature=norm(np.diff(link.forward,axis=0))/np.diff(link.metric)
        lateral=abs((np.gradient(link.forward,axis=0)*link.right).sum(axis=1)/np.gradient(link.metric))
        vert=abs((np.gradient(link.forward,axis=0)*link.up).sum(axis=1)/np.gradient(link.metric))
        allowed=np.full_like(lateral,.037)
        if r.key in steep.COMPACT and steep.COMPACT[r.key][0]==i:
            _,a,b=rb.tricks[i]
            radius=steep.COMPACT[r.key][1]
            apex=(link.metric>a)&(link.metric<b)&(abs(link.up[:,1])<.07)
            # The compact top is a steering bend in a vertical plane.
            # Check its designed radius and the actual inside shoulder,
            # retaining the full ordinary bend limit everywhere else.
            allowed[apex]=1.06/radius
            if not np.any(apex) or abs(np.median(lateral[apex & (abs(link.forward[:,1])<.85)])*radius-1.)>.04:
                errors.append(f'E{i} incorrect apex radius')
            if (lateral*link.width)[apex].max()>.50:errors.append(f'E{i} inner shoulder')
        if (lateral>allowed).any():
            idx=np.argmax(lateral-allowed)
            errors.append(f'E{i} side {lateral[idx]:.3f} at {link.metric[idx]:.0f}')
        if vert.max()>.042:errors.append(f'E{i} vert {vert.max():.3f} at {link.metric[vert.argmax()]:.0f}')
        vertical=abs(link.forward[:,1])
        if i in rb.steep:
            kind,a,b=rb.tricks[i]
            region=(link.metric>=a)&(link.metric<=b)
            for direction in [-1,1]:
                travel=np.sum((direction*link.forward[region,1])>.97)*link.length/(link.count-1)
                if travel<45:errors.append(f'E{i} missing vertical {kind}')
            if link.up[region,1].min()<-.12:errors.append(f'E{i} frame overturned on vertical wall')
            vertical=vertical[~region]
        if i in rb.loops:
            for start,end in rb.loop_parts[i]:
                inside=(link.metric>=start)&(link.metric<=end)
                if link.forward[inside,1].max()<.87 or link.forward[inside,1].min()>-.87 or link.up[inside,1].min()>-.76:
                    errors.append(f'E{i} incomplete vertical loop')
            _,a,b=rb.tricks[i]
            vertical=vertical[(link.metric<a)|(link.metric>b)]
        if vertical.max()>.58:errors.append(f'E{i} slope {vertical.max():.2f}')
        if link.width.min()<(5.25 if i in rb.halves else 6.35):errors.append(f'E{i} narrow')
        if link.action=='fork':
            main=link.after[link.preferred]
            for other in link.after:
                if other==main:continue
                middle=rb.thirds.get(main.id)==other.id
                if i in rb.branches:
                    direct,longer,_=rb.branches[i]
                    assert other.id==direct and main.id==longer[0]
                    d=sum(g.links[j].length for j in longer)-other.length
                else:
                    row=[other.id] if middle else next(row for row in rb.alt if row[0]==other.id)
                    d=succession.distance(rb,g,main.id)-sum(g.links[j].length for j in row)
                if d<(4 if middle else 14):errors.append(f'E{i}→{other.id} detour {d:.1f}')
                if middle and link.after[1]!=other:errors.append(f'E{i} missing middle exit')
        if np.max(abs(link.apron))>.54:errors.append(f'E{i} apron {np.max(abs(link.apron)):.2f}')
    # Compare ALL exits with non-neighbouring ribbons, including the air paths.
    p=np.vstack([np.column_stack((e.xyz,e.start+e.metric*e.ratio,np.full(e.count,e.id),e.width))[::5] for e in g.links])
    i,j=np.triu_indices(len(p),1)
    delta=abs(p[j,3]-p[i,3])
    selected=(delta>85)&(delta<g.length-85)&(abs(p[i,0]-p[j,0])<43)&(abs(p[i,2]-p[j,2])<43)
    i,j=i[selected],j[selected]
    if len(i):
        d=norm((p[i,:3]-p[j,:3])*[1,1.05,1])
        limits=np.full_like(d,34.)
        for road,parts in rb.loop_parts.items():
            if len(parts)!=2:continue
            # Closely spaced coils require an edge-to-edge clearance
            # check instead of the broad 34 m centre-line test. Only use
            # this on the same pair; all other crossings keep their limit.
            both=(p[i,4]==road)&(p[j,4]==road)
            start,end=parts[0][0],parts[-1][1]
            link=g.links[road]
            both&=(p[i,3]>=link.start+(start-55.)*link.ratio)&(p[j,3]<=link.start+(end+55.)*link.ratio)
            limits[both]=p[i[both],5]+p[j[both],5]+9.
            d[both]=norm(p[i[both],:3]-p[j[both],:3])
        k=(d-limits).argmin()
        if d[k]<limits[k]:
            errors.append(f'crossing {d[k]:.1f} @ E{int(p[i[k],4])} {p[i[k],3]/g.length*100:.1f}% / E{int(p[j[k],4])} {p[j[k],3]/g.length*100:.1f}%')
    return errors

if __name__=='__main__':
    import sys
    for r in load():
        if len(sys.argv)>1 and r.key not in sys.argv[1:]: continue
        rb=Ribbon(r)
        g=rb.build()
        if errors:=inspect(rb,g):print(r.key,' | '.join(errors))
