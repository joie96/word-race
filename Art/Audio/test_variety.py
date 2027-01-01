"""Find arrangements that still share a long passage at different tempi.

Measure the strongest match anywhere in each pair. A high value warrants
listening to the named bars. This is a regression test for a shared backing
track, not an opinion score or a music recognition service.
"""
from itertools import combinations
import numpy as np
from cup_scores import lines
from dsp import decode, OUT


def envelope(x, bars):
    # Normalize a whole loop to 4096 samples per beat. Both releases use
    # zero loop offset, 4/4 and whole bars. Remove gain and static EQ.
    # Linear interpolation follows the pitch change made by the game mixer.
    # No extra audio files are created for this test.
    y=np.interp(np.linspace(0.,x.size,bars*16384,endpoint=False),np.arange(x.size),x)
    assert np.isfinite(y).all() and np.mean(y*y)>.001
    bins=np.fft.rfftfreq(1024,1/4096)
    freq=np.geomspace(8,1700,48)
    weights=np.maximum(0,1-abs(np.log2((bins[None,:]+.1)/freq[:,None]))/np.log2(freq[1]/freq[0])).T
    weights/=np.maximum(.001,weights.sum(axis=0))
    windows=np.lib.stride_tricks.sliding_window_view(np.pad(y,(512,511),'wrap'),1024)[::512]
    power=np.abs(np.fft.rfft(windows*np.hanning(1024),axis=1))**2
    z=np.log(.1+power@weights)
    z-=np.mean(z,axis=0)
    z=z.reshape(bars,32*len(freq))
    return (z/np.maximum(np.linalg.norm(z,axis=1)[:,None],1e-6)).astype('float32')


def strongest(a,b,count=4):
    # Normalize each bar separately, then move both starts independently.
    sim=a@b.T
    z=sum(sim[i:len(a)-count+i+1,i:len(b)-count+i+1] for i in range(count))/count
    x,y=np.unravel_index(np.argmax(z),z.shape)
    return float(z[x,y]),int(x+1),int(y+1)


def report(loops):
    matched=[]
    for group in sorted({i[0] for i in loops}):
        rows=[(strongest(loops[i],loops[j]),i,j)
              for i,j in combinations(sorted(k for k in loops if k[0]==group),2)]
        (corr,x,y),first,second=max(rows)
        print(f'{group}: {len(rows)} pairs, median {np.median([r[0] for r,*_ in rows]):.3f}, '
              f'max {corr:.3f}: {first} bar {x} / {second} bar {y}')
        matched.extend(rows)
    for label,group in [('worlds',[v for v,a,_ in matched if a[0]!='h']),
                        ('highway',[v for v,a,_ in matched if a[0]=='h'])]:
        print(label,len(group),'median / P90 / peak',np.round(np.percentile([r[0] for r in group],[50,90,100]),3))
    return matched


if __name__=='__main__':
    loops={}
    for key,(_,_,_,form,*_) in lines().items():
        x=decode(OUT/'cups'/(key+'.ogg'),1)
        loops[key]=envelope(x,len(form)*8)
    pairs=report(loops)
    assert len(loops)==71 and len(pairs)==273
    # A formerly shared eight-bar recording gave > .9 even after changing
    # its bass layer, BPM and order. Flag likely reuse for review.
    assert max(pairs)[0][0]<.90,max(pairs)
