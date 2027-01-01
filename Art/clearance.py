"""Verify the assembled courses, inside Blender, against the racing envelope.

Run after worlds.py and landscape.py. Reads the actual .scape transforms and
the mesh library. Uses the same local track frames and bank radius as Godot.
Default mode only writes diagnostics to Build. After authoring a new landscape
run with --fit once to open the crossing galleries, resize arches and remove
or reposition obstructions. Never modifies the race graph or original files.
"""
from pathlib import Path
from mathutils.bvhtree import BVHTree
import numpy as np
import json, struct, sys
import bpy
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from grounding import Landscape, OUTCROP
RES=BASE.parent/'Game/assets'
OUT=BASE.parent/'Build'
OUT.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(BASE/'Environment/Worlds.blend'),load_ui=False,use_scripts=False)

def parse(path):
    b=path.read_bytes()
    end=8+struct.unpack_from('<I',b,4)[0]
    return json.loads(b[8:end]),np.frombuffer(b,dtype='<f4',offset=end)

def mesh(verts,faces):
    return BVHTree.FromPolygons(verts.tolist(),faces,all_triangles=True,epsilon=0.001)

def strip(n,m):
    r=[]
    for j in range(0,(n-1)*m,m):
        for i in range(j,j+m-1):
            r.extend([(i,i+1,i+m),(i+m,i+1,i+1+m)])
    return r

lib={}
for ob in bpy.context.scene.objects:
    if ob.type!='MESH':continue
    data=ob.data
    data.calc_loop_triangles()
    a=np.empty(3*len(data.vertices),np.float32)
    data.vertices.foreach_get("co",a)
    a=a.reshape(-1,3)[:,[0,2,1]]*[1,1,-1]
    inds=np.empty(3*len(data.loop_triangles),np.int32)
    data.loop_triangles.foreach_get("vertices",inds)
    lib[ob.name]=(a,inds.reshape(-1,3).tolist())

# The station rotates about its local vertical. Include the entire swept
# silhouette with a small radial tolerance, also between the hub's spokes.
for rotor in ["Wheel","Spindle"]:
    w,_=lib[rotor]
    r=np.hypot(w[:,0],w[:,2])
    lo,hi=r.min()-.2,r.max()+.2
    floor,roof=w[:,1].min()-.2,w[:,1].max()+.2
    profile=[(lo,floor),(hi,floor),(hi,roof),(lo,roof),(lo,floor)]
    swept=np.array([[r*np.cos(t),h,r*np.sin(t)] for t in np.linspace(0.,2*np.pi,129) for r,h in profile])
    lib[rotor]=(swept,strip(129,5))

# The hanging basket pivots at the hook. A cylinder enclosing every
# position in the 3.8 degree swing is conservative for its entire height.
angles=np.arange(65)*np.pi/32.
load,_=lib["QuarryNet"]
outer=np.hypot(load[:,0],load[:,2])+np.abs(load[:,1])*.067+.17
radius=outer.max()
bottom,upper=load[:,1].min()-.34,load[:,1].max()+.31
swept=np.array([[r*np.cos(t),h,r*np.sin(t)] for t in angles for r,h in
                [(0.,bottom),(radius,bottom),(radius,upper),(.0,upper)]])
lib["QuarryNet"]=(swept,strip(65,4))

# The animated game meshes come from specimens.mjs and have no Blender
# stand-ins. Keep the whole current clear even during --fit. The second
# check in audit_specimens.py uses 256 actual poses and the measured clips.
from encounters import ENVELOPES
for kind,(radius,low,high) in ENVELOPES.items():
    swept=np.array([[r*np.cos(t),h,r*np.sin(t)] for t in angles for r,h in
                    [(0.,low),(radius,low),(radius,high),(0.,high)]])
    lib[kind]=(swept,strip(65,4))

# Allow the entire heave of the suspended cargo cradle at the readout.
for key in ("HoverLifter","Escort","LifterJets"):
    v,f=lib[key]
    lo=v-[0.,.48,0.]
    hi=v+[0.,.48,0.]
    lib[key]=(np.vstack((lo,v,hi)),np.concatenate([np.asarray(f)+i*len(v) for i in range(3)]).tolist())
# Sweep the actual stepped conical profile instead of a box around the
# drill. A long jump passes close to its tip on the edge of the ice river.
v,_=lib["Auger"]
r=np.linalg.norm(v[:,:2],axis=1)
z=v[:,2]
bins=np.arange(np.floor(z.min())-1.,np.ceil(z.max())+1.,1.)
profile=[(.01,bins[0])]
for depth in bins:
    near=(np.abs(z-depth)<=2.9)
    profile.append((np.max(r[near])+.19 if near.any() else 1.4,depth))
profile.extend([(.01,bins[-1]),profile[0]])
swept=np.array([[r*np.cos(t),r*np.sin(t),z] for t in np.linspace(0.,2*np.pi,97) for r,z in profile])
lib["Auger"]=(swept,strip(97,len(profile)))
# Cutting drums: test every angular position, but preserve their hollow
# centres. The contact annulus includes a margin for the polygon chords.
for rotor in ["CuttingHead","SecondHead"]:
    v,_=lib[rotor]
    radii=np.linalg.norm(v[:,:2],axis=1)
    inner=radii.min()-.61
    outer=radii.max()+.62
    low,high=v[:,2].min()-.07,v[:,2].max()+.07
    profile=[(inner,low),(outer,low),(outer,high),(inner,high),(inner,low)]
    swept=np.array([[r*np.cos(t),r*np.sin(t),z] for t in np.linspace(0.,2*np.pi,97) for r,z in profile])
    lib[rotor]=(swept,strip(97,len(profile)))
if "Extractor" in lib:
    # Each fan turns in a separate well in the rear wall of the lab.
    v,_=lib["Extractor"]
    low,high=v[:,2].min()-.05,v[:,2].max()+.05
    r=np.hypot(abs(v[:,0])-27.5,v[:,1]-69.21).max()+.12
    outer=[(.01,low),(r,low),(r,high),(.01,high),(.01,low)]
    swept=np.array([[27.5+r*np.cos(t),69.21+r*np.sin(t),z] for t in np.linspace(0.,2*np.pi,73) for r,z in outer])
    fan=np.array(strip(73,5))
    lib["Extractor"]=(np.vstack([swept,swept-[55.,0.,0.]]),np.vstack([fan,fan+len(swept)]))
lib["Ferns"]=lib["Bush"]
for rotor in ["Cogwheel","Blades","Ripsaw","Blade"]:
    if rotor not in lib:continue
    w,_=lib[rotor]
    radius=np.hypot(w[:,0],w[:,1]).max()+.13
    depth=np.abs(w[:,2]).max()+.13
    profile=[(.001,-depth),(radius,-depth),(radius,depth),(.001,depth),(.001,-depth)]
    swept=np.array([[r*np.cos(t),r*np.sin(t),z] for t in np.linspace(0.,2*np.pi,73) for r,z in profile])
    lib[rotor]=(swept,strip(73,5))

def garden_groups(table,data,rows,zone,orbital):
    # All parts of one hanging planter must move together. In particular
    # the fern uses the same mesh as a bush rooted on the valley floor.
    parts={}
    i=0
    for name,n in table.items():
        if name in ("Planter","Banana","Ferns","OrchidSpray") or (orbital and name in ("Orchid","Bush","RainTree","Kapok","HighAlbizia","HighKapok","Starvine","Trumpet")):
            parts[name]=data[i:i+n*12].reshape(-1,4,3).copy()
        i+=n*12
    if "Planter" not in parts:return {}
    units=[[("Planter",j)] for j in range(len(parts["Planter"]))]
    if orbital:
        # Trees, flowers, and the ferns at their bases are different sizes
        # inside each revolving greenhouse. They travel with their own pot.
        pots=parts["Planter"][:,3]
        for name,plants in parts.items():
            if name=="Planter":continue
            for i,plant in enumerate(plants):
                distance=np.linalg.norm(pots-plant[3],axis=1)
                if distance.min()>5.01:raise ValueError(f"{name} has no pot in the biosphere")
                units[distance.argmin()].append((name,i))
    else:
        if any(len(units)!=len(parts.get(name,())) for name in ("Ferns","Banana")):
            raise ValueError("Incomplete planting beds. Regenerate the source .scape before fitting.")
        for j,u in enumerate(units):u.extend([("Ferns",j),("Banana",j)])
        for i,orchid in enumerate(parts.get("OrchidSpray",[])):
            d=np.linalg.norm(parts["Ferns"][:,3]-orchid[3],axis=1)
            if d.min()>.04:raise ValueError("An orchid has no matching pot")
            units[d.argmin()].append(("OrchidSpray",i))
    result={name:{} for name in parts}
    for unit in units:
        objects=[]
        for name,j in unit:
            m=parts[name][j]
            v,f=lib[name]
            objects.append((v@m[:3]+m[3],f))
        def clear(delta):
            return not any(mesh(v+delta,f).overlap(zone) for v,f in objects)
        mat=parts["Planter"][unit[0][1]]
        origin=mat[3]
        delta=0.
        if not clear(delta):
            road=rows[np.argmin(np.sum((rows[:,:3]-origin)**2,axis=1)),:3]
            side=mat[0]/np.linalg.norm(mat[0])
            if np.dot(side,origin-road)<0:side=-side
            outward=origin-road
            outward/=max(.01,np.linalg.norm(outward))
            # Keep vegetation level with the planting bed, prioritise a
            # small move directly across the verge over a change in height.
            delta=next((d*mag for mag in (1.,2.,3.,5.,8.,12.) for d in (side,outward) if clear(d*mag)),None)
            if delta is None:continue
        for name,j in unit:
            m=parts[name][j].copy()
            m[3]+=delta
            result[name][j]=m
    return {k:np.asarray([v[j] for j in sorted(v)]) for k,v in result.items()}

def sight_centres(lines):
    return np.vstack([np.linspace(eye,deck,21) for _,_,eye,deck in lines])

def driving_zone(head,rows,sightlines=()):
    """Triangulated volume for chassis, camera, landings and wall rides."""
    verts=[]
    tris=[]
    meta=[]
    links=[]
    offset=0
    base=0
    for i,e in enumerate(head['links']):
        n=e['count']
        a=rows[offset:offset+n]
        offset+=n
        origin=a[:,:3]
        up=a[:,6:9]
        right=np.cross(a[:,3:6],up)
        links.append((origin,up,right))
        w=a[:,9:10]-.65
        if e['air']: w=np.minimum(w,7.6)
        # Both the chassis and the trailing camera need clearance.
        cross=np.stack([origin-w*right+up*h for h in (.18,1.58,3.98)]+[origin+w*right+up*3.98,origin+w*right+up*1.58,origin+w*right+up*.18,origin-w*right+up*.18,origin+w*right+up*1.58,origin-w*right+up*1.58],axis=1)
        def add(surface,label):
            nonlocal base
            r,m,_=surface.shape
            verts.append(surface.reshape(-1,3))
            tr=np.array(strip(r,m))
            for j in tr[:,0]//m: meta.append((int(i),int(j),label))
            tris.extend((tr+base).tolist())
            base+=r*m
        add(cross,'road' if not e['air'] else 'air')
        # Also test the approach plate before the rear tyre touches down.
        # Merge nodes with a continuous road underneath have no such plate.
        if not e['air'] and e['before'] and all(head['links'][k]['air'] for k in e['before']):
            add(np.array([cross[0]-a[0,3:6]*z for z in (18.4,0.)]),'landing')
        if e['wall']:
            sign=e['wall']
            bank=np.abs(a[:,10:11])
            turn,travel,base_length=head['wall_profile']
            edge=a[:,9:10]-bank*base_length
            q=[]
            for h in [.18,3.17]:
                pts=[]
                for percent in np.linspace(.001,1,15):
                    radius=((travel+base_length)*bank-.2)*percent
                    angle=np.clip(radius/turn,0,np.pi/2)
                    x=edge+(turn-h)*np.sin(angle)
                    y=turn-(turn-h)*np.cos(angle)+np.maximum(0,radius-turn*np.pi/2)
                    pts.append(origin+sign*x*right+y*up)
                q+=pts if h<1. else pts[::-1]
            add(np.stack(q,axis=1),'wall')
    # Optional third-person camera paths measured in Godot at mid-flight.
    # A thin cross on the sightline also catches narrow scenery behind
    # a crest or under a ramp which a pure chassis sweep can miss.
    for i,high,eye,deck in sightlines:
        p=np.array([eye,deck],dtype=float)
        axis=np.cross([0,1,0],p[1]-p[0])
        axis/=np.linalg.norm(axis)
        for radius in (axis*.15,np.array([0.,.10,0.])):
            add(np.stack((p-radius,p+radius),axis=1),'sight-high' if high else 'sight-low')
    return np.vstack(verts),tris,links,meta


def tunnel_recess(course,family,instances):
    """Keep the original footprint centre and the neighbouring rock faces."""
    if course=="ed2" and family=="Stack":
        # At 950 m the road is inverted. Sink the exposed edge below
        # the lining of the vaulted passage, clear of the brass fitting.
        for m in instances:
            if np.linalg.norm(m[3,[0,2]]-[-54.51,-449.53])<.15:
                m[3,1]=min(m[3,1],-217.17)
    if course=="om2" and family=="Basalt":
        # On the outside of the first furnace tunnel only the east spur
        # needs to be narrower. Preserve its summit and buried footing.
        for m in instances:
            if np.linalg.norm(m[3,[0,2]]-[-28.,121.])<.15:
                width=np.linalg.norm(m[0])
                if width>16.45:m[0]*=16.45/width


def tunnel_shell(links,e,start,end,mode):
    """Use exactly the same segmented wall as Landscape.tunnel in Godot."""
    p,y,x=[q[start:end+1] for q in links[e]]
    n=32 if mode in [1,3,5] else (14 if mode in [2,6,7] else 20)
    if mode==10:n=12
    if mode in [11,12,13,16]:n=8
    if mode==14:n=32
    if mode==15:n=12
    ring=[]
    for k,a in enumerate(np.linspace(-np.pi,np.pi,n+1)):
        if mode==10:
            sx,h=[(0.,-7.),(9.68,-7.),(13.72,-3.17),(14.03,1.1),
                  (12.32,7.23),(10.21,9.45),(0.,9.45)][min(k,n-k)]
            ring.append(p+y*h+x*(sx if k>6 else -sx))
            continue
        if mode==15:
            sx,h=[(0.,-5.8),(10.7,-5.8),(12.48,-3.18),(12.48,1.63),
                  (12.36,5.46),(9.46,7.88),(0.,7.88)][min(k,n-k)]
            ring.append(p+y*h+x*(sx if k>6 else -sx))
            continue
        if mode in [11,12,13,16]:
            a+=np.pi/8.
            ring.append(p+y*(1.35+np.cos(a)*9.61)+x*np.sin(a)*(21.6 if mode==12 else 14.8))
            continue
        radius=21. if mode==3 else 15.6
        if mode in [4,7]:
            k=np.arange(start,end+1)[:,None]
            radius+=.65*np.sin(k*.36+a*7)+.6*np.sin(3*a+k*.118)
        ring.append(p+y*1.35+(x*np.sin(a)+y*np.cos(a))*radius)
    points=np.stack(ring,axis=1).reshape(-1,3)
    return p,n,points

def check(path,fit=False,sightlines=()):
    head,raw=parse(path)
    name=path.stem
    rows=raw.reshape(-1,15).astype(float)
    scene,data=parse(RES/'Scenery'/(name+'.scape'))
    land=Landscape(scene,data)
    verts,tris,links,meta=driving_zone(head,rows,sightlines)
    zone=mesh(verts,tris)
    use=rows[::5]
    if sightlines:
        extra=np.zeros((21*len(sightlines),rows.shape[1]))
        extra[:,:3]=sight_centres(sightlines)
        use=np.vstack((use,extra))
    margin=np.where(use[:,10]!=0.,40.,18.)
    matches=[]
    def record(label,index,p,basis,intersections):
        if not intersections:return
        hits={}
        for _,k in intersections:
            e,j,t=meta[k]
            if (e,t) not in hits:hits[(e,t)]=[]
            hits[(e,t)].append(j)
        for (e,t),js in hits.items():
            road=head['links'][e]
            a,b=[round(road['begin']+float(j)/(road['count']-1)*(road['end']-road['begin']),1) for j in (min(js),max(js))]
            matches.append(dict(name=label,index=int(index),link=e,area=t,begin=a,end=b,pos=list(np.round(p,1))))
    cursor=0
    groups={}
    galleries=[]
    planted=garden_groups(scene['table'],data,rows,zone,name in ('sp1','sp2')) if fit else {}
    # Vectorized broad phase keeps distant facades and rocks out of the BVH.
    for family,count in scene['table'].items():
        instances=data[cursor:cursor+count*12].reshape(-1,4,3)
        cursor+=count*12
        if family in planted:
            if len(planted[family]):groups[family]=planted[family]
            continue
        if family not in lib:
            raise RuntimeError(family+' missing')
        v,f=lib[family]
        keep=np.ones(count,dtype=bool)
        instances=instances.copy()
        if fit and family in OUTCROP:
            land.attach(instances,v)
            tunnel_recess(name,family,instances)
        for j,m in enumerate(instances):
            # Both projected figures are non-solid. Their shader fades out
            # *before* a camera or a car crosses the projection volume.
            if family in ('Vision','Colossus','RightGuide','LeftGuide'):continue
            p=m[3].astype(float)
            verts=v@m[:3]+p
            a=verts.min(axis=0)
            b=verts.max(axis=0)
            near=(use[:,0]>a[0]-margin)&(use[:,0]<b[0]+margin)&(use[:,2]>a[2]-margin)&(use[:,2]<b[2]+margin)&(use[:,1]>a[1]-margin)&(use[:,1]<b[1]+margin)
            if not near.any():continue
            hits=mesh(verts,f).overlap(zone)
            record(family,j,p,m,hits)
            if not hits or not fit:continue
            if family in ENVELOPES:
                raise RuntimeError(f"{name} {family} needs an open swim lane")
            if family in ('Bore','Sepulchre','Throat','Projector','ScanBeam','Condenser','Radiator','SkyDragon','Crucible','Biosphere','Meridian','BotanicCollar','Dynamo','Collector','PowerBeam','BeamColumn','Wheel','Spindle','PrismGate','LockRing','SkyDock','Winch','Downshaft','LiftRack','Piston','Cogwheel','Mill','GearBlock','Furnace','Adit','Refinery','LavaJet','Lampion','Cantilever','Post','Trestle','Ripsaw','SawMotor','Sawmill','MeshCeiling','Nursery','Condensation','Lumber','LogRollers','FigArch','Strangler','Raincrown','Transit','LockHouse','Inlet','Flare','IceArcade','IceArcadeEast','SnowTruss','PolarHall','PolarGlass','HoverLifter','LifterJets','Escort','IceCitadel','CitadelGlass',
                          'EyeVault','GalleryScreen','GalleryTie','Conductors','SunMast','SolarWall','SolarWallGold','SolarWallBlue','SolarSpur','SolarBed','SolarQuay','LockBridge','SunCore','SunPlasma','HorizonGate','Pyramidion',
                          'Jackal','SunCourt','RoyalVault','SunWall','Pharaoh','CrimsonSpan','Abydos','Concourse','Aerostat','Dockside','Heliport','LabHall','TestLaunch','TestLanding','LabPressure','LabIntake','KilnArc','Smelter','SkyFin','CanopyTower','ChevronWall','HoverDeck','Underbrace','WingSign','BasinWall','Caisson','Breakwater','FrozenCut','CuttingHead','SecondHead','DrillLining','DrillBase','DoublePier','TideDock','TideHall','TideWorks','Manta','Airship','SkyAd','ShalePort','CanopyCut','Bowspan','RootArch','CrownVault','WildBridge','Grapple','GorgeGate','SkyYoke','Lattice','Limestone','TwinBluff','BlueDivide','SlateBridge','FlueRidge','FumeArch','Fractionator','Retort','Sluice','SignalTiles','QuarryPortal','QuarryNet','QuarryCrane','Skull'):
                # The galleries and their portal rings share a world-space
                # reference. A conflict here must be fixed in the model.
                continue
            # Open up an arch without moving the driving line. Tall, far
            # free-standing props move away from the nearest section instead.
            if family in ('StartArch','SunGate','LabBridge','Gantry','Torii','Iris','CableGate','Portico','Control','Marina'):
                for sx in (1.,1.09,1.22,1.38,1.52,1.7):
                    q=m.copy()
                    q[0]*=sx
                    if family=='Iris':q[1]*=sx
                    if family=='StartArch':q[3]-=q[1]*.54
                    if not mesh(v@q[:3]+q[3],f).overlap(zone):
                        instances[j]=q
                        break
                else:
                    if family=='StartArch': raise RuntimeError('Start gate intersects: '+name)
                    keep[j]=False
            elif family in ("Heliconia","MistCurtain","Extractor","TwinLift","GroveBelt","GardenLetters"):
                continue
            elif family in ("Loam","Sisal","Calathea","Buttress"):
                keep[j]=False
            elif family in OUTCROP:
                # Avoid raising a seated cliff off its foundation.
                keep[j]=False
            elif family=="SphinxPass":
                raise RuntimeError("The Sphinx must clear the centre lane and both side routes.")
            elif family in ('Pressure','Rampart','Heliostat','Brace','Arrow','ArrowLeft','Emitter','LightMast','Column'):
                keep[j]=False
            else:
                index=int(np.argmin(np.sum((rows[:,:3]-p)**2,axis=1)))
                delta=p-rows[index,:3]
                if family in ('Temple','Idol','Sphinx'):delta[1]=0
                delta=delta/max(.01,np.linalg.norm(delta))
                for dist in (6.,12.,20.,37.,61.):
                    shift=delta*dist
                    if not mesh(verts+shift,f).overlap(zone):
                        instances[j,3]+=shift
                        break
                else:keep[j]=False
        if keep.any():groups[family]=instances[keep]
    # A projected chevron has no collision volume, but it does need an
    # emitter. Remove any pair the clearance test displaced at a crossing.
    if 'Emitter' in scene['table']:
        stems={p.tobytes() for p in groups.get('Emitter',[])}
        for key in ('LeftGuide','RightGuide'):
            if key not in groups:continue
            visible=[p for p in groups[key] if p.tobytes() in stems]
            if visible:groups[key]=np.asarray(visible)
            else:del groups[key]
    for j,(e,start,end,mode) in enumerate(scene['tubes']):
        p,n,points=tunnel_shell(links,e,start,end,mode)
        intersections=mesh(points,strip(len(p),n+1)).overlap(zone)
        record("Tunnel",j,p[0],None,intersections)
        if not intersections or not fit:
            galleries.append([e,start,end,mode])
            continue
        # A portal before and after each crossing rather than a wall across
        # the other road. Leave a small margin for the chase camera.
        skip=set()
        for k,_ in intersections:
            t=k//(2*n)
            skip.update(range(t-5,t+6))
        a=start
        for t in range(end-start+1):
            if t not in skip and t<end-start:continue
            if start+t-a>=12:galleries.append([e,a,start+t,mode])
            a=start+t+1
    if scene['size']:
        n=scene['size']
        field=land.ground
        coords=np.rint((rows[:,[0,2]]-scene['origin'])/scene['step']).astype(int)
        h=rows[:,1]-field[coords[:,1],coords[:,0]]
        if h.min()<3.:print('Terrain centre line',name,h.min())
    if fit:
        scene['tubes']=galleries
        # A pressure collar is fixed to an actual ring of its glazed
        # tunnel. Discard fittings orphaned by cuts at an overpass.
        if 'Pressure' in groups:
            necks=[links[e][0][a:b+1]+links[e][1][a:b+1]*1.35
                   for e,a,b,m in galleries if m==5]
            centers=np.vstack(necks) if necks else np.empty((0,3))
            held=[part for part in groups['Pressure']
                  if np.any(np.linalg.norm(centers-part[3],axis=1)<.05)]
            if held:groups['Pressure']=np.array(held)
            else:del groups['Pressure']
        paths=[link[0][::6] for link,e in zip(links,head['links']) if not e['air']]
        scene['occlusion'],shade=land.bake(groups,paths)
        surface=shade+bytes(-len(shade)%4)+land.ground.tobytes() if land.n else b''
        scene['table']={family:len(arr) for family,arr in groups.items()}
        header=json.dumps(scene,separators=(',',':')).encode()
        geom=np.vstack(list(groups.values()))
        payload=b'WRS2'+struct.pack('<I',len(header))+header+geom.astype('<f4').tobytes()+surface
        (RES/'Scenery'/(name+'.scape')).write_bytes(payload)
    return matches

if __name__=="__main__":
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    selected=[x for x in args if not x.startswith('--')]
    all_hits={}
    for path in sorted((RES/'roads').glob('*.road')):
        if selected and path.stem not in selected:continue
        if '--fit' in args: check(path,True)
        hits=check(path)
        all_hits[path.stem]=hits
        print(path.stem,len(hits),sorted(set(h['name'] for h in hits)),flush=True)
    (OUT/'clearance.json').write_text(json.dumps(all_hits,indent=2))
    print('Conflicts with the driving envelope:',sum(map(len,all_hits.values())))
    if any(all_hits.values()) and '--strict' in args:raise RuntimeError('Unresolved scenery conflicts')
