"""Compile the signed survey in routes.txt into WRG2. Uses the same surface,
guardrails, dynamic jumps, switch relays and contact tests as the classic tracks.
"""
import sys
from plan import *
sys.path.insert(0,str(HERE.parent))
import roads

def frame_tangent(p):
    t=np.gradient(p,axis=0)
    t[0]=t[-1]=.5*(p[1]-p[-2])
    return unit(t)

def arc(p,w,bank,tangent):
    # Banking is authored about the forward axis, even through a complete roll.
    f=unit(np.gradient(p,axis=0))
    f[[0,-1]]=tangent
    side=unit(np.cross(f,UP))
    up=np.cross(side,f)*np.cos(bank[:,None])+side*np.sin(bank[:,None])
    return np.column_stack((p,f,up,w))

def shoulder(x):
    return smooth(0,1,x)

FIRST_RAMP_GRADE={'c07':(175,-.09)}
# Metres measured from the far touchdown, indexed by event, not by lap.
# Let both trajectories get their steering back before tightening the radius.
# The underwater descent has its own vertical easing, independent of plan.
TOUCHDOWN_RUNS={
    # Straight catch, end of blend, finish matching the local grade
    ('u06',0):(64,251,201),
    ('s09',0):(15,172,103),
    ('v10',0):(18,114,103),
}
# The lower landing can extend beyond the short arc on partial thrust.
# Its sideways detour must start beyond the last point of contact.
LOWER_CLEAR={('u10',1):48, ('s09',0):24}


class Ribbon:
    def __init__(self,r):
        self.route=r
        self.rng=np.random.default_rng(r.seed+3)
        p,self.events=survey(r)
        import pressure
        pressure.shoreline(r.key,p)
        self.p=p
        self.lines=[]
        self.table=[]
        self.alt=[]
        self.gated=[]
        self.shots=[]
        self.air_pairs=[]
        self.incomplete=[]
        self.main=[]
        self.next=0
        self.special={}
        self.switches=[]
        self.d=np.arange(r.size+1)
        self.width=11.66-r.number*.202+.35*np.sin(2*np.pi*(3*self.d/r.size+.16))
        self.width+=.86*(1-smooth(55,145,np.minimum(self.d,r.size-self.d)))
        self.reshape()
        self.sectors()
        import split_ramps
        split_ramps.apply(self)
        import aerobatics
        aerobatics.apply(self)
        import steep
        steep.apply(self)
        import causeways
        causeways.apply(self)
        import interlace
        interlace.apply(self)
        import tandem
        tandem.apply(self)
        import crossovers
        crossovers.apply(self)
        import bends
        bends.apply(self)
        aerobatics.extend(self)
        steep.tighten(self)
        import junctions
        junctions.apply(self)
        import succession
        succession.apply(self)
        split_ramps.fit_aprons(self)

    def reshape(self):
        p=self.p
        d=self.d
        fade=np.ones(len(p))
        for e in self.events:
            t=e.kind.lower()
            a,b=e.at,e.b
            if t in 'sh':
                # One physical take-off. A short arc ends on the approach
                # apron or under the bridge. Long and short flights use
                # precisely the same axis all the way to touchdown.
                z=a+e.run
                w=self.width[a]
                self.width+= (w-self.width)*smooth(a-60,a,d)*smooth(z+55,z,d)
                slope=unit((p[z]-p[a])*[1,0,1])
                dist=norm((p[z]-p[a])*[1,0,1])
                delta=(p[z,1]-p[a,1])
                end_y=p[a,1]+np.clip(delta,-28.,21.)
                e.lip_y=max(end_y-10,p[a,1]+9.8)
                e.high_y=end_y+(8. if t=='h' else 0)
                if t=='h':
                    e.high_y+=np.clip(.36*(p[e.b,1]-e.high_y),-7.,11.)
                e.low_y=e.high_y-(21. if t=='h' else 0)
                pos=p[a]+np.outer((d-a)*dist/e.run,slope)
                # A fast bend may need more room to unwind the steering.
                # Reserve a straight final run-in in the authored direction,
                # outside a preceding split or a landing. The last part of
                # a wall/cover can turn gently into the same sweep.
                lead,straight=84,6
                if e.index in self.route.runways:
                    straight=self.route.runways[e.index]
                    lead=min(84+2*straight,a-45)
                    if e.index:
                        prev=self.events[e.index-1]
                        margin=-48 if prev.kind.lower() in 'lrt' else 8
                        lead=min(lead,a-prev.b-margin)
                    assert lead>=straight+68,(self.route.key,e.index,lead,straight)
                catch,exit_run,fall=TOUCHDOWN_RUNS.get((self.route.key,e.index),(6,76,103))
                blend=smooth(a-lead,a-straight,d)*smooth(z+exit_run,z+catch,d)
                p[:,[0,2]]+=(pos-p)[:,[0,2]]*blend[:,None]
                # Ease into the lip from 48m out. Last section is pitched
                # at 1:2. Leave a flat, straight catch deck on both levels.
                base=e.lip_y-10.0
                t0=np.clip((d-a+40)/40.,0,1)
                lip=base+10*t0*t0
                # Take the dip before Redstone Rush's first ramp into the braking zone.
                # Match both the incoming grade and the slope at the foot.
                # All other ramps keep their original height profile.
                transition=FIRST_RAMP_GRADE.get(self.route.key) if not e.index else None
                if transition:
                    reach,grade=transition
                    start=a-reach
                    end=a-40
                    entry=p[start,1]-p[start-1,1]
                    average=(base-20.*grade-p[start,1])/(end-start)
                    s=d[start:end]-start
                    u=s/(end-start)
                    p[start:end,1]=p[start,1]+s*(entry*(1.-u)**2+average*u*(3.-2.*u)-grade*u*(1.-u))
                    p[end:a+1,1]=(lip-20.*grade*(1.-t0)**2)[end:a+1]
                else:
                    p[:,1]+=(lip-p[:,1])*smooth(a-88,a-35,d)*(d<=a)
                p[:,1]+=(e.high_y-p[:,1])*smooth(z+fall,z+17,d)*(d>a)
                fade*=1-smooth(a-93,a-32,d)*smooth(z+75,z+22,d)
            if t=='q':
                self.width+=.72*smooth(a-18,a+55,d)*smooth(b+18,b-55,d)
            if t=='b' or t=='h':
                # Fork and merge noses share a plane. In particular there
                # must be no sliver of raised asphalt between the two rails.
                for k in ([a,b] if t=='b' else [b]):
                    q=abs(d-k)
                    blend=smooth(165,36,q)
                    p[:,1]+=(p[k,1]-p[:,1])*blend
                    fade*=1-smooth(134,78,q)
            if t in 'lr':
                fade*=1-.8*smooth(a-55,a+45,d)*smooth(b+55,b-45,d)
        # A nearby fork can still influence the end of the previous jump
        # through its 165 m approach. Keep the common apron pinned to the
        # ballistic touchdown, then resume the climb toward the divide.
        for e in self.events:
            if e.kind!='s':continue
            z=e.at+e.run
            if abs(p[z,1]-e.high_y)>.0001 or abs(p[z-e.gap,1]-e.low_y)>.0001:
                hi=z+67
                y=z-e.gap
                p[y:hi,1]+=(e.high_y-p[y:hi,1])*smooth(hi,z+16,d[y:hi])
        self.f=frame_tangent(p)
        turn=(np.gradient(self.f,axis=0)*unit(np.cross(self.f,UP))).sum(axis=1)
        # Exclude open water / air chords from the camber solver.
        turn=np.clip(turn,-.022,.022)
        turn=soften(turn[:-1],22)
        turn=np.r_[turn,turn[0]]
        # The tyre steering carries the bend. Save a deliberate bank
        # for one sustained curve on selected courses. A broad bell
        # keeps the deck quiet in the reversals either side of it.
        pockets={'w05':.25,'w08':.22,'u04':.74,'u09':.62,'e07':.93,
                 's04':.57,'s10':.18,'j04':.67,'j10':.77,'o06':.15,
                 'v06':.61,'c02':.21,'c08':.82}
        centre=pockets.get(self.route.key,-2)*self.route.size
        sweep=smooth(256,63,abs(d-centre))
        bank=np.arctan(turn*(11.+sweep*26.))
        self.bank=np.clip(bank,-.197-.24*sweep,.197+.24*sweep)*fade
        for e in self.events:
            if e.kind=='q':
                u=np.clip((d-e.at)/(e.b-e.at),0.,1.)
                self.bank+=e.side*2*np.pi*(u-.7*np.sin(u*2*np.pi)/(2*np.pi))

    def node(self):
        self.next+=1
        return self.next

    def append(self,a,b,stations,alt=False,**attrs):
        i=len(self.lines)
        if not alt:self.main.append(i)
        self.lines.append(dict(a=a,b=b,stations=stations.tolist(),**attrs))
        return i

    def section(self,a,b,x,z,p=None,width=None,bank=None,alt=False,**attrs):
        assert z>x
        pts=self.p[x:z+1] if p is None else p
        w=self.width[x:z+1] if width is None else width
        rot=self.bank[x:z+1] if bank is None else bank
        st=arc(pts,w,rot,self.f[[x,z]])
        # Thin the metre survey to arc controls. The underlying WRG2 sectors
        # are then rebuilt with the same step as the classic cup (1.60 m).
        count=max(2,math.ceil((z-x)/6.))
        return self.append(a,b,st[np.rint(np.linspace(0,z-x,count+1)).astype(int)],alt,**attrs)

    def fork(self,e,a,b):
        x,z=e.at,e.b
        if self.route.survey:
            from divides import crossing, banked
            edge,cut,fade=crossing(self,e)
            w=self.width[x:z+1]
            main=self.section(a,b,x,z,edge,w+.55*fade,banked(self,e,edge,fade,upper=True))
            alt=self.section(a,b,x,z,cut,w-1.82*fade,banked(self,e,cut,fade),alt=True)
            self.alt.append([alt])
            if e.kind=='B':self.gated.append((alt,e.side))
            return main
        p=self.p[x:z+1]
        q=np.linspace(0.,1.,len(p))
        bell=np.sin(q*np.pi)**2
        w=self.width[x:z+1]
        # Shift the main route to the outside of the bend. The second
        # road cuts across it. Fixed chord normal avoids pinching a curve.
        side=unit(np.cross(p[-1]-p[0],UP))*e.side
        tight=1.-norm(p[-1]-p[0])/(z-x)
        outer=max(23.,54.-tight*105)
        inside=64-outer
        blend=smooth(.29,.48,q)*smooth(.71,.52,q)
        edge=p-np.outer(bell,side*outer)
        cut=p+np.outer(bell,side*inside)
        riser=p[0,1]+(p[-1,1]-p[0,1])*smooth(.224,.776,q)
        edge[:,1]=riser
        cut[:,1]=riser-blend*3.
        # Extra clearance for the centre of an S where the chord would
        # point along the road instead of across it.
        widen=1.1-.6*self.route.number/10.
        main=self.section(a,b,x,z,edge,w+.55*bell)
        alt=self.section(a,b,x,z,cut,w-(widen+1.6)*bell,alt=True)
        self.alt.append([alt])
        if e.kind=='B':self.gated.append((alt,e.side))
        return main

    def launch(self,e,a,b):
        x=e.at
        z=x+e.run
        y=z-e.gap
        high=self.node() if e.kind=='h' else b
        low=self.node()
        p=self.p
        w=self.width
        def pose(k,height):
            f=unit(self.f[k]*[1.,0.,1.])
            return np.r_[p[k,0],height,p[k,2],f,UP,w[k]]
        lip=pose(x,e.lip_y)
        top=pose(z,e.high_y)
        base=pose(y,e.low_y)
        # Vary hang time with jump length and actual touchdown height.
        high_arc=round(max(21.,e.run*.177+(e.lip_y-e.high_y)*.22),2)
        low_arc=round(max(12.,(y-x)*.163+(e.lip_y-e.low_y)*.13),2)
        far=self.append(a,high,np.vstack((lip,top)),air=high_arc)
        near=self.append(a,low,np.vstack((lip,base)),alt=True,air=-low_arc)
        # Fix both deck starts so rails and the ballistic test use the
        # actual touchdown tangent, even on an otherwise descending pass.
        self.f[z]=top[3:6]
        self.f[y]=base[3:6]
        self.air_pairs.append((far,near))
        if e.kind=='s':
            apron=self.section(low,b,y,z,alt=True)
            self.incomplete.append(apron)
        else:
            end=e.b
            alt=p[y:end+1].copy()
            d=np.arange(y,end+1)
            start=LOWER_CLEAR.get((self.route.key,e.index),11)
            q=np.clip((d-z-start)/(end-z-start),0.,1.)
            bell=np.sin(q*np.pi)**2
            side=unit(np.cross(p[end]-p[z],UP))*e.side
            alt-=np.outer(bell,side*47.)
            u=smooth(0.,.735,q)
            difference=alt[-1,1]-e.high_y
            alt[:,1]=e.high_y+u*difference
            upper=alt[z-y:,1].copy()
            alt[:,1]-=21.*smooth(.675,.08,q)
            pts=self.p[z:end+1].copy()
            pts[:,1]=upper
            main=self.section(high,b,z,end,p=pts)
            bypass=self.section(low,b,y,end,alt,w[y:end+1]+.7*bell,alt=True)
            self.alt.append([near,bypass])
            self.special[main]='upper'
            self.special[bypass]='below'
        return far

    def sectors(self):
        x=node=0
        for e in self.events:
            a=self.node()
            b=self.node()
            approach=self.section(node,a,x,e.at)
            if e.kind in 'sh':
                i=self.launch(e,a,b)
                x=e.b if e.kind=='h' else e.at+e.run
            elif e.kind in 'bB':
                i=self.fork(e,a,b)
                x=e.b
            else:
                x=e.b
                wall=e.side if e.kind in 'lLrR' else 0
                i=self.section(a,b,e.at,x,wall=wall)
                if e.kind in 'LR':self.gated.append((i,e.side))
            self.special[i]=e.kind
            self.table.append((e,i))
            node=b
        self.section(node,0,x,self.route.size)

    def build(self):
        plan=dict(name=self.route.name,lines=self.lines,main=self.main,prefer=self.prefer,pickup_guides=[],boost_guides=[])
        g=roads.Graph(self.route.key,plan)
        assert [e.id for e in g.path]==self.main
        g.side_roads=self.branches
        g.launch_roads=self.sequences
        import aerobatics
        aerobatics.measure(self,g)
        import steep
        steep.measure(self,g)
        return g
