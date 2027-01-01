"""Scenery for the 80 circuits. Adapt the studio's kits to the survey rather
than copying placements from the original maps. All dimensions in metres."""
import sys, random, json, struct, argparse
from plan import *
from ribbon import Ribbon
sys.path.insert(0,str(HERE.parent/'Environment'))
from mesh_table import MeshTable
from landscape import Scenery, LAND, direction, terrain_noise, FORWARD, DEST
from grounding import Landscape
from encounters import ENVELOPES
import hunting
import pressure
import springs
import calderas
import arches
import flora
from functools import lru_cache

LOOK={}
for row in (HERE/'art_direction.txt').read_text(encoding='utf-8-sig').splitlines():
    if not row.strip() or row.startswith('#'):continue
    key,yaw,tint,fog,density,*motifs=row.split()
    LOOK[key]=dict(sun=int(yaw),tint=tint,fog=float(fog),density=float(density),motifs=motifs)
assert list(LOOK)==[r.key for r in load()]

def header(path):
    with path.open('rb') as f:
        f.seek(4)
        return json.loads(f.read(int.from_bytes(f.read(4),'little')))

@lru_cache(maxsize=1)
def assets():
    kits={}
    models={}
    finishes={}
    for k in STYLES:
        for suff in ('','-collection'):
            rows=header(DEST/'Detail'/(k+suff+'.decor'))
            kit=rows['kit']
            kits[k,suff]=kit
            for name,props in rows['models'].items():models[kit,name]=props[1:]
            finishes.update(rows.get('finishes',{}))
    world=MeshTable()
    tables={kit:MeshTable(DEST/'Detail'/(kit+'.glb')) for kit in set(kits.values())|{'Tour'}}
    # Native faces and generated distance meshes share one object per
    # assembly in Godot. The survey stores only transforms and a source tag.
    for name in tables['Tour'].shapes:models['Tour',name]=[2,0,True]
    return world,tables,kits,models,finishes

def put_file(path,magic,description,arrays):
    first=json.dumps(description,separators=(',',':'),ensure_ascii=False).encode()
    with path.open('wb') as f:
        f.write(magic+struct.pack('<I',len(first))+first)
        for block in arrays:
            if isinstance(block,bytes):f.write(block)
            else:
                v=np.asarray(block,dtype='<f4')
                assert np.isfinite(v).all(),path
                f.write(v.tobytes())

def axis(v):
    return unit(v*[1.,0.,1.])

def pose(p,scale=1.,f=FORWARD,u=UP):
    a=unit(np.cross(f,u))
    t=np.stack([a,unit(u),unit(np.cross(a,u))])
    return np.vstack([np.asarray(scale).reshape(-1,1)*t,p])

class Set(Scenery):
    def __init__(self,r):
        self.route=r
        self.id=r.style
        self.key=r.key
        self.look=LOOK[self.key]
        self.density=self.look['density']
        self.world=STYLES[r.style]
        self.family=r.cup.code
        self.r=random.Random(r.seed+3087)
        self.rng=np.random.default_rng(r.seed+499)
        self.rb=Ribbon(r)
        self.g=self.rb.build()
        # Detect stale roads before baking props against the wrong survey.
        dest=ROOT/('Game/assets/roads/'+r.key+'.road')
        assert abs(header(dest)['length']-self.g.length)<.001
        self.occupied=[]
        self.items={}
        self.extra=[{},{}]
        self.tubes=[]
        self.positions=np.vstack([e.xyz[::3] for e in self.g.links])
        self.center=(self.positions.min(0)+self.positions.max(0))*.5
        self.fly=self.id in (1,2,3,4)
        self.fluid,self.bottom,self.height,self.scale=LAND[self.id]
        self.dims=385 if not self.fly else 0
        self.extent=np.max(np.ptp(self.positions,axis=0))+1570.
        self.spacing=self.extent/(self.dims-1) if self.dims else 1.
        self.corner=self.center[::2]-self.extent*.5
        self.terrain=self.landform() if self.dims else np.zeros((0,0))
        self.terrain=springs.carve(self,self.terrain)
        arches.formation(self)
        self.hunt=hunting.prepare(self)
        self.rock=Landscape(dict(size=self.dims,step=self.spacing,origin=self.corner),self.terrain.ravel())
        self.mesh,self.tables,self.kits,self.properties,self.finish=assets()
        self.kit=self.kits[self.world,'']
        self.bands=[]
        self.keep=np.vstack([e.xyz[::3] for e in self.g.links]+[e.side(e.wall)[::3] for e in self.g.links if e.wall])
        self.plan_tubes()
        self.special_dive=None
        if self.key in ('u03','u06','u09'):
            if self.key=='u03':
                monster,road,station,size,room='Humpback',4,84.,25.7,74.
            elif self.key=='u09':
                monster,road,station,size,room='Kraken',10,49.,30.6,94.
            else:
                monster,road,station,size,room='Coils',15,0.,1.,67.
                assert any(i==road and t==5 and a==0 for i,a,b,t in self.tubes)
            edge=self.g.links[road]
            pt=edge.xyz[abs(edge.metric-station).argmin()]
            assert pt[1]+size*2.35<self.fluid
            self.special_dive=dict(model=monster,road=road,metre=station,scale=size)
            if monster=='Kraken':
                at=abs(edge.metric-station).argmin()
                pt=pt-54.*unit(np.cross(edge.forward[at],UP))+UP*19.
                assert min(norm(x.xyz-pt).min() for x in self.g.links)>53.
            self.occupied.append([float(pt[0]),float(pt[2]),room])
            self.bands.append(pt)
        self.startline()
        if self.family=="u":
            pressure.clamps(self)
        self.features()
        self.structure_pass()
        self.headliners()
        self.skyline()
        self.district()
        self.habitat()
        arches.clear_sill(self)
        springs.garden(self)
        self.decorate()
        # The reserve keeps its base survey. Only the live editions have
        # individual sectors, populated structures and roadside materials.
        from finishing import DIRECTIONS,Dressing
        self.elevated={}
        self.dressing=None
        if self.key in DIRECTIONS:
            previous={k:len(rows) for k,rows in self.items.items()}
            self.dressing=Dressing(self)
            self.dressing.build()
            self.dressing.piers()
            # At the end of each batch the new trees sit on ledges, decks
            # or planters. Godot should only ground the preceding rows.
            elevated=('Canopy','Kapok','HighKapok','RainTree','HighAlbizia','Palm','Bush')
            # Loose sandstone is seated on the actual ledge. If we extend
            # it to the valley floor a five metre stone becomes a spire.
            if self.family=='c':elevated+=('Scree','Boulder')
            for k in elevated:
                extra=len(self.items.get(k,()))-previous.get(k,0)
                if extra>0:self.elevated[k]=extra

    def landform(self):
        # The rock face rises differently in each biome. Shape it around
        # the lowest of overlapping roads, with room for camera and stunts.
        n=self.dims
        k=self.family
        noise=lambda f:terrain_noise(self.rng,n,f)
        mass,ribs,stone,grit=noise(6),noise(14),noise(42),noise(117)
        i,j=np.meshgrid(np.arange(n)*self.spacing+self.corner[0],np.arange(n)*self.spacing+self.corner[1])
        a=self.look['sun']*math.pi/180.
        stripe=i*math.cos(a)+j*math.sin(a)
        cross=i*math.sin(a)-j*math.cos(a)
        height=self.bottom+self.height*np.clip(.55+.16*mass+.22*ribs+.068*stone+.018*grit,.12,1.04)
        if k=='c':
            height+=23.*np.sin(stripe*.017+mass*.9)-11.*np.cos(cross*.027)
            height=height*.64+np.round(height/17.)*17.*.36
        if k=='s':
            # Sculpt parallel, wind-worn dune crests and a stepped valley.
            height=-34.+26.*mass+13.*ribs+4.*stone+grit
            height+=13.*np.sin(stripe*.055+1.5*mass+ribs*.61)+2.4*np.sin(.22*stripe+stone*.62)
        if k=='v':
            height+=49.*np.sin(cross*.016+ribs*.4)
            if self.id==10:
                height-=np.maximum(0.,np.cos(.019*stripe+mass*.55))**2*133.
        if k=='e':
            height+=32*np.sin(.012*stripe+mass)-np.maximum(0.,np.sin(.02*cross+1.24*ribs))**3*111.
        if k=='u':
            base=self.positions[:,1].min()
            # The shallow harbour, the reefs and the abyss have different
            # soundings. One vertical shaft should not take the entire sea
            # floor, pier foundations and viewing windows down with it.
            shelf={'u03':84.,'u04':92.,'u05':119.,'u06':147.,'u09':126.,'u10':142.}
            sounding=shelf.get(self.key,130.)
            height=self.fluid-sounding+21*mass+19*ribs+6*stone+1.5*grit
            height+=6*np.sin(.064*stripe+1.4*ribs+stone*.24)
            height=np.minimum(height,self.fluid-44.+3.*mass)
            self.bottom=min(base-120.,self.bottom)
        if k=='j':
            x0,z0=self.center[::2]
            basin=np.hypot((i-x0)/390.,(j-z0)/465.)+mass*.17
            if self.id==6:height-=150.*smooth(1.1,.26,basin)
            else:height+=13.*np.sin(.038*cross+mass)
        # A horizontal distance field with the correct 3-D clearance for
        # each sample. Rolls need clearance BELOW as well as over the car.
        cap=np.full((n,n),2000.)
        local=np.full((n,n),-2000.)
        z,x=np.ogrid[-17:18,-17:18]
        depth={'c':38,'s':16,'e':27,'v':31,'j':26,'u':50}[k]
        for e in self.g.links:
            roll=self.rb.special.get(e.id) in ('q','i','undertow') or e.id in self.rb.tricks
            for idx in range(0,e.count,4):
                p=e.xyz[idx]
                ix,iz=(p[::2]-self.corner)/self.spacing
                cx,cz=round(ix),round(iz)
                region=(slice(cz-17,cz+18),slice(cx-17,cx+18))
                d=np.hypot(x+cx-ix,z+cz-iz)*self.spacing
                free=depth+4.*abs(e.right[idx,1])
                if e.air:free+=55.
                if roll:free+=14.
                up=np.maximum(d-24.,0.)**1.20
                h=p[1]-free+up*(.32 if k=='s' else .51)
                np.minimum(cap[region],h,out=cap[region])
                # Keep the verge close enough for trees and plinths.
                if not e.air and k not in ('c','u'):
                    np.maximum(local[region],p[1]-depth-11.-d*.24,out=local[region])
        if k not in ('c','u'):
            height=np.maximum(height,local-10.+6.*stone)
        height=np.minimum(height,cap)
        if k=='u':
            # Carry the lip of a deep trench past the finite survey window
            # without a square step on the seabed. The two diagonal passes
            # give sloping fans on both sides of the buried road.
            step=self.spacing*.94
            for grid in (height,height[::-1],height.T,height.T[::-1]):
                for n0 in range(1,len(grid)):
                    prev=grid[n0-1]
                    row=grid[n0]
                    np.minimum(row,prev+step,out=row)
                    np.minimum(row[1:],prev[:-1]+step*1.41,out=row[1:])
                    np.minimum(row[:-1],prev[1:]+step*1.41,out=row[:-1])
        # Blend the shoulders against the flight corridor without ever
        # raising its cap. Open dunes keep their narrower scalloped rim.
        for _ in range(4 if k in ('v','j','c','u') else 2):
            neighbors=height[:-2,1:-1]+height[2:,1:-1]+height[1:-1,:-2]+height[1:-1,2:]
            height[1:-1,1:-1]=.6*height[1:-1,1:-1]+.1*neighbors
        return np.minimum(height+.95*grit,cap-1.6)

    def floor(self,p):
        if self.fly:return -211.
        i,j=(np.asarray(p)[::2]-self.corner)/self.spacing
        x=max(0,min(self.dims-2,int(i)))
        z=max(0,min(self.dims-2,int(j)))
        u=i-x
        v=j-z
        a,b=self.terrain[z,x:x+2]
        c,d=self.terrain[z+1,x:x+2]
        return float(a+(b-a)*u+(c-a)*v+(d+a-b-c)*max(0.,u+v-1.))

    def space(self,q,r,remember=False,check=True):
        # Global exclusion in plan also protects the jump landing, gate
        # apron, alternate lane, and the player's raised wall camera.
        if np.any((self.keep[:,0]-q[0])**2+(self.keep[:,2]-q[2])**2<(19.75+r)**2):return False
        if self.hunt and hunting.reserved(self.hunt,q,r):return False
        if self.spring and springs.flooded(self,q):return False
        if check:
            for x,z,w in self.occupied:
                if (q[0]-x)**2+(q[2]-z)**2<(.88*r+w)**2:return False
        if remember:self.occupied.append([float(q[0]),float(q[2]),float(r)])
        return True

    def prop(self,name,p,scale=1.,f=FORWARD,u=UP):
        # Keep transforms and catalogue independent: all eight worlds use
        # the same CC0 material library, loaded only when present on a map.
        index=1 if ('Collection',name) in self.properties else 0
        if not index and (self.kit,name) not in self.properties:
            assert name in self.mesh.shapes or name in ENVELOPES or name=='Ferns',(self.key,name,self.kit)
            self.add(name,p,scale,f,u)
            return
        self.extra[index].setdefault(name,[]).append(pose(p,scale,f,u))

    def point(self,d):
        d%=self.g.length
        e=next((x for x in self.g.path if x.start<=d<x.end),self.g.first)
        i=round(np.clip((d-e.start)/(e.end-e.start),0.,1.)*(e.count-1))
        return e,i

    def roadside(self,d,distance):
        e,i=self.point(d)
        f=axis(e.forward[i])
        return e.xyz[i]+np.cross(f,UP)*distance,f,e,i

    def plan_tubes(self):
        for e in self.g.links:
            if e.air or e.wall:continue
            label=self.rb.special.get(e.id)
            if self.family=='u':
                # These are sockets for the classic 3D clamps. The continuous
                # shell, including all air paths, is generated by hulls.py.
                if label=='t':self.tubes.append([e.id,0,e.count-1,5])
                continue
            if label=='t':
                style={'w':10,'o':15,'v':13 if self.id==5 else 12,'j':8,'e':7,'c':2,'s':6}[self.family]
                self.tubes.append([e.id,0,e.count-1,style])
            if label=='q' and self.family=='o' and self.route.number in (5,7,9):
                self.tubes.append([e.id,30,e.count-31,3])

    def covered(self,e,i,extend=4):
        return any(e.id==owner and lo-extend<=i<=hi+extend for owner,lo,hi,_ in self.tubes)

    def startline(self):
        start=self.g.first
        # The cross brace just below the tape must clear the dip on exit.
        foot=start.xyz[0]-start.up[0]*(.16 if self.key=='s05' else 0.)
        self.add('StartArch',foot,(start.width[0]/10.8,1.,1.),start.forward[0],start.up[0])
        for owner,lo,hi,mode in self.tubes:
            e=self.g.links[owner]
            if mode==5 and self.special_dive and self.special_dive['model']=='Coils' and owner==self.special_dive['road']:
                # One support in the gap between each pair of embracing
                # arms. Keep both end collars clear of their moving tips.
                for station,part in ((1.6,'Pressure'),(100.7,'Pressure'),(201.5,'SealClamp')):
                    j=int(abs(e.metric-station).argmin())
                    scale=1.006 if part=='Pressure' else 1.
                    self.prop(part,e.xyz[j]+1.35*e.up[j],scale,e.forward[j],e.up[j])
            elif mode==5:
                # Reserve the heavy clamp for the ends. Even on the longest
                # descent there are widely spaced plain hoops in between.
                for j in range(lo+6,hi-3,36):
                    self.prop('Pressure',e.xyz[j]+1.35*e.up[j],1.006,e.forward[j],e.up[j])
                if hi-lo>=26:
                    self.prop('SealClamp',e.xyz[hi-4]+1.35*e.up[hi-4],1.,e.forward[hi-4],e.up[hi-4])
            if mode in (2,3,7):
                for i in [lo,hi]:
                    self.add('Iris',e.xyz[i]+1.35*e.up[i],1.15,e.forward[i],e.up[i])

    def arcway(self,e,i,key,boost=1.):
        if self.covered(e,i,9) or e.wall or e.air or e.ramp[i]>.01 or min(e.rails[i])<.98:return False
        if e.id in self.rb.tricks:
            _,a,b=self.rb.tricks[e.id]
            if a-31.<e.metric[i]<b+31.:return False
        if abs(e.forward[i,1])>.55 or e.up[i,1]<.9 and self.rb.special.get(e.id)!='q':return False
        if any(norm(a-e.xyz[i])<26 for a in self.bands):return False
        # The rig is set outside both rails even on the broad first stages.
        size=max(1.,(e.width[i]+.67)/10.8)*boost
        self.prop(key,e.xyz[i],(size,1.12*boost,1.),e.forward[i],e.up[i])
        self.bands.append(e.xyz[i])
        return True

    def features(self):
        k=self.family
        gateway=dict(w='CloudFrame',u='DryLock' if self.id==7 else 'WetLock',o='CosmicFrame',
                     s='TempleFrame',v='HaulPortal',j='PodGate',e='FrostFrame',c='TimingArch')[k]
        # Distinct start lines, anticipation frames before jumps and horizon
        # marks repeated in the moving reference frame through a barrel roll.
        self.arcway(self.g.first,74,gateway)
        for e in self.g.links:
            if e.air:continue
            label=self.rb.special.get(e.id)
            if label=='q':
                for i in range(10,e.count-8,43):
                    self.arcway(e,i,gateway,1.03)
            elif e.action=='ramp' and e.length>152:
                self.arcway(e,e.count-64,gateway)
            elif e.action=='fork' and e.length>214 and k in ('s','v','c','w'):
                self.arcway(e,e.count-62,{'s':'SunGate','v':'KilnArc' if self.id==10 else 'HaulPortal','c':'Gantry','w':'CloudFrame'}[k])
            elif e.length>405 and not e.wall and not label:
                self.arcway(e,int(e.count*.56),gateway)
            if k=='c' and not e.wall and label not in ('q','upper','below') and e.length>220:
                for i in range(49,e.count-43,53):
                    if (e==self.g.first and i<98) or (e==self.g.last and e.count-i<78):continue
                    self.arcway(e,i,'Gantry')
            if k=='o' and e.length>260 and not e.wall and not label:
                # Spacing and the first opening depend on the port.
                first=87+(self.route.number*29+e.id*11)%53
                coils=self.rb.loop_parts.get(e.id,())
                for i in range(first,e.count-38,106+7*(self.route.number%4)):
                    # The outside petals of a docking collar can reach
                    # across the gap to the adjacent turn. Keep the port
                    # markers on the approach and exit of a double loop.
                    if len(coils)>1 and coils[0][0]-38.<e.metric[i]<coils[-1][1]+38.:continue
                    # A second lane may still be beside this one near a
                    # fork. Keep the whole annulus outside the shared apron.
                    if self.covered(e,i) or min(e.rails[i])<.99:continue
                    if len(e.after[0].before)>1 and e.count-i<76:continue
                    if len(e.before[0].after)>1 and i<76:continue
                    if any(norm(b-e.xyz[i])<48. for b in self.bands):continue
                    size=max(.96,e.width[i]/11.1)+.07*((i+e.id)%3)
                    self.add('LockRing',e.xyz[i]+e.up[i]*1.6,size,e.forward[i],e.up[i])
                    self.bands.append(e.xyz[i])

    def structure_pass(self):
        # Exposed rims carry guides only on the outside of a corner. Do
        # not place a support through a shortcut below an elevated landing.
        for e in self.g.links:
            if e.air:continue
            for i in range(10,e.count-7,17):
                p=e.xyz[i]
                f=e.forward[i]
                u=e.up[i]
                side=e.right[i]
                w=e.width[i]
                if min(e.rails[i])<.99 or e.wall:continue
                delta=self.positions-(p-u*4.)
                zone=(np.abs(delta@f)<7.)&(np.abs(delta@side)<18.)
                if np.any(zone&(delta@u<-1.5)&(delta@u>-12.)):continue
                if not self.covered(e,i):
                    self.add('Brace',p,(w/10.94,1.,1.),f,u)
                if (i-10)%51==0 and u[1]>.93 and not self.fly and not self.covered(e,i):
                    start=p-u*5.8
                    floor=self.floor(start)-6.
                    height=start[1]-floor
                    horizontal=np.sum((self.keep[:,::2]-start[::2])**2,axis=1)
                    block=(self.keep[:,1]<p[1]-11.)&(self.keep[:,1]>floor-12.)&(horizontal<21**2)
                    if 6.<height<295. and not block.any():
                        self.add('Column',start,(1.,height,1.))
                if (i-10)%85!=0 or self.covered(e,i) or e.ramp[i]>.01:continue
                if self.family in ('o','u','s','e','v') and e.length>165 and u[1]>.5:
                    if any(norm(a-p)<10 for a in self.bands):continue
                    for sign in (-1,1):
                        self.add('LightMast',p+side*sign*(w+.55),1.,f*sign,u)
            last=-100
            for i in range(7,e.count-6,5):
                if min(e.rails[i])<.99 or e.ramp[i]>.12 or self.covered(e,i):continue
                a,f,u=e.right[i],e.forward[i],e.up[i]
                turn=(e.forward[min(e.count-1,i+15)]-e.forward[max(0,i-5)]).dot(a)
                # The chevrons rotate with a steering corner, even on a
                # vertical hairpin or an inverted deck. A pitch loop does
                # not need instructions to steer into the sky.
                if abs(turn)<.192:continue
                if e.id in self.rb.tricks:
                    trick,a0,b0=self.rb.tricks[e.id]
                    if trick in ('loop','dive','lift') and a0-22.<e.metric[i]<b0+22.:continue
                side=-math.copysign(1.,turn)
                if e.lift[i]*side>0.:continue
                if i-last<32 and i-last>10:continue
                if i-last>10:last=i
                edge=e.xyz[i]+a*side*(e.width[i]-e.clip[i,int(side>0)]+.94)
                aim=unit(f*.56+a*side)
                scale=(.974,.81,.81)
                self.add('Emitter',edge,scale,aim,u)
                self.add('RightGuide' if side<0 else 'LeftGuide',edge,scale,aim,u)
        self.sponsors()

    def extent_for(self,name):
        if name in self.mesh.shapes:return self.mesh.box(name)
        if name in self.tables[self.kit].shapes:return self.tables[self.kit].box(name)
        if name in self.finish:
            boxes=np.array([self.tables['Collection'].box(item) for item in self.finish[name]])
            return np.stack((boxes[:,0,:].min(0),boxes[:,1,:].max(0)))
        return np.array([[-8.,-3.,-8.],[8.,24.,8.]])

    def pocket(self,name,d,sign,scale,extra=0.,reserve=True):
        # A complete assembly lives on one foundation. Look back into the
        # bend so its identifying front can be seen as the driver approaches.
        lo,hi=self.extent_for(name)
        radius=norm(np.maximum(abs(lo),abs(hi))[::2])*scale+1.5
        if name=='Shiver':radius=27.*scale
        if name=='Strangler':radius=37.*scale
        if name=='Auger':radius=31.*scale
        if name=='Vent':radius=19.*scale
        q,f,e,i=self.roadside(d,sign*(radius+27.+extra))
        if not self.space(q,radius,remember=reserve):return False
        street=e.xyz[i,1]
        towards=unit((e.xyz[i]-q)*[1.,0.,1.]-f*17.)
        turn=-towards
        ground=self.floor(q)
        k=self.family
        if self.fly:
            q[1]+=self.r.uniform(-29.,29.)
        elif name in ['Derrick','SeaFort']:
            q[1]=self.fluid
        elif name in ['FireKite','Airship','HoverLifter','Escort','SkyDragon','Vault']:
            q[1]=max(ground+70.,street+56.)
        elif name in ['Terminal','Citadel','Archive','Petro','Arcology','CanopyTower',
                      'Exchanger','LabPressure','PilotStack','FlueStack','Retort','GearBlock','Condenser','Strangler','Pharaoh','Jackal']:
            extra_y=18 if name not in ['Strangler','Jackal','Pharaoh'] else 2
            q[1]=min(ground-.9*lo[1]*scale-1.,max(ground+3.,street+extra_y*scale))
            if k=='u':q[1]=min(q[1],self.fluid-61.)
        elif name=='Dome':
            q[1]=max(ground+14.*scale,street+12.)
            if k=='u':q[1]=min(q[1],self.fluid-43.)
        elif name=='Auger':
            q[1]=ground+36.*scale
        else:q[1]=ground-min(2.4,.85*scale)
        if name=='Shiver':
            self.prop(name,q-UP*13.,(19*scale,71*scale,17*scale),turn)
            return True
        if name=='Cataract':
            self.prop('Stack',q-turn*3.-UP*46.*scale,(36.*scale,107.*scale,34.*scale),turn)
        if name=='Dome':
            self.prop('Truss',q-UP*13.*scale,(1.9*scale,max(1.,(q[1]-ground)/24.),1.9*scale),turn)
        if name=='Vent':
            self.prop('Blades',q,scale,turn)
        if name=='Strangler':
            self.prop('Raincrown',q,scale,turn)
            self.prop('FigGarden',q+towards*6.+UP*18.*scale,scale*.79,turn)
        if name=='HoverLifter':self.prop('LifterJets',q,scale,turn)
        if name=='Obelisk':self.prop('Electrum',q,scale,turn)
        if name=='GearBlock':
            self.prop('GearJacket',q,scale,turn)
            self.prop('CageLight',q+UP*12.*scale,scale*1.6,turn)
        if name=='Auger':
            self.prop('GearBlock',q+turn*10.*scale,scale,turn)
            self.prop('GearJacket',q+turn*10.*scale,scale,turn)
        if name=='Exchanger':
            self.prop('CoolerFins',q,scale,turn)
        if name=='Dynamo':
            self.prop('Wheel',q-UP*13.*scale,scale*.54,turn)
        if name=='Biosphere':
            self.prop('Meridian',q,scale,turn)
        if name=='RingHotel':self.prop('Skimmer',q,scale,turn)
        if name=='Heliport':
            self.prop('SkySurvey',q+UP*4.*scale,scale*.55,turn)
        if name=='LabPressure':self.prop('VortexCap',q+UP*13.*scale,scale,turn)
        if name=='Derrick':
            self.prop('RigRadio',q,scale,turn)
        if name=='Research':
            self.prop('ListeningPost',q,scale,turn)
        self.prop(name,q,scale,turn)
        return True

    def headliners(self):
        # Hero pieces sit on the approach to a named feature or opposite
        # a landing. A different trio and staging order for every circuit.
        self.heroes=[]
        for j,name in enumerate(self.look['motifs']):
            feature=self.g.links[self.rb.table[min(len(self.rb.table)-1,j*len(self.rb.table)//3)][1]]
            target=[min(feature.start+45.,326.),self.g.length*.47,self.g.length*.78][j]
            sign=-1 if (self.route.uid+j)%2 else 1
            base={'Orchid':2.8,'OrchidSpray':2.8,'StonePine':2.34,'Palm':2.28,'PilotStack':1.39,'FireKite':1.56,
                  'SkySurvey':1.83,'Petro':1.32,'Vent':1.78,'Vault':1.22,'Guardian':1.53,'EyeVault':.91,
                  'Biosphere':.98,'Strangler':1.28,'Vulcan':2.15,'Shiver':1.17,'Cataract':1.33}.get(name,1.22)
            for attempt in range(32):
                target_d=target+(-1)**(attempt//2)*(attempt//2)*43.
                if self.pocket(name,target_d,sign*(-1)**attempt,base*(1. if attempt<15 else .77),4.*(attempt%4)):
                    self.heroes.append((name,round(target_d%self.g.length)))
                    break
        assert len(self.heroes)==3,(self.key,self.heroes)

    def skyline(self):
        # Background silhouettes are constrained to the outside of the course
        # hull, including the diagonals of wide figure-eight layouts.
        r=self.r
        k=self.family
        boundary=norm((self.positions-self.center)[:,::2]).max()
        if self.fly:
            for j in range(65 if k=='w' else 28):
                p=self.center+direction(j*2.399963)*r.uniform(boundary+92.,boundary+661.)
                p[1]+=r.uniform(-190.,119.)
                f=direction(r.uniform(0.,math.tau))
                name=r.choice(['Orbiter','Halo','Wheel','SkyDock'] if k=='o' else ['Needle','Skimmer','Citadel','Harbour','Terminal'])
                self.prop(name,p,r.uniform(.81,2.4),f)
            if k=='w':
                for i in range(12):
                    p=self.center+direction(i*math.tau/12.)*(boundary+246.)
                    p[1]=self.positions[:,1].min()-176.
                    self.add('District'+str(1+i%3),p,r.uniform(.88,1.22),direction(i*2.5))
            return
        names={'j':['Karst','Butte','Stack'],'e':['Horn','Massif','Col','Saddle','Iceberg'],'s':['Butte','Mesa','Plateau'],
               'u':['Basalt','Karst','Ridge'],'v':['Karst','Butte','Ridge'],'c':['Mesa','Butte','Stack']}[k]
        for j in range(98):
            angle=math.tau*j/98.
            width=r.uniform(58.,144.)
            point=self.center+direction(angle)*r.uniform(boundary+width*1.58+78.,boundary+599.)
            point[1]=self.floor(point)-102.
            h=r.uniform(198.,419.)*{'j':.92,'v':1.15,'e':1.3,'s':.58,'u':.58,'c':.66}[k]
            self.add(r.choice(names),point,(width,h,width*r.uniform(.67,1.16)),direction(angle+.76))
            if self.family=='s' and j%8==0:
                q=point-direction(angle)*83.
                q[1]=self.floor(q)-7.
                self.add('Pyramid',q,r.uniform(.98,1.68),direction(0.))

    def district(self):
        k=self.family
        r=self.r
        motifs=self.look['motifs']
        mix={
            'w':['Skimmer','Needle','Citadel','Arcology','Dockside','Harbour','Terminal','Vent','Heliport','Aerostat'],
            'o':['Orbiter','SkyDock','Dish','Halo','Dynamo','Wheel','Terminal','Citadel','Biosphere','HabitationRing'],
            'u':['Research','Terminal','Dome','Archive','Inlet','Citadel'],
            'v':['Retort','Cataract','FlueStack','Condenser'] if self.id==5 else ['Vulcan','FlueStack','LavaJet','Condenser'],
            'e':['Arcology','GearBlock','Dome','Auger','Petro','Shiver','Shiver'],
            's':['Guardian','Obelisk','Obelisk','Pyramid','Lotus','Hypostyle','Sphinx','Jackal'],
            'c':['Petro','PilotStack','Exchanger','LabPressure','PilotStack'],
            'j':['Strangler','CanopyTower','Strangler','HighKapok','Palm','Canopy']
        }[k]
        strip={'w':34.,'o':64.,'u':108.,'e':114.,'s':61.,'c':83.,'v':117.,'j':51.}[k]
        for i in range(round(2.6*self.g.length/strip)):
            d=r.uniform(0.,self.g.length)
            sign=1 if i%2 else -1
            # Reserve long uncluttered sections between city blocks.
            phase=d/self.g.length*math.tau
            intensity=.56+.57*self.density+.24*math.sin(phase*3.+self.route.number)
            if r.random()>intensity:continue
            hero=r.choice(motifs)
            unique=['Vault','EyeVault','Cataract','SkyDragon','Airship','HoverLifter','GardenIsland','Derrick','SeaFort']
            key=hero if i%6==0 and hero not in unique else r.choice(mix)
            extra=(r.random()**1.5)*253.
            size=r.uniform(.64,1.22)
            self.pocket(key,d,sign,size,extra)
        # Native ground formations and vertical accumulations at the brink.
        if self.fly:return
        names={'e':['Shelf','Shiver','Spires','Crust','Iceberg'],'s':['Mesa','Butte','Stack','Tor','Plateau'],
               'j':['Stack','Crag','Basalt','Ridge'],'u':['Ridge','Basalt','Crag'],
               'v':['Butte','Basalt','Stack','Crag'],'c':['Stack','Mesa','Butte','Tor']}[k]
        for i in range(round(self.g.length*.09)):
            w=r.uniform(9.,55.)
            q,f,e,j=self.roadside(r.random()*self.g.length,(1 if i%2 else -1)*(26.+1.68*w+r.uniform(0.,160.)))
            if not self.space(q,1.53*w):continue
            q[1]=self.floor(q)-19.
            height=r.uniform(34.,107.)*{'e':1.33,'s':.51,'c':1.04,'v':1.18,'j':.82,'u':.76}[k]
            self.add(r.choice(names),q,(w,height,w*r.uniform(.62,1.06)),direction(r.uniform(0,math.tau)))

    def habitat(self):
        k=self.family
        r=self.r
        if k=='o':
            for n in range(round(self.g.length*.081)):
                d=r.uniform(0.,self.g.length)
                q,f,e,i=self.roadside(d,(-1)**n*r.uniform(44.,269.))
                q[1]+=r.uniform(-149.,98.)
                if not self.space(q,14.):continue
                if n%4==0:
                    self.prop('Meteor'+str(n%5),q,r.uniform(.81,2.1),f)
                else:self.prop(r.choice(['Breccia','Gabbro','LunarGlass']),q,r.uniform(.7,1.34),f,direction(n*4.06)+UP)
            return
        if k=='w':
            for j in range(13):
                q,f,_,_=self.roadside(j*self.g.length/13.,(-1)**j*r.uniform(58.,175.))
                if self.space(q,28.,True):
                    self.prop('GardenIsland' if self.id==3 else 'FireKite',q+UP*r.uniform(-20,49.),r.uniform(.7,1.21),f)
            return
        if k=='u':
            # Keep each encounter in a clear section of glass. A passing
            # turtle or ray follows the full orbit defined in Specimens.
            windows=pressure.SWIMMERS
            if self.key=='u10':
                # The ray crosses above the glass here. A planar exclusion
                # radius would push it behind the reef. Reserve the orbit
                # overhead and check the animated fins in test_pelagic.
                swimmer,d,offset,size,depth=windows[self.key]
                radius,lo,hi=ENVELOPES[swimmer]
                q,f,e,i=self.roadside(d,offset)
                q[1]+=40.
                assert e.id==12 and not self.covered(e,i) and q[1]+hi*size<self.fluid-depth
                assert q[1]+lo*size>self.floor(q)+15. and norm(self.keep-q).min()>39.
                self.occupied.append([float(q[0]),float(q[2]),radius*size])
                self.prop(swimmer,q,size,f,unit(UP+np.cross(f,UP)*.09))
            elif self.key in windows:
                swimmer,d,offset,size,depth=windows[self.key]
                radius,lo,hi=ENVELOPES[swimmer]
                q,f,e,i=self.roadside(d,offset)
                ground=self.floor(q)
                q[1]=min(q[1]+13.,self.fluid-depth-hi*size)
                assert not self.covered(e,i) and e.xyz[i,1]<self.fluid-17.
                assert q[1]+lo*size>ground+12. and self.space(q,radius*size,True),(self.key,'encounter')
                self.prop(swimmer,q,size,f,unit(UP+np.cross(f,UP)*.26))
            elif self.key in pressure.LOCKS:
                assert self.special_dive,(self.key,'missing marine encounter')
            if self.id==7:
                for j in range(22):
                    q,f,e,i=self.roadside(j*self.g.length/22.,(-1)**j*(32.+19.*r.random()))
                    if e.xyz[i,1]<-52 or not self.space(q,4.):continue
                    q[1]=self.fluid
                    self.prop('Beacon',q,1.28,f)
        elif k in ('v','e','j'):
            trees={'v':['StonePine','RedMaple','StonePine','Fir'],'e':['Fir','Fir','AlpineFir','Spruce'],
                   'j':['Acacia','HighKapok','Palm','Canopy','Kapok','RainTree','HighAlbizia','Banana']}[k]
            for j in range(round(self.g.length*(.30 if k=='j' else .17))):
                d=r.random()*self.g.length
                q,f,e,i=self.roadside(d,(-1)**j*r.uniform(37.,173.))
                q[1]=self.floor(q)-1.4
                if q[1]<self.fluid+1.:continue
                if self.id==10 and r.random()<.66:continue
                name=flora.crown(self.key,d,q,r.randrange(8)) if self.key in flora.CANOPY else r.choice(trees)
                scale=r.uniform(.61,1.45)
                radius=(24. if k=='j' else 10.)*scale
                if not self.space(q,radius,check=j%4>0):continue
                self.prop(name,q,scale,direction(r.random()*math.tau))
        else:
            for j in range(round(self.g.length*.059)):
                q,f,e,i=self.roadside(r.random()*self.g.length,(-1)**j*r.uniform(29.,153.))
                q[1]=self.floor(q)-1.
                if not self.space(q,14.):continue
                if k=='s':self.prop(r.choice(['Palm','QuiverTree','Obelisk']),q,r.uniform(.73,1.22),f)
                else:self.prop('ShaleSteps',q,r.uniform(.49,.81),f)
        groups={'v':['SilverReeds','CloudShrub','CurledFern','CapeGold','StonePine','MossStone','RoundLeaf','ChalkLedge'],
                'e':['Serac','Spruce','Winterberry','Moraine','Spruce','AlpineFir','Scree'],
                's':['Sandstone','QuiverTree','NileAgave','FallenGate','Boulder','Sandstone'],
                'u':['FanCoral','ReefPlinth','Reef','Tangles','ChimneySponge','Conch','Reef'],
                'j':['MossBank','Ferns','PrayerPlant','RoundLeaf','OrchidSpray','TreeFern','CapeGold','Bromeliad',
                     'CurledFern','SplitLeaf','SpearFern','Ferns','FlameLily','RockLily','Sisal','Starvine','LaceLeaf'],
                'c':['Scree','Boulder','ShaleSteps','Boulder','Scree']}[k]
        if self.id==10:groups=['BasaltOrgan','SlagPool','Boulder','Scree','Boulder']
        # A patch has a direction and a local species palette. Alternate
        # clear vistas with banks of growth at the height of the camera.
        density={'c':.037,'s':.063,'e':.115,'j':.18,'u':.084,'v':.115}[k]
        for j in range(round(self.g.length*density)):
            d=r.random()*self.g.length
            q,f,e,i=self.roadside(d,(-1)**j*(25.+r.random()**1.8*67.))
            if not self.space(q,7.,check=False):continue
            pool=flora.floor_mix(self.key,d,q,groups) if self.key in flora.GROUPS else groups
            bank=r.sample(pool,min(4,len(pool)))
            for n in range(r.randint(2,7)):
                point=q+direction(2.4*n)*r.uniform(2,16.)
                point[1]=self.floor(point)
                if k=='u' and point[1]>self.fluid-22.:continue
                if k in ('v','e','j') and point[1]<self.fluid-1.:continue
                name=r.choice(bank)
                s=r.uniform(.68,1.43)
                if name in ['Boulder','Scree']:s*=r.uniform(2.5,6.1)
                if name=='Conch':s*=2.
                if name=='OrchidSpray':
                    if (n+j)%3:name='Orchid'
                    else:s*=.92
                if name in ['Ferns','MossStone','RoundLeaf','Bromeliad','SpearFern','Sisal','LaceLeaf']:s*=1.32
                bounds=self.extent_for(name)
                radius=norm(np.maximum(abs(bounds[0]),abs(bounds[1]))[::2])*s
                if not self.space(point,max(3.,radius),check=False):continue
                drop=.42 if name not in ('Scree','Boulder') else .135
                self.prop(name,point-UP*drop*s,s,direction(r.uniform(0.,math.tau)))

    def decorate(self):
        # Exposed bolts, cooling and light assemblies are fixed to supports,
        # not scattered in open air. Per-world CC0 assets share their atlases.
        if self.family=='c' or self.id==10:
            for j in range(36):
                q,f,e,i=self.roadside((j+.2)*self.g.length/36.,(-1)**j*(23.+self.r.uniform(6.,33.)))
                if not self.space(q,7.):continue
                q[1]=self.floor(q)
                if q[1]<self.fluid+1.:continue
                self.prop('CoolingRack',q,1.72,f)
                for n in (-1,1):
                    p=q+np.cross(f,UP)*n*3.1
                    p[1]=self.floor(p)-.14
                    self.prop('CoolantDrum',p,1.56,f)
        if self.family in ('o','w','e') or self.id==5:
            for e in self.g.links:
                if e.air or e.wall:continue
                for j in range(13,e.count-10,32):
                    if min(e.rails[j])<.98:continue
                    side=1 if (j//32+e.id)%2 else -1
                    p=e.xyz[j]+e.right[j]*side*(e.width[j]+.88)-e.up[j]*.66
                    self.prop('CageLight',p,.92,e.forward[j]*side,e.up[j])
        if self.family=='j':
            for m in self.items.get('Strangler',[]):
                x,y,z,p=m.reshape(4,3)
                for a in range(4):
                    radial=unit(x*math.sin(1.57*a)+z*math.cos(1.57*a))
                    q=p+y*(3.+a*6.)+radial*8.*norm(y)
                    self.prop('BracketFungus',q,norm(x)*1.21,-radial)
                    self.prop('Bromeliad',q+UP*.6,norm(x)*.87,-radial)

    def bake(self):
        springs.footings(self)
        matrices={k:np.asarray(t).reshape(-1,4,3) for k,t in self.items.items() if len(t)}
        for name in ['Mesa','Plateau','Butte','Scree','Boulder','Tor','Stack','Massif','Col','Saddle','Basalt','Karst','Horn','Iceberg','Shiver','Crust','Shelf','Ridge','Crag','Spires']:
            if name in matrices:
                vertices=self.mesh.geometry(name)[0]
                count=len(matrices[name])-self.elevated.get(name,0)
                self.rock.attach(matrices[name][:count],vertices)
        if self.key in calderas.ACTIVE:calderas.tree_line(self,matrices)
        field,bits=self.rock.bake(matrices,[e.xyz[::3] for e in self.g.links if not e.air])
        from surfaces import paint
        zones=paint(self,matrices) if self.dressing and self.dims else b''
        counts={key:len(rows) for key,rows in matrices.items()}
        head=dict(table=counts,size=self.dims,step=self.spacing,origin=self.corner.tolist(),
                  water=self.fluid,tubes=self.tubes,occlusion=field,landmarks=self.heroes)
        if self.window:head.update(sandstone=self.window)
        if self.key in calderas.ACTIVE:head.update(calderas=calderas.survey(self,matrices))
        if self.hunt:head.update(hunt=self.hunt)
        if self.spring:head.update(spring=self.spring)
        if self.special_dive:head.update(special_dive=self.special_dive)
        if self.dressing:
            head.update(elevated=self.elevated,regions=self.dressing.regions,deposition=self.dims if zones else 0,
                        accent=self.dressing.palette,passages=self.dressing.aisles,signatures=self.dressing.plates)
        for i,suffix in enumerate(['','-collection']):
            kit=self.kits[self.world,suffix]
            layout=self.extra[i]
            assert layout,(self.key,kit)
            extra=[name for name in layout if ('Tour',name) in self.properties]
            meta=dict(course=self.key,kit=kit,models={key:[len(rows),*self.properties['Tour' if key in extra else kit,key]] for key,rows in layout.items()})
            if extra:
                assert not i
                meta.update(annex=extra,palette=self.dressing.palette)
            if self.dressing and not i:assert extra,(self.key,'missing signature model')
            if i==1:meta['finishes']={key:self.finish[key] for key in layout if key in self.finish}
            put_file(DEST/'Detail'/(self.key+suffix+'.decor'),b'WRD1',meta,layout.values())
        put_file(DEST/(self.key+'.scape'),b'WRS2',head,[*matrices.values(),bits,bytes(-len(bits)%4),zones,self.terrain])
        extra=sum([sum(len(rows) for rows in layout.values()) for layout in self.extra])
        print(f'{self.key} {sum(counts.values())} + {extra} instances / {len(counts)} primary models / {len(self.tubes)} galleries / {self.heroes}',flush=True)

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('keys',nargs='*')
    args=args.parse_args()
    errors=[]
    for r in selected_routes(args.keys):
        try:Set(r).bake()
        except Exception as error:
            import traceback
            traceback.print_exc()
            print(r.key,str(error),flush=True)
            errors.append(r.key)
    if errors:sys.exit('Rejected '+','.join(errors))
