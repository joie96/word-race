"""Course-specific landmarks and the rock cut below Mistfall Pass's hairpin."""
import math
import numpy as np

UP=np.array([0.,1.,0.])


def assemble(s):
    from karst import MIST
    for name,(x,z) in MIST.items():s.structure(name,[x,0.,z])
    first=s.g.first
    links=s.g.links
    s.on(first,0.,"Smelter",scale=(1.48,.93,1.05),level=True)
    for position in (-42.,11.):
        s.on(first,0.,"Sluice",(0.,.04,position),level=True)
    for k in (-1,1):
        for d in (-72.,-14.,32.):
            p=first.xyz[0]+first.forward[0]*d+UP*10.48+first.right[0]*21.78*k
            s.add("SignalTiles",p,(1.05,.96,1.),first.forward[0]+first.right[0]*k*.631)
    s.on(first,0.,"Skull",(0.,11.62,31.8),.869,True)
    # Anchor the four columns against the outside edge of the banked
    # gallery. Keep the wide sections of their bodies out of the rail.
    e=links[2]
    for d in (187.,336.):
        s.on(links[5],d,"SkyYoke",level=True)
    s.on(links[5],246.,"Trestle",scale=(.74,.81,.95),level=True)
    for i,d in [(14,294.),(16,3.)]:
        for side in (-1,1):
            s.on(links[i],d,"Lattice",(19.87*side,0.,0.),(.85,.94,.85),True)
    s.structure('GorgeGate',[-765.,38.,550.])
    s.structure('GorgeGate',[-566.,36.,710.],1.,-math.pi/2.)
    s.structure('Grapple',[-612.,54.,755.])
    s.structure('Grapple',[-639.,62.,768.],1.13)
    # Cooling towers on opposite sides of the raised wall.
    s.structure('Condenser',[-808.5,-17.,-253.5],(.339,.452,.339))
    s.structure('Radiator',[-670.,-15.,-310.],(.273,.502,.273))
    for d in (205.,225.,244.,268.):
        j=round((e.count-1)*d/e.length)
        right=np.cross(e.forward[j],UP)
        p=e.xyz[j]+right*(19.41/np.linalg.norm(right))
        s.add('Retort',p+UP*1.56,1.,e.forward[j])
    s.structure('Fractionator',[214.,0.,224.],1.,math.pi*.3,25.)
    for j,d,h in [(27,35.,15.87),(35,43.,17.69)]:
        s.on(links[j],d,'Skull',(0.,h,0.),1.217,True)
    s.on(links[37],582.,'Skull',(0.,15.4,0.),1.16,True)
    for e,a,b,k in [(5,196.,220.,13),(5,298.,328.,13),(27,37.,187.,13),
                    (26,232.,348.,13),(37,1.,35.,16),(37,233.,301.,14)]:
        s.tunnel(links[e],a,b,k)
    for e,d,scale in [(37,4.,1.),(37,232.,1.02),(37,300.,1.06)]:
        s.on(links[e],d,'QuarryPortal',scale=scale)


def border(s):
    trees=['Canopy','Kapok','RainTree','Palm','Bush','Fir','Boulder','Tor','Scree','Spires']
    rocks=['Butte','Vulcan','Stack','Karst','Basalt','Crag','Ridge','Column']
    fixtures=['LightMast','Emitter','LeftGuide','RightGuide','Arrow','ArrowLeft','BillLeft','BillRight']
    for name in trees+rocks+fixtures:
        if name not in s.items:continue
        keep=[]
        for a in s.items[name]:
            x,y,z=a[-3:]
            if -50.<x<127. and -213.<z<41.:continue
            if name not in fixtures and ((x+670.)**2+(z+310.)**2<42.**2 or
                                         (x+802.)**2+(z+250.)**2<41.**2):continue
            if name not in fixtures and any((x-a)**2/b**2+(z-c)**2/d**2<1.
                    for a,b,c,d in [(16.,173.,739.,127.),(-665.,197.,687.,189.),
                                   (-768.,97.,168.,189.),(240.,119.,409.,119.)]):continue
            if name not in fixtures and -522.<x<81. and -493.<z<-194.:continue
            if name in fixtures and ((-812.<x<140. and z>530. and x<-543.) or
                     (-503.<x<30. and -419.<z<-211.) or
                     (-821.<x<-693. and 13.<z<295.) or
                     (x>-111. and z>667.) or (x>143. and 359.<z<489.)):
                if name in ['LightMast','BillLeft','BillRight']:continue
            if 35.<x<365. and 62.<z<321.:continue
            if name in fixtures and 301.<x<663. and -61.<z<319.:continue
            if name in rocks and (x-494.)**2+(z-106.)**2<149.**2:continue
            keep.append(a)
        if keep:s.items[name]=keep
        else:del s.items[name]
