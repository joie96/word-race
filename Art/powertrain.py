"""Generate dry, loopable stems for the six engine banks and their inlets.

The two revolutions of a four-stroke cycle occupy an integer number of
cycles per loop. Fractional-delay interpolation plus a circular impulse
response keep the phase intact through the seam, even at idle.
"""
import math
import numpy as np
from sound import rate, t, tau, write

# Exhaust-event phasing, firing energy, cycles per 3 s, three pipe resonances.
BANKS=[
    ((0,90,180,270,360,450,540,630), (1,.74,.85,.66,.97,.94,.71,.88),75,(103,206,488)),
    ((0,180,360,540), (1,.86,.75,.93),86,(114,283,673)),
    ((0,72,144,216,288,360,432,504,576,648), (1,.85,.7,.76,.98,.85,.87,.8,.69,.97),81,(142,261,578)),
    ((0,120,240,360,480,600), (1,.69,.92,.75,.95,.77),72,(98,148,308)),
    ((0,90,180,270,360,450,540,630), (1,.74,.43,.77,1,.46,.86,.67),62,(77,169,361)),
    ((0,90,270,360,450,630), (1,.93,.87,1,.88,.92),67,(93,191,377)),
]


def hiss(rng,n,lo,hi):
    f=np.fft.rfftfreq(n,1/rate)
    v=np.fft.rfft(rng.standard_normal(n))
    if lo>0: v*=1-1/(1+(f/lo)**6)
    v/=1+(f/hi)**6
    y=np.fft.irfft(v,n)
    return y/(y.std()+1.e-7)


def ring(x,hz,q=4):
    # Circular, damped band-pass with a zero at DC.
    f=np.fft.rfftfreq(len(x),1/rate)/hz
    gain=1j*f/q
    return np.fft.irfft(np.fft.rfft(x)*(gain/(1.-f*f+gain)),len(x))


def sat(x,gain=1.):
    return np.tanh(gain*x/(x.std()+1.e-9))


def pump(bank):
    order,power,count,res=BANKS[bank]
    gen=np.random.default_rng(815+bank)
    s=t(3.)
    n=len(s)
    cycle=rate*3/count
    # Combustion variation and the separate left and right headers.
    pressure=np.zeros(n)
    pulses=np.zeros(n)
    shake=hiss(gen,n,.37,4.7)*.0018
    for j in range(count):
        for k,angle in enumerate(order):
            x=(j+angle/720.)*cycle
            f=x+shake[int(x)]*cycle+gen.normal(0,1.31)
            ratio=power[k]*gen.uniform(.85,1.15)
            for y,amt in ((f,ratio),(f+.023*cycle,.151*ratio),(f+.041*cycle,-.244*ratio)):
                i=math.floor(y)
                pressure[i%n]+=amt*(i+1-y)
                pressure[(i+1)%n]+=amt*(y-i)
            pulses[int(f)%n]=ratio
    # The inlet opens on a different stroke. Feed the broadband component
    # through a pulse envelope so each firing also moves the intake hiss.
    kernel=np.exp(-np.mod(np.arange(n),n)/(.0031*rate))
    env=np.fft.irfft(np.fft.rfft(pulses)*np.fft.rfft(kernel),n)
    env/=max(env.mean(),1.e-7)
    rumble=hiss(gen,n,41,346)
    high=hiss(gen,n,354,3867)
    # A finite resonator for each pipe length, a low rotating mechanical
    # fundamental, and a delayed negative reflection from the collector.
    bpm=tau*count*s/3
    crank=np.sin(2*bpm+.33*np.sin(bpm*4/count)+shake*24)
    pulse=sum(g*sat(ring(pressure,r,q),.67)
              for r,g,q in zip(res,(.85,1.18,.556),(3.1,2.7,3.98)))
    tail=.83*pulse+.493*crank+.287*sat(ring(pressure,res[0]*.876,1.94))
    tail+=.193*np.roll(pulse,61)-.156*np.roll(pulse,109)
    tail+=.43*rumble+(.038+.029*env)*high
    tail*=1+.044*hiss(gen,n,.41,14.4)+.051*np.sin(bpm)
    tail=sat(tail,.718)
    # Separate the two exhaust banks. Keep the pulsing low orders
    # audible between shifts and leave high-frequency bite to the intake.
    firing=bpm*len(order)
    overtone=np.sin(firing+shake*45+.18*np.sin(bpm))
    split=np.sin(bpm*3+shake*22+.23*np.sin(2*bpm))
    low=(.21,.085,.075,.19,.28,.16)[bank]
    tail=.84*tail+low*split+.093*overtone+.049*sat(ring(pressure,1215,3.6))
    tail+=.088*sat(ring(pressure,res[2]*1.23,2.4))
    # Mechanical mesh whine, harmonics and an air column three octaves
    # above the fundamental. Intake opens at a throttle-dependent level.
    gear=round((11+bank%3)*count*2)
    blower=np.sin(tau*s*gear/3+shake*67+np.sin(tau*s*5)*.136)
    note=np.sin(tau*2*gear*s/3+shake*59)
    draw=.88*sat(ring(pressure,res[1]*3,2))+.68*sat(ring(pressure,res[2]*2.33,2))
    draw+=(.098,.185,.126,.055,.092,.057)[bank]*(blower+.46*note)
    draw+=.345*high*(.21+np.roll(env,n//count//2))+.118*rumble
    # The inlet whine is load-controlled independently of the tailpipe.
    rasp=sat(ring(pressure,res[1]*2.05,3.9))
    draw=sat(.87*draw+.43*rasp+.18*overtone+.106*blower,.63)
    for name,x in (('motor',tail),('intake',draw)):
        x-=x.mean()
        # Leave headroom for the fastest NitroX2 shift on a 44.1 kHz mix.
        f=np.fft.rfftfreq(n,1/rate)
        x=np.fft.irfft(np.fft.rfft(x)/(1+(f/6860)**12),n)
        assert np.isfinite(x).all() and abs(x[0]-x[-1])<.411
        print(name,bank,'rms',round(x.std(),3),'seam',round(abs(x[0]-x[-1]),4))
        write(name+str(bank),x,True)


def ignition():
    # Short initial valve, a descending pressure hit, then a rising induction
    # tone. Sustained thrust is the separate, seamlessly looped spool stem.
    rng=np.random.default_rng(9302)
    s=t(.74)
    valve=hiss(rng,len(s),1800,6800)*np.exp(-41*s)
    wave=hiss(rng,len(s),132,2910)*(1-np.exp(-43*s))*np.exp(-6.8*s)
    body=np.sin(tau*(49*s-1.31*np.exp(-58*s)))*np.exp(-11*s)
    turbine=np.sin(tau*(126*s+685*s*s)+.28*np.sin(tau*17*s))
    write('boost',.39*valve+.88*wave+1.15*body+.41*turbine*np.exp(-5.4*s))


def banks():
    for bank in range(6):pump(bank)
    gen=np.random.default_rng(535)
    s=t(.319)
    # A mechanical dog engagement click and a short compressed exhale.
    tick=hiss(gen,len(s),800,7200)*np.exp(-134*s)
    puff=np.exp(-22*s)*np.minimum(s*74,1)*hiss(gen,len(s),1500,5841)
    clunk=np.exp(-28*s)*np.sin(tau*(86*s-.66*np.exp(-124*s)))
    write('shift',tick*.283+clunk*.861+puff*.319+.34*np.roll(tick,1089)+.46*np.roll(clunk,1240))
    s=t(.512)
    chirp=np.sin(tau*(636*s-279*s*s)+.117*np.sin(92*s))
    hissed=hiss(gen,len(s),1060,4647)
    write('bypass',(hissed*.62+.4*chirp)*np.exp(-9*s)*(.94+.26*np.sin(145*s)))
    s=t(2.)
    n=len(s)
    breath=hiss(gen,n,310,2100)
    write('wind',hiss(gen,n,89,670)+.55*breath+.181*hiss(gen,n,2200,9100),True)
    whir=np.sin(tau*732*s+hiss(gen,n,3,41)*.16)+.31*np.sin(tau*421*s)
    carrier=tau*139*s+.28*np.sin(tau*3*s)+.17*np.sin(tau*19*s)
    rotor=np.sin(carrier)+.35*np.sin(2*carrier+.38*np.sin(tau*9*s))
    hiss_layer=hiss(gen,n,2011,6400)
    write('spool',(.52*breath+.38*hiss_layer+.23*whir+.49*rotor)*
          (1+.045*np.sin(tau*13*s)+.067*np.sin(tau*6*s)),True)
    # Tread block impacts. Coarse and fine road contact are separate mix layers.
    impacts=(1+np.cos(tau*17*s+.24*np.sin(13*tau*s)))**17/2**17
    rumble=hiss(gen,n,74,398)
    write('road',(.77+.25*impacts)*rumble+.364*hiss(gen,n,370,1800)+.183*breath,True)
    write('tread',.444*rumble+(.253+.788*impacts)*hiss(gen,n,99,1104)+.52*hiss(gen,n,704,6500),True)
    p=tau*858*s+.374*np.sin(tau*26*s)+hiss(gen,n,1,55)*.834
    skid=np.sin(p)+.448*np.sin(2*p)+.231*np.sin(tau*1411*s+.43*np.sin(103*tau*s))
    write('slide',hiss(gen,n,627,4742)*.793+skid*(.75+.32*np.sin(tau*11*s)),True)
    s=t(.674)
    v=np.exp(-((s-.225)/.141)**2)
    write('pass',v*(.49*hiss(gen,len(s),102,1755)+.72*np.sin(tau*(139*s-61*s*s))+
             .15*np.sin(tau*(572*s-180*s*s))))
    s=t(.871)
    # Impact with two softer rebounds and a releasing spring.
    thump=(.52*hiss(gen,len(s),86,963)+np.sin(tau*(56*s-.476*np.exp(-84*s))))*np.exp(-16*s)
    clatter=hiss(gen,len(s),1090,7280)*np.exp(-37*s)
    # Axles arrive in succession. A quick tyre slap precedes the body resonance.
    shell=np.sin(tau*(63*s-.57*np.exp(-56*s)))*np.exp(-12*s)
    tyre=hiss(np.random.default_rng(433),len(s),360,1970)*np.exp(-30*s)
    write('land',.87*thump+.63*np.roll(thump,1740)+.16*np.roll(thump,5560)+
          .60*shell+.17*tyre+.18*clatter+.095*np.roll(clatter,2371))
    s=t(2.)
    n=len(s)
    whoosh=.7*hiss(gen,n,73,1372)+.32*hiss(gen,n,1279,5641)
    electric=np.sin(tau*282*s+1.23*np.sin(4*tau*s)+.286*np.sin(tau*13*s))
    write('voltage',whoosh*(.69+.214*np.sin(tau*13*s))+electric*.287,True)


if __name__=='__main__':banks()
