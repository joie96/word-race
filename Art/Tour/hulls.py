"""Bake a watertight envelope around a union of race corridors.

Each sphere sweeps a clearance volume. Surface nets integrate these in a
single coordinate system, so a four-way junction or two jump arcs can never
leave glass in the middle. Generate only the outer skin, not the partitions.
Output is read directly by pressure_hull.gd. No volume meshing in the game.
"""
from pathlib import Path
import argparse, json, struct, time
import numpy as np
from plan import ROOT, load, unit, norm, smooth
from ribbon import Ribbon
from pressure import LOCKS, spans, bore

DEST=ROOT/'Game/assets/Scenery/Pressure'
# Smaller than a car length. Smaller surface elements around the coiled gallery.
STEP=1.86
# Enclosed steel vaults and luminous currents interleaved with clear galleries.
# Intervals are in shared race metres. Never close a marine viewing window.
# Finish cladding before either side of a join loses its local radial frame.
# At shared forks a continuous glass skin replaces two competing tile charts.
CHAMBERS={
    'u03':[(824,970,'current'),(1320,1425,'steel'),(2244,2388,'steel')],
    'u04':[(920,1096,'current'),(1786,1927,'steel'),(2851,3011,'steel'),(3481,3672,'current'),
           (4868,4948,'steel')],
    'u05':[(779,938,'steel'),(1619,1757,'steel'),(3365,3610,'current'),(4632,4758,'steel'),
           (4836,4962,'current')],
    'u06':[(787,973,'current'),(1745,1870,'steel'),(2531,2715,'steel'),
           (3387,3479,'current'),(5057,5193,'steel'),(5411,5569,'current')],
    'u09':[(812,971,'current'),(2043,2144,'steel'),(2800,2945,'steel'),
           (4278,4460,'steel'),(4871,4952,'current'),(5470,5562,'current'),(6251,6424,'steel')],
    'u10':[(311,480,'current'),(1087,1267,'steel'),(1835,1995,'steel'),
           (2688,2798,'steel'),(3733,3874,'current'),(7932,8115,'steel')],
}

def seeds(rb,g,plan):
    r=rb.route
    result=[]
    slabs=[]
    # centre, radius, both transported transverse axes, longitudinal vector,
    # course metre, end-plane id + 1 and seam confidence.
    def sweep(e,i,pos,radius,coverage=1.,door=0):
        result.append(np.column_stack((pos, np.broadcast_to(radius,len(i)),
            e.right[i],e.up[i],e.forward[i]*e.ratio,e.start+e.metric[i]*e.ratio,
            np.broadcast_to(door,len(i)),np.broadcast_to(coverage,len(i)),np.full(len(i),e.id),i)))
    routes=set()
    for link,a,b in plan['runs']:
        e=g.links[link]
        routes.add(link)
        i=np.flatnonzero((e.metric>=a-12.)&(e.metric<=b+12.))
        x=e.metric[i]
        ids=np.zeros(len(i),int)
        for t,sign in [(a,1),(b,-1)]:
            if min(t,e.length-t)<.001:continue
            u=t/e.length*(e.count-1)
            k=int(u)
            v=u-k
            origin=(e.xyz[k]+1.35*e.up[k])*(1.-v)+(e.xyz[k+1]+1.35*e.up[k+1])*v
            direction=unit(e.forward[k]*(1.-v)+e.forward[k+1]*v)*sign
            slabs.append((origin,direction))
            ids[abs(x-t)<48.]=len(slabs)
        # Simple link boundaries share their local coordinate frame.
        # A discontinuous clock at the finish line still needs a break.
        incoming=len(e.before)==1 and len(e.before[0].after)==1 and e.start>1.
        outgoing=len(e.after)==1 and len(e.after[0].before)==1 and e.after[0].start>1.
        confidence=smooth(2.,16.,np.minimum(x if not incoming else x+16.,
                                            (e.length-x) if not outgoing else (e.length-x)+16.))
        center=e.xyz[i]+1.35*e.up[i]
        # Fit the 15.6 m cast hoops precisely. The transition outside the cast
        # section leaves the extra clearance required by the next road.
        radius=bore(rb,e,i)
        if e.air:
            radius[:]=19.25
            confidence[:]=0.
        if e.wall:
            rise=e.side(e.wall)[i]-center
            high=np.flatnonzero(abs(e.lift[i])>.06)
            confidence*=smooth(.42,.0,np.abs(e.lift[i]))
            for blend in (.37,.72,1.):
                sweep(e,i[high],(center+rise*blend)[high],14.8,0.)
        sweep(e,i,center,radius,confidence,ids)
    for high,low in rb.air_pairs:
        if high not in routes:continue
        hi,lo=g.links[high],g.links[low]
        # Every power level may land on the way down. Sweep the full vertical
        # section between both parabolas and the catch deck below the bridge.
        i=np.arange(hi.count)
        d=norm((hi.xyz-hi.xyz[:1])[:,::2])
        short=norm((lo.xyz-lo.xyz[:1])[:,::2])
        bottom=np.interp(d,short,lo.xyz[:,1])
        for weight in (.19,.39,.61,.8,1.):
            p=hi.xyz.copy()
            p[:,1]+=np.minimum(bottom-p[:,1],0.)*weight+1.35
            keep=np.flatnonzero(bottom<hi.xyz[:,1]-2.)
            sweep(hi,i[keep],p[keep],18.8,0.)
    # The upper and lower roads of the roll share one viewing chamber.
    for link,(kind,begin,end) in rb.tricks.items():
        if kind!='mirror':continue
        hi=g.links[link]
        lo=next(e for e in hi.before[0].after if e.id!=link)
        idx=np.flatnonzero((hi.metric>begin-62.)&(hi.metric<end+62.))
        lower=next(path for path in rb.alt if path[0]==lo.id)
        low_pos=np.vstack([g.links[j].xyz for j in lower])
        low_up=np.vstack([g.links[j].up for j in lower])
        near=norm(hi.xyz[idx,None,::2]-low_pos[None,:,::2]).argmin(axis=1)
        for blend in (.33,.67):
            mid=(1.-blend)*(hi.xyz[idx]+1.35*hi.up[idx])+blend*(low_pos[near]+1.35*low_up[near])
            sweep(hi,idx,mid,17.4,0.)
    assert all(len(s)>0 for s in result)
    return np.vstack(result).astype('f4'),slabs

def volume(seed):
    p=seed[:,:3]
    base=np.floor((p.min(axis=0)-27.)/STEP)*STEP
    size=np.ceil((p.max(axis=0)+27.-base)/STEP).astype(int)
    assert np.prod(size)<185_000_000 and len(seed)<65535
    axes=[start+np.arange(int(end),dtype='f4')*STEP for start,end in zip(base,size)]
    field=np.full(size,5000.,dtype='f4')
    owners=np.zeros(size,dtype='u2')
    for index,(x,y,z,rad) in enumerate(seed[:,:4]):
        lo,hi=np.round((seed[index,:3]+np.array([[-1.],[1.]])*(rad+5.)-base)/STEP).astype(int)
        cut=tuple(slice(a,b+1) for a,b in zip(lo,hi))
        a,b,c=[line[r] for line,r in zip(axes,cut)]
        squared=((a[:,None,None]-x)**2+(b[None,:,None]-y)**2)+(c[None,None,:]-z)**2-rad**2
        old=field[cut]
        np.copyto(owners[cut],np.uint16(index),where=squared<old)
        np.minimum(old,squared,out=old)
    join_throats(field)
    return base,field,owners

def join_throats(field):
    """Where two lobes meet at a grazing angle a grid square may have
    alternating signs. Joining the *interior* diagonal maintains clearance
    and prevents four polygons sharing an edge. Propagate only around the
    changed nodes, without changing ordinary circles or their normals.
    """
    inside=field<0.
    strides=np.array(field.strides)//4
    changes=[]
    quads=[]
    for axis in range(3):
        a,b=strides[(axis+1)%3],strides[(axis+2)%3]
        q=np.array([0,a,a+b,b])
        quads.append(q)
        block=np.moveaxis(inside,axis,0)
        i,j,k=np.nonzero(block[:,:-1,:-1]!=block[:,1:,:-1])
        use=(block[i,j,k]==block[i,j+1,k+1])&(block[i,j+1,k]==block[i,j,k+1])
        if use.any():
            d=np.moveaxis(inside,axis,0).strides
            changes.append((d[0]*i[use]+d[1]*j[use]+d[2]*k[use])[:,None]+q)
    if not changes:return
    flat=field.ravel()
    work=np.vstack(changes)
    for step in range(96):
        if not len(work):return
        values=flat[work]
        nearest=np.where(values>=0.,values,np.inf).argmin(axis=1)
        hits=np.unique(work[np.arange(len(work)),nearest])
        flat[hits]=-np.clip(flat[hits]*.4,1.8,8.)
        local=np.concatenate([np.unique(hits[:,None]-q)[:,None]+q for q in quads])
        a,b,c,d=(flat[local]<0.).T
        work=local[(a==c)&(b==d)&(a!=b)]
    raise ValueError('Unresolved hull boundary')

def surface(field):
    """One indexed vertex per cut cell. A sign-changing edge of the volume
    generates one face, accumulated over its four incident cells.
    """
    shape=np.array(field.shape)
    dn=np.array(field.strides,dtype='i4')//4
    ids=[]; locations=[]
    for a in range(3):
        size=shape.copy()
        size[a]-=1
        b,c=dn[(a+1)%3],dn[(a+2)%3]
        q=np.array([0,-b,-b-c,-c],dtype='i4')
        for left in range(0,size[0],36):
            right=min(size[0],left+36)
            lo=[slice(0,n) for n in size]
            lo[0]=slice(left,right)
            hi=lo.copy()
            hi[a]=slice(lo[a].start+1,lo[a].stop+1)
            now=field[tuple(lo)]
            later=field[tuple(hi)]
            f=np.nonzero((now<0.)!=(later<0.))
            if not len(f[0]):continue
            start=now[f]
            t=start/(start-later[f])
            corners=np.array(f,dtype='i4').T
            corners[:,0]+=left
            quad=(corners@dn)[:,None]+q
            flip=start>0.
            quad[flip]=quad[flip,::-1]
            ids.append(quad)
            p=corners.astype('f4')
            p[:,a]+=t
            locations.append(p)
    raw=np.vstack(ids)
    cell,flat=np.unique(raw.ravel(),return_inverse=True)
    faces=flat.reshape(raw.shape).astype('i4')
    count=np.bincount(flat)
    xyz=np.column_stack([np.bincount(flat,np.repeat(pos,4))/count for pos in np.vstack(locations).T])
    # Trilinear gradient integrated over the destination cell.
    d=field.ravel()
    normals=[]
    for a in range(3):
        b,c=dn[(a+1)%3],dn[(a+2)%3]
        g=cell[:,None]+[0,b,b+c,c]
        normals.append((d[g+dn[a]]-d[g]).sum(axis=1))
    n=unit(np.column_stack(normals))
    assert np.isfinite(n).all()
    return xyz,n,faces

def frames(metre,trust):
    # A fork can have two independent charts on opposite sides of its
    # roof. Never draw half of a circular strap across the shared glass.
    # A node every 24 m covers both the 48 m straps and the cables
    # between them. Keep a flat 10 m window round each strap for AA.
    doubtful=np.sort(metre[trust<.999])
    if not len(doubtful):return trust
    nodes=metre/24.
    left=np.floor(nodes)
    def intact(x):
        return np.searchsorted(doubtful,x+16.)==np.searchsorted(doubtful,x-16.)
    weight=smooth(10.,14.,24.*(nodes-left))
    return np.minimum(trust,intact(24.*left)*(1.-weight)+intact(24.*(left+1))*weight)


def tied_rails(metre,rails,collars):
    """Stop a cable where it meets a full hoop, never over a junction."""
    which=np.floor(metre/48.).astype(int)
    across=np.abs(metre-np.round(metre/48.)*48.)<3.
    loose=(rails<.998)|(across&(collars<.998))
    gaps=np.sort(metre[loose])
    k=np.unique(which)
    spans=k[np.searchsorted(gaps,k*48.-1.4)==np.searchsorted(gaps,k*48.+49.4)]
    if not len(spans):return np.zeros_like(rails)
    phase=metre-48.*which
    intact=np.isin(which,spans)
    taper=smooth(2.5,0.,phase)*np.isin(which-1,spans)+smooth(45.5,48.,phase)*np.isin(which+1,spans)
    return np.minimum(rails,np.where(intact,1.,taper))

def vaults(points,quads,metre,paint,rail,period):
    # A branch has one position for each point on the skin, but two choices
    # of lane and angle near the roof. Transport only the continuous station
    # across that ridge. Port windows and the axial spars keep their own UVs.
    a=quads.ravel()
    b=np.roll(quads,1,axis=1).ravel()
    # Do not interpolate across the start line or between remote loops.
    delta=np.abs(metre[a]-metre[b])
    cut=delta>min(period*.25,56.)
    trouble=np.zeros(len(points),bool)
    trouble[a[cut]]=True
    trouble[b[cut]]=True
    # Diffuse on the welded outer mesh, before it is split into render cells.
    keep=(~cut)&(~paint[a])&(rail[a]<.01)
    x=a[keep]
    y=b[keep]
    weight=1./np.maximum(.3,norm(points[x]-points[y]))
    ids,inverse=np.unique(x,return_inverse=True)
    total=np.bincount(inverse,weights=weight)
    s=metre.astype('f8')
    for _ in range(48):
        smooth_s=np.bincount(inverse,weights=weight*s[y])/total
        s[ids]+=.71*(smooth_s-s[ids])
    # Find potential folds and steeply sheared bands after unwrapping.
    strain=np.ptp(s[quads],axis=1)
    trouble[quads[strain>5.85].ravel()]=True
    collar=frames(s,(~trouble).astype('f4'))
    return s,collar


def mapping(g,key,seed,slabs,base,field,owners):
    vox,n,faces=surface(field)
    own=owners[tuple(np.rint(vox).astype(int).T)]
    v=seed[own]
    points=base+vox*STEP
    delta=points-v[:,:3]
    metre=v[:,13]+(delta*v[:,10:13]).sum(axis=1)
    radial=np.column_stack([(delta*v[:,a:a+3]).sum(axis=1) for a in (4,7)])
    # The nearest grid node only identifies the local branch. Reproject
    # onto its true continuous station. Otherwise the collars wobble up to
    # a metre on the inside of a tight, banked corner.
    for e in g.links:
        use=np.flatnonzero((v[:,16]==e.id)&(v[:,15]>.001))
        if not len(use):continue
        index=v[use,17].astype('f8')
        frame=np.column_stack([e.xyz+1.35*e.up,e.forward,e.right,e.up])
        along=(e.count-1)/e.length
        for _ in range(3):
            i=np.minimum(index.astype(int),e.count-2)
            line=frame[i]
            slope=frame[i+1]-line
            at=line+slope*(index-i)[:,None]
            delta=points[use]-at[:,:3]
            error=(delta*at[:,3:6]).sum(axis=1)
            rate=(slope[:,:3]*at[:,3:6]-delta*slope[:,3:6]).sum(axis=1)
            index=np.clip(index+np.clip(error/np.maximum(rate,.32),-1.6,1.6),0.,e.count-1.)
        metre[use]=e.start+(index/along)*e.ratio
        for channel,start in enumerate((6,9)):
            radial[use,channel]=(delta*at[:,start:start+3]).sum(axis=1)
    radial/=np.maximum(norm(radial),.1)[:,None]
    inside=np.full(len(points),54.)
    for j,(origin,axis) in enumerate(slabs):
        mask=v[:,14]==j+1
        inside[mask]=(points[mask]-origin)@axis
    # Keep the straddling triangles for an exactly planar cut in the shader.
    faces=faces[inside[faces].max(axis=1)>-.01]
    trust=v[:,15].copy()
    # Do not draw a warped seam over an intersecting branch or over lap zero.
    bad=(np.ptp(metre[faces],axis=1)>7.)|(np.ptp(radial[faces],axis=1).max(axis=1)>.55)
    breaks=np.unique(faces[bad])
    affected=np.zeros(len(v),bool);affected[breaks]=True
    for shade in (0.,.04,.24,.63):
        if not len(breaks):break
        trust[affected]=np.minimum(trust[affected],shade)
        affected[faces[np.any(affected[faces],axis=1)].ravel()]=True
    steel=np.zeros(len(v))
    current=np.zeros(len(v))
    for a,b,mode in CHAMBERS[key]:
        mix=smooth(-6.,6.,np.minimum(metre-a,b-metre))
        influence=steel if mode=='steel' else current
        np.maximum(influence,mix,out=influence)
    # A distant part of the track can come close in world space. Keep the
    # glazing clear along such a seam, especially at facing mirrored lanes.
    # A broken chart should never cut a slit through a steel plate or a
    # current. Move the entire section when editing its road, not single UVs.
    paint=(steel>0.)|(current>0.)
    assert np.all(trust[paint]>.998), (key,'cladding over a junction',metre[paint&(trust<=.998)][:6])
    rails=frames(metre,trust)
    metre,collars=vaults(points,faces,metre,paint,rails,g.length)
    rails=tied_rails(metre,rails,collars)
    color=np.column_stack([rails,steel,current,collars])
    # Switch diagonal for a less skewed quad near contact ridges.
    q=points[faces]
    swap=norm(q[:,1]-q[:,3])<norm(q[:,0]-q[:,2])
    faces[swap]=np.roll(faces[swap],1,axis=1)
    indices=faces[:,[0,1,2,2,3,0]].reshape(-1,3)
    return points,-n,np.column_stack([metre,inside]),radial,color,indices

def tideline(seed,level,slabs):
    """Value and derivative of the same volume at mean sea level. The shader
    evaluates it at the displaced triangle, including crests and troughs.
    """
    step=1.36
    wet=seed[abs(seed[:,1]-level)<seed[:,3]+23.]
    if not len(wet):return [],b''
    low=np.floor((wet[:,[0,2]].min(axis=0)-50.)/step)*step
    width,height=np.ceil((wet[:,[0,2]].max(axis=0)+50.-low)/step).astype(int)
    a=low[0]+np.arange(width)*step
    b=low[1]+np.arange(height)*step
    value=np.full((height,width),1300.)
    slope=np.zeros_like(value)
    for row in wet:
        x,y,z,r=row[:4]
        ix,iz=np.rint(([x,z]-low)/step).astype(int)
        col=slice(ix-32,ix+33)
        line=slice(iz-32,iz+33)
        delta=level-y
        k=(b[line,None]-z)**2+(a[None,col]-x)**2+delta*delta-r*r
        if row[14]:
            origin,direction=slabs[int(row[14])-1]
            lip=(a[None,col]-origin[0])*direction[0]+(level-origin[1])*direction[1]+(b[line,None]-origin[2])*direction[2]
            k=np.maximum(k,-lip*32.)
        old=value[line,col]
        np.copyto(slope[line,col],2.*delta,where=k<old)
        np.minimum(old,k,out=old)
    pixels=np.dstack(((value+480.)/1780.,(slope+88.)/176.))
    return [int(width),int(height),float(low[0]-.5*step),float(low[1]-.5*step),step],np.clip(np.rint(pixels*255),0,255).astype('u1').tobytes()

def pack(g,key,plan,slabs,base,field,owners,seed):
    pos,n,uv,angle,color,faces=mapping(g,key,seed,slabs,base,field,owners)
    assert np.isfinite(pos).all()
    water,pixels=tideline(seed,plan['level'],slabs)
    # Spatial sections are remapped from the *same* surface after clipping.
    # Shared vertices and normals remain bit-identical along the boundaries.
    cells=np.floor((pos[faces].mean(axis=1)-base)/[176.,128.,176.]).astype('i4')
    ids,cells=np.unique(cells[:,0]+64*cells[:,1]+4096*cells[:,2],return_inverse=True)
    order=np.argsort(cells,kind='stable')
    batches=[]
    buf=bytearray(pixels)
    for part in np.split(order,np.cumsum(np.bincount(cells))[:-1]):
        group,indices=np.unique(faces[part].ravel(),return_inverse=True)
        batches.append([len(group),len(indices)])
        # Native PackedVector3/2Array headers so the game can read each
        # attribute in one go, without a per-vertex GDScript conversion.
        for data,tag in [(pos,36),(n,36),(uv,35),(angle,35)]:
            buf.extend(struct.pack('<II',tag,len(group)))
            buf.extend(data[group].astype('<f4').tobytes())
        buf.extend(np.rint(color[group]*255.).astype('u1').tobytes())
        buf.extend(indices.astype('<i4').tobytes())
    header=dict(course=key,level=plan['level'],profile=plan['runs'],tide=water,batches=batches,
                doors=len(slabs),step=STEP,sections=CHAMBERS[key],triangles=len(faces))
    data=json.dumps(header,separators=(',',':')).encode('utf-8')
    data+=bytes((-len(data))%4)
    return b'WRH1'+struct.pack('<I',len(data))+data+buf,header

def generate(r):
    rb=Ribbon(r)
    g=rb.build()
    plan=spans(rb,g)
    seed,slabs=seeds(rb,g,plan)
    base,field,owners=volume(seed)
    return pack(g,r.key,plan,slabs,base,field,owners,seed)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('courses',nargs='*')
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    assert set(args.courses)<=set(LOCKS)
    DEST.mkdir(parents=True,exist_ok=True)
    for route in load():
        if route.key not in (args.courses or LOCKS):continue
        then=time.perf_counter()
        raw,header=generate(route)
        out=DEST/(route.key+'.scape')
        if args.check:assert raw==out.read_bytes(),out
        else:out.write_bytes(raw)
        print('%s %d doors, %d draw cells, %d triangles, %.1f MB, %.2fs' %
            (route.key,header['doors'],len(header['batches']),header['triangles'],1e-6*len(raw),time.perf_counter()-then),flush=True)
