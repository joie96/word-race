"""Instrument and drum voices used to print the different race arrangements.

Pitch is free of the sample rate of the session takes. A note includes its
own release, the buses wrap the tail back into the opening of the loop.
"""
from functools import lru_cache
import math
import numpy as np
from dsp import RATE, TAU, n, rms, ease, band

# Spectrum at key-down, motion depth, decay, release and vibrato.
# Instrument names are production notes, not runtime settings.
TIMBRES={
    'oud':       ((.75,1.,.51,.21,.38,.16,.28,.085,.064,.03,.065,.044),.16,4.7,.18,.015),
    'kalimba':   ((1.,.28,.03,.07,.02,.031),.14,4.8,.26,.007),
    'koto':      ((.57,.96,.33,.23,.38,.11,.09,.19,.085,.055,.09,.06,.053),.17,4.4,.15,.013),
    'bell':      ((1.,.38,.22,.07,.031),.23,2.1,.38,.006),
    'glass':     ((1.,.04,.21,.14,.012,.09),.12,3.8,.4,.011),
    'bamboo':    ((1.,.11,.38,.035,.01),.07,5.,.126,.008),
    'piano':     ((1.,.81,.17,.32,.11,.06,.05,.03,.045,.02,.024),.08,1.22,.23,.012),
    'rhodes':    ((1.,.42,.3,.03,.025,.02),.12,1.61,.14,.004),
    'organ':     ((1.,.76,.66,.42,.12,.15,.054,.072,.036),.29,.19,.083,.045),
    'brass':     ((.55,.93,.8,.44,.28,.22,.25,.1,.11,.08,.07,.023,.04),.19,.74,.12,.055),
    'strings':   ((.84,.77,.56,.45,.21,.15,.19,.11,.047,.03,.055,.026),.27,.47,.23,.061),
    'horn':      ((.66,1.,.34,.42,.4,.162,.09,.037),.22,.49,.162,.042),
    'reed':      ((1.,.12,.8,.19,.4,.058,.17,.072,.113,.03,.048),.17,.77,.148,.085),
    'flute':     ((1.,.38,.14,.08,.025,.044),.13,.37,.15,.060),
    'silk':      ((1.,.23,.28,.12,.068,.025),.24,.39,.353,.054),
    'laser':     ((.83,.48,.41,.13,.25,.079,.13,.058,.13,.059,.14,.044,.024),.21,2.24,.112,.02),
    'pluck':     ((1.,.5,.18,.28,.16,.135,.108,.079,.074,.055,.068,.025),.27,5.,.17,.011),
    'prism':     ((1.,.31,.064,.22,.13,.01,.093,.027,.032),.135,.91,.244,.034),
    'pulse':     ((1.,.26,.51,.22,.28,.11,.21,.127,.069,.074,.045,.063),.31,1.08,.126,.032),
    'twang':     ((.84,.88,.15,.13,.24,.13,.06,.05,.12,.04,.05,.09),.12,2.52,.184,.023),
    'power':     ((1.,.68,.22,.12,.07,.085,.047,.065,.029),.17,2.1,.133,.035),
    'saw':       ((1.,.5,.33,.25,.20,.166,.14,.125,.11,.10,.09,.08,.077,.07,.07,.06),.35,.86,.16,.045),
    'pad':       ((1.,.31,.29,.145,.12,.05,.052,.045,.019),.31,.18,.36,.016),
    'sub':       ((1.,.27,.16,.064,.03,.02),.05,.46,.085,.0),
    'moog':      ((1.,.61,.48,.34,.15,.12,.13,.092,.13,.067,.07,.054,.035,.05),.09,1.42,.091,.005),
    'pick':      ((1.,.62,.24,.36,.18,.21,.042,.08,.119,.052,.035,.08,.028,.03),.12,2.52,.087,.028),
    'reese':     ((1.,.73,.54,.27,.39,.22,.18,.17,.15,.08,.15,.07,.09,.056),.29,.82,.087,.021),
    'grit':      ((1.,.66,.25,.4,.24,.11,.086,.2,.17,.07,.038,.04,.11,.059),.17,1.88,.087,.017),
    'rubber':    ((1.,.7,.63,.24,.15,.13,.074,.096,.057,.032,.01,.01),.1,2.43,.117,.017)}
STRINGS={'twang','oud','koto','piano','pick','power'}
WIND={'horn','flute','brass','reed','strings'}
BASSES={'sub','moog','pick','grit','reese','rubber'}
METAL={'kalimba':(4.81,10.7),'glass':(3.12,7.9),'bell':(2.73,5.4),'bamboo':(3.98,9.78),'prism':(2.01,5.02)}


@lru_cache(maxsize=384)
def play(kind,midi,duration,bend=0):
    spectrum,width,decay,tail,vib=TIMBRES[kind]
    f=440.*2**((midi-69)/12.)
    count=n(duration+tail)
    t=np.arange(count,dtype='f')/RATE
    rng=np.random.default_rng(midi+311*list(TIMBRES).index(kind))
    attack=.005
    if kind in WIND:attack=.021 if kind in {'horn','brass'} else .031
    if kind in STRINGS or kind in METAL:attack=.0026
    if kind=='pad':attack=.124
    attack=min(attack,duration*.54)
    freq=f*(1.+vib*.0578*np.sin(TAU*(4.67+.013*midi)*t)*ease((t-.05)/.16))
    if kind in WIND:freq*=1.-.016*np.exp(-56*t)
    if kind in {'twang','power','reed'}:freq*=1.+.0086*np.exp(-19*t)
    if kind in BASSES:freq*=1.+.018*np.exp(-49*t)
    if bend:freq*=1.+(2**(bend/12.)-1)*np.exp(-t/.031)
    phase=TAU*np.cumsum(freq,dtype='d')/RATE
    phase=phase.astype('f')
    y=np.zeros_like(t)
    for k,amp in enumerate(spectrum,1):
        if k*f>15700:break
        # The upper partials die away fastest on a plucked string. The
        # formant opens after the breath attack on sustained wind notes.
        start=rng.uniform(-.35,.35)
        if k>2:
            if kind in WIND:weight=ease((t+.005)/(.021+.001*k))*(.76+.24*np.cos(t*9.))
            elif kind in STRINGS:weight=.085+.915*np.exp(-t*k*.85)
            elif kind in BASSES:weight=.09+.91*np.exp(-t*(k*.88+4.))
            else:weight=.17+.83*np.exp(-t*k*.36)
        else:weight=1.
        partial=k*(1.+(.000018*k*k if kind in STRINGS else 0.))
        y+=amp*np.sin(phase*partial+start)*weight
    if kind in METAL:
        q,p=METAL[kind]
        y+=.49*np.sin(phase*q)*np.exp(-9.*t)+.19*np.sin(phase*p)*np.exp(-24.*t)
    if kind in {'pluck','glass','prism','laser','rhodes','rubber'}:
        i=1.003 if kind in {'laser','rubber','pluck'} else 3.502
        y+=.66*np.sin(phase+(3. if kind=='rubber' else 1.65)*np.sin(i*phase)*np.exp(-t*9.1))
    if kind in {'power','grit'}:
        y+=.77*np.sin(phase*1.498)*np.exp(-t*1.71)
        y=np.tanh(y*2.9)
        eq=np.fft.rfftfreq(len(y),1/RATE)
        cab=np.interp(eq,[0,45,95,172,569,1265,1933,2780,3330,4490,6100,9100],
                     [0,.38,1.18,.92,.6,.85,1.27,1.03,1.11,.47,.02,0])
        y=np.fft.irfft(np.fft.rfft(y)*cab,len(y)).astype('f')
    if kind in {'saw','pulse','strings','brass','horn'}:
        saws=np.zeros_like(t)
        # Detuned but bandlimited, brighter on the chorus, with a much
        # softer edge on bowed or blown notes.
        for detune in (.9871,.9964,1.0082,1.0144):
            q=phase*detune+rng.uniform(-1.6,1.6)
            for k in range(1,min(17,int(11800./f))):
                saws+=np.sin(q*k)/k
        y+=saws*(.62 if kind=='saw' else .285)
    if kind=='organ':
        y+=.19*np.sin(phase*.5)
        y*=1.-.085*np.sin(TAU*6.67*t)
    if kind in {'saw','strings','pad','reese','pulse','brass','horn'}:
        for i in (.9937,1.0043):
            y+=.33*(np.sin(i*phase)+.54*np.sin(i*phase*2.)+.23*np.sin(i*phase*4.))
    if kind in STRINGS or kind in WIND:
        y+=rng.standard_normal(count,dtype='f')*(.042 if kind in STRINGS else .019)*np.exp((-112. if kind in STRINGS else -9.)*t)
    env=ease(t/attack)*np.exp(-decay*t)*ease((duration+tail-t)/tail)**1.4
    y*=env
    # Match the transient window, not the silence at the end of the note.
    y*=.215/max(.025,rms(y[:min(n(.119),n(duration+tail*.42))]))
    # A slow independent partial in each ear. Bass fundamentals stay mono.
    w=width*np.sin(phase*1.0049+.7)*env*.18
    y=np.column_stack([y+w,y-w])
    y[0]=y[-1]=0.
    return y.astype('f')


@lru_cache(maxsize=32)
def kit(name):
    # Kick body and snap have separate envelopes. Variable shells for
    # breaks, half-time and four-on-the-floor. All other tones are original.
    seed=int.from_bytes(name.encode('ascii'),'little')
    rng=np.random.default_rng(seed)
    t=np.arange(n(.76),dtype='f')/RATE
    def noise(lo,hi):
        y=band(rng.standard_normal(len(t)),lo,hi).astype('f')
        return y/rms(y)
    def wave(f,sweep,rate):
        return np.sin(TAU*(f*t+sweep*(1.-np.exp(-rate*t))))
    start=ease(t/.0008)
    base=rng.uniform(46.,61.)
    k=wave(base,rng.uniform(1.02,1.74),rng.uniform(66.,97.))*np.exp(-t*rng.uniform(10.2,15.3))
    kick=np.tanh(k*1.92)*.76+.3*np.exp(-348.*t)*noise(2000.,7500.)
    shell=rng.uniform(148.,217.)
    snare=.66*wave(shell,.94,54)*np.exp(-24*t)+.175*wave(shell*1.74,.81,64)*np.exp(-23*t)
    snare+=noise(rng.uniform(820.,1930.),10300.)*.29*np.exp(-rng.uniform(12.,24.)*t)
    snare+=noise(270.,1470.)*.29*np.exp(-50*t)
    flick=noise(1400.,7000.)
    clap=.132*np.exp(-14*t)*flick
    for hit in (0.,.0083,.0148,.029):
        clap+=.34*flick*np.exp(-210*np.maximum(t-hit,0.))*(t>=hit)
    metal=noise(7080.,15000.)*.13+np.sin(7380.*TAU*t)*np.sin(4219.*TAU*t)*.058
    hat=metal*np.exp(-68.*t)
    openhat=metal*np.exp(-10.*t)
    rim=.38*wave(470.,.95,110.)*np.exp(-56*t)+.23*noise(1200.,5000.)*np.exp(-79*t)
    toms=[.62*wave(f,1.35,27.)*np.exp(-15*t)+.156*noise(1250.,4680.)*np.exp(-70*t) for f in (187.,146.,107.)]
    return [np.column_stack([v,v])*start[:,None]*ease((t[-1]-t)/.042)[:,None]
            for v in (kick,snare,clap,hat,openhat,rim,*toms)]
