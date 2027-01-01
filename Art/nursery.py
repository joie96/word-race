"""Planting and industrial elements, with positions measured along the roads."""
import math, random
import numpy as np
from roads import UP, norm, unit


def plant(world):
    roads=world.g.links
    r=random.Random(6435+world.id)
    def frame(e,s):
        edge=roads[e]
        j=round(min(.999,s/edge.length)*(edge.count-1))
        d=unit(edge.forward[j]*[1,0,1])
        return edge.xyz[j],d,np.cross(d,UP)
    def bed(e,a,b,signs=(-1,1),step=10.,orchids=False):
        for j,s in enumerate(np.arange(a,b,step)):
            p,f,w=frame(e,s)
            if norm(f)<.86: continue
            edge=roads[e]
            j0=round(s*(edge.count-1)/edge.length)
            up=unit(edge.up[j0]-np.dot(edge.up[j0],f)*f)
            for k in signs:
                x=k*r.uniform(16.,19.)
                if world.id==6 and e in (1,15,24,32):
                    x+=k*2.85
                    if e in (15,24):x+=k*2.32
                if world.id==14 and e in (8,25):
                    x+=k*3.48
                # The upper landing of the next jump comes back alongside
                # these two pots. Keep both plants and their stone supports
                # together on the outer side of the garden instead.
                if world.id==6 and e==1 and k==1 and 220.<s<245.:
                    x=-26.5
                q=p+w*x
                sh=r.uniform(.86,1.48)
                # Low leaves at the Y merge leave a view down either lane.
                if world.id==14 and e==53 and s<8.:sh=min(sh,.874)
                if world.id==6 and e==15 and j==0 and k==1:sh=min(sh,.96)
                d=w*k*math.sin(1.44*j)+f*math.cos(1.44*j)
                world.add("Banana",q-up*r.uniform(3.2,6.),(sh*.83,sh,sh*.83),d,up)
                # The hanging garden rests on the narrow ledge of the deck.
                world.add("Planter",q-up*4.74,(1.13,1.62,1.75),f,up)
                world.add("Ferns",q-up*2.7,1.67,-d,up)
                if orchids and j%2==0:
                    t=.37+r.random()*.32
                    world.add("OrchidSpray",q-up*2.67,t,d,up)
    def arch(e,s,scale=1.):
        p,f,w=frame(e,s)
        world.add("FigArch",p,scale,f,-UP if world.id==6 and e==15 else UP)
        world.occupied.append([p[0],p[2],21.])
    def trees(e,a,b,t,base=1.):
        for s in np.arange(a,b,t):
            p,f,w=frame(e,s)
            if norm(w)<.75:continue
            for k in (-1,1):
                q=p+w*k*r.uniform(28.,55.)+f*r.uniform(-9.,9.)
                scale=base*r.uniform(.67,1.18)
                q[1]=max(world.floor(q)-11.,p[1]-r.uniform(8.,34.))
                crown=q+UP*(54.*scale)
                layers=world.positions[np.abs(world.positions[:,1]-crown[1])<13.+18.*scale]
                if len(layers) and np.min(norm((layers-q)[:,::2]))<12.+scale*38.:continue
                if not world.clear(q,9.*scale,q[1]-120.,q[1]+66.*scale,True,False):continue
                axis=w*k*math.sin(s)+f*math.cos(s)
                world.add("Strangler",q,scale,axis)
                world.add("Raincrown",q,scale,axis)
    if world.id==6:
        bed(32,92.,200.,step=8.4,orchids=True)
        bed(0,0.,96.,step=8.3,orchids=True)
        bed(1,113.,244.,step=10.4)
        bed(1,356.,505.,step=11.4)
        bed(15,963.,1077.,step=12.)
        bed(24,128.,459.,step=11.7)
        bed(29,121.,226.,(1,),10.3,True)
        bed(30,134.,227.,(-1,),10.3,True)
        arch(3,12.)
        arch(1,302.,1.22)
        arch(24,1072.,1.11)
        arch(15,998.,(.99,.88,1.))
        for e,a,b,t,h in [(0,13,120,43,1.32),(1,113,529,27,1.45),(3,0,236,36,1.79),
                           (3,480,620,28,2.52),(12,64,200,30,1.5),(24,17,913,41,1.37),
                           (15,388,1264,32,1.35),(30,148,220,43,1.43)]:trees(e,a,b,t,h)
    else:
        bed(53,30.,128.,step=8.91)
        bed(2,21.,171.,(1,),10.)
        bed(1,7.,117.,(-1,),10.)
        bed(17,331.,377.)
        bed(25,33.,248.,step=13.)
        bed(53,0.,25.,step=9.)
        arch(2,203.,1.02)
        arch(17,348.,1.33)
        arch(25,184.,1.16)
        arch(53,76.,(1.11,1.36,1.34))
        for e,a,b,t,h in [(2,11,490,28,1.45),(5,30,165,33,1.26),(17,283,390,31,1.4),
                           (19,17,483,43,1.4),(22,74,230,38,1.33),(25,57,465,42,1.35),
                           (26,80,310,33,1.64),(46,20,131,39,1.7),(53,30,139,32,1.49)]:
            trees(e,a,b,t,h)
        # Shared centre of the ribbed walls and their glass skin.
        for k in ["Nursery","Condensation","GroveBelt","GardenLetters"]:
            world.structure(k,[-155.,0.,-889.])
        for k in ["Sawmill","MeshCeiling"]:world.structure(k,[-622.,58.,-600.])
        from mill_sites import racks,cutters
        for p,q,scale,d in racks(roads):
            world.add("Lumber",p,scale,d)
            world.add("LogRollers",q,scale,d)
        for p,scale,d in cutters(roads):
            for name in ('Ripsaw','SawMotor'):
                world.add(name,p,scale,d)
        # No natural rock spires, shrubs or crowns inside the mill.
        for name in ('Karst','Butte','Tor','Crag','Palm','Canopy','Kapok','RainTree','BillLeft','BillRight'):
            if name not in world.items:continue
            kept=[a for a in world.items[name] if not (-787.<a[-3]<-468. and -846.<a[-1]<-218.)]
            if kept:world.items[name]=kept
            else:del world.items[name]
