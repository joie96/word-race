"""Buildings bracketing the treetop fork, crater rim and industrial canopy."""
import math
import numpy as np
from roads import UP,unit,norm


def assemble(s):
    links=s.g.links
    def tower(p,t=1.):
        s.structure('CanopyTower',p,t,reserve=16.*(t if isinstance(t,float) else t[0]))
    def fin(p,a,t=1.):s.structure("SkyFin",p,t,a,44.)
    if s.id==6:
        from karst import JUNGLE
        for name,(x,z) in JUNGLE.items():s.structure(name,[x,0.,z])
        s.on(links[15],1041.,"ShalePort")
        s.on(links[15],1214.,"ShalePort")
        s.on(links[24],273.,"ShalePort")
        s.on(links[24],938.,"ShalePort")
        s.on(links[0],0.,"BasinWall",level=True)
        s.structure("Airship",[459.,57.,-66.],1.,1.384)
        # Sponsor panels flanking each route on the crater rim.
        for point,yaw in [([436.,27.,-442.],2.42),([379.,29.,-386.],3.02),
                          ([518.,18.,-111.],-2.54),([431.,17.,-116.],2.976)]:
            s.structure("SkyAd",point,1.,yaw)
        for q in [[178.,-18.,23.],[178.,-18.,108.]]:
            tower(q,1.04)
        tower([291.,-29.,23.],(.615,.918,.615))
        tower([-568.,0.,-1055.],(2.,2.23,2.))
        fin([-355.,22.,-799.],.115)
        fin([-567.,36.,-732.],math.pi+.018,(1.12,1.14,1.14))
        s.structure("ChevronWall",[-471.,-7.,-1103.],(.911,.839,1.))
        s.structure("ChevronWall",[-482.,54.,-478.],(1.11,1.,1.),math.pi+.535)
        s.structure("ChevronWall",[382.,-20.,-462.],(.92,.97,.94),math.pi*.75)
        for t in (158.,203.,249.):
            s.on(links[3],t,"WingSign",scale=(1.1,.84,.964))
        for e in (10,11,23):s.on(links[e],11.46,"HoverDeck",level=True)
        s.structure("Underbrace",[-469.1,36.,-802.],(1.11,1.,1.))
        s.structure("Underbrace",[-468.4,32.2,-830.],(1.22,1.243,1.))
    else:
        from karst import CANOPY
        for name,(x,z) in CANOPY.items():s.structure(name,[x,0.,z])
        s.on(links[53],115.2,"RootArch",scale=(1.03,1.99,1.12))
        s.on(links[2],28.,"RootArch",(-3.9,.12,.0),(1.38,1.11,1.),True)
        s.on(links[2],154.,"RootArch",(.46,.22,.0),(1.057,1.25,.95),True)
        s.on(links[53],132.,"FigArch",scale=(1.36,1.63,1.51))
        s.on(links[2],77.,"FigArch",(-6.14,0.,0.),(1.37,1.32,1.83),True)
        s.on(links[7],56.,"Bowspan",level=True)
        s.on(links[17],17.,"ShalePort")
        s.on(links[19],439.,"ShalePort")
        s.on(links[19],613.,"ShalePort")
        for p,a in [([-439.,97.,-845.],-1.833),([-426.,97.,-799.],-1.835),
                    ([363.,44.,329.],.231),([313.,44.,316.],.247),
                    ([-263.,27.,586.],2.08),([287.,45.,398.],.245)]:
            s.structure("SkyAd",p,.85,a)
        fin([-487.,16.,631.],2.46,(1.13,.91,1.37))
        fin([-768.,39.,-152.],2.94,(1.15,.88,1.24))
        fin([-521.,53.,-41.],-1.22,(1.13,.91,1.14))
        for q in [[86.,20.,-552.],[-49.,19.,-550.],[144.,2.,-503.]]:tower(q,.916)
        tower([-766.,72.,494.],2.)
        for e in (6,13,24,41,43):
            s.on(links[e],11.46,"TwinLift" if e in (6,13) else "HoverDeck",level=True)


def border(s):
    stones='Boulder Tor Scree Spires Butte Vulcan Stack Karst Basalt Crag Ridge'.split()
    plants='RainTree Kapok Canopy Palm Bush Strangler Raincrown'.split()
    aerial='BillLeft BillRight'.split()
    for name in plants+stones+aerial:
        if name not in s.items:continue
        keep=[]
        for a in s.items[name]:
            x,y,z=a[-3:]
            if s.id==6:
                if ((x-402.-.084*(z+268.))/230.)**2+((z+268.)/233.)**2<1.09:continue
                if -115.<x<225. and -1020.<z<-428.:
                    if name in stones+aerial or x>0.:continue
                    if -90.<x<31. and -1003.<z<-898.:continue
                if name in stones and 228.<x<575. and -589.<z<-39.:continue
                if name in aerial and (-254.<x<190. and -121.<z<148. or -604.<x<-329. and -1115.<z<-411.):continue
                if name in stones+plants:
                    if -95.<x<154. and abs(z-37.-.268*(x-46.))<42.:continue
                    if -609.<x<-541. and -858.<z<-609.:continue
                    if -383.<x<-305. and -917.<z<-674.:continue
                    if -1210.<z<-989. and (x+568.)**2+(z+1055.)**2<43.**2:continue
                if name in stones:
                    if -660.<x<-293. and -1150.<z<-373.:continue
                    if 111.<x<329. and -53.<z<162.:continue
            else:
                if name in aerial and (-298.<z<-116. or -800.<x<-268. and z>250.):continue
                if name in stones+plants:
                    if -669.<x<-503. and 301.<z<442.:continue
                    if -662.<x<-376. and -143.<z<49.:continue
                    if -818.<x<-731. and -291.<z<19.:continue
                    if -558.<x<-413. and 572.<z<728.:continue
                if name in stones and (-25.<x<168. and -625.<z<-349. or -730.<x<-378. and 269.<z<490.):continue
            keep.append(a)
        if keep:s.items[name]=keep
        else:del s.items[name]
    valley(s)


def valley(s):
    """Plant short runs on the raised banks, leaving the two landing plates clear."""
    import random
    rng=random.Random(606+s.id)
    def bed(link,start,end,side,serrated=False,wall=False):
        e=s.g.links[link]
        for t in np.arange(start,end,10.8):
            j=round(t/e.length*(e.count-1))
            if j<0 or j>=e.count or e.up[j,1]<.9:continue
            u=unit(e.right[j]*[1.,0.,1.])*side
            forward=unit(np.cross(UP,u))
            edge=e.xyz[j]+e.right[j]*side*e.width[j]
            floor=edge+u*rng.uniform(5.43,6.27)-UP*rng.uniform(.91,2.24)
            if wall:
                s.add("Buttress",floor+u*2.7,(1.,rng.uniform(.72,1.08),.86),forward)
            else:
                s.add("Loam",floor,(1.,1.,.946),forward)
            for k in range(3 if not wall else 1):
                big=serrated and k==1
                radius=rng.uniform(1.09,1.41) if big else rng.uniform(.53,.931)
                radius*=.63 if wall else 1.
                delta=(k-1)*3.76+rng.uniform(-1.41,1.41)
                p=floor+forward*delta+u*(1.9 if big else rng.uniform(-1.15,.85))-UP*.63
                if wall:p-=u*2.16
                a=rng.uniform(0.,math.tau)
                scale=(radius,radius*rng.uniform(.81,1.36),radius)
                s.add("Sisal" if big or rng.random()<.196 else "Calathea",p,scale,forward*math.cos(a)+u*math.sin(a))
    if s.id==14:
        from avenue import run_frame
        p,f,r=run_frame(s,4)
        for family in ("Heliconia","MistCurtain","Extractor"):
            s.add(family,p-r*1.85,1.,f)
        bed(2,115.,312.,1,True)
        bed(2,218.,337.,-1)
        bed(2,322.,447.,-1,wall=True)
        bed(2,364.,500.,1,True)
        bed(2,443.,515.,-1)
        bed(5,1.,205.,1)
        bed(5,5.,62.,-1)
        # The two-tier spiral has a continuous planting tray, narrow
        # enough to leave the racing line below open at every crossing.
        e=s.g.links[8]
        for side in (-1,1):
            for j in range(14 if side<0 else 8,265 if side<0 else 232,3):
                r0=e.right[j]*side
                up=e.up[j]
                k=rng.uniform(4.87,10.87)
                base=e.xyz[j]+r0*(e.width[j]+k)
                for off in (-1,1):
                    a=rng.uniform(-2.87,2.95)
                    f0=r0*math.sin(a)+e.forward[j]*math.cos(a)
                    scale=rng.uniform(.73,1.29) if off>0 else rng.uniform(.41,.78)
                    pos=base+e.forward[j]*off*1.04+r0*off*1.72-up*.66
                    s.add("Sisal" if j%13==3 else "Calathea",pos,scale,f0,up)
        # Clear the visible gallery and the solar veins around it.
        for tag in "Karst Crag Ridge Bush RainTree Kapok Canopy Palm Strangler Raincrown Truss BillLeft BillRight".split():
            if tag not in s.items:continue
            q=np.stack(s.items[tag])[:,-3:]-p
            x=np.abs(q@r)
            d=q@f
            remove=(x<104.)&(d>401.)&(d<625.)
            if tag in ("Strangler","Raincrown"):remove|=(q@r>22.)&(x<81.)&(d>139.)&(d<220.)
            if tag.startswith("Bill"):remove|=(x<62.)&(d>5.)&(d<422.)
            if tag in ("Karst","Crag","Ridge"):remove|=(x<103.)&(d>181.)&(d<436.)
            s.items[tag]=[a for a,kill in zip(s.items[tag],remove) if not kill]
            if not s.items[tag]:del s.items[tag]
    else:
        bed(1,63.,227.,-1,True)
        bed(1,212.,336.,1)
        bed(3,109.,271.,1,True)
        bed(15,167.,283.,-1)
        bed(24,245.,357.,-1,True)
        bed(32,32.,146.,1)
