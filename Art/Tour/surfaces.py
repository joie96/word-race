"""Tour landscape masks. Regenerate after moving the props or terrain.
RGBA8, no colour space conversion. Coordinates match the survey height grid.
One low-frequency lookup modulates the existing high-resolution CC0 scans.
"""
from math import cos,sin,pi
import numpy as np


VEGETATION={
    'Canopy':27,'Fir':14,'Kapok':25,'Strangler':36,'HighAlbizia':24,'HighKapok':27,
    'Acacia':16,'Palm':19,'Banana':13,'StonePine':15,'RedMaple':17,'Nursery':79,'Orchid':15,'Loam':16,
    'AlpineFir':13,'Spruce':8,'Bush':12,'RainTree':17,'SeedVault':21,'WetBank':13,
    'Reef':12,'ReefPlinth':21,'Tangles':14,'ChimneySponge':13,'FanCoral':17,'Conch':5,
    'QuiverTree':13,'NileAgave':9,'OrchidSpray':16,'Cataract':38,'TreeFern':12
}
SITES={
    'LabPressure':46,'Exchanger':34,'InductionTower':24,'LabIntake':28,'PilotStack':19,
    'Petro':28,'FlueStack':38,'Condenser':54,'Firebox':48,'Retort':28,'Adit':38,'KilnArc':35,
    'Vulcan':93,'LavaJet':62,'Refinery':53,'SlagPool':18,'BasaltOrgan':24,
    'CanopyTower':28,'SeedVault':27,'Geofarm':28,
    'SeaFort':50,'Archive':31,'Exchange':34,'Derrick':52,'Bathyscope':21,
    'Research':38,'Inlet':26,'TidalFork':21,'Dome':33,'LiftHouse':29,'GearBlock':38,
    'Observatory':45,'CableSaddle':13,'Mill':37,'Auger':25,
    'Pyramid':84,'Guardian':28,'Pharaoh':26,'Sphinx':26,'Obelisk':15,
    'SunCore':65,'SolarFalcon':19,'Rampart':9,'Lotus':10,'SunGate':34,'Hypostyle':26,
}
FACES={'Stack','Ridge','Crag','Basalt','Karst','Butte','Plateau','Mesa','Tor','Iceberg','Shelf','Crust'}


def paint(s,matrices):
    n=s.dims
    if not n:return b''
    water=np.zeros((n,n),dtype='f')
    site=np.zeros_like(water)
    talus=np.zeros_like(water)
    def stamp(channel,p,r,power):
        x,z=(p[::2]-s.corner)/s.spacing
        w=max(1.09,r/s.spacing)
        a,b=max(0,int(x-2.37*w)),min(n,int(x+2.37*w)+1)
        c,d=max(0,int(z-2.37*w)),min(n,int(z+2.37*w)+1)
        if a>=b or c>=d:return
        i,j=np.ogrid[c:d,a:b]
        channel[c:d,a:b]+=power*np.exp(-((i-z)**2+(j-x)**2)/(w*w))
    for group in [matrices,*s.extra]:
        for name,rows in group.items():
            if name not in VEGETATION and name not in SITES and name not in FACES:continue
            for m in rows:
                m=m.reshape(4,3)
                p=m[3]
                size=np.sqrt(np.linalg.norm(m[0])*np.linalg.norm(m[2]))
                if name in FACES:
                    if size<80:stamp(talus,p,size*1.41,.84)
                elif name in VEGETATION:
                    stamp(water,p,VEGETATION[name]*size,.91)
                if name in SITES:
                    stamp(site,p,SITES[name]*size,1.66 if name in ('Vulcan','Firebox','LavaJet') else .94)
    # Wind exposure and drainage are characteristic of this survey and
    # stable across terrain detail levels. A small secondary octave breaks
    # up the edges of deposits on long, almost level ground.
    z,x=np.mgrid[:n,:n]*s.spacing
    a=s.look['sun']*pi/180.
    u=x*cos(a)+z*sin(a)
    v=z*cos(a)-x*sin(a)
    h=s.terrain
    dz,dx=np.gradient(h,s.spacing)
    orientation=-dx*cos(a)-dz*sin(a)
    shelter=orientation/np.sqrt(1.+dx*dx+dz*dz)
    y=np.pad(h,3,mode='edge')
    basin=((y[:-6,3:-3]+y[6:,3:-3]+y[3:-3,:-6]+y[3:-3,6:])*.25-h)/(2.*s.spacing)
    waviness=np.sin(.048*u+.84*np.sin(.061*v)+.192*np.sin(.2*u)+.021*h)
    drift=.5+.149*waviness+.211*shelter+.178*np.tanh(basin)+.073*np.cos(.017*v+.05*h)
    layers=np.stack((1.-np.exp(-water),1.-np.exp(-site),1.-np.exp(-talus),drift),axis=2)
    assert np.isfinite(layers).all()
    return np.rint(255.*np.clip(layers,0.,1.)).astype('uint8').tobytes()
