"""Tire contact, pressure, drivetrain transients, UI and short game signals."""
import numpy as np
from dsp import *

gen = np.random.default_rng(801455)

# Kenney, Impact Sounds 1.0, CC0. See Kenney/README.md for the source.
PLATES = {
    'impactPlate_heavy_000.ogg': '112d4f93ddcc370b410630f971c0f5d991856102da9c76bc5c5540d388e75aaa',
    'impactPlate_heavy_002.ogg': 'b0cab75d1befa32b4cf215d8ee7e1c400a39182e8b105963b8e310f825b198a1',
}


def friction(key, start, end, size, low, high, rate=1., amount=.76):
    # Overlap differently offset copies so no single rub or gust acts as a clock.
    x = speed(raw(key)[n(start):n(end)],rate)
    x = stable(band(x,low,high), amount, .058)
    a = seam(x, .18)
    b = seam(speed(x, .947), .21)
    count = n(size+.28)
    return unit(seam(wrap(a,count)+.68*wrap(b,count,len(b)//2),.28))


def press(key, start, dur, factor=1., low=37., high=12300., end=.016):
    take = raw(key)[n(start):n(start+dur*factor+.1)]
    clip = speed(take,factor)[:n(dur)]
    return unit(fade(band(clip,low,high),.0004,end))


def hiss(t, lo, hi):
    return filtered_noise(gen,len(t),lo,hi)


def oscill(t, base, extra, decay):
    return np.sin(TAU*(base*t+extra*(1-np.exp(-decay*t))/decay))


def wheels():
    t = clock(4.)
    # A low tyre contact growl and a bright tread component. Their levels
    # depend on contact, speed and material, not throttle position.
    blocks = ((1+np.cos(TAU*23*t+.6*np.sin(TAU*4*t)))/2)**12
    roll = friction('rolling',.19,4.27,4,70,2600,.895)
    dust = friction('rolling',.36,4.02,4,782,8200,1.08)
    # A faint tread pulse sits above smooth, lower rolling contact. Avoid
    # a loud series of individual grains masking the engine at top speed.
    texture = (.78+.17*blocks)*dust + .28*roll + .58*hiss(t,326,1680)
    tread = band(stable(texture,.77,.081),369,2790)
    wav('tread',radiate(tread,.35,.017),-16.7,True)
    lane = .51*roll+.77*hiss(t,87,565)+.17*hiss(t,301,2180)
    wav('road',radiate(band(lane,69,1485),.35,.014,220.),-15.3,True)
    # The bright slipping layer only engages past the initial scrub.
    rub = friction('rubber',.88,4.41,4,510,6730,.927)
    roll2 = friction('rolling',.29,3.8,4,438,3400,1.25)
    # Transpose the new dry tyre squeal into a tread register. The bright
    # edge is a separate layer controlled by the actual slip angle.
    tire = speed(eleven('drift').mean(1),.681)
    skid = seam(stable(band(tire[n(.23):n(4.53)],404,3190),.78),.30)
    rubber = unit(band(rub,345,2450))
    grit = .61*unit(band(skid,449,1470))+.39*unit(band(skid,1300,3070))
    slide = .82*grit+.46*rubber+.23*roll2+.13*hiss(t,620,3470)
    wav('slide',radiate(slide,.33,.014),-15.7,True)
    wav('scrub',.65*roll2+.16*dust+.48*roll+.24*rubber+
        .14*hiss(t,93,970)*np.sin(2*TAU*14*t),-15.9,True)
    metal = friction('grind',.31,3.11,4,315,5530,.72,.95)
    wav('rail',.68*metal+.47*hiss(t,340,2700)+.36*roll2+.28*roll,-16,True)
    # Alternating reflection and rushing air make a wider bed than a single
    # identical noise loop panned to both sides. Low frequencies stay centred.
    moving = friction('sky',.4,7.8,4,150,2900,1.09)
    wind = .73*hiss(t,64,432)+.47*moving+.16*hiss(t,560,4500)
    diffuse = .39*hiss(t,248,1340)+.135*hiss(t,1620,7250)+.19*np.roll(moving,n(.025))
    wav('wind',np.stack([wind+diffuse,wind-diffuse],axis=1),-15,True)
    mech = friction('jet',.24,2.88,4,671,3900,.54)
    tooth = np.sin(TAU*573*t+.37*np.sin(TAU*2*t)+.18*hiss(t,.1,37.))
    tooth2 = np.sin(TAU*1146*t+.26*np.sin(TAU*17*t))
    wav('mesh',.92*mech+.24*tooth+.051*tooth2+.36*hiss(t,291,1278),-17,True)
    # A quiet, damped real detent replaces the old strike from a crash.
    # Preserve the initial wheel/engine motion throughout the gear change.
    t = clock(.249)
    detent = eleven('shift')[n(.052):n(.166)].mean(1)
    tick = .12*hiss(t,940,3460)*np.exp(-68*t)
    thunk = oscill(t,105,73,62)*ease(t/.007)*np.exp(-23*t)
    puff = .52*hiss(t,274,1850)*ease(t/.029)*np.exp(-17*t)
    def lever(rate, tail):
        x = speed(detent,rate)
        x = fade(band(x,204,2380),.003,.009)
        y = np.zeros_like(t)
        place(y,unit(x),.008)
        return band(y,139,1670)*(1.-(1.-tail)*ease((t-.072)/.029))
    hand = .128*lever(.54,.36)
    wav('shift',hand+.74*thunk+.71*puff+tick,-16.2,attack=.005)
    wav('down',.12*lever(.49,.18)+.6*thunk+.55*puff,-17.,attack=.005)
    wav('quickshift',.083*lever(.71,.21)+.95*puff+.29*thunk,-16.7,attack=.005)
    wav('clutch',.118*lever(.47,.53)+.84*thunk+.19*np.roll(thunk,n(.05))+.59*puff,-16.2,attack=.005)
    t = clock(.33)
    exh = press('muscle',3.76,.33,1.11,66,4170,.075)
    y = hiss(t,177,4220)*.64 + oscill(t,76,281,71)
    wave = y*np.exp(-23*t) + .29*exh*np.exp(-8*t)
    wav('crackle',band(wave+.34*np.roll(wave,n(.069))+.19*np.roll(wave,n(.131)),65,1570),-16.5,attack=.004)
    t = clock(.43)
    hissed = hiss(t,1007,6551)
    chirp = np.sin(TAU*(1246*t-860*t*t)+.32*np.sin(TAU*51*t))
    valve = press('burn',1.26,.43,1.01,566.,7554.,.081)
    wav('bypass',band((.43*valve+.48*hissed+.071*chirp)*ease(t*36.)*np.exp(-8.1*t),358,3610),-16.)


def thrust():
    # Keep the transient short so a 50 ms tap does not sound like a full tank.
    # The pressure loop and release are controlled independently in the game.
    # Open a valve, then glide into the continuous pressure bed. Slow the
    # attack of the gas to prevent repeated small taps becoming a drumroll.
    t = clock(.415)
    air = press('burn',.851,.415,1.08,104.,6240.,.094)
    vapor = hiss(t,174.,1268.)*.47+.19*hiss(t,924.,4660.)
    seal = .21*hiss(t,780,7000)*np.exp(-45*t)
    # Short rush from the new pressure recording. Keep the sustained
    # boost dependent on the trigger. Short taps have no fixed tail.
    thrust = eleven('boost').mean(1)
    burst = unit(band(thrust,72,3220)[n(.058):n(.058)+len(t)])
    pressure = .43*unit(band(burst,234,2980))+.54*burst+.19*air+.44*vapor
    jet = (stable(pressure,.43,.089)+.34*seal)*ease(t/.053)*np.exp(-2.7*t)
    wav('boost',radiate(jet,.42,.013,302.,loop=False),-14.,release=.128)
    wav('pulse',radiate(jet,.31,.012,366.,loop=False)[:n(.247)],-15.2,release=.111)
    t = clock(.46)
    vane = press('burn',1.55,.46,1.09,310.,8800.,.08)
    tail = unit(band(thrust,147,2180)[n(.204):n(.204)+len(t)])
    bleed = (.11*vane+.31*hiss(t,388,2740)+.49*tail)*np.exp(-7.3*t)
    wav('release',radiate(bleed,.34,.009,loop=False),-15.6,attack=.035)
    wav('strip',.34*vane*np.exp(-5*t)+.64*np.sin(TAU*(201*t+743*t*t))*np.exp(-6*t)
        +oscill(t,73,203,52)*np.exp(-15*t),-12.5)
    t = clock(4.)
    vapor = friction('burn',.631,1.96,4,79,5100,1.04,.91)
    turbo = friction('jet',.02,3.45,4,624,5700,.94)
    cycle = TAU*136*t+.17*np.sin(TAU*14*t)+.02*hiss(t,1,69)
    rotor = np.sin(cycle)+.38*np.sin(cycle*2.)+.19*np.sin(cycle*5+.42*np.sin(21*TAU*t))
    body = .54*vapor+.21*turbo+.21*rotor+.64*hiss(t,88,916)
    body = band(body,68,2790)
    wav('spool',radiate(body,.59,.016,187.),-15.,True)
    electric = np.sin(TAU*309*t+.8*np.sin(6*TAU*t)+.26*np.sin(13*TAU*t))
    fly = .61*hiss(t,119,1281)+.57*friction('sky',.25,7.6,4,424,3703,.97)
    wav('voltage',(fly+.19*electric+.21*rotor)*(.89+.11*np.sin(9*TAU*t)),-15.,True)
    t = clock(.64)
    lurch = press('burn',.28,.64,1.14,124.,4121.,.11)
    throw = np.sin(TAU*(114*t+342*t*t-167*t**3))
    rush = unit(band(thrust,121,3580)[:len(t)])
    launch = .31*lurch+.22*throw+.41*rush+.17*hiss(t,831,3911)
    wav('launch',radiate(launch*ease(t*36.)*np.exp(-4.3*t),.31,loop=False),-14.)
    t = clock(.69)
    w = press('sky',1.03,.69,1.23,80.,3510.,.07)
    fall = .56*w+.59*hiss(t,134.,1231.)+.41*oscill(t,57,324,4.)
    wav('fall',radiate(fall*ease(t*8.)*np.exp(-3.2*t),.47,.012,179.,loop=False),-14.,release=.24)
    v = np.exp(-((t-.155)/.124)**2)
    wav('pass',v*(.54*w+.37*hiss(t,131,1739)+.53*np.sin(TAU*(187*t-93*t*t))+
        .22*np.sin(TAU*(547*t-213*t*t))),-13.8)


def collisions():
    t = clock(.685)
    panel = press('smash',.018,.685,1.,53.,8033.,.112)
    detail = press('grind',.449,.685,1.04,1250,7912,.088)
    cone = oscill(t,57,195,53)*np.exp(-12*t)
    snap = hiss(t,1623,8350)*np.exp(-40*t)
    hit = .59*panel+.96*cone+.33*snap
    wav('barrier',.64*hit+.21*detail*np.exp(-3.8*t)+.57*oscill(t,165,161,19)*np.exp(-8*t),-11.9)
    t = clock(.51)
    body = press('smash',.013,.51,1.32,68.,2160.,.124)
    light = hiss(t,384,7317)*np.exp(-33*t)
    rubber = oscill(t,94,105,14)*np.exp(-18*t)
    wav('tap',.18*body*np.exp(-9*t)+.49*light+.93*rubber,-13.9)
    wav('pylon',.49*light+.61*rubber+.44*np.roll(light+rubber,n(.087))
        +.47*oscill(t,203,274,27)*np.exp(-15*t),-13.5)
    wav('thud',.44*body+.69*oscill(t,55,268,69)*np.exp(-13*t)+.24*light,-11.2)
    wav('field',.26*light+.34*body*np.exp(-9*t)+.64*oscill(t,82,316,26)*np.exp(-11*t)
        +.29*np.sin(TAU*237*t+1.4*np.sin(TAU*84*t))*np.exp(-8*t),-11.2)
    t = clock(.81)
    axle = press('smash',.027,.81,.76,70.,1470.,.14)
    hissed = hiss(t,462,2905)*np.exp(-37*t)
    rubber = (.47*hiss(t,87,631)+.77*oscill(t,59,193,63))*np.exp(-17*t)
    slap = rubber+.19*axle*np.exp(-9*t)+.19*hissed
    wav('land',slap+.7*np.roll(slap,n(.046))+.25*np.roll(rubber,n(.139))+
        .67*oscill(t,61,103,34)*np.exp(-9*t),-11.2)
    wav('settle',(.52*slap+.31*np.roll(rubber,n(.031)))*np.exp(-11*t),-15.7)
    t = clock(.98)
    spill = press('smash',.016,.98,.89,41,7240,.21)
    wav('crash',spill+.22*press('grind',.456,.98,.71,221.,5423.,.17)+
        oscill(t,56,182,32)*np.exp(-10*t),-11.4)


def match_transient(x, seconds):
    return x/max(power_envelope(x, seconds).max(), TINY)


def body_layer(source, t, offset, rate, lo, hi, start=0., decay=0.):
    y = np.zeros_like(t)
    place(y,speed(source[n(start):],rate),offset)
    y = band(fade(y,.001,.04),lo,hi,6)*np.exp(-decay*t)
    return match_transient(y,.063)


def coachwork():
    """Bake the direction and force variants. A collision uses just one voice."""
    scuff, bumper, shell = (eleven(k).mean(1) for k in ('fender','bumper','chassis'))
    plates = [decode(HERE / 'Kenney' / filename) for filename in PLATES]
    for side in (False,True):
        for i,key in enumerate(('brush','bump','crumple')):
            t = clock((.32,.483,.68)[i]+(.046 if side else 0))
            rate = (1.043,.936,.855)[i]
            # Bumper compression, then the chassis flexes. Leave the low
            # orders in phase so a mono downmix still carries the impact.
            base = body_layer(bumper,t,0.,rate,46.,3050.,.019)
            core = body_layer(shell,t,.013,rate,54.,1280.,.004,(9.,4.,.88)[i])
            crunch = body_layer(shell,t,.009,rate*1.04,610.,5340.,.057,(14.,5.3,1.55)[i])
            edge = body_layer(scuff,t,.004,(1.28,1.04,.91)[i],345.,3720.,.013,1.14)
            plate = body_layer(plates[i%2],t,.015,.83*rate,135.,2150.,0.,6.)
            x = base*(.79,.65,.574)[i]+core*(.096,.373,.621)[i]
            x += crunch*(.06,.137,.231)[i]+plate*(.21,.263,.20)[i]+edge*(.066,.093,.149)[i]
            thump = oscill(t,(85,69,55)[i],119.,68.)*np.exp(-(26.,19.,14.)[i]*t)
            x += match_transient(thump,.063)*(.364,.51,.592)[i]
            buckle = body_layer(raw('smash'),t,.014,rate*.87,63.,3900.,.028,(12.,4.8,1.24)[i])
            x += buckle*(.15,.42,.675)[i]
            if i:
                recovery = body_layer(raw('smash'),t,(0.,.133,.193)[i],.956*rate,95.,2950.,.599)
                x += recovery*(.196 if i==1 else .27)
            if side:
                # The scrape starts on contact and falls behind the player.
                rub = body_layer(scuff,t,.014,.82*rate,104.,2050.,.024,2.4)
                skim = body_layer(raw('grind'),t,.021,.78*rate,450.,4120.,.497)
                x = x*.813+(.293,.26,.333)[i]*rub+.227*skim*np.exp(-3.7*t)
            y = radiate(band(x,39.,7610.,6),.246,.007,440.,6700.,loop=False)
            wav(key+('_side' if side else ''),y,(-13.1,-11.95,-11.31)[i],release=.046,attack=.00088)


def pickup_layer(key, t, start, rate, lo, hi, decay):
    source = eleven(key).mean(1)
    source = band(source,18.,min(19800.,18100./rate),10)
    y = np.interp((start+t*rate)*RATE,np.arange(len(source)),source,right=0.)
    shaped = band(fade(y,.0016,.012),lo,hi,8)*np.exp(-decay*t)
    return match_transient(shaped,.046)


def pickups():
    """An electric pluck, a short upward zip and a spray of pinpoints."""
    t = clock(.294)
    for alternate in (False,True):
        pluck = pickup_layer('prism',t,0.,3.12 if alternate else 2.71,590.,4150.,9.)
        lift = pickup_layer('flux',t,.018,.561 if alternate else .502,1170.,4860.,13.)
        spray = pickup_layer('motes',t,.081 if alternate else .024,.674,2840.,8550.,13.)
        flick = pickup_layer('flux',t,.033 if alternate else .104,.665,3100.,7450.,28.)
        texture = .361*pluck+.292*lift+.265*spray+.206*flick
        for i,key in enumerate(('ring','chain','rush')):
            if alternate and i==0: continue
            # The partials open out of a single attack. Close the envelope
            # earlier on crowded lines without chopping off the rising edge.
            length = (1.,.928,.81)[i]
            x = texture.copy()
            for gain, hz, start, ratio, bend, decay in (
                    (.776,1032,0.,.926,.003,29.), (.853,1551,.023,.948,.0045,12.),
                    (.477,2064,.025,.934,.004,16.), (.222,3082,.028,.97,.004,17.)):
                local = np.maximum(0.,t-start*length)
                phase = TAU*hz*(local-bend*(1.-ratio)*(1.-np.exp(-local/bend)))
                pulse = np.sin(phase)+.08*np.sin(phase*2+.23)
                x += gain*pulse*ease(local/.0031)*np.exp(-decay*local/length)
            x *= np.exp(-t*(0.,2.68,6.4)[i])
            short = fade(x[:n((.292,.154,.098)[i])],.0005,(.063,.055,.033)[i])
            image = radiate(short,.237,.0062,1385.,8190.,loop=False)
            wav(key+('_alt' if alternate else ''),image,(-15.35,-15.65,-15.95)[i],
                attack=.0006,release=.036 if i else .053)


def dashboard():
    # Use one detent of the switch. Different actions have their own
    # envelopes and directions, even when heard at the same pitch.
    tick = eleven('tick').mean(1)[n(.077):n(.115)]
    sweep = eleven('sweep').mean(1)
    dry = unit(fade(band(tick,1060,7180,6),.0014,.01))
    # A quiet, wide brush of air on the larger panel transitions only.
    air = unit(band(sweep,2950,7540,6))
    def pulse(t, f, attack, fall, duration, slope=.11):
        # A rounded electronic key with a soft bottom and defined upper edge.
        phase = TAU*f*(t-slope*attack*np.expm1(-t/attack))
        tone = np.sin(phase)+.192*np.sin(phase*2.)*np.exp(-t*58.)
        return tone*ease(t/.0014)*np.exp(-fall*np.maximum(t-duration,0.))

    def contact(y, ratio, amount, at=0.):
        x = speed(dry,ratio)
        place(y,amount*x/max(1.,np.max(abs(x))),at)

    t = clock(.069)
    move = pulse(t,1264,.004,73.,.004,.12)
    move += .29*pulse(t,472,.006,107.,.001,.19)
    contact(move,.728,.66)
    wav('move',move,-18.95,attack=.00065,release=.017)
    t = clock(.05)
    adjust = .53*pulse(t,1488,.004,101.,.001,.064)
    adjust += .41*pulse(t,598,.003,121.,.001,.13)
    contact(adjust,.918,1.3)
    wav('adjust',adjust,-19.05,attack=.00066,release=.013)

    for name,pitch,ratio,duration,rise in [('ok',914.,1.16,.21,True),
                                           ('back',616.,.818,.186,False)]:
        t = clock(duration)
        y = pulse(t,pitch,.0038,26.,.024,-.047 if rise else .074)
        y += .57*pulse(t,pitch*.5,.007,31.,.016,-.034 if rise else .045)
        y += .63*pulse(t,147.,.007,44.,.008,.78)
        wave = speed(sweep,ratio)[:len(t)]
        if not rise: wave = wave[::-1]
        y += .08*unit(band(wave,1670.,4970.,6))*np.exp(-t*31.)
        y += .041*air[:len(t)]*ease(t/.011)*np.exp(-t*22.)
        contact(y,.694 if rise else .602,.90)
        wav(name,radiate(y,.23,.007,684.,loop=False),-16.95 if rise else -17.5,attack=.0013,release=.034)

    t = clock(.222)
    section = .53*pulse(t,691.,.011,25.,.024,-.069)
    section += .55*pulse(t,188.,.018,24.,.019,.65)
    section += .125*unit(band(sweep[:len(t)],1805.,4750.))*np.exp(-t*17.)
    section += .31*air[:len(t)]*ease(t/.014)*np.exp(-t*17.)
    contact(section,.657,.67)
    wav('section',radiate(section,.41,.006,386.,loop=False),-17.35,attack=.0012,release=.045)
    t = clock(.177)
    rejected = pulse(t,299.,.007,49.,.008,.076)+.33*pulse(t,519.,.007,53.,.007,.077)
    contact(rejected,.52,.33)
    locked = rejected.copy()
    place(locked,.85*speed(rejected,.895),.062)
    wav('locked',locked,-17.,release=.034,attack=.00125)


def lights():
    # A switch, a pressure impulse and an electronic lamp on the same tick.
    # Green has a distinct longer tone but never discloses the launch window.
    noise = np.random.default_rng(4517)
    for go,key in enumerate(('count','go')):
        length = .522 if go else .314
        t = clock(length)
        hz = 1058. if go else 621.
        click = filtered_noise(noise,len(t),955,4560)*np.exp(-t*82)
        relay = press('smash',.023,length,.996,328,2180,.077)
        pressure = oscill(t,66 if go else 82,199,62)*np.exp(-t*17.9)
        switch = .184*click+.195*relay*np.exp(-t*31)+.901*pressure
        edge = oscill(t,hz,-hz*(.069 if go else .023),146.)
        tone = .64*edge+.095*np.sin(TAU*hz*2*t+.11)+.16*np.sin(TAU*hz*.5*t)
        hold = .168 if go else .077
        contour = (1.-.265*ease(t/.044))*np.exp(-np.maximum(t-hold,0.)*(10.3 if go else 26.))
        air = filtered_noise(noise,len(t),414,2261)
        tail = air*ease(t/.031)*np.exp(-8.91*t)
        trail = oscill(t,213,527,12.)*ease(t/.011)*np.exp(-24.*t)
        y = switch+tone*contour+(.317 if go else .287)*tail+.225*trail
        wav(key,radiate(y,.29,.011,351.,loop=False),-12.6 if go else -13.,release=.057,attack=.0013)


def signals():
    pickups()
    lights()
    t = clock(.62)
    stamp = press('gold',.05,.62,.34,238,7420,.159)
    twist = np.sin(TAU*(402*t+848*t*t)) * np.exp(-7*t)
    stamp *= np.exp(-4.85*t)
    wav('wheel',.44*stamp+.39*np.roll(stamp,n(.112))+.69*twist+.26*hiss(t,1264,8266)*np.exp(-6*t),-13.)
    # Rotations can be completed in the middle of a ring line. A moving
    # breath beneath the bell register keeps those two rewards distinct.
    spray = np.random.default_rng(4118)
    sweep = filtered_noise(spray,len(t),338,2241)*ease(t/.046)*np.exp(-8.*t)
    glide = oscill(t,963,-532,9.)*np.exp(-8.*t)*ease(t/.01)
    twist = .215*glide+.28*sweep+.078*stamp
    wav('trick',radiate(twist,.41,.019,loop=False),-15.,release=.192)
    link = .61*twist+.171*oscill(t,735,-354,14)*np.exp(-10*t)
    wav('link',link[:n(.34)],-15.5,release=.11)
    t = clock(1.09)
    bell = press('gold',.058,1.09,.403,251.,6421.,.31)
    wav('surge',.4*bell*np.exp(-3.3*t)+.4*hiss(t,537,5804)*np.exp(-4.5*t)*ease(t*12)+
        .7*np.sin(TAU*(93*t+75*t*t))*np.exp(-4*t),-13.7)
    dashboard()
    # Reserve the original random draws so lap and finish remain identical.
    gen.standard_normal(n(.179)+n(.408)+n(.071)+n(.168))
    for name,pitch,length,level in [('lap',770,.55,-13.),('finish',880,.97,-12.4)]:
        t = clock(length)
        tick = hiss(t,864,8049)*np.exp(-t*136)
        bell = press('gold',.061,length,pitch/2800.,365.,6680.,min(.105,length*.4))
        hit = oscill(t,pitch*.5,pitch*.09,89)
        plated = .43*oscill(t,pitch,pitch*.046,113)+.26*hit+.145*np.sin(TAU*pitch*2*t)
        signal = (plated+.19*bell)*np.exp(-t*3.86/length)+.16*tick
        signal += .32*np.roll(bell*np.exp(-t*6.6/length),n(length*.18))
        signal += .37*oscill(t,69,237,44)*np.exp(-t*14.)
        if name=='finish':
            signal += .28*hiss(t,220,1224)*np.exp(-5.*t)+.19*hit*np.exp(-2.*t)*ease(t*6.)
        wav(name,signal,level,release=min(.12,length*.32))


def all_fx(*, include_originals=True):
    wheels()
    thrust()
    collisions()
    # The full game build sources these groups from the two selections.
    if include_originals:
        coachwork()
        signals()


if __name__ == '__main__':
    all_fx()
