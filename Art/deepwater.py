"""Architecture and ring gaskets around the two dive routes."""
from math import sin, cos, pi
import numpy as np
from roads import UP, norm, unit


def harbour(world):
    # Shared datum for both jump paths, so the two waterside facades frame
    # the high and low approaches equally. Coordinates: right, downrange.
    nose=world.g.links[10].xyz[0]
    f=unit((world.g.links[10].xyz[-1]-nose)*[1.,0.,1.])
    r=np.cross(f,UP)
    def frame(x,d,h=.0):
        return nose+x*r+d*f+h*UP

    # Leave open water around the airship and the quays, as well as a
    # clear approach to the bend between the dome and the control tower.
    for family in ['SeaFort','Derrick','Buoy','Lifeboat','Flare','Inlet',
                   'Terminal','Citadel','Pod','Reef','Island','Research']:
        if family not in world.items:continue
        survivors=[]
        for item in world.items[family]:
            delta=item[-3:]-nose
            x,d,h=delta@r,delta@f,delta[1]
            occupied=(x+226.3)**2+(d-393.2)**2<217.**2 or (-346.<x<-29. and -14.<d<204.)
            if family in ('SeaFort','Derrick','Lifeboat','Inlet','Flare','Island','Research'):
                occupied=occupied or (-293.<x<426. and 47.<d<547.)
            if family=='Buoy' and -198.<x<175. and 91.<d<368.:occupied=True
            if not occupied:survivors.append(item)
        if survivors: world.items[family]=survivors
        else:del world.items[family]
    # Seven portals carrying both landings above the through road.
    for d in np.linspace(456.,564.,7):
        world.add("DoublePier",frame(-6.8,d,-33.6),(1.143,1.,1.),f)
    if 'Brace' in world.items:
        world.items['Brace']=[i for i in world.items['Brace']
            if not (abs((i[-3:]-nose)@r+6.8)<9. and 450.<(i[-3:]-nose)@f<569. and
                    i[-2]>nose[1]-38.)]
    world.add('TideHall',frame(-226.3,393.2),1.,f)
    world.add('TideWorks',frame(-184.,108.),1.,f)
    world.add('Manta',frame(19.2,161.,-15.3),1.,r*(3**.5/2)+f*.5)
    world.add('TideDock',frame(40.,285.),1.,r*.5-f*(3**.5/2))


def station(world):
    blue=world.id==7
    roads=world.g.links
    f=np.array([1.,0.,0.]) if blue else np.array([3**.5/2,0.,-.5])
    start=roads[0].xyz[0]
    world.add("LockHouse" if blue else "Transit",start-f*(20. if blue else 26.),1.,f)

    def smokestack(x,z,h,size):
        q=np.array([x,h,z])
        for name in ("Inlet","Flare"):world.add(name,q,size)
        for family in ['SeaFort','Derrick','Buoy','Lifeboat']:
            if family not in world.items:continue
            kept=[a for a in world.items[family] if norm((a[-3:]-q)[::2])>(33. if family in ('Buoy','Lifeboat') else 68.)]
            if kept:world.items[family]=kept
            else:del world.items[family]

    if blue:
        for x,y,z,t,dx,dz,angle in [
                # Partially collapsed financial district, visible through the spiral.
                (307,-117,102,.68,.143,-.052,.541),(329,-127,24,.92,.3,.071,.96),
                (373,-161,119,1.21,.26,.02,.319),(399,-168,11,1.17,-.37,.154,-.481),
                (450,-171,115,1.28,-.183,.097,.94),(494,-163,10,1.34,.33,-.18,.081),
                (528,-176,139,1.29,-.31,.24,.64),(596,-201,160,1.72,.38,-.16,-.51),
                (721,-203,19,1.55,-.024,-.16,.54),(811,-148,-166,1.28,-.016,.031,.13),
                (743,-221,109,1.82,.13,.31,.89),(850,-165,95,1.14,-.121,.064,.48),
                (701,-184,-161,.95,-.093,-.061,.12),(525,-247,-130,1.18,-.24,.146,.19),
                (522,-223,-44,.98,.061,.17,.75),(284,-118,181,1.09,-.42,-.19,.47)]:
            p=np.array([x,y,z])
            world.add("Archive" if x%2 else "Exchange",p,t,np.array([sin(angle),0.,-cos(angle)]),unit(np.array([dx,1.,dz])))
        for a,b,h,s in [(217,16,-11,1.16),(194,146,-13,1.48),(-155,-11,-11.,1.16),(-155,152,-11.,1.16),
                        (-442,4,-11.,1.3),(-650,283,-11.,1.41),(625,-490,-11.,1.58)]:
            smokestack(a,b,h,s)
        # Shell around the two full turns of the helical ascent. Exclude
        # floating props from the lock and from behind the breakwater.
        centre=np.array([173.,.0,-395.])
        for family in ['SeaFort','Derrick','Buoy','Lifeboat','Truss','Column','Dome','Pedestal']:
            if family not in world.items:continue
            survivors=[]
            for record in world.items[family]:
                delta=record[-3:]-centre
                reach=170. if family in ('SeaFort','Derrick') else 125.
                if delta[2]>-25.:reach+=66.
                if norm(delta[::2])>reach:survivors.append(record)
            if survivors:world.items[family]=survivors
            else:del world.items[family]
        world.add("Caisson",centre)
        world.add("Breakwater",centre)
        # Oil platforms at the first descent.
        world.add("Derrick",np.array([134.,-11.,-12.]),1.26,f)
    else:
        for a,b,h,target in [(573,-225,-28.,87.),(621,47,-28.,82.),(341,-535,-28.,91.),
                         (4,-534,-28.,96.),(17,-408,-28.,103.),(-330,143,-28.,96.),
                         (410,-65,-28.,59.),(123,23,-28.,61.),(100,-62,-28.,46.)]:
            smokestack(a,b,h,(target-h)/87.)
        world.add("SeaFort",np.array([28.,-28.,-65.]),1.41,f)
        harbour(world)
    # Continuous glazing, with a clamped, faceted expansion joint every
    # 21 or 39 metres. The initial plunge in SC1 is an open water vortex.
    for e,a,b,m in world.tubes:
        if m!=5 or (not blue and (e in (0,1) or (e==2 and a==0))):continue
        edge=roads[e]
        pitch=21.23 if blue else 38.6
        m_per=edge.length/(edge.count-1)
        for s in np.arange(a*m_per,b*m_per+1.,pitch):
            j=round(s/m_per)
            world.add("Pressure",edge.xyz[j]+edge.up[j]*1.35,1.,edge.forward[j],edge.up[j])
