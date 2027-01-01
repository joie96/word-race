"""Offline strip builder for road-sized scenery.

The game reads packed attributes, not the construction instructions. A hall
is split into a permanent silhouette and a second set of small fittings.
All dimensions are in metres. The shared shader uses the second UV pair
for a construction material and a local lighting coefficient.
"""
from collections import defaultdict
import struct
import numpy as np
from plan import UP, arclength, norm, unit, interp


def indices(h,w):
    i,j=np.mgrid[:h-1,:w-1]
    k=(i*w+j).ravel()
    return np.stack((k,k+1,k+w,k+w,k+1,k+w+1),axis=1).reshape(-1,3)


class Mesh:
    def __init__(self):
        self.items=defaultdict(list)
        self.bars=defaultdict(list)
        self.ori=None
        self.lights=[]
        self.motion=[]
        self.moving=0

    def drive(self,role,centre,axis,speed):
        """One local axis per articulated part, shared across both LODs.
        For a shuttle, centre is the displacement to the end of its run.
        """
        assert self.moving==0 and len(self.motion)<16
        assert abs(np.linalg.norm(axis)-1.)<1.e-5 and abs(speed)>0.
        self.motion.append((role,np.asarray(centre),axis,speed))
        self.moving=32*len(self.motion)

    def stop(self):
        self.moving=0

    def motors(self):
        assert self.moving==0
        # The mesh uses a local origin. Avoid large coordinates in the
        # vertex shader, particularly around the 5 km return loops.
        return [[role,*np.round(centre if role=='rail' else centre-self.ori,5),
                 *np.round(axis,7),round(rate,6)]
                for role,centre,axis,rate in self.motion]

    def strip(self,grid,paint,shade=1.,detail=0,uv=None,normal=None):
        p=np.asarray(grid)
        h,w=p.shape[:2]
        if normal is None:
            v,u=np.gradient(p,axis=(0,1))
            normal=unit(np.cross(v,u))
        if uv is None:
            a=arclength(p.mean(axis=0))
            b=np.r_[0.,norm(np.diff(p,axis=0)).mean(axis=1).cumsum()]
            # A closed ring's mean lies at its centre and is not a UV.
            if min(np.diff(a))<.001:
                a=np.r_[0.,norm(np.diff(p,axis=1)).mean(axis=0).cumsum()]
            uv=np.stack(np.meshgrid(a,b),axis=-1)
        uv2=np.stack(np.broadcast_arrays(np.asarray(paint)+self.moving,shade,np.ones((h,w)))[:2],axis=2)
        self.items[detail].append((p.reshape(-1,3),normal.reshape(-1,3),uv.reshape(-1,2),uv2.reshape(-1,2),indices(h,w)))

    def bar(self,p,q,width,depth,paint,axis=UP,shade=1.,detail=0):
        self.bars[detail].append((p,q,axis,width,depth,paint+self.moving,shade))

    def beams(self):
        # Vectorised eight-sided extrusion with narrow, actual bevels.
        for detail,items in self.bars.items():
            a,b,hint,w,h,coat,tone=map(np.asarray,zip(*items))
            along=unit(b-a)
            right=np.cross(along,hint)
            fix=norm(right)<.01
            right[fix]=np.cross(along[fix],[0.,0.,1.])
            right=unit(right)
            vert=np.cross(right,along)
            bevel=np.minimum(.15,np.minimum(w,h)*.18)
            w=w*.5
            h=h*.5
            x=np.stack((w-bevel,w,w,w-bevel,bevel-w,-w,-w,bevel-w),1)
            y=np.stack((h,h-bevel,bevel-h,-h,-h,bevel-h,h-bevel,h),1)
            section=x[:,:,None]*right[:,None]+y[:,:,None]*vert[:,None]
            p0,p1=a[:,None]+section,b[:,None]+section
            p=np.stack((p0,p1,np.roll(p1,-1,axis=1),np.roll(p0,-1,axis=1)),2)
            n=unit(np.cross(along[:,None],p[:,:,3]-p[:,:,0]))
            n=np.broadcast_to(n[:,:,None,:],p.shape)
            uv=np.zeros((*p.shape[:-1],2))
            uv[:,:,1:3,0]=norm(b-a)[:,None,None]
            uv[:,:,2:,1]=norm(p[:,:,0]-p[:,:,3])[:,:,None]
            tag=np.broadcast_to(np.column_stack([coat,tone])[:,None,None,:],uv.shape)
            tri=(np.arange(len(a)*8)[:,None]*4+np.array([0,1,2,0,2,3])).reshape(-1,3)
            self.items[detail].append((p.reshape(-1,3),n.reshape(-1,3),uv.reshape(-1,2),tag.reshape(-1,2),tri))
            # The same bevel at the end of the bar keeps silhouettes round.
            cap=np.concatenate([p0,p1])
            n=np.broadcast_to(np.vstack((-along,along))[:,None],cap.shape)
            uv=np.tile(np.stack([x,y],2),(2,1,1))
            tag=np.repeat(np.tile(np.column_stack([coat,tone]),(2,1))[:,None],8,axis=1)
            row=np.column_stack(([0]*6,np.arange(1,7),np.arange(2,8)))
            tri=(8*np.arange(len(cap))[:,None,None]+row).reshape(-1,3)
            self.items[detail].append((cap.reshape(-1,3),n.reshape(-1,3),uv.reshape(-1,2),tag.reshape(-1,2),tri))
        self.bars.clear()

    def batches(self):
        self.beams()
        for detail,items in sorted(self.items.items()):
            assert detail in (0,1),detail
            v,n,u,m,f=zip(*items)
            base=np.r_[0,np.cumsum(list(map(len,v)))]
            faces=np.vstack([i+j for i,j in zip(base,f)])
            p=np.vstack(v)
            normals=np.vstack(n)
            valid=norm(normals)>.4
            if not np.all(valid):normals[~valid]=UP
            assert np.isfinite(p).all()
            yield detail,p,normals,np.vstack(u),np.vstack(m),faces

    def encode(self,buf):
        layers=[]
        for detail,p,n,u,m,f in self.batches():
            # Match PackedVector{2,3}Array storage so the reader can upload
            # each attribute in one go. Keep positions local for the GPU.
            if self.ori is None:self.ori=np.round(.5*(p.max(0)+p.min(0)))
            offset=self.ori
            for array,code in [(p-offset,36),(n,36),(u,35),(m,35)]:
                buf.extend(struct.pack('<II',code,len(p)))
                buf.extend(array.astype('<f4').tobytes())
            buf.extend(f.astype('<i4').tobytes())
            layers.append([detail,len(p),int(f.size)])
        return layers


class Profile:
    """Horizontal transverse slices with locally varying width and rise.
    No partition between roads, even if a third exit or a jump is present.
    """
    def __init__(self,g,spec,half,height):
        self.g=g
        self.spec=spec
        edge=g.links[spec.road]
        self.fork=spec.a<0.
        self.aprons=[]
        if self.fork:
            assert len(edge.before)==1
            prev=edge.before[0]
            assert prev.action=='fork' and len(prev.after)>1 and not prev.air
            self.links=[prev]+prev.after
            self.a=max(spec.a,6.-prev.length)
            self.b=min(spec.b,min(t.length for t in prev.after)-8.)
            self.aprons.append((prev.id,prev.length+self.a,prev.length))
            self.aprons.extend((z.id,0.,self.b) for z in prev.after)
        else:
            assert not edge.air
            self.a,self.b=spec.a,spec.b
        self.length=self.b-self.a
        assert self.length>35.,spec
        # The plane of every section is vertical. A steep grade must not
        # rotate a pillar into another road below a bridge.
        x=self.grid(2.)
        points=[]
        if self.fork:
            before=interp(prev.metric,prev.xyz,prev.length+x)
            for e in prev.after:
                after=interp(e.metric,e.xyz,x)
                points.append(np.where(x[:,None]<0,before,after))
        else:
            points=self.reach(g,edge,x)
            if spec.twin>=0:
                # The upper branch is inverted. Align slices by the shared
                # plan view, not by race distance (the two rolls add length).
                top=g.links[spec.twin]
                dist=norm(points[0][:,None,::2]-top.xyz[None,:,::2])
                ids=dist.argmin(1)
                assert max(dist.min(1))<17 and np.min(top.up[ids,1])<-.94,spec
                s=top.metric[ids]
                assert np.all(np.diff(s)>=0),spec
                remap=top.xyz[ids,:].copy()
                remap[:,1]+=2.
                points.append(remap)
                self.aprons.append((top.id,s[0],s[-1]))
                half+=6.3 if spec.kind in ('reef','vent') else 1.6
        rim=np.stack(points)
        centre=rim.mean(0)
        # Multiple vertical levels must not swing a rib into the lower
        # road. Keep orientations tied to the primary curve at the split.
        guide=points[0] if not self.fork and len(points)>1 else centre
        f=unit(np.gradient(guide,axis=0)*[1.,0.,1.])
        # Suppress the small changes in the first few metres of a fork.
        win=np.hanning(15);win/=win.sum()
        f=unit(np.stack([np.convolve(np.pad(v,7,mode='edge'),win,mode='valid') for v in f.T],1))
        right=np.cross(f,UP)
        dx=((rim-centre)*right).sum(2)
        base=np.min(rim[:,:,1],axis=0)
        rise=np.ptp(rim[:,:,1],axis=0)
        centre[:,1]=base
        centre+=right*((dx.max(0)+dx.min(0))*.5)[:,None]
        # Expand to fit both the gates and the moving chase cameras.
        widths=half+.5*np.ptp(dx,axis=0)
        if not self.fork and len(points)>1:
            # Follow the outer envelope with a small allowance for the
            # diagonal approach at a wall, loop or airborne crossing.
            dist=abs(x[:,None]-x)
            widths=(widths[None,:]-.48*dist).max(axis=1)+3.
            low=(base[None,:]+.34*dist).min(axis=1)
            top=((base+rise)[None,:]-.38*dist).max(axis=1)
            centre[:,1]=low
            rise=top-low+2.5
        # A horizontal floor five metres below the centreline is too
        # close to a tilted shoulder, especially through a split which
        # rolls onto the ceiling. Project the entire driven envelope,
        # including its headroom, onto world up. Carry the extra reserve
        # through both portals so no step crosses the road at either end.
        below=0.
        above=0.
        outward=0.
        for i,a,b in self.aprons:
            e=g.links[i]
            use=(e.metric>=a-16.)&(e.metric<=b+16.)
            shoulder=np.abs(e.right[use,1])*(e.width[use]+1.6)+np.abs(e.forward[use,1])*2.4
            tilt=e.up[use,1]
            below=max(below,np.max(shoulder+np.where(tilt<0.,-9.*tilt,1.6*tilt)))
            above=max(above,np.max(shoulder+np.where(tilt<0.,-1.6*tilt,9.*tilt)))
            outward=max(outward,np.max(np.sqrt(np.clip(1.-tilt**2,0.,1.))))
        # An airborne landing also needs room for the suspension, the
        # descending boom camera and the low receiver under the high arc.
        landing=any(g.links[i].air for i,_,_ in self.aprons)
        drop=max(0.,below-3.85)+(3.2 if landing else 0.)
        centre[:,1]-=drop
        rise+=drop+max(0.,above-11.75)
        widths+=max(0.,outward-.22)*7.5
        self.samples=x
        self.data=np.column_stack([centre,right,widths,height+rise])
        self.anchors=[]
        for i,a,b in self.aprons:
            e=g.links[i]
            self.anchors.extend(interp(e.metric,e.xyz,np.linspace(a,b,2+round((b-a)/13.))))
        self.anchors=np.asarray(self.anchors)

    def reach(self,g,edge,x):
        """Survey an old gallery in metres along its through path.
        A new split under the same roof has a second set of sections.
        The close and distant landing trajectories also share one room.
        """
        i=edge.id
        if i in g.side_roads:
            middle,other,finish=g.side_roads[i]
            return self.parallel(g,edge,middle,other,finish,x)
        if i in g.launch_roads:
            upper,lower,apron,finish=g.launch_roads[i]
            return self.parallel(g,edge,upper,[lower,apron],finish,x)
        assert self.b<=edge.length,(self.spec,edge.length)
        self.links=[edge]
        self.aprons.append((edge.id,self.a,self.b))
        return [interp(edge.metric,edge.xyz,x)]

    def parallel(self,g,lead,middle,other,finish,x):
        # Distances on a second arm can be longer than the through road.
        # Preserve its own metre positions for shading/audio at both portals.
        lane=g.links[middle]
        last=g.links[finish]
        self.links=[]
        def spans(path,lo,hi):
            cursor=lo
            length=sum(e.length for e in path)
            scale=length/(hi-lo)
            for e in path:
                a=max(0.,(self.a-cursor)*scale)
                b=min(e.length,(self.b-cursor)*scale)
                if b-a>.1:
                    self.links.append(e)
                    self.aprons.append((e.id,a,b))
                cursor+=e.length/scale
        begin=lead.length
        end=begin+lane.length
        assert self.b<end+last.length
        spans([lead],0.,begin)
        spans([lane],begin,end)
        spans([last],end,end+last.length)
        primary=np.where((x<begin)[:,None],interp(lead.metric,lead.xyz,x),
                    np.where((x>end)[:,None],interp(last.metric,last.xyz,x-end),
                             interp(lane.metric,lane.xyz,x-begin)))
        if self.b<=begin-18. or self.a>=end+18.:return [primary]
        pieces=[g.links[j] for j in other]
        spans(pieces,begin,end)
        metric=np.r_[0.,np.cumsum(np.hstack([np.diff(e.metric) for e in pieces]))]
        u=(x-begin)/lane.length*metric[-1]
        def sample(rows):
            p=np.vstack([m[:-1] for m in rows]+[rows[-1][-1:]])
            return np.where(((x>=begin)&(x<=end))[:,None],interp(metric,p,u),primary)
        result=[primary,sample([e.xyz for e in pieces])]
        if any(e.wall for e in pieces):
            result.append(sample([e.side(e.wall) if e.wall else e.xyz for e in pieces]))
        return result


    def grid(self,step):
        return np.linspace(self.a,self.b,2+round((self.b-self.a)/step))

    def section(self,x):
        p=interp(self.samples,self.data,np.atleast_1d(x))
        centre=p[:,:3]
        right=unit(p[:,3:6])
        width=p[:,6]
        height=p[:,7]
        if np.isscalar(x):
            return centre[0],right[0],width[0],height[0]
        return centre,right,width,height

    def path(self,x,side=0.,dx=0.,v=0.,dy=0.):
        p,r,w,h=self.section(x)
        return p+np.asarray(side*w+dx)[...,None]*r+np.asarray(v*h+dy)[...,None]*UP

    def swept(self,x,outline):
        # Each vertex uses (fractional width, offset, fractional roof height,
        # offset) so mouldings follow both walls of a widening hall.
        p,r,w,h=self.section(x)
        sx,mx,sy,my=np.asarray(outline).T
        return p[:,None,:]+(w[:,None]*sx+mx)[:,:,None]*r[:,None,:]+(h[:,None]*sy+my)[:,:,None]*UP
