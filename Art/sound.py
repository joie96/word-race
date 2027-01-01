"""Legacy synthesizer for comparisons only. Build the game with Art/Audio/build.py."""
from pathlib import Path
import math
import wave
import subprocess
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'Build/LegacyAudio'
OUT.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(349)
rate=32000
tau=math.tau
sin=np.sin

def t(length):return np.arange(round(length*rate))/rate

def noise(n,lo=0,hi=16000):
    a=rng.standard_normal(n)
    f=np.fft.rfftfreq(n,1/rate)
    v=np.fft.rfft(a)/(1+(f/hi)**5)
    if lo:v*=1-1/(1+(f/lo)**5)
    a=np.fft.irfft(v,n)
    return a/(a.std()+1.e-7)

def write(name,data,loop=False):
    data=data.copy()
    if not loop:
        data[:128]*=np.linspace(0,1,128)
        data[-256:]*=np.linspace(1,0,256)
    data=.9*np.tanh(data/np.max(abs(data))*1.65)
    packed=(data*32767).astype('<i2').tobytes()
    if data.ndim==2:
        subprocess.run(['ffmpeg','-loglevel','error','-y','-f','s16le','-ar',str(rate),'-ac','2','-i','-','-c:a','libvorbis','-q:a','5',str(OUT/(name+'.ogg'))],input=packed,check=True)
    else:
        with wave.open(str(OUT/(name+'.wav')),'wb') as out:
            out.setparams((1,2,rate,0,'NONE','NONE'))
            out.writeframes(packed)

def engines():
    from powertrain import banks
    from acoustics import all_scenes
    banks()
    all_scenes()

def effects():
    for name,pitches,duration in [('ring',[1140,1710],.083),('move',[740,976],.032),
                                  ('ok',[438,660,880],.065),('lap',[523,659,784,1046],.085),
                                  ('finish',[330,392,494,660,784,988,1318],.128),
                                  ('count',[425],.148),('go',[854,1281],.17)]:
        out=t(duration*(len(pitches)+4))*0
        for j,hz in enumerate(pitches):
            x=t(duration*4)
            off=round(duration*j*rate)
            out[off:off+len(x)]+=(sin(tau*hz*x)+.21*sin(tau*hz*2.002*x))*np.exp(-x/duration*1.52)*np.minimum(1,x*390)
        write(name,out)
    x=t(.52)
    write('bump',(noise(len(x),127,3009)*np.exp(-x*16)+1.2*sin(tau*(49*x-1.42*np.exp(-63*x))))*np.exp(-11*x))
    from powertrain import ignition
    ignition()

def note(midi): return 440*2**((midi-69)/12)

def score(n):
    bpm=[108,132,142,128][n]
    beat=60/bpm
    bars=32
    track=t(beat*4*bars)*0
    side=track.copy()
    def add(b,part,pan=0):
        off=round(b*beat*rate)%len(track)
        end=off+len(part)
        for channel,mul in [(track,1),(side,pan)]:
            channel[off:end]+=mul*part[:len(track)-off]
            if end>len(track): channel[:end-len(track)]+=mul*part[len(track)-off:]
    x=t(.38)
    kick=sin(tau*(51*x-2.95*np.exp(-54*x)))*np.exp(-12*x)
    snare=(noise(len(x),1500,8450)*.34+sin(tau*(179*x-.72*np.exp(-43*x)))*.41)*np.exp(-15*x)
    hat=noise(len(x),6300,11800)*np.exp(-47*x)
    seq=[[45,41,48,43],[40,36,43,38],[42,45,38,40],[38,41,36,43]][n]
    for b in range(bars):
        root=seq[(b//2)%4]
        chord=[0,3 if root==seq[0] or n==3 else 4,7,12,14,19]
        for j in range(4):
            q=b*4+j
            if (n or b%8>=2) and b!=23:
                add(q,kick*.97)
                if j%2:add(q,snare*.81,.095)
                add(q+.5,hat*.196,-.27)
                if b%8>=4:add(q+.75,hat*.13,.47)
            if j==0:
                x=t(beat*4.75)
                for k,degree in enumerate(chord[:3]):
                    p=tau*note(root+degree+12)*x
                    envelope=np.minimum(1,x*3)*np.clip((x[-1]-x)*1.76,0,1)
                    envelope*=1-.45*np.exp(-9*np.mod(x,beat))
                    add(q,(sin(p)+.68*sin(p*1.006)+.51*sin(p*1.997))*.061*envelope,(k-1)*.52)
            for k in range(2):
                x=t(beat*.46)
                p=tau*note(root-12+12*k)*x
                tone=sin(p)+.37*sin(2*p)+.19*sin(3*p)
                bass=np.tanh(1.65*tone)*np.exp(-3.55*x)*np.minimum(1,x*272)*np.minimum(1,(x[-1]-x)*85)
                add(q+.5*k,bass*(.33 if not k else .211))
            for k in range(4):
                if (b<4 or 20<=b<24) and k%2:continue
                x=t(beat*.64)
                idx=[0,2,3,1,0,3,2,4,0,2,5,4,1,2,3,4][j*4+k]
                p=tau*note(root+12+chord[idx])*x
                voice=(sin(p+.32*sin(2*p))+.18*sin(3*p))*np.exp(-14*x)*np.minimum(1,x*274)*np.minimum(1,(x[-1]-x)*58)
                add(q+k*.25,voice*.128,(-1)**k*.37)
                add(q+k*.25+.75,voice*.047,(-1)**(k+1)*.72)
        if b%8 in (0,4):
            x=t(beat*4)
            add(4*b,.123*noise(len(x),5300,8850)*np.exp(-2.2*x),.33)
        if b%8==7:
            x=t(beat*2)
            add(4*b+2,.093*noise(len(x),2400,6000)*(x/x[-1])**2,-.27)
    write('score%d'%n,np.column_stack([track+side,track-side]),True)

if __name__=='__main__':
    engines()
    effects()
    for i in range(4):score(i)
