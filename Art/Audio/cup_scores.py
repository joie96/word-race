"""Print the 71 separate race recordings as native loops.
A race uses its own session. The old arrangement tools remain available for
offline work and are not fallback recordings for a missing race.
"""
from functools import lru_cache
import argparse, math, sys
import numpy as np
from dsp import HERE, SOURCES, OUT, RATE, n, clock, decode, bridge, ease, rms, linear, ogg, band
from score import master
import editions

# Session, recorded tempo, edit lead-in to the downbeat, level dB RMS.
CUES = {
    'w': ('Jetstream',140,.096,-17.85),
    'u': ('ice',168,.064,-17.70),
    'e': ('Whiteout',160,.105,-17.95),
    's': ('Mirage',140,.105,-17.70),
    'j': ('jungle',150,.066,-17.45),
    'o': ('solar',144,.065,-17.90),
    'v': ('melt',136,.064,-17.90),
    'c': ('Arcflash',150,.099,-18.05),
    'h': ('Startline',140,.098,-18.05)}
# Off-beat answers. Position in sixteenths, first beat = 0.
BEATS = {
    'tide':    ( [0,6,11],      [2,7,10,15], [2,6,11] ),
    'samba':   ( [0,3,7,10,14], [2,4,8,11,15], [3,6,10,12] ),
    'chase':   ( [0,3,6,10,13], [1,2,5,7,9,10,13,14], [0,3,7,10,14] ),
    'rail':    ( [0,4,8,12],    [2,6,10,13,14], [2,7,11,14] ),
    'steps':   ( [0,7,13],      [2,5,6,10,14], [0,5,7,11] ),
    'triplet': ( [0,5.333,10.667,14], [2,4,6.667,9.333,12,15], [0,2.667,6.667,10.667] )}
# Scale degrees in a local voicing. Each instrument has its own articulation.
PARTS = {
    'wood':  [0,1,2,1,0,2,1,2,0,1,2,3], 'bell':  [2,1,0,3,2,1,1,2,3,2,0,1],
    'pulse': [0,0,2,1,0,2,3,1,0,1,0,1], 'glass': [1,3,2,1,2,0,1,2,3,1,2,0],
    'drive': [0,2,1,0,2,1,0,3,2,1,0,2], 'reed':  [1,1,0,2,3,1,1,0,2,3,1,2],
    'keys':  [0,1,2,0,3,2,1,0,2,1,3,1]}

def lines():
    # Keep one physical song per scheduled entry, including each alternative
    # championship score. Manual choices point at these same recordings.
    sys.path.insert(0,str(HERE.parent/'Tour'))
    from plan import STYLES,CLASSIC_ORDER,calendar,load,fixed_arrangements,families
    races=load()
    keys=STYLES+[r.key for r in races]
    venue=families(races)
    order=['h'+keys[i] for i in CLASSIC_ORDER]
    order.extend(venue[keys[i]]+keys[i] for group in calendar(races) for i in group)
    assert len(order)==len(set(order))
    assert set(fixed_arrangements())<=set(order)
    assert set(order)==set(editions.cue_sheet())
    return {key:editions.custom(key) for key in order}


def session(family):
    name,bpm,pre,level=CUES[family]
    path=HERE/'Higgsfield'/SOURCES[name]['file'] if name in SOURCES else HERE/'CupSessions'/(name+'.wav')
    # Deliberately only uncompressed session audio or our earlier masters.
    x=decode(path,2,'highpass=f=32,equalizer=f=203:width_type=o:w=1.18:g=-1.42,'
                    'equalizer=f=2350:width_type=o:w=1.24:g=-1.05').copy()
    bar=240./bpm
    # The first block has no preceding bar. Pick up its upbeat from a
    # neighbouring measure of the very same groove, without a gap or click.
    before=n(1.)
    opening=x[n(4*bar)-before:n(4*bar)+n(.067)].copy()
    blend=len(opening)-before
    x[:blend]=bridge(opening[-blend:],x[:blend])
    full=np.vstack((opening[:before],x))
    # Harmony guides for short answering figures. Quantise to a consonant
    # subset of each two-bar harmony, not to the singer/soloist's melody.
    chord={}
    for i in range(math.ceil(len(x)/RATE/bar/2)):
        a=x[n(2*i*bar):n(2*(i+1)*bar)].mean(axis=1)
        if len(a)<n(.24):continue
        bins=np.fft.rfftfreq(len(a),1./RATE)
        mask=(bins>73.)&(bins<880.)
        power=abs(np.fft.rfft(a*np.hanning(len(a))))[mask]**1.62
        notes=np.round(69.+12*np.log2(bins[mask]/440.)).astype(int)
        chroma=np.bincount(notes%12,power,minlength=12)
        scale=[]
        for pitch in np.argsort(-chroma):
            if all((pitch-v)%12 not in [1,6,11] for v in scale):scale.append(int(pitch))
            if len(scale)==3:break
        pool=sorted(p for p in range(54,85) if p%12 in scale)
        chord[i]=pool[:4]
    return full,before,chord

def arrange(family,form):
    name,bpm,pre,_=CUES[family]
    bar=240./bpm
    x,before,guide=session(family)
    marks=[ord(c)-65 for c in form]
    count=n(bar*8*len(marks))
    out=np.empty((count,2),np.float32)
    join=n(.112)
    for i,mark in enumerate(marks):
        a,b=[n(k*bar*8) for k in (i,i+1)]
        offset=before+n(mark*8*bar-pre)
        assert offset>=join and offset+b-a<=len(x),(family,form,i)
        out[a:b]=x[offset:offset+b-a]
        upcoming=marks[(i+1)%len(marks)]
        take=before+n(upcoming*8*bar-pre)
        out[b-join:b]=bridge(out[b-join:b],x[take-join:take])
    return out,guide

@lru_cache(maxsize=160)
def voice(kind,pitch):
    t=clock(.81)
    p=t*math.tau*440*2**((pitch-69)/12.)
    def s(harmonic):return np.sin(p*harmonic)
    if kind=='glass':
        v=(s(1)+.46*s(2.003)+.31*s(3.008)*np.exp(-7*t))*np.exp(-6.3*t)
    elif kind=='bell':
        v=(np.sin(p+.92*s(2)*np.exp(-16*t))+.23*s(4.001))*np.exp(-8.1*t)
    elif kind=='wood':
        v=(s(1)+.47*s(2.)+.56*s(4.07)*np.exp(-33*t))*np.exp(-14*t)
    elif kind=='keys':
        v=(np.sin(p+.85*s(1.002))+.53*s(2.)+.42*s(.998))*np.exp(-7.2*t)
    elif kind=='reed':
        v=(s(1)+.38*s(3)+.16*s(5)+.39*s(1.006))*np.exp(-8*t)*ease(t/.029)
    elif kind=='drive':
        v=np.tanh(1.8*s(.5)+.35*s(1.001)+.25*s(1.499))*np.exp(-13*t)
    else:
        v=(s(.5)+.4*s(1.)+.38*s(1.501)+.22*s(2))*np.exp(-18*t)
    return (v*ease(t/.0038)*ease((t[-1]-t)/.042)/np.max(abs(v))).astype(np.float32)

def instruments(seed):
    rng=np.random.default_rng(seed)
    t=clock(.64)
    def beat(base,a,b):
        x=np.sin(math.tau*(base*t+a*(1-np.exp(-b*t))))*np.exp(-15*t)
        return (x*ease(t/.001)).astype(np.float32)
    def dust(hz,life):
        x=band(rng.standard_normal(len(t)),hz,13600)*np.exp(-life*t)*ease(t/.001)
        return (x/np.max(abs(x))).astype(np.float32)
    return beat(56.,1.16,86),dust(6900,60),dust(3650,10),beat(153,1.3,25)*.46+dust(1600,25)*.64

def stamp(dst,src,at,level,pan):
    x=n(at)%len(dst)
    count=min(len(src),len(dst)-x)
    gain=np.array([1.-pan,1.+pan],dtype=np.float32)*level
    dst[x:x+count]+=src[:count,None]*gain
    if count<len(src): dst[:len(src)-count]+=src[count:,None]*gain

def players(shape,guide,family,form,kind,pattern,levels,seed):
    _,tempo,lead,_=CUES[family]
    bar=240/tempo
    beat=bar/16
    pickup=.062 if family in 'hwesc' else .066
    pulse,hat,air,tom=instruments(seed)
    song=np.zeros(shape,np.float32)
    drums=np.zeros(shape,np.float32)
    base,tops,keys=BEATS[pattern]
    phrase=PARTS[kind]
    random=np.random.default_rng(seed+31)
    for k in range(len(form)*8):
        clock0=k*bar+pickup
        j=k//8
        level=int(levels[j])
        if not level:continue
        for pos in base:
            stamp(drums,pulse,clock0+pos*beat,.52 if pos else .77,0.)
        for index,pos in enumerate(tops):
            swing=.007*int(index%2==1 and pattern in ['samba','tide'])
            stamp(drums,hat,clock0+pos*beat+swing,.29+random.uniform(-.05,.05),(-1)**index*.32)
        if k%4==3:
            for i,pos in enumerate(([12,13,15] if k%8==7 else [14.5])):
                stamp(drums,tom,clock0+pos*beat,.33+.12*i,.3*(i-1))
        if k%8==0:stamp(drums,air,clock0,.51,0.)
        if level==1 or (k%4==3 and level!=3):continue
        # Play in the gaps. The answer changes direction in each new section.
        step=(ord(form[j])-65)*4+(k%8)//2
        scale=guide[step]
        for i,pos in enumerate(keys):
            if k%8==7 and pos>=10:break
            if (i+k)%3==1 and level!=3:continue
            ix=(k*len(keys)+i+j*2+seed)%len(phrase)
            pitch=scale[phrase[ix]]
            t=clock0+beat*pos+random.uniform(-.002,.002)
            power=(.74 if i else 1.)*(1 if level==3 else .67)
            stamp(song,voice(kind,pitch),t,power,.21*math.sin(k*2.7+.6*pos))
    # A synced stereo reflection leaves the middle free for the powertrain.
    shift=n(beat*3.)
    song+=.241*np.roll(song[:,::-1],shift,axis=0)
    song+=.104*np.roll(song,3*shift,axis=0)
    parts=(song/max(.01,rms(song))*linear(-14.2 if kind in ('drive','pulse') else -16.)
          +drums/max(.01,rms(drums))*linear(-15.3 if pattern in ('steps','rail','chase') else -17.3))
    return parts

def varispeed(x,count):
    if count==len(x):return x
    # A sampling-rate edit of at most 5%. Extend in both directions so the
    # reconstruction filter also sees the samples across the loop boundary.
    phase=np.arange(count,dtype=np.float64)*(len(x)/count)
    ix=phase.astype(int)
    a=(phase-ix).astype(np.float32)[:,None]
    p0=x[ix-1]
    p1=x[ix]
    p2=x[(ix+1)%len(x)]
    p3=x[(ix+2)%len(x)]
    return p1+.5*a*(p2-p0+a*(2*p0-5*p1+4*p2-p3+a*(3*(p1-p2)+p3-p0)))

def mix(row):
    family,key,bpm,form,kind,pattern,levels=row
    _,tempo,_,level=CUES[family]
    if kind!='session':
        core,guide=arrange(family,form)
        seed=int.from_bytes((family+key).encode('ascii'),'little')
        accompaniment=players(core.shape,guide,family,form,kind,pattern,levels,seed)
        core+=accompaniment*rms(core)
        core=varispeed(core,n(240.*8*len(form)/bpm))
    else:
        import studio
        core=studio.track(family+key)
    output=master(core,level)
    # Put the decoder boundary at a low-energy zero crossing, just
    # before the first downbeat. Rotating the complete loop never removes
    # or doubles a sample, even when the playback rate was changed.
    search=n(.012)
    local=output[:search+1]
    slope=np.max(abs(np.diff(local,axis=0)),axis=1)
    cost=slope+np.max(abs(local[:-1]),axis=1)*.52
    edge=int(cost.argmin())+1
    output=np.roll(output,-edge,axis=0)
    assert np.max(abs(output[0]-output[-1]))<.056,(family,key,'step')
    return output

def render(row):
    x=mix(row)
    ogg('cups/'+row[0]+row[1],x,7)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('keys',nargs='*')
    args=parser.parse_args()
    table=lines()
    (OUT/'cups').mkdir(exist_ok=True)
    for key in args.keys or table:
        render(table[key])
