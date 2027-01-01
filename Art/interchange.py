"""Cross-sections at paired forks and short shared aprons.

The navigation graph gives a half width at each *centre*, which means that
two splines describing one Y can each include part of the neighbouring deck.
Where one side rises into a ramp, stop the lower surface at the foot of the
ramp. Keep both outer edges, the projected centre lines and lap distances.
"""
import numpy as np


# Link, shoulder (- left, + right), near and far station in metres from the
# start of this branch, distance from guide to separator, approach, release.
# The shared flat part remains wide. Neither end of the ramp itself is cut.
DIVIDERS = {
    'vc1':[(6,-1,76,108,5.64,28,21)],
    'om1':[(2,-1,96,132,5.27,24,25),
           (8,1,55,94,5.08,23,26),(14,1,76,113,5.14,25,24),
           (25,1,85,127,5.33,26,26)],
    'vj2':[(1,1,63,109,5.2,29,25),(15,1,64,108,5.17,27,24),
           (15,1,359,379,7.28,27,29)],
    'sc2':[(23,-1,48,88,5.23,26,25)],
    'sc1':[(21,1,12,43,5.13,13,22)],
    'ed1':[(3,-1,76,119,5.19,24,25),(17,1,94,141,5.16,22,22),
           (26,-1,89,131,5.15,23,25),(26,-1,797,832,6.51,24,24),
           (32,1,133,156,8.26,23,21)],
    'ed2':[(6,1,49,94,5.17,23,23),(21,-1,73,118,5.16,23,25)],
    'ic2':[(1,-1,74,122,5.2,27,27),
           (17,1,23,30,7.58,18,28),(18,-1,24,32,3.83,20,11),
           (17,1,207,218,5.1,29,22),(22,-1,37,68,3.98,16,20),
           (27,-1,14,46,5.14,15,24)],
    'om2':[(2,-1,91,135,5.21,21,24),(12,1,79,119,5.22,26,24),
           (29,-1,52,94,5.14,26,22)],
    'ic1':[(1,-1,78,112,5.13,27,28),(23,1,73,109,5.11,21,24)],
    'vj1':[(2,-1,83,129,5.14,26,23),(19,-1,64,109,5.17,25,21),
           (33,-1,53,101,5.05,24,27)]}


def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def unit(x):
    return x/np.maximum(np.linalg.norm(x,axis=1,keepdims=True),1e-8)


def seat(branch,reference,start,inner,outer,vertical=False):
    """Match the plane of the common throat in the first few metres.

    Splines that climb out of the same concave dip can disagree in height.
    Fit only Y and bank to the local reference plane. No lateral relocation
    of a station, endpoint edit, length change or change to a flying arc.
    """
    distance=branch.metric if start else branch.length-branch.metric
    ix=np.flatnonzero(distance<outer)
    weight=(1.-smooth(distance[ix],inner,outer))[:,None]
    p=branch.xyz[ix]
    delta=p[:,None]-reference.xyz[None,:]
    j=np.sum(delta*delta,axis=-1).argmin(axis=1)
    f=reference.forward[j]
    q=reference.metric[j]+np.sum((p-reference.xyz[j])*f,axis=1)
    project=lambda v: np.stack([np.interp(q,reference.metric,k) for k in v.T],axis=1)
    up=unit(project(reference.up))
    # On a vertical wall the downhill path must retain its altitude.
    # In that case blend just the roll as the road separates from the wall.
    if not vertical:
        if np.min(np.abs(up[:,1]))<.24:
            raise ValueError(f'vertical apron {branch.id}')
        height=np.sum((p-project(reference.xyz))*up,axis=1)/up[:,1]
        correction=-weight[:,0]*height
        correction[distance[ix]<.01]=0.
        branch.xyz[ix,1]+=correction
    normal=unit(up*weight+branch.up[ix]*(1.-weight))
    f=unit(np.gradient(branch.xyz,axis=0))
    f[0],f[-1]=branch.forward[0],branch.forward[-1]
    branch.forward[ix]=f[ix]
    branch.right[ix]=unit(np.cross(f[ix],normal))
    branch.up[ix]=unit(np.cross(branch.right[ix],f[ix]))


def shape(graph):
    edges=graph.links
    if graph.key=='om1':
        # The inside guide includes the low point of the dip, while the
        # outside one spans its whole length in a single chord.
        seat(edges[25],edges[24],True,22.,44.)
    if graph.key=='ic1':
        seat(edges[30],edges[29],False,23.,37.)
    if graph.key=='ic2':
        seat(edges[18],edges[17],True,14.,34.)
        seat(edges[22],edges[21],True,12.,27.,vertical=True)
        seat(edges[22],edges[17],False,17.,34.)
    for index,side,a,b,radius,taper,release in DIVIDERS.get(graph.key,[]):
        e=edges[index]
        s=e.metric
        alpha=smooth(s,a-taper,a)*(1.-smooth(s,b,b+release))
        alpha*=smooth(np.minimum(s,e.length-s),0.,10.)
        w=np.maximum(e.width-radius,0.)*alpha
        i=int(side>0)
        e.clip[:,i]=np.maximum(e.clip[:,i],np.round(w,4))


def splices(graph):
    """Connect the flat sheet to the bank with an expansion strip. Each
    pair of rows belongs to the actual edge meshes, including their bias.
    End under the first upstanding guard, never inside a free jump."""
    if graph.key!='ic2':return []
    pairs=[]
    for lower,i,higher,j,n in [(17,16,18,17,19),(17,111,22,20,22)]:
        a,b=graph.links[lower],graph.links[higher]
        assert not a.wall and not b.wall and not a.air and not b.air
        x=a.side(1)[i:i+n]
        y=b.side(-1)[j:j+n]
        assert np.max(np.linalg.norm(x-y,axis=1))<5.
        pairs.append([lower,i,higher,j,n])
    return pairs

# Sample the neighbouring spline along its own tangent. Orthographic XZ
# distance breaks down at the inverted merges and the two vertical splits.
# Offsets belong to the paving, not to the underlying layout. Eleven knots
# match the columns emitted by road_mesh.gd, from left sill to right sill.
COLUMNS=11

def elevations(e,f,start):
    distances=lambda v:v.metric if start else v.length-v.metric
    region=lambda v:np.flatnonzero(distances(v)<min(124.,v.length*.91))
    row=region(e)
    other=region(f)
    if min(len(row),len(other))<3:
        return None
    d=distances(e)[row]
    x=np.linspace(e.clip[row,0]-e.width[row],e.width[row]-e.clip[row,1],COLUMNS,axis=1)
    pts=(e.xyz[row,None]+e.right[row,None]*x[:,:,None]).reshape(-1,3)
    v=pts[:,None]-f.xyz[None,other]
    longitudinal=(v*f.forward[other]).sum(axis=2)
    # The first/last row at the common node remains exactly as surveyed.
    pairs=(longitudinal[:,1:]<=0.) & (longitudinal[:,:-1]>=0.)
    lengths=(v[:,:-1]**2).sum(axis=2)
    i=np.where(pairs,lengths,np.inf).argmin(axis=1)
    t=np.arange(len(i))
    frac=np.clip(longitudinal[t,i]/np.maximum(1e-8,longitudinal[t,i]-longitudinal[t,i+1]),0.,1.)
    j=other[i]
    def lerp(a):
        u=frac if a.ndim==1 else frac[:,None]
        return a[j]+u*(a[j+1]-a[j])
    normal=unit(lerp(f.up))
    offset=pts-lerp(f.xyz)
    right=unit(lerp(f.right))
    transverse=(offset*right).sum(axis=1)
    clearance=lerp(f.width)-np.abs(transverse)-np.where(transverse<0.,lerp(f.clip[:,0]),lerp(f.clip[:,1]))
    height=(offset*normal).sum(axis=1)
    alignment=(normal*np.repeat(e.up[row],COLUMNS,axis=0)).sum(axis=1)
    relative=lerp(distances(f))
    # Fall away beyond the shared patch. A car can straddle the joint,
    # including inside a concave turn. Keep a smooth shoulder on either side.
    weight=smooth(clearance,-8.,.5)*smooth(alignment,.78,.96)
    weight*=pairs.any(axis=1)*smooth(relative,0.,3.)*(1.-smooth(relative,93.,118.))
    weight*=np.repeat(smooth(d,0.,3.)*(1.-smooth(d,93.,118.)),COLUMNS)
    weight*=1.-smooth(np.abs(height),1.25,2.1)
    # Never drag the rising lip back down to a neighbouring straight.
    weight*=(1.-smooth(np.repeat(e.ramp[row],COLUMNS),0.,.44))*(1.-smooth(lerp(f.ramp),0.,.44))
    lift=-weight*height/(1.+np.maximum(0.,alignment))
    return row,lift.reshape(-1,COLUMNS),clearance.reshape(-1,COLUMNS)


def paving(graph):
    # Both ribbons meet halfway. Keep the second sheet's small depth bias
    # to avoid coplanar flicker underneath paint and contact shadows.
    for e in graph.links:
        e.apron=np.zeros([e.count,COLUMNS])
    groups=[(graph.outs,True),(graph.ins,False)]
    for junctions,start in groups:
        for incident in junctions.values():
            edges=[e for e in incident if not e.air and not e.wall]
            for a,l in enumerate(edges):
                for r in edges[a+1:]:
                    for e,f in ((l,r),(r,l)):
                        values=elevations(e,f,start)
                        if values is None:continue
                        row,lift,clearance=values
                        if np.max(np.abs(lift)*(clearance>-.7))<.021:continue
                        current=e.apron[row]
                        e.apron[row]=np.where(np.abs(lift)>np.abs(current),lift,current)
    for e in graph.links:
        if not e.apron.any():continue
        for axis in (0,1,0):
            pad=np.zeros((2,2),dtype=int)
            pad[axis]=1
            q=np.pad(e.apron,pad,mode='edge')
            e.apron=.5*e.apron+.25*(np.take(q,range(q.shape[axis]-2),axis)+np.take(q,range(2,q.shape[axis]),axis))
            e.apron[[0,-1]]=0.
        e.apron=np.round(e.apron,4)
        assert not np.any(e.apron[[0,-1]])
