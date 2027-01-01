"""Fifteen stereo landscapes, secondary beds driven by the road and the sea."""
import numpy as np
from dsp import *

# Each recording yields several clean takes for use in different places.
# Keep the occasional bird or ice crack out of the continuous, repeating bed.
SPANS = dict(deep=(.05,12.88), birds=(.1,4.55), magma=(.08,8.91),
             orbital=(.39,8.29), dunes=(.18,8.82), glacier=(3.92,8.91),
             sky=(.17,7.85), jet=(.075,3.54), rolling=(.37,4.19), grind=(.31,2.77))
# Exterior, speed, secondary texture, mix, audible events.
WORLDS = [
    ('dunes',1.31,'orbital',.58,'lab'),
    ('sky',1.19,'jet',.18,'air'),
    ('orbital',1.32,'sky',.31,'satellite'),
    ('sky',.85,'orbital',.38,'port'),
    ('orbital',.74,'jet',.16,'beam'),
    ('dunes',1.42,'birds',.28,'fall'),
    ('birds',.85,'sky',.46,'canopy'),
    ('sky',.82,'deep',.15,'coast'),
    ('dunes',1.04,'sky',.26,'sand'),
    ('glacier',.92,'dunes',.57,'shelf'),
    ('magma',1.24,'dunes',.61,'furnace'),
    ('dunes',.76,'orbital',.16,'sand'),
    ('sky',1.13,'deep',.21,'coast'),
    ('glacier',1.12,'orbital',.62,'shelf'),
    ('birds',1.01,'dunes',.59,'canopy'),
]


class Place:
    def __init__(self, secs, seed):
        self.gen = np.random.default_rng(seed)
        self.t = clock(secs)
        self.out = np.zeros((len(self.t), 2))
        self.secs = secs

    def layer(self, key, gain, factor=1., lo=58, hi=8200):
        a,b = SPANS[key]
        clip = raw(key)[n(a):n(b)].astype(float)
        # Interleaved takes whose rate, lateral spread and gain evolve
        # slowly. Keep frequencies below 170 Hz largely in the middle.
        tile = stable(band(clip,lo,hi),.55,.14)
        for channel in range(3):
            source = speed(tile, factor*(1.,.865,1.095)[channel])
            piece = seam(source, .42)
            # Crossfade under the loop point. The modulation itself is periodic.
            unit_loop = wrap(piece,len(self.t)+n(.71),self.gen.integers(len(piece)))
            voice = seam(unit_loop,.71)
            theta = TAU*self.t/self.secs
            voice *= .75+.24*np.sin(theta*(channel+2)+self.gen.uniform(-3.,3.))
            side = (0.,-.81,.81)[channel]
            low = band(voice,0,165.,4)
            self.out += gain*(pan(voice-low,side) + low[:,None])

    def event(self, source, at, vol, rate=1., pos=None, echo=.0):
        if pos is None:
            pos = self.gen.uniform(-.91,.91)
        y = fade(speed(source,rate),.013,.064)
        env = power_envelope(y,.078)
        y *= vol/max(TINY,np.max(env))
        place(self.out, y, at, pos,True)
        if echo:
            place(self.out, y*.39,at+echo,-pos*.64,True)
            place(self.out, y*.19,at+echo*1.98,pos*.75,True)

    def air(self,center,rate=1.):
        x = clock(3.2)
        whoosh = np.sin(np.pi*x/3.2)**4
        rpm = 169.*x-11.4*x*x+.019*np.sin(TAU*24*x)
        blade = np.sin(TAU*rpm)+.47*np.sin(TAU*1.98*rpm)
        sound = (.6*blade+.66*unit(band(raw('sky')[:len(x)],106.,1546.)))*whoosh
        self.event(sound,center,1.24,rate,.57,.163)
        self.event(sound,center+.6,1.26,rate*.937,-.46,.164)

    def airlock(self,at):
        x = clock(.86)
        k = filtered_noise(self.gen,len(x),911,4842)
        valve = (k*.58+np.sin(TAU*(398*x-223*x**2)))*ease(x*22)*np.exp(-5.3*x)
        self.event(valve,at,.77,self.gen.uniform(.65,1.2),echo=.181)

    def birds(self,amount,low):
        for j in range(amount):
            a,b = [(4.61,6.42),(8.3,10.48)][j%2]
            self.event(raw('birds')[n(a):n(b)],(j+.19+self.gen.random()*.48)*self.secs/amount,
                       self.gen.uniform(1.7,2.58), self.gen.uniform(low,low+.33),echo=.29)

    def ice(self,amount):
        for j in range(amount):
            # Weight and distance of the ice slab determine pitch and echo time.
            a,b = [(1.74,2.59),(2.6,3.64)][j%2]
            self.event(raw('glacier')[n(a):n(b)],(j+.1+self.gen.random()*.7)*self.secs/amount,
                       1.94,self.gen.uniform(.37,.95),echo=.377)
        self.event(raw('smash')[n(.21):n(1.11)],self.secs*.58,1.21,.51,echo=.41)

    def plumes(self,count):
        y = raw('magma')
        for k in range(count):
            at = self.gen.uniform(0.,6.94)
            self.event(band(y[n(at):n(at+1.23)],291,7615),self.gen.uniform(0.,self.secs),1.26,
                       self.gen.uniform(.77,1.6),echo=.109)

    def stone(self):
        for j in range(4):
            t = clock(3.25)
            gust = filtered_noise(self.gen,len(t),127,1101)
            moan = np.sin(TAU*(229.*t+.173*np.sin(3*t)))
            self.event((gust+.45*moan)*np.sin(np.pi*t/3.25)**3,
                       (j+self.gen.random()*.67)*self.secs/4,.96,self.gen.uniform(.74,1.36),echo=.198)

    def write(self, name):
        # Stereo matrix with a short cross reflection. These are dry relative
        # to the player's mechanical sounds, never fed back into a tunnel.
        x = self.out
        y = x+.113*np.roll(x[:,::-1],n(.042),axis=0)+.084*np.roll(x,n(.135),axis=0)
        mono = y.mean(axis=1)
        level = power_envelope(mono,.31)
        gain = np.clip((rms(mono)/np.maximum(.001,level))**.45,.42,1.49)
        gain[:n(.2)] = 1.+(gain[:n(.2)]-1.)*np.linspace(0,1,n(.2))
        gain[-n(.2):] = 1.+(gain[-n(.2):]-1.)*np.linspace(1,0,n(.2))
        y = unit(y*gain[:,None])*linear(-17.)
        ogg(name, .89*np.tanh(y/.89),5)


def world(i):
    key, rate, key2, blend, style = WORLDS[i]
    out = Place(30.+(i*7%11)*.5, 17706+i)
    out.layer(key, .84,rate)
    out.layer(key2,blend,rate*.93)
    if style in ('port','air','coast','satellite'):
        out.air(3.37, (.817 if style=='coast' else 1.16))
        out.air(21.3,.77)
    if style in ('lab','port','beam','satellite'):
        for k in range(5): out.airlock(k*6.4+.7)
    if style=='fall': out.birds(3, .61)
    if style=='canopy': out.birds(6, .69 if i==6 else .91)
    if style=='sand': out.stone()
    if style=='shelf': out.ice(4)
    if style=='furnace': out.plumes(19)
    if style=='coast':
        surf = raw('sky')[n(2):n(7)]
        for j in range(5):
            out.event(band(surf,279,5817)*np.sin(np.linspace(0,np.pi,len(surf)))**2,j*6.2,1.51,.94)
    out.write('habitat%02d'%i)


def landmarks():
    # Site layers are shorter and play out of phase with the main beds.
    # Their volume follows the distance from scenery anchor points.
    for i,key in enumerate(['orbital','sky','jet','birds','deep','dunes','magma','glacier','grind','sky']):
        site = Place(19.+i*.25,102+i)
        if i==0:
            site.layer(key,1.,1.16)
            for k in (3.,13.): site.airlock(k)
        elif i==1:
            site.layer(key,.71,.67)
            t = site.t
            blade = TAU*44*t/site.secs+.2*np.sin(TAU*2*t/site.secs)
            site.out *= (.42+1.3*(.5+.5*np.cos(blade))**3)[:,None]
        elif i==2:
            site.layer(key,.52,.57,132.,3631.)
            site.layer('orbital',.87,.91)
        elif i==3:
            site.layer(key,.45,1.08)
            site.layer('dunes',.29,1.44)
            site.birds(4, .52)
        elif i==4:
            site.layer(key,1.,.94,58.,2640.)
            for k in range(7):
                site.event(band(raw('deep')[n(2.12):n(3.96)],337.,1500.),k*2.7+.3,.92,site.gen.uniform(.76,1.24),echo=.32)
        elif i==5:
            site.layer(key,.7,1.17)
            site.stone()
        elif i==6:
            site.layer(key,1.,.97,71.)
            site.plumes(14)
        elif i==7:
            site.layer(key,.6,.77)
            site.ice(4)
        elif i==8:
            site.layer('rolling',.58,.82)
            site.layer(key,.18,.79,216.,4822.)
            for k in range(5): site.airlock(3.*k+.41)
        else:
            site.layer('sky',1.,1.47,157.,8312.)
            site.layer('deep',.36,1.41,280.,3742.)
        site.write('site%d'%i)

    # A rush of foam and the low pressure thump crossing the actual water level.
    t = clock(1.05)
    y = unit(band(raw('deep')[n(2):n(3.05)],121.,4300.))
    h = filtered_noise(np.random.default_rng(411),len(t),832.,5870.)
    pulse = np.sin(TAU*(54*t-.83*np.exp(-35*t)))*np.exp(-7*t)
    wav('dive',pulse+(.37*y+.29*h*np.exp(-3.1*t))*ease(t*27.)*np.exp(-2.*t),-13.,release=.21)


def all_locations():
    for index in range(len(WORLDS)):
        world(index)
    landmarks()


if __name__ == '__main__':
    all_locations()
