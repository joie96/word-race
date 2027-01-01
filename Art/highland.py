"""Course-specific bridge and lift placements in the two polar basins."""
import math
import numpy as np
from roads import UP

def carve(s,terrain):
    if s.id not in (9,13):return
    y,x=np.ogrid[0:s.dims,0:s.dims]
    x=x*s.spacing+s.corner[0]
    y=y*s.spacing+s.corner[1]
    def yard(cx,cy,width,bottom):
        ramp=np.hypot(x-cx,y-cy)
        elevation=bottom+np.maximum(0.,ramp-width)**1.43*.27
        np.minimum(terrain,elevation,out=terrain)
    if s.id==13:
        yard(-57.,-175.,92.,-23.)
        yard(-1210,21,91.,-22.)
        yard(-593,-650,64.,-17.)
        along=(x+478.22)*.865866+(y+625.14)*.500276
        side=-(x+478.22)*.500276+(y+625.14)*.865866
        reach=np.maximum(np.maximum(-40.-along,along-594.),0.)
        np.minimum(terrain,-45.+np.maximum(0.,np.hypot(reach,side)-48.)**1.53*.34,out=terrain)
        # Clear an opening towards the sea on the approach to the lift.
        shore=np.maximum(0.,y-76.)*.41
        depth=-48.+np.maximum(0.,x+1310.)*.91+np.maximum(0.,-y+23.)*1.63-shore
        np.minimum(terrain,depth,out=terrain)
    else:
        yard(-143,348,46.,-37.)
        yard(-256.,-472.,194.,-46.)
        yard(57,42,45.,-19.)

def excavation(s):
    # Work in the upper approach frame to cover both the charged and the
    # low route. The second cutting wheel frames the entire high arc.
    air=s.g.links[39]
    p=air.xyz[0]
    f=air.xyz[-1]-p
    f[1]=0.
    f/=np.linalg.norm(f)
    r=np.cross(f,UP)
    origin=p+UP*15.3
    for name in ['FrozenCut','CuttingHead','DrillLining','DrillBase']:
        s.add(name,origin,1.,f)
    s.add('SecondHead',origin,1.,f)
    for x,y,z,size in [(34.,24.,79.,.746),(-27.6,-14.,347.,.74)]:
        point=origin+f*z+UP*y+r*x
        for key in ('Escort','LifterJets'):
            s.add(key,point,size,f*.53-r*(.848 if x>0 else -.848))


def equipment(s):
    # Three points along the upper deck and a hauler above the first fork.
    # These are independent from the suspended cable cars crossing the gorge.
    yard=[([262.,33.,-246.],2.96),([-324.,43.6,-380.],.785),
          ([-199.,49.,-466.],.785),([-448.,97.,-69.],1.61)] if s.id==9 else [([-40.,49.,-403.],-1.42)]
    for index,(p,yaw) in enumerate(yard):
        s.structure("HoverLifter" if index==0 else "Escort",p,1.,yaw)
        s.structure("LifterJets",p,1.,yaw)
    if s.id==9:
        # Dark granite banks flank the take-off over the lower causeway.
        for x,z,w,h,d,yaw in [(189,-343,41,134,67,.24),(322,-273,38,151,73,-.193),
                (305,-187,44,187,94,-.41),(183,-249,33,119,51,-.14),
                (210,-123,56,163,92,-.59),(389,-310,58,162,94,-.26),
                (372,-144,43,123,73,.286)]:
            s.structure("Col",[x,-47.,z],(w,h,d),yaw)
        s.structure("IceCitadel",[-256.,-42.,-472.])
        s.structure("CitadelGlass",[-256.,-42.,-472.])
        s.at(0.,"SnowTruss")
        s.at(0.,"IceArcade")
        s.structure("Mill",[-143.,-4.,348.],(1.,1.16,1.),-.46,28.)
        for index,metre in [(1,270),(7,83),(9,64),(16,114),(16,214),(18,97),(27,137),(33,157),(37,95)]:
            s.on(s.g.links[index],metre,'CableGate')
        # The paired posts rise from the concrete sill of the banked turn.
        s.structure("GearBlock",[309,-3,-50],1.22,-.31,20.)
        s.structure("GearBlock",[-605,12,-220],1.21,1.48,20.)
        return
    excavation(s)
    for name in ('PolarHall','PolarGlass','IceArcadeEast'):s.at(0.,name)
    s.structure('Winch',[-1210.,0.,21.],1.,0.,89.)
    s.structure('Downshaft',[-593.,0.,-650.],(.71,.875,.71),-math.pi*.5,64.)
    s.structure('Spindle',[-1210.,378.,21.],1.041)
    s.structure('Piston',[-1210.,0.,21.])
    s.structure('LiftRack',[-1210.,0.,78.])
    for n in range(5):
        h=78.+52.*n
        x=-1210.+(-12. if n%2 else 12.)
        s.structure("Cogwheel",[x,h,74.],1.02)
        s.structure("Cogwheel",[x+(-1 if n%2==0 else 1)*21.,h,74.],.69)
    for n in range(4):
        s.structure("Cogwheel",[-639.,62.+52.*n,-648.],1.38,1.57)
    for index,metre in [(3,103.),(11,63.),(27,98.),(26,361.),(41,63.),(45,133.)]:
        s.on(s.g.links[index],metre,'CableGate')
    for p,yaw in [([-684,334,-464],-.75),([-758,335,-548],-.75),([-554,16,-680],1.57),([-554,16,-621],1.57)]:
        s.structure('GearBlock',p,1.15,yaw,19.)

def clear_chambers(s):
    if s.id not in (9,13):return
    def allowed(p):
        x,y,z=p
        if s.id==13:
            along=(x+478.22)*.865866+(z+625.14)*.500276
            side=-(x+478.22)*.500276+(z+625.14)*.865866
            if -43.<along<620. and abs(side)<92. and y<141.:return False
            return math.hypot(x+57.,z+175.)>101. and math.hypot(x+1210.,z-21.)>92. and math.hypot(x+593.,z+650.)>70.
        return math.hypot(x+256.,z+472.)>201. and math.hypot(x+143.,z-348.)>42. and not (abs((x-227.)*.966-(z+502.7)*.259)<21. and -121.<(x-227.)*.259+(z+502.7)*.966<123.)
    for kind in ['Spires','Scree','Fir','Ridge','Crust','Cirque','Schist','Massif','Saddle','Col','Horn','Boulder','Tor','Lift','Shelf','Iceberg','Basalt','Shiver','Dome','Truss','Petro','Arcology','Column','LightMast']+(['Auger','BillLeft','BillRight','CableGate'] if s.id==13 else []):
        if kind in s.items:
            kept=[v for v in s.items[kind] if allowed(v[-3:])]
            if kept:s.items[kind]=kept
            else:del s.items[kind]

def spurs(s):
    """Follow contours left exposed by the road cuts. Keep the centre
    of a buttress below the snow and its crest above the up-slope side."""
    if s.id not in (9,13):return
    rng=np.random.default_rng(s.id+12041)
    dy,dx=np.gradient(s.terrain,s.spacing)
    slope=np.hypot(dx,dy)
    z,x=np.where((slope>.57)&(slope<4.2))
    loc=np.column_stack((x,z))*s.spacing+s.corner
    road=s.positions[::3]
    placed=[]
    def allow(p,radius,clear):
        for other,width in placed:
            if np.sum((other-p)**2)<((radius+width)*clear)**2:return False
        return True
    def add(key,site,dims,forward):
        placed.append((site[::2].copy(),dims[0]))
        s.add(key,site,dims,forward)
    # First hairpin. The wall on the far side of the suspended lane cuts
    # across the local granite beds at an awkward angle. Keep the gap below
    # the lift clear while continuing the strata towards the frozen river.
    if s.id==9:
        for i,(u,v,w,h,d) in enumerate([(439.,-164.,18.,39.,13.),(434.,-136.,22.,42.,12.),
                (439.,-112.,21.,38.,13.),(445.,-38.,29.,49.,16.),(438.,4.,32.,58.,23.),
                (448.,39.,24.,47.,21.),(434.,86.,25.,42.,14.)]):
            pt=np.array((u,.0,v))
            pt[1]=s.floor(pt)-h*.23
            add("Schist" if i%2 else "Cirque",pt,(w,h,d),np.array((-1.,0.,rng.uniform(-.24,.31))))
    for j in rng.permutation(len(loc)):
        if len(placed)>=184:break
        q=loc[j]
        dist=np.sum((road[:,::2]-q)**2,axis=1)
        near=np.argmin(dist)
        a,b=z[j],x[j]
        if dist[near]<27.**2 or dist[near]>151.**2:continue
        if s.terrain[a,b]<s.fluid-4. or s.terrain[a,b]>road[near,1]+115.:continue
        radius=rng.uniform(8.7,23.2)
        if not allow(q,radius,.82):continue
        depth=radius*rng.uniform(.44,.9)
        height=min(63.,radius*rng.uniform(.65,1.66)+8.7*slope[a,b])
        p=np.array((q[0],s.terrain[a,b]-height*.18,q[1]))
        direction=np.array((-dx[a,b],0.,-dy[a,b]))/slope[a,b]
        if direction.dot(road[near]-p)<-6.:continue
        if not s.clear(p,max(depth,radius)*1.13,p[1]-height*.3,p[1]+1.5*height):continue
        add("Schist" if rng.uniform()<.47 else "Cirque",p,(radius,height,depth),direction)
