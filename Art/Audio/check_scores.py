"""Decode the shipped loops, including the Vorbis edge. No waveforms in git."""
from pathlib import Path
import numpy as np
from cup_scores import lines
from dsp import decode, RATE, OUT, db, n, rms


def check_edits(audio,bpm,order):
    """Check all four-bar cuts, including the return to the opening."""
    worst=0.
    edits=0
    for i,part in enumerate(order):
        if ord(part)==ord(order[i-1])+1:continue
        pos=n(960.*i/bpm)
        left=audio[pos-n(.25):pos] if i else audio[-n(.25):]
        right=audio[pos:pos+n(.25)]
        change=np.abs(np.diff(np.concatenate((left,right)),axis=0)).max(axis=1)
        ratio=change[len(left)-1]/max(.0001,np.percentile(change,98))
        worst=max(worst,float(ratio))
        edits+=1
    return edits,worst


def inspect(key,row,order=None):
    path=OUT/'cups'/(key+'.ogg')
    audio=decode(path,2)
    bpm,form=row[2:4]
    samples=n(8*len(form)*240./bpm)
    assert abs(len(audio)-samples)<=1 and np.isfinite(audio).all(),(path,len(audio),samples)
    # A bad loop can be quieter than the loudest sample of a snare.
    # Compare against typical slopes at *both* sides of the actual join.
    sides=np.concatenate((audio[-n(.10):],audio[:n(.1)]))
    delta=np.abs(np.diff(sides,axis=0)).max(axis=1)
    peak=db(np.abs(audio).max())
    level=db(rms(audio))
    jump=delta[len(delta)//2]
    steepness=jump/max(1.e-6,np.percentile(delta,98))
    mark=(str(key),round(len(audio)/RATE,4),round(float(peak),3),round(float(level),3),round(float(jump),6),round(float(steepness),3))
    print(*mark)
    assert jump<.08 and steepness<2. and -22.<level< -9. and peak<-.1,mark
    if order:
        edits,ratio=check_edits(audio,bpm,order)
        assert edits and ratio<2.,(key,'splice',ratio)
        seconds=audio[:len(audio)//RATE*RATE].reshape(-1,RATE,2)
        assert np.min(np.sqrt(np.mean(seconds**2,axis=1)))>10**(-45./20),(key,'quiet channel')
    # Compare fragments of both channels, not the file header.
    return mark,audio[::239].tobytes()


if __name__=='__main__':
    clips=lines()
    # Manual playback uses one of the masters of the scheduled races.
    import hashlib,json
    from editions import TAKES
    here=Path(__file__).parent/'CupSessions'
    records=json.loads((here/'eleven.json').read_text(encoding="utf-8-sig"))
    assert len(clips)==15+8*7 and set(clips)==set(TAKES)
    for code,(title,key,*_) in TAKES.items():
        doc=records[key]
        assert hashlib.sha256((here/doc['file']).read_bytes()).hexdigest()==doc['sha256'],code
    known=set()
    values=[]
    for key,row in clips.items():
        stats,trace=inspect(key,row,TAKES[key][-1])
        assert trace not in known,('repeated arrangement',key)
        known.add(trace)
        values.append(stats[1:])
    transitions=[(s[i-1],s[i]) for *_,s in TAKES.values() for i in range(len(s))]
    print(len(transitions),'groups,',sum(ord(b)!=ord(a)+1 for a,b in transitions),'edits')
    print(len(values),'distinct decodes. Bounds (seconds, peak, rms, step, relative step)')
    print(np.min(values,axis=0),np.max(values,axis=0))
