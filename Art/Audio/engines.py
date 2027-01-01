"""Continuous, load-sensitive car audio from the selected dry recordings.

The game drives RPM. Keep the pressure variations of the original takes and
match their waveform at the edit. Avoid a firing sampler, a clipper or a
separate rev-up for each gear. The exhaust pair shares one audio transport.
"""
import numpy as np
from dsp import *

# Source, speed, bass / mid / articulation, air detail, second-order presence.
# Index order is the seven engine families in Game/core/gearbox.gd.
ENGINES = [
    ('v8',    .945, .62, .60, .28, .135, .12),
    ('turbo', 1.01, .37, .68, .25, .085, .34),
    ('ten',   1.01, .46, .71, .31, .128, .18),
    ('six',   .993, .49, .63, .28, .119, .12),
    ('truck', .808, .69, .58, .32, .138, .09),
    ('turbo', .930, .47, .55, .28, .185, .19),
    ('v8',    .967, .57, .64, .31, .16,  .14)
]
LENGTH = 4.
SIZE = n(LENGTH)


def steady(x, amount=.69, sec=.12):
    """Slow, circular gain control. The gain curve itself must also loop."""
    k = n(sec)
    # Smooth the energy over sliding windows. Padding wraps both the
    # measurement and interpolation, even when the last window is partial.
    power = power_envelope(np.pad(x, 2*k, mode='wrap'), sec)[2*k:-2*k]
    level = np.maximum(band(power, 0, .92/sec, 4), .31*rms(x))
    return unit(x / level**amount)


def cycle(source, rate, fade_time=.238, offset=.5):
    """Find a phase-compatible overlap, retaining one unbroken revolution.

    All pitch corrections here are fixed per recording. A single uniform
    resample puts the selected number of cycles into exactly four seconds.
    """
    overlap = n(fade_time)
    span = min(int(rate*SIZE), len(source)-overlap-n(.09))
    dev = n(.018)
    start = n(.036)+int(offset*(len(source)-span-overlap-n(.072)-dev))
    ref = band(source, 39, 450)
    a = unit(ref[start:start+overlap])
    b = ref[start+span-dev:start+span+dev+overlap]
    energy = np.r_[0., np.cumsum(b*b)]
    corr = np.correlate(b, a, 'valid')/np.sqrt(energy[overlap:]-energy[:-overlap]+TINY)
    span += np.argmax(corr)-dev
    x = seam(source[start:start+overlap+span], fade_time)
    # Periodic interpolation. Anti-alias before octave transposition, too.
    if span > SIZE:
        x = band(x, 0, RATE*.42*SIZE/span, 12)
    return np.interp(np.arange(SIZE)*span/SIZE, np.arange(span+1), np.r_[x, x[0]])


def take(name):
    x = eleven(name)
    if name != 'ten':
        return x.mean(1)
    # The V10 has an inverted bass channel. Do not lose that register on
    # mono speakers or replay the few overloaded peaks in the MP3 decoder.
    clean = x.copy()
    for channel in clean.T:
        good = np.flatnonzero(abs(channel)<.988)
        bad = np.flatnonzero(abs(channel)>=.988)
        channel[bad] = np.interp(bad, good, channel[good])
    mid = band(clean.mean(1), 93, 5100)
    side = band((clean[:,0]-clean[:,1])*.5, 48, 108)
    return unit(mid)+.57*unit(side)


# Exhaust resonances at unit playback rate (Hz, relative level). Split banks
# are deliberately strongest below the primary firing order on the V engines.
ORDERS = [
    [(94,.75),(141,.50),(188,.73),(282,.33),(376,.26),(564,.10)],
    [(64,.40),(128,.84),(192,.29),(256,.68),(384,.55),(512,.16)],
    [(70,.44),(140,.81),(210,.33),(280,.55),(420,.32),(560,.26)],
    [(84,.59),(126,.55),(168,.80),(252,.36),(336,.28),(504,.13)],
    [(66,.66),(99,.71),(132,.62),(198,.44),(264,.24),(396,.15)],
    [(92,.61),(138,.21),(184,.57),(368,.36),(552,.13)],
    [(93,.61),(96,.57),(144,.44),(186,.58),(192,.62),(288,.34),(384,.22)]
]


def manifold(bank, x, scale=1.):
    # Feed the actual recording through resonant exhaust paths. Working on
    # a circular spectrum avoids a filter transient on the four-second seam.
    hz = np.fft.rfftfreq(len(x),1/RATE)
    source = np.fft.rfft(x)
    out = np.zeros_like(x)
    for center, level in ORDERS[bank]:
        freq = center*scale
        if freq<37: continue
        width = max(.81, freq*.0104)
        weight = 1./(1.+((hz-freq)/width)**4)
        response = np.fft.irfft(source*weight,len(x))
        out += level*steady(response,.58,.135)
    return steady(out, .48)


def print_loop(key, x, level):
    # Apply look-ahead gain only to isolated peaks. Never reshape the
    # waveform on the output stage: dsp.wav stays in its linear region.
    x = unit(x-x.mean(axis=0))
    k = n(.02)
    for _ in range(4):
        peak = abs(x)*linear(level)
        if peak.max()<.665:
            break
        if peak.ndim==2:
            peak=peak.max(1)
        env = peak.reshape(-1,k).max(1)
        env = np.maximum(env, np.maximum(np.roll(env,1),np.roll(env,-1)))
        control = np.minimum(.637/np.maximum(env,TINY),1.)
        multiplier = np.interp(np.arange(SIZE),np.arange(len(env))*k+k/2,control,period=SIZE)
        x = unit(x*(multiplier[:,None] if x.ndim==2 else multiplier))
    assert np.abs(x-x.mean(axis=0)).max()*linear(level)<.667, key
    wav(key, x, level, True)


# Airbox and side-pipe speed, pipe contribution, exhaust and inlet presence.
# Input speed is independent of the run-time pitch tracking. Body and
# detail are printed to the same loop so neither can run ahead of the crank.
DETAIL = [
    (.862, .793, .74, .94, .95),
    (.881, .901, .32, .94, 1.07),
    (.966, .986, .37, 1.02, .99),
    (.769, .708, .53, .97, .94),
    (.905, .843, .81, .83, .91),
    (.838, .953, .23, .79, 1.02),
    (.878, .824, .69, .97, .87)
]


def tame_lines(x):
    """Keep attack and air. De-emphasise stationary dyno whistles.

    A single tall partial in an intake layer becomes a siren as the engine
    sweeps up. Measure power in 40 Hz and 400 Hz windows on the continuous
    recording. Only shave bands that stand proud of their neighbours.
    """
    s = np.fft.rfft(x)
    energy = abs(s)**2
    def smooth(width):
        k = round(width*LENGTH*.5)
        integral = np.cumsum(np.pad(energy,(k+1,k),mode='reflect'))
        return (integral[2*k+1:]-integral[:-2*k-1]) / (2*k+1)
    broad = smooth(400.)
    narrow = smooth(40.)
    gain = np.minimum(1.,np.sqrt((broad*1.9+TINY)/(narrow+TINY)))
    return np.fft.irfft(s*gain,len(x))


def register(x, low, high):
    return steady(band(x,low,high,10),.57,.091)


def unpulse(x):
    # Spread the dyno's unrelated tick over the cycle. This leaves its
    # frequency colour in the recording, but lets the car's own firing
    # pattern take over, for example on a straight six or a turbine.
    return steady(sum(np.roll(x,n(lag)) for lag in
                      [.011,.157,.293,.311,.438,.859,1.311,2.411]),.78,.017)


def detail(bank,engine):
    inlet,pipe,blend,amount,breath = DETAIL[bank]
    # The first recording has a very strong, fixed firing tone. Only
    # retain the upper induction detail. The second supplies dry pulses.
    a = tame_lines(cycle(take('airbox'),inlet,.232,.31))
    b = tame_lines(cycle(take('pipes'),pipe,.251,.74))
    # Bind the brighter strokes to the *actual* combustion pressure of
    # this car. Use the existing exhaust take for its own mechanical edge.
    pulses = np.tanh(register(engine,72,285))
    rasp = register(b,446,5570)
    rush = register(a,679,6410)
    rim = tame_lines(engine)
    centre = register(rim,524,1490)
    crest = register(rim,1435,3970)
    # The turbo and turbine takes have little usable energy above 1 kHz.
    # Limit the contribution of the original high-order buzz in those.
    weight = (.51,.16,.51,.5,.5,.21,.53)[bank]
    smooth = unpulse(rasp)
    edge = unpulse(rush)
    # A diesel keeps more of the recorded valve ticks, the turbine less.
    bite = (.34,.14,.12,.19,.63,.054,.31)[bank]
    mixed = blend*(bite*rasp + (1.-bite)*smooth)+(1.-blend)*(.24*rush+.76*edge)
    mouth = unit((.69*centre+.21*crest)*weight+.78*mixed)
    note = (.184*register(mouth,480,1270) + .114*register(mouth,1193,2853)
            + .071*register(mouth,2705,5980) + .026*register(mixed,5300,7650))
    note *= (1.+.32*pulses)*amount
    # Air is a distinct, throttle-controlled stereo source. Use a different
    # phase and weighting from the exhaust to avoid time-varying notches.
    intake = np.roll(.52*edge+.48*smooth,n(.143+.037*bank))
    suction = (.38*register(intake,590,1605)+.28*register(intake,1530,3450)
               +.226*register(intake,3170,6110)+.105*register(intake,5750,8900))
    # Keep the mechanical tick independent of the large low-frequency
    # movement of the chassis at idle.
    valve = bite*rasp+(1.-bite)*smooth
    tick = .59*register(valve,532,1950)+.38*register(valve,1750,4610)+.19*register(edge,3970,7430)
    return note, breath*suction, tick


def render(bank):
    name, rate, bass, mid, presence, breath, extra = ENGINES[bank]
    stem = take(name)
    engine = steady(cycle(stem, rate))
    if bank==6:
        # Double Barrel: a second, slightly slower block feeding the same pipe.
        other = cycle(stem, rate*.981, .30, .11)
        engine = steady(engine+.68*np.roll(unit(other), n(.117)))
    if bank==5:
        # Rocket cars keep the existing turbine wash behind the steady take.
        rotor = steady(cycle(band(raw('jet'),82,3200), .69, .37))
        engine = steady(.72*engine+.68*rotor)
    low = steady(band(engine,42,99,6), .59)
    combustion = steady(band(engine,85,229,6))
    # Keep quiet air/valve detail audible on laptop speakers. Do not boost
    # the very top of the spectrum in the I4: this take is mostly low orders.
    body = steady(band(engine,196,490,6), .81)
    edge = steady(band(engine,443,2240), .8)
    octave = unit(band(np.tile(combustion[::2],2), 180, 640))
    exhaust = bass*low+mid*combustion+presence*body+breath*edge+extra*octave
    manifold_note = manifold(bank,engine)
    definition = (.56,.925,.48,.66,.48,.53,.73)[bank]
    # A quiet, phase-related upper register preserves the sound of the
    # throttle on smaller speakers, without hardening the top of the revs.
    clarity = (.216,.19,.159,.178,.14,.12,.204)[bank]
    formant = steady(band(manifold_note+.54*body,253,696,6),.61)
    exhaust += definition*manifold_note+clarity*formant
    detail_note, suction, tappets = detail(bank,engine)
    exhaust = steady(band(exhaust,42,3150,6), .58)
    exhaust = steady(band(exhaust+detail_note,42,8560,10), .31)
    header = steady(.65*low+.62*combustion+.22*body+.11*octave, .47)
    # The intake runs at a different speed. Isolate real friction and air
    # from the cylinder tone. A narrow, static whistle can mask a gear change.
    gen = np.random.default_rng(2831+bank)
    flow = filtered_noise(gen,SIZE,245,1290)
    valve = steady(band(engine,690,3620), .83)
    air = .267*edge+.147*valve+.268*body+.144*flow
    if bank in (1,5):
        air += .25*steady(band(cycle(raw('jet'), .67), 540,2250))
    air = steady(band(air+.59*suction,248,9340,10), .45)
    # Idle keeps the selected car's exhaust and a longer shared tick-over
    # recording. Its relative pitch follows the model's actual idle tuning.
    core = cycle(take('idle'),(.91,1.01,1.02,.988,.83,.94,.892)[bank], .205)
    tick = .72*steady(band(core,44,260))+.20*steady(band(core,197,980))
    slow = steady(cycle(stem,rate*.51,.216,.33))
    running = .74*steady(band(slow,43,205))+.32*steady(band(slow,163,540))
    at_rest = .69*tick + .61*running + .062*steady(band(slow,545,2390)) + .58*manifold(bank,slow,.51)
    at_rest += .128*steady(band(core,141,593),.69)
    if bank==5:
        at_rest = .48*tick+.37*running+.43*band(rotor,96,1290)+.34*manifold(bank,slow,.52)
    idle = steady(band(at_rest,41,3020), .56)
    # The idle voice sweeps by nearly an octave before its crossfade.
    # Restrict its top register so the valve motion cannot turn into a chirp.
    idle = steady(idle+band(.075*tappets+.103*detail_note,0,4660,8), .41)
    print_loop('motor%d'%bank,exhaust,-15.)
    print_loop('header%d'%bank,radiate(header,.21,.012,138.),-15.)
    print_loop('intake%d'%bank,radiate(air,.27,.005),-16.)
    print_loop('idle%d'%bank,radiate(idle,.25,.012,181.),-15.)


def all_engines():
    for bank in range(len(ENGINES)):
        render(bank)


if __name__ == '__main__':
    all_engines()
