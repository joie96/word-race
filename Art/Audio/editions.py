"""Original ElevenLabs music sessions and cue sheet for the world tour.

Source markers are in groups of four bars, before the transient at the
start of the measure. Printing a loop is deterministic and entirely offline.
"""
from functools import lru_cache
from pathlib import Path
import math
import numpy as np
from dsp import HERE, RATE, TAU, decode, bridge, band, ease, n, rms


# Each race must resolve to one recording, with a matching credit in the
# production log. Missing or duplicate takes should fail before rendering.
def read_sheet():
    import json
    manifest=json.loads((HERE/'CupSessions/eleven.json').read_text(encoding="utf-8-sig"))
    takes={}
    labels={}
    unique=set()
    for line in (HERE/'CupSessions/edits.txt').read_text(encoding="utf-8-sig").splitlines():
        if not line or line.startswith('#'):continue
        code,title,file,bpm,mark,cut,guide=line.split('|')
        record=manifest[file]
        assert code not in takes and file not in unique and record['file']==file+'.mp3'
        assert record['model']=='eleven_music_v2' and record['seconds']>0
        assert title and guide and cut and cut.isalpha() and cut.isupper(),line
        bpm,mark=int(bpm),float(mark)
        bars=(ord(max(cut))-64)*4
        assert mark+240*bars/bpm<=record['seconds'],code
        takes[code]=(title,file,bpm,mark,cut)
        labels[code]=(title,guide)
        unique.add(file)
    assert len(takes)==len(set(v[0] for v in labels.values()))
    for attr in ('sha256','generation'):
        assert len({manifest[k][attr] for k in unique})==len(takes),attr
    return takes,labels


TAKES,GUIDES=read_sheet()
# The arranger can also audition a prototype using isolated percussion.
# It takes the source by landscape. The race print uses the complete ID.
KITS={'s':'ss04','u':'uu06','w':'ww06','e':'ee07','j':'jj04',
      'o':'oo10','v':'vv05','c':'cc08','h':'hvc2'}


@lru_cache(maxsize=1)
def charts():
    # Physical programme, working title, metronome, form, tonic,
    # scale, harmony, rhythm section, lead, backing, two scored phrases.
    rows={}
    for line in (HERE/'circuits.txt').read_text(encoding='utf-8-sig').splitlines():
        if line.startswith('#') or not line.strip():continue
        code,title,part,a,b=line.split('|')
        bpm,form,tonic,scale,harmony,kit,lead,comp=part.split()
        a=a.replace(' ','')
        b=b.replace(' ','')
        assert len(a)==len(b)==32 and len(harmony)==8,(code,a,b,harmony)
        assert not set(form)-set('PMRVBCFT') and 78.<len(form)*1920./int(bpm)<120.,(code,form,bpm)
        assert code not in rows
        rows[code]=(title,int(bpm),form,int(tonic),scale,harmony,kit,lead,comp,a,b)
    return rows


def cue_sheet():
    return GUIDES


def custom(code):
    if code in TAKES:
        title,file,bpm,_,mix=TAKES[code]
        assert len(mix)%2==0 and 78.<len(mix)*960./bpm<120.,(code,mix,bpm)
        return code[0],code[1:],bpm,mix[::2],'session',file,title
    title,bpm,form,base,scale,harmony,kit,lead,*_=charts()[code]
    return code[0],code[1:],bpm,form,lead,kit,title


@lru_cache(maxsize=2)
def source(code):
    _,file,bpm,mark,_=TAKES[code]
    path=HERE/'CupSessions'/(file+'.mp3')
    take=decode(path,2,'highpass=f=31,equalizer=f=239:width_type=o:w=1.03:g=-.83').copy()
    # Pickup before the first full bar. All later edits have real pre-roll.
    roll=n(1.)
    pickup=take[n(4*240./bpm)-roll:n(4*240./bpm)+n(.029)]
    take[:n(.029)]=bridge(pickup[roll:],take[:n(.029)])
    return np.vstack([pickup[:roll],take]),roll+n(mark),bpm


def splice(code):
    title,file,tempo,_,sequence=TAKES[code]
    take,first,bpm=source(code)
    assert tempo==bpm
    block=4*240./bpm
    out=np.empty((n(block*len(sequence)),2),'f')
    assert take.shape[1]==2 and np.isfinite(take).all(),file
    pre=n(.051)
    join=n(.072)
    # The transition ends before the downbeat, keeping the attack intact
    # even when the phrase before it comes from later in the performance.
    def place(i):return first+n(block*(ord(sequence[i%len(sequence)])-65))-pre
    for i,c in enumerate(sequence):
        a,b=n(i*block),n((i+1)*block)
        lo=place(i)
        hi=place(i+1)
        out[a:b]=take[lo:lo+(b-a)]
        if abs(lo+b-a-hi)>2:
            out[b-join:b]=bridge(out[b-join:b],take[hi-join:hi])
    return out


def percussion(take):
    """Retain the stereo attacks of an original session as a rhythm layer.
    Use the same time/frequency mask in both ears. The new arrangements
    do not carry the full melodic backing of the source recording.
    """
    size=1536
    step=384
    win=np.hanning(size+1)[:-1,None].astype('f')
    pad=step*13
    src=np.pad(take,((pad,pad),(0,0)),mode='reflect')
    dest=np.zeros_like(src)
    slide=np.lib.stride_tricks.sliding_window_view
    windows=slide(src,size,axis=0).swapaxes(1,2)[::step]
    freq=np.fft.rfftfreq(size,1./RATE)
    retaining=np.interp(freq,[0,80,150,360,1440,3200,12000,17800],[0,.02,.22,.46,.88,1.,.98,.2])
    for start in range(8,len(windows)-8,160):
        count=min(160,len(windows)-8-start)
        fft=np.fft.rfft(windows[start-8:start+count+8]*win,axis=1)
        mag=np.mean(abs(fft),axis=2)
        sustain=np.median(slide(mag,17,axis=0),axis=-1)
        # Peaks across many neighbouring frequencies are transients.
        transient=np.median(slide(np.pad(mag[8:-8],((0,0),(6,6)),mode='reflect'),13,axis=1),axis=-1)
        mask=retaining[None,:]*(transient**3/(transient**3+(1.75*sustain)**3+1.e-10))
        frames=np.fft.irfft(fft[8:-8]*mask[:,:,None],axis=1)
        for k,frame in enumerate(frames):
            a=(start+k)*step
            dest[a:a+size]+=frame*win/1.5
    return dest[pad:-pad]


@lru_cache(maxsize=2)
def breaks(family):
    x,beat,bpm=source(KITS[family])
    return percussion(x),beat,bpm
