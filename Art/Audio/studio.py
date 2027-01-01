"""Print a self-contained, sample-accurate lap of music for one venue.
This is an offline instrument rack. The game has no timing or synth logic.
"""
import math
from functools import lru_cache
import numpy as np
from dsp import RATE, TAU, n, rms, ease, band, bridge, HERE
from editions import charts, breaks, TAKES, splice
from ensemble import play, kit, WIND as WIND_LEADS

# Bass drum, backbeat, bass attacks, lift, swing in fractions of a sixteenth.
# Accent sequences use 0..f (sixteenths) and remain explicit per style.
GROOVES={
    'house':('048c','4c','267abe','moog',.035),
    'disco':('048c','4c','03678abe','pick',.072),
    'garage':('06a','4c','037aef','rubber',.23),
    'breaks':('038a','4c','02578ae','reese',.039),
    'rush':('0a','4c','037ac','sub',.018),
    'liquid':('06a','4c','05aef','reese',.009),
    'toms':('0369b','48e','0347ad','pick',.098),
    'latino':('037abd','4ac','0367ad','rubber',.09),
    'funk':('03a','4c','02567abd','pick',.127),
    'trance':('048c','4c','1235679abdef','reese',0.),
    'swing':('057a','4c','03578ad','rubber',.26),
    'synth':('048b','4c','02468ace','moog',0.),
    'steel':('0258ac','4c','02578acd','grit',0.),
    'heavy':('0356ad','8','0358abd','grit',.058),
    'tech':('048c','4c','1369bcf','moog',.013),
    'dusk':('039e','8','0569ce','sub',.088),
    'skate':('028a','4c','02468ace','pick',.028),
    'dubby':('03abe','8','03abe','rubber',.083),
    'orbit':('05a','4c','1358acf','sub',.023),
    'drive':('0468b','4c','02678abc','grit',.065),
    'train':('0368b','4c','02689bcf','pick',.161),
    'chase':('069b','4c','025689cdf','reese',.025),
    'sparks':('0a','4c','013479aef','moog',.035),
    'rally':('0348bd','4c','03468bcf','pick',.048)}
# Two-bar interludes. Keep the identity of the rhythm section even when
# the main beat drops away. Pairs are kick, snare, bass attacks, hats and
# chord entries, then the two featured voices and the kind of response.
# A dot means a complete rest. Each part returns to the written groove for
# the last turnaround before the next section.
INTERLUDES={
    'house':('08/048c','./4c','268e/267abe','26ae/26ae','2a/26ae','rhodes','glass','keys'),
    'disco':('04a/08b','4c/4c','067a/037be','0369c/036ac','06c/2a','twang','lead','call'),
    'garage':('03/069','4/4d','039/7af','26e/15ad','3b/16a','lead','kalimba','drops'),
    'breaks':('0a/037','4c/49c','0a/037d','0246ae/24ace','05/7d','lead','twang','brass'),
    'rush':('0/0a','8/5ce','08/59e','26a/246ade','08/0e','strings','glass','lift'),
    'liquid':('06/a','4c/4','06a/28af','26ae/026ae','0a/5b','lead','rhodes','keys'),
    'toms':('036/0ab','9/6c','0369/07ab','048c/036ab','0a/36c','bamboo','lead','toms'),
    'latino':('07d/03a','4a/7c','037a/37ad','147ad/147ac','37a/37d','lead','bamboo','toms'),
    'funk':('03/0a','4c/4b','03a/058bc','256e/26ae','03a/6d','lead','organ','call'),
    'trance':('./08','./.','0/08e','./26ae','0/0a','strings','lead','lift'),
    'swing':('05/07a','4c/4c','057/07ad','268e/26ae','0a/5d','oud','lead','call'),
    'synth':('048/08','c/4c','048c/26ae','2468ace/26ae','2a/06b','pulse','lead','keys'),
    'steel':('025a/058','8/8e','025a/058a','048c/048c','05a/058','lead','power','metal'),
    'heavy':('03/069','8/8','038/069c','2a/26ae','038/069','power','horn','metal'),
    'tech':('08c/048c','c/4','36b/69be','26ae/26ae','3b/69','pluck','lead','drops'),
    'dusk':('0/.','./8','0/59','./5d','0/5','lead','silk','lift'),
    'skate':('028/08a','4c/4c','028a/68a','048c/048c','08/2a','lead','twang','call'),
    'dubby':('03/0b','8/8','03a/7be','26ae/26ae','26/ae','lead','organ','drops'),
    'orbit':('0/05','./ac','05/05ae','05af/05a','0/5a','glass','lead','drops'),
    'drive':('046/08b','c/4c','0468/08bc','08/048c','06/8b','lead','brass','metal'),
    'train':('036b/06','4c/4c','036/069c','02468ace/0268ae','03/69','oud','lead','call'),
    'chase':('069/0b','4c/4c','069c/27bd','246ae/026ae','09/27','laser','lead','brass'),
    'sparks':('./0a','4c/4c','1/4be','2ade/156ae','0/4','lead','prism','drops'),
    'rally':('034/08bd','8/4c','034/8bd','048c/246ac','03/8b','twang','lead','brass')}
MODE={'m':(0,2,3,5,7,8,10),'M':(0,2,4,5,7,9,11),
      'd':(0,2,3,5,7,9,10),'p':(0,1,3,5,7,8,10),
      'h':(0,2,3,5,7,8,11),'x':(0,2,4,5,7,9,10),
      'f':(0,1,4,5,7,8,10),'l':(0,2,4,6,7,9,11)}
# Mix states. Structure is not tied to elapsed race time.
# drum, bass, harmony, pad, main, answer, arpeggio
MOOD={'P':(.68,.76,.9,1.,0.,.39,.4),
      'M':(.93,1.,.66,.47,1.,0.,.23),
      'R':(.94,1.,.79,.7,0.,1.,.54),
      'V':(.82,.93,1.,.36,0.,.39,.21),
      'B':(.58,.42,.49,1.,.78,0.,.24),
      'C':(1.,1.,.66,.62,1.,.58,.44),
      'F':(1.,1.,.81,.49,.52,1.,.6),
      'T':(1.,.96,.79,.34,.57,0.,1.)}
# Each arrangement draws session colours from the location, even when
# the road is played as an extra stage in the Highway 35 championship.
# Clipped close-miked transients from the eight recordings. Family
# percussion and the kit's acoustic colour can come from different takes:
# a fast ice break is a useful drummer for a metal theme in the canyon.
SHELL={'house':'w','disco':'j','garage':'u','liquid':'e','rush':'e','trance':'o',
       'heavy':'v','steel':'v','train':'c','skate':'c','latino':'j',
       'breaks':'s','swing':'s','synth':'u','rally':'c','drive':'v',
       'chase':'e','toms':'j','orbit':'o','dubby':'u','tech':'o','sparks':'e','funk':'j','dusk':'u'}
PLAYERS={'swing':'brush','garage':'hollow','trance':'club','latino':'live',
         'breaks':'backbeat','liquid':'delta','house':'club','synth':'retro',
         'tech':'club','rally':'live','steel':'amp','drive':'amp',
         'skate':'live','chase':'delta','rush':'delta','toms':'live','sparks':'delta',
         'funk':'live','disco':'retro','train':'brush','dubby':'hollow',
         'dusk':'hollow','orbit':'retro','heavy':'amp'}
# drum bed, shell, clap, air, room, bass, lead, backing, pumping
CHANNELS={
    'club':    (.073,1.08,.88,.92,.19,1.31,1.11,1.11,1.55),
    'delta':   (.141,.84,.19,.56,.11,1.40,.89,1.25,1.1),
    'live':    (.122,.93,.12,.6,.35,1.07,1.19,1.08,.45),
    'retro':   (.092,.97,.59,.56,.47,1.1,1.05,1.33,.81),
    'brush':   (.165,.67,.11,.44,.24,1.04,1.21,.86,.46),
    'hollow':  (.11,1.,.51,.59,.43,1.27,1.08,.81,1.33),
    'backbeat':(.128,.97,.41,.69,.32,1.05,1.22,.96,.96),
    'amp':     (.119,1.13,.14,.93,.31,1.24,1.02,1.43,.67)}


@lru_cache(maxsize=24)
def live_hits(family,flavor):
    raw,first,tempo=breaks(family)
    d=raw[:n(40.)].mean(1)
    # Find well-isolated hits by octave-band energy. Keep the two
    # channels of the chosen attack in their original phase relationship.
    w=2048
    hop=147
    v=np.lib.stride_tricks.sliding_window_view(d,w)[::hop]
    bands=[]
    for part in np.array_split(v,40):
        spec=abs(np.fft.rfft(part*np.hanning(w),axis=1))**1.3
        bands.append(np.stack([spec[:,2:7].sum(1),spec[:,7:28].sum(1),
                               spec[:,28:125].sum(1),spec[:,125:350].sum(1),
                               spec[:,350:769].sum(1)],axis=-1))
    bands=np.vstack(bands)
    midi=bands/np.maximum(np.mean(bands,0),1e-7)
    s,b,p,h,t=midi.T
    weights=[s+.48*b-.7*p-.76*t,
             .32*b+.66*p+.34*h-.41*s,
             h+t-.25*p-.32*s]
    results=[]
    for j,key in enumerate(weights):
        # Choose a different close hit per drummer, keeping the strongest
        # of each family. Space candidates by at least one eighth note.
        score=key-.73*np.roll(key,18)
        score[:100]=score[-100:]=-1e8
        pick=0
        for _ in range(1+((flavor+3*j)%5)):
            pick=score.argmax()
            score[pick-38:pick+38]=-1e8
        first=pick*hop+w//2
        env=np.convolve(np.abs(d[first-n(.029):first+n(.022)]),np.ones(105),'same')
        th=np.flatnonzero(env>=env.max()*.21)
        offset=first-n(.029)+int(th[0])-n(.0023)
        clip=raw[offset:offset+n([.21,.17,.095][j])].copy()
        t=np.arange(len(clip))/RATE
        clip*=((ease(t/.002)*ease((t[-1]-t)/(t[-1]*.7)))[:,None]).astype('f')
        clip=(clip*([.318,.239,.102][j]/max(rms(clip[:n(.047)]),1.e-5))).astype('f')
        results.append(np.tanh(clip*.95))
    return results


def colour_kit(pattern,family,seed):
    mixing=PLAYERS[pattern]
    hits=[e.astype('f') for e in kit(pattern+family)]
    mic=live_hits(SHELL[pattern],seed%17)
    wet={'club':.24,'delta':.55,'hollow':.38,'retro':.37,
         'live':.52,'backbeat':.42,'brush':.61,'amp':.46}[mixing]
    for i,j in enumerate((0,1,3)):
        hits[j]*=(1.-wet)
        hits[j][:len(mic[i])]+=mic[i]*wet*1.41
    if mixing=='amp':
        hits[1]+=np.roll(hits[1],(n(.012),1),axis=(0,1))*.34
    if mixing in ('retro','hollow'):
        hits[1]=np.tanh(hits[1]*1.76)*.81
    if mixing=='club':
        hits[1]=hits[1]*.63+.59*hits[2]
    return hits


def room(stereo,amount,seed):
    wet=stereo.copy()
    # Diffuse short reflections and a different return time from each wall.
    rng=np.random.default_rng(seed)
    for lag in (.019,.034,.057,.091,.143,.194,.245):
        wet+=np.roll(wet[:,::-1],n(lag*rng.uniform(.85,1.15)),axis=0)*(.323 if lag<.1 else .185)
    return stereo+(wet-stereo)*amount


@lru_cache(maxsize=1)
def where():
    import sys
    sys.path.insert(0,str(HERE.parent/'Tour'))
    from plan import families
    return families()


def pos(s):
    return [int(x,16) for x in s]


def stereo(dst,a,sound,gain,pan=0.):
    if gain<=.00001:return
    g=np.array([math.sqrt(1.-pan),math.sqrt(1.+pan)],dtype='f')*gain
    i=n(a)%len(dst)
    count=min(len(sound),len(dst)-i)
    dst[i:i+count]+=sound[:count]*g
    if count<len(sound):dst[:len(sound)-count]+=sound[count:]*g


def spray(seed,beat):
    rng=np.random.default_rng(seed)
    t=np.arange(n(beat*2.),dtype='f')/RATE
    hiss=band(rng.standard_normal(len(t)),3800.,12800.).astype('f')
    source=hiss/rms(hiss)*np.exp(-3.4*t/beat)*ease(t/.003)*ease((t[-1]-t)/.042)
    return np.column_stack([source,np.roll(source,n(.005))])


def stem(family,bpm,measure,bars=2):
    # Extract the transients of a different bar group, in stereo. Quarter-
    # and half-bar offsets are expressed on the source performance grid.
    take,first,tempo=breaks(family)
    target=n(240.*bars/bpm)
    ratio=bpm/tempo
    lead=n(.025)
    u=first+n(measure*240./tempo)+np.arange(-lead,target-lead+3)*ratio
    i=u.astype(np.int32)
    assert i.min()>1 and i.max()<len(take)-2,(family,measure,bars)
    a=(u-i).astype('f')[:,None]
    x=take[i]+a*(take[i+1]-take[i])
    x[:lead]*=ease(np.arange(lead)/lead)[:,None]
    x[-lead:]*=ease(np.arange(lead)[::-1]/lead)[:,None]
    return x/max(.008,rms(x))


def echo(x,beat,amount,extra=1.):
    # Cross feedback, in fractions of a beat, with a much shorter room
    # pair below it. Delay all the way around the cut, including pickups.
    y=x.copy()
    for sec,level,flip in ((.021,.17,True),(.039,.124,False),(.066,.084,True),
                           (beat*.75,.245,True),(beat*1.5,.121,False),(beat*2.25,.056,True)):
        y+=np.roll(x[:,::-1] if flip else x,n(sec),axis=0)*(level*amount*(extra if sec>.1 else 1.))
    return y


def layer_mix(stems,drums,bpm,duck):
    # Three musical buses leave space for the attack of the real kick.
    # No normalisation of individual bars, so the break retains its drop.
    q=duck[:,None]
    parts=echo(stems[0],60./bpm,.63,.54)
    parts+=echo(stems[1],60./bpm,1.,.89)
    return drums+stems[2]*(1.-.37*q)+parts*(1.-.22*q)


def track(code):
    if code in TAKES:
        return performance(code)
    title,bpm,form,tonic,mode,harmony,pattern,lead,comp,a,b=charts()[code]
    family=where()[code[1:]]
    seed=int.from_bytes(code.encode('ascii'),'little')
    kicks,snares,line,bass,swing=GROOVES[pattern]
    beats=pos(kicks)
    # One bar of space and its answer. The sparse bridge has its own
    # melody entrances and orchestration instead of only a level change.
    *rhythm,entry,answer,style=INTERLUDES[pattern]
    reply=[[pos(bar) if bar!='.' else [] for bar in pair.split('/')] for pair in rhythm]
    voices=[lead if v=='lead' else v for v in (entry,answer)]
    sn=pos(snares)
    pulses=pos(line)
    is_rock=pattern in ('heavy','skate','drive','steel','rally','train')
    is_fast=pattern in ('rush','liquid','sparks')
    arp={'w':'piano','u':'glass','e':'bell','s':'oud','j':'bamboo','o':'prism','v':'laser','c':'pulse'}[family]
    beat=60./bpm
    bar=4*beat
    count=n(bar*8*len(form))
    cycle=np.zeros((4,count,2),'f')
    back,solo,low,drums=cycle
    duck=np.zeros(count,'f')
    hits=colour_kit(pattern,family,seed)
    character=PLAYERS[pattern]
    bed,body,claps,air,space,floor,focus,hue,pump=CHANNELS[character]
    splash=spray(seed,beat)
    lanes=[stem(family,bpm,i) for i in [4+seed%4,9+seed%3,14+seed%4,18+seed%4]]
    scale=MODE[mode]
    def midi(i):
        oct,degree=divmod(i,7)
        return tonic+12*oct+scale[degree]
    def strike(bus,time,kind,k,span,gain,pan=0.,slide=0):
        if gain<=.0001:return
        assert 22<=k<=94,(code,k,kind)
        stereo(bus,time,play(kind,k,round(span,3),slide),gain,pan)
    def clock(m,d):
        return bar*m+beat*.25*(d+(swing if d%2==1 else 0))
    def phrase(bus,part,m,voice,gain,trans,side,short=False):
        if not gain:return
        # A dash extends the preceding attack, a dot is true silence.
        row=part[m%4*8:(m%4+1)*8]
        last=None
        for j,c in enumerate(row):
            if c in '.-':continue
            val=int(c,16)+trans
            s=1
            while j+s<8 and row[j+s]=='-':s+=1
            d=2*j
            if j in (3,6) and s==1 and character in ('brush','live','hollow'):
                d-=1 if j==3 else -1
            if short and d in (4,12):continue
            k=midi(val)
            while k>87:k-=12
            at=clock(m,d)+(.004 if (m+j)%3 else -.003)
            dur=beat*.5*(s-(.32 if s==1 else .24))
            velocity=1. if d%4==0 else .84 if d in [2,10] else .741
            vel=gain*velocity*(.88+.12*math.cos(m*1.81+j*5.7))
            glide=0 if last is None or abs(k-last)>4 or s==1 else last-k
            strike(bus,at,voice,k,dur,vel,side+.077*math.sin(j+m*.6),glide)
            if voice in WIND_LEADS and j in [0,4] and s>=2 and m%2:
                strike(bus,at-.052,voice,midi(val-1),.065,vel*.53,side)
            last=k
            if s>=3 and voice in ('reed','flute','brass','prism','strings'):
                strike(bus,at+.013,'silk',k-12,dur*.9,vel*.28,-side)
    pluck=comp in ('pluck','piano','bamboo','twang','koto','oud','rhodes','glass','organ')
    # A syncopated pattern for doubled chord attacks, including the answer
    # on the & of four. Avoid doubling the bass with a root every time.
    strikes=((0,7,12),(2,6,10,14),(0,3,9,11),(0,6,10),(0,5,8,11,14),(1,4,10,13))[seed%6]
    for m in range(8*len(form)):
        section=m//8
        pos8=m%8
        role=form[section]
        lift=role in 'CFT'
        beatgain,bg,ac,pg,sg,rg,cg=MOOD[role]
        root=int(harmony[pos8])
        # Alternate eight-bar response in the relative key; the melody
        # itself stays in the same scale. The bridge resolves to tonic.
        if role in 'RF':root=int(harmony[(pos8+4)%8])
        reduced=role=='B' and pos8<7
        if role=='B':
            idx=pos8 if style in ('keys','brass','call','toms') else pos8//2+2
            root=int(harmony[idx])
        if reduced:
            pulses_b,snare_b,bass_b,hats_b,comp_b=(pair[pos8%2] for pair in reply)
            if style=='lift' and pos8<4:beatgain*=.61
            if style=='metal':bg*=1.24
            if style in ('toms','brass'):beatgain*=1.16
        if role=='V':root=int(harmony[(pos8*3)%8])
        start=m*bar
        if pos8%2==0:
            source=lanes[(m//2+section+(1 if role=='F' else 0))%len(lanes)]
            stereo(drums,start-.025,source,(bed if role!='B' else bed*.61)*beatgain)
        pulses_now=beats
        if reduced:pulses_now=pulses_b
        elif pos8==7:pulses_now=sorted(set([v for v in beats if v<12]+[11,14]))
        elif lift and pos8%2:pulses_now=sorted(set(beats+[7]))
        for i in pulses_now:
            when=clock(m,i)
            stereo(drums,when,hits[0],body*beatgain*(1.07 if i%4==0 else .883))
            frame=n(when)
            env=np.arange(n(.25),dtype='f')/RATE
            env=ease(env/.003)*np.exp(-16.*env)
            end=min(len(env),count-frame)
            np.maximum(duck[frame:frame+end],env[:end],out=duck[frame:frame+end])
            if end<len(env):np.maximum(duck[:len(env)-end],env[end:],out=duck[:len(env)-end])
        for i in (snare_b if reduced else sn):
            stereo(drums,clock(m,i)-.0007,hits[1],body*beatgain*(.986 if is_rock else .842))
            stereo(drums,clock(m,i)+.009,hits[2],beatgain*claps,.16)
        if pos8 in [1,3,6] and role!='B':
            stereo(drums,clock(m,15)+.003,hits[5],.26,-.29)
            stereo(drums,clock(m,9),hits[1],.18,.08)
        if reduced and style=='toms':
            # Differentiate the samba pattern from the slower tom break.
            for j,i in enumerate((0,3,7,10,14) if pattern=='latino' else (0,3,6,9,11)):
                stereo(drums,clock(m,i),hits[6+(j+m)%3],.49 if j%2==0 else .30,.4-j*.21)
        for i in (hats_b if reduced else range(0,16,1 if lift or is_fast else 2)):
            op=i%4==2 and (not is_fast or pos8%2==0)
            stereo(drums,clock(m,i)+.002,hits[4 if op else 3],
                   (.45 if op else .47 if i%2==0 else .24)*beatgain*air,(.25 if i%4==2 else -.28))
        if pos8==0:
            stereo(drums,start,splash,.073 if role!='B' else .029,.073)
        if pos8==7 or (pos8==3 and lift):
            for i in range(3 if m%8==3 else 5):
                step=15-1.0*i if not is_fast else 15-1.5*i
                stereo(drums,clock(m,step),hits[8-i%3 if i<3 else 1],(.57-i*.047)*beatgain,.19-i*.14)
            if pos8==7:stereo(drums,start+bar-len(splash)/RATE,splash[::-1],.046,-.06)
        # A bass instrument and its fundamental. Place the root in the
        # playable range before the octave jumps, not after them.
        base=midi(root)
        while base>44:base-=12
        if base<31:base+=12
        path=bass_b if reduced else pulses
        for j,i in enumerate(path):
            nextstep=path[j+1] if j+1<len(path) else 16
            pitch=base
            if (j+pos8)%5==3 and i%4!=0:pitch+=7
            elif i>=13 and pos8%2==1:pitch+=12
            elif (j+pos8)%6==4 and bass=='pick':pitch+=midi(root+2)-midi(root)
            if role in 'FR' and (i+pos8)%3==1:pitch+=12
            length=beat*.25*max(.48,(nextstep-i)*(.71 if pluck else .82))
            at=clock(m,i)+.0032
            strike(low,at,bass,pitch,length,.964*bg if i%4==0 else .84*bg,.0,-3 if j==0 and pos8%4==0 else 0)
            if bass!='sub' and pitch<56:
                strike(low,at,'sub',base,length+.015,.36*bg)
        # Voice the pads in a fixed range. The lower bass and upper
        # answers are allowed to move independently against these chords.
        chord=[midi(root+j) for j in (0,2,4,6)]
        voicing=sorted([p-12 if p>68 else p for p in chord])
        for j,key in enumerate(voicing[:4 if role in 'BR' else 3]):
            strike(back,start+.012*j,'pad',key-12,bar*.936,pg*(.238 if j!=2 else .16),-.65+.42*j)
        pattern_now=strikes
        if comp in ('strings','silk','pad'):pattern_now=(0,10) if not lift else (0,6,12)
        if comp in ('power','brass','horn'):pattern_now=(0,6,9,13) if lift else (0,7,10)
        if reduced:pattern_now=comp_b
        for j,p in enumerate(pattern_now):
            if role=='M' and p in (9,10) and pos8%2:continue
            t=clock(m,p)
            dur=beat*(.4 if pluck or comp=='power' else .74 if comp in ('horn','brass') else 1.37)
            keys=voicing[:3] if comp!='power' else [chord[0]-12]
            for z,k in enumerate(keys):
                strike(back,t+.008*z,comp,k,dur,(.51 if comp=='power' else .25)*ac,(-.37+.29*z)*(-1 if j%2 else 1))
        # Distinct rhythm sections. The rock records have separate takes
        # on each side, the club tracks use octave answers and offbeat
        # gates, the orchestral responses take longer breaths.
        if character=='amp' and role not in 'PB':
            riff=pulses if lift else [0,3,7,10]
            if pattern=='heavy':riff=[0,3,5,10,13]
            for i,step in enumerate(riff):
                p=base+12+(7 if i==len(riff)-1 and pos8%2 else 0)
                end=riff[i+1] if i+1<len(riff) else 16
                span=beat*(end-step)*(.19 if (i+m)%3 else .132)
                strike(back,clock(m,step),'power',p,span,.365,-.82,-2 if i==0 else 0)
                strike(back,clock(m,step)+.012,'power',p+7,span*.94,.302,.76)
        if character=='club' and role!='B':
            for j in range(4):
                chord_t=clock(m,4*j+2)
                for k,v in enumerate(voicing[:3]):
                    strike(back,chord_t,'saw' if pattern=='trance' else 'pulse',v+12,
                           (.39 if not lift else .51)*beat,.18 if not lift else .25,(k-1)*.54)
        if character=='delta':
            if lift or role in 'MR':
                for i in [3,6,9,14] if pos8%2 else [5,7,10,14,15]:
                    stereo(drums,clock(m,i)+.001,hits[1 if i%2 else 5],.36 if i in (3,10) else .24,-.24)
            if role in 'BVMR':
                strike(back,start,'strings',voicing[2]+12,bar*.92,.28,.59)
                strike(back,start+.016,'strings',voicing[1]+12,bar*.87,.24,-.5)
        if character in ('live','brush') and role!='B':
            offsets=[1,4,7,9,12,15] if pattern in ('latino','toms') else [2,6,10,14]
            for i,step in enumerate(offsets):
                time=clock(m,step)
                for j,p in enumerate(voicing[:2]):
                    strike(back,time+.007*j,'twang' if character=='live' else 'bamboo',
                           p+12,.204*beat,.225 if j==0 else .156,.32)
                if i%2:stereo(drums,time,hits[6+i%3],.36,-.4)
        if character=='hollow' and pos8%2==1:
            for i in range(3):
                when=clock(m,7)+beat*.75*i
                strike(solo,when,'bell',voicing[0]+12,beat*.68,.33*.59**i,.47*(-1)**i)
        pattern_up=[0,2,4,6,7,6,4,2] if pos8%2==0 else [4,2,0,2,7,4,6,2]
        for j,note in enumerate(pattern_up):
            t=clock(m,2*j)
            degree=note+root
            k=midi(degree)
            if k>84:k-=12
            strike(back,t+.003,arp,k,beat*.29,.325*cg,.36 if j%2 else -.44)
        if role=='B':
            # A local solo, a long rising string line or a cross-stage
            # call-and-response. Keep an identifiable sound of the venue.
            left,right=voices
            if style=='lift':
                for z,key in enumerate(voicing[1:]):
                    strike(solo,start+z*.042,left,key+(12 if z==2 else 0),bar*.91,.185+.029*pos8,-.52+z*.46)
                if pos8>=3:phrase(solo,b,m,right,.63,0,.13)
            elif style in ('call','brass','metal'):
                second=(pos8%2==1) if style!='metal' else (pos8%4>1)
                voice=right if second else left
                phrase(solo,b if second else a,m,voice,.64,0 if not second else -3,
                       .21 if second else -.19,style=='brass')
                if style=='metal':
                    for step in bass_b if reduced else (0,7):
                        strike(back,clock(m,step),'power',base+12,.57*beat,.38,-.7)
                        strike(back,clock(m,step)+.019,'power',base+19,.5*beat,.30,.64)
            elif style=='drops':
                phrase(solo,a if pos8<4 else b,m,left if pos8<4 else right,.67,0,-.12,True)
                if m%2:
                    for j in range(3):
                        strike(solo,clock(m,5+3*j),arp,voicing[2]+12,.48*beat,.40*(.61**j),.52*(-1)**j)
            else:
                phrase(solo,b if pos8<4 else a,m,right if pos8<4 else left,.61,0,-.12)
                if pos8%2:phrase(solo,a,m,arp,.31,-3,.41,True)
        elif role=='P':
            if pos8>=4:phrase(solo,b,m,arp,rg,-3,-.24)
        elif role=='V':
            if pos8%2:phrase(solo,a,m,comp,.54,-3,-.29)
            else:phrase(solo,b,m,arp,rg,0,.24)
        else:
            if sg:
                phrase(solo,a,m,lead,sg*.84,0 if pos8<4 or role=='M' else 2,-.09,role=='T')
            if rg:
                phrase(solo,b,m,lead if role in 'RF' else arp,rg*(.83 if role!='C' else .56),-3 if role=='C' else 0,.19,role=='C')
            if lift and pos8>=4:
                phrase(solo,a if role!='F' else b,m,'strings',.18,-7,.41,True)
    if character in ('amp','live'):
        back=np.tanh(back*2.7)*.56
        if character=='amp':low=np.tanh(low*1.62)*.82
    if character=='delta':solo=echo(solo,beat,.54)
    return layer_mix((room(back,space*1.2,seed)*hue,room(solo,space*1.45,seed)*focus,low*floor),
                     room(drums,space,seed),bpm,duck*pump)


def performance(code):
    # Opening take and reprise of the new recording. Preserve the lead
    # instrument, bringing in extra drum fills and filtered interludes
    # only in the second part of the arrangement.
    _,_,tempo,_,seq=TAKES[code]
    beat=60./tempo
    block=beat*16
    x=splice(code)
    y=x/rms(x)
    kitname=code+'-session'
    hits=kit(kitname)
    flash=spray(855+ord(code[0]),beat)
    drum=np.zeros_like(y)
    gains=[np.clip((1./rms(y[n(i*block):n((i+1)*block)]))**.61,.86,1.52) for i in range(len(seq))]
    for i,part in enumerate(seq):
        a,b=n(i*block),n((i+1)*block)
        s=y[a:b]
        # Smooth the quieter pickup sections, retaining the intended lift.
        blend=n(.18)
        w=ease(np.arange(blend)/blend)
        s[:blend]*=(gains[i-1]+(gains[i]-gains[i-1])*w)[:,None]
        s[blend:]*=gains[i]
        if i in (0,len(seq)//2,len(seq)-2):
            stereo(drum,i*block+.051,flash,.374,.09)
        if i in (len(seq)//2-1,len(seq)-3):
            t=np.linspace(0.,1.,len(s))[:,None]
            w=ease(t*7.)*ease((1.-t)*7.)
            # Wet delay remains in phase with the current recording.
            low=band(s,46.,5300.,4)
            s[:]=s*(1.-w)+(.8*low+np.roll(low[:,::-1],n(.75*beat),axis=0)*.24)*w
        if i<len(seq)//2:continue
        for m in range(4):
            t=i*block+4*m*beat+.051
            for j in (2,6,10,14):
                stereo(drum,t+beat*j*.25,hits[4],.48,-.18 if j==2 else .2)
            if m==3:
                for j in (0,1,2):
                    stereo(drum,t+beat*(13+j)*.25,hits[6+j],.52,.23-j*.24)
            else:
                for j in (3,7,12,15):
                    stereo(drum,t+beat*j*.25,hits[5],.31,.28)
        if i==len(seq)-1:stereo(drum,len(y)/RATE+.051-len(flash)/RATE,flash[::-1],.33,-.12)
    return y+drum
