"""Location beds for the starting grid and sheltered sections.
All signals are synthesized here. The .ogg files are stereo and cyclic.
"""
import numpy as np
from sound import rate, write, t, tau
from powertrain import hiss,ring

def scene(index,scene):
    rng=np.random.default_rng(7630+index)
    x=t(15.)
    n=len(x)
    a=np.zeros((n,2))
    def add(data,offset=0.,pan=0.):
        # Wrap rather than truncate tails near the loop boundary.
        pad=np.zeros(n)
        pad[:len(data)]=data
        a[:,0]+=np.roll(pad,round(rate*offset+pan*10))*(.5-pan*.5)**.5
        a[:,1]+=np.roll(pad,round(rate*offset-pan*10))*(.5+pan*.5)**.5
    def gust(low,high,v,pan=0.):
        z=hiss(rng,n,low,high)
        gust=.7+.221*np.sin(tau*x*rng.integers(1,6)/15+pan*1.6)+.06*hiss(rng,n,.01,1.3)
        add(z*gust*v,0.,pan)
    def bed(f,v,pan=.0):
        p=tau*x*round(f*15)/15+.27*np.sin(tau*x*2/15)
        add((np.sin(p)+.27*np.sin(2*p))*v,.0,pan)
    def pulse(y,time,position,delay=.0,count=3):
        add(y,time,position)
        if delay:
            for j in range(1,count+1):
                add(y*.49**j,time+j*delay,-position*(-1)**j)
    for k in (-1,1):
        gust(58,304,.37,k*.691)
        gust(332,1274,.124,k*.72)
    if scene=='lab':
        bed(58,.276)
        bed(176,.114,-.59)
        gust(180,860,.24,.31)
        for j in range(7):
            y=t(.6)
            sig=np.sin(tau*(526+128*(j%3))*y)*np.minimum(1,y*50)*np.exp(-13*y)
            pulse(.181*sig,j*1.18+2.63,-.643,.141)
    if scene in ('mill','vapor'):
        for k in (-1,1):gust(79,1700,.72,.831*k)
        for j in range(3):
            y=t(4.)
            # A propeller passes overhead, descending in pitch.
            v=np.sin(tau*(178*y-15*y*y))+np.sin(tau*(235*y-20*y*y))
            v+=.674*hiss(rng,len(y),107,1348)
            add(v*np.sin(y*np.pi/4)**6*.38,.59+4.51*j,(-1.)**j*.63)
    if scene in ('dome','city'):
        bed(89,.245,-.32)
        bed(183,.19,.61)
        gust(193,1792,.353,-.33)
        for j in range(4):
            y=t(2.)
            chirp=np.sin(tau*(136*y-27*y**2))
            pulse(chirp*.32*np.sin(np.pi*y/2)**2,.94+j*3.1,.717,.277)
    if scene in ('mist','lava'):
        for k in (-1,1):gust(32,144,.84,.638*k)
        gust(1740,6656,.12,-.36)
        for j in range(104):
            y=t(.221)
            v=(.126*hiss(rng,len(y),521,4234)+.234*np.sin(tau*(232*y-110*y*y)))*np.exp(-y*31)
            add(v,rng.uniform(0,15),rng.uniform(-1,1))
        if scene=='lava':bed(47,.41)
        else:gust(631,2142,.236,.53)
    if scene in ('canopy','jungle'):
        for k in (-1,1):
            gust(716,5654,.173,k*.81)
            y=t(.87)
            for i in range(39):
                # Alternating distant two-note bird calls and cicadas.
                f=rng.uniform(1860,2520)
                c=np.sin(tau*(f*y+.16*f*y**2)+.55*np.sin(24*tau*y))
                a0=c*np.minimum(1,y*67)*np.exp(-y*13)
                pulse(.27*a0+.18*np.roll(a0,7234),rng.uniform(0,15),.79*k,.236,1)
    if scene in ('pressure','deep'):
        bed(59,.35,-.544)
        bed(127,.32,.686)
        gust(22,140,.67)
        for j in range(41):
            y=t(.45)
            f=rng.uniform(143,431)
            y0=np.sin(tau*f*y*(1+y*.69))*np.minimum(1,y*72)*np.exp(-y*11)
            add(y0*.23,rng.uniform(0,15),rng.uniform(-1,1))
        for j in range(2):
            y=t(1.87)
            y0=np.sin(tau*(523.2+index)*y)*np.minimum(1,y*22)*np.exp(-y*4.2)
            pulse(.31*y0,1.35+j*6.92,-.686,.413)
    if scene in ('dune','stone'):
        for k in (-1,1):gust(190,446,.358,.93*k)
        gust(1302,5310,.116,.34)
        for j in range(3):
            y=t(3.43)
            w=ring(hiss(rng,len(y),110,990),320+j*48,31)
            add(w*np.sin(np.pi*y/3.43)**2*.924,1+5*j,.6*(-1.)**j)
    if scene in ('ice','glacier'):
        gust(400,923,.27,-.32)
        gust(1136,7242,.111,.62)
        for j in range(12):
            y=t(.62)
            f=rng.uniform(160,280)
            v=(.21*hiss(rng,len(y),240,1885)+np.sin(tau*f*y*(1-y*.67)))*np.exp(-y*19)
            pulse(v*.74,rng.uniform(0,15),rng.uniform(-1,1),.167)
    print(index,scene)
    write('habitat%02d'%index,a,True)

def all_scenes():
    for index,name in enumerate(('lab','mill','city','vapor','dome','mist','canopy',
                                 'deep','dune','glacier','lava','stone','pressure','ice','jungle')):
        scene(index,name)

if __name__=='__main__':all_scenes()
