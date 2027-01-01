"""Record the actual race bus, render an aligned 20 s excerpt per calendar entry.

--capture uses the Godot dummy driver. No sound device, microphone, system
audio, saved profile or network is involved. Keep the uncompressed takes
and evidence in the temporary QA folder, only publish the verified excerpts.
"""
from pathlib import Path
import argparse
import os
import subprocess
import sys
import tempfile
import wave
from concurrent.futures import ThreadPoolExecutor, as_completed

import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path[:0]=[str(ROOT/'Art/Tour'),str(ROOT/'Art')]
from plan import STYLES, championships, families, selected_routes, CLASSIC_ORDER
from driver_views import GALLERY
from tracklist import MIX_FOLDER, MIX_START as START, MIX_LENGTH as LENGTH
from dsp import decode, RATE

STAGE=ROOT/'Build/Review320/Mixes'
AUDIO=ROOT/'Game/assets/audio/cups'
OUTPUT=ROOT/'Build'/GALLERY/MIX_FOLDER


def entries():
    ids={k:i for i,k in enumerate(STYLES)}
    ids.update({r.key:r.uid for r in selected_routes()})
    family=families()
    # Record both uses of a classic track in their actual championship.
    for i in CLASSIC_ORDER:
        yield 'h'+STYLES[i],i,True
    for cup in championships():
        for key in cup.keys:
            yield family[key]+key,ids[key],False


def take(track,classic):
    return STAGE/(('highway' if classic else 'world')+str(track))


def verify(code,track,classic):
    base=take(track,classic)
    log=base.with_suffix('.log').read_text(encoding="utf-8-sig")
    message=f"RECORD res://assets/audio/cups/{code}.ogg driver {track} selected {track}"
    if message not in log or 'ERROR:' in log or log.count("Score ")!=1 or 'Reefline GT' not in log:
        raise ValueError(f"{code}: the recorded event does not match the calendar")
    with wave.open(str(base.with_suffix('.wav')),'rb') as wav:
        if (wav.getframerate(),wav.getnchannels(),wav.getsampwidth())!=(RATE,2,2) or wav.getnframes()<RATE*24:
            raise ValueError(f"{code}: incomplete capture")
    return base.with_suffix('.wav')


def capture(entry,godot,reuse):
    code,track,classic=entry
    base=take(track,classic)
    if reuse:
        try:
            verify(*entry)
            return code+' reused'
        except (OSError,ValueError,wave.Error,EOFError):
            pass
    with tempfile.TemporaryDirectory(dir=STAGE,prefix=code+'-') as user:
        env=dict(os.environ,APPDATA=user,LOCALAPPDATA=user)
        cmd=[godot,"--headless","--path",str(ROOT/'Game'),"--audio-driver","Dummy",
             "--log-file",str(base.with_suffix('.log')),"--script","res://tests/audio_capture.gd",
             "--","--test","--mix","--tour","--cup-mix","--track",str(track),"--time","26"]
        if classic:cmd.append('--highway')
        out=subprocess.run(cmd,env=env,capture_output=True,timeout=125)
        if out.returncode:
            raise RuntimeError(f'{code}: {out.stderr[-600:]}')
    verify(*entry)
    return code+' recorded'



def locate(mixed,score,positions):
    # Correlate three distant windows with the decoded race master. The
    # capture begins after the deck was started, offset by a few buffers.
    n=3*RATE
    measurements=[]
    for t in positions:
        x=mixed[t*RATE:t*RATE+n].mean(axis=1)
        y=score[t*RATE-RATE:t*RATE+n+RATE].mean(axis=1)
        if len(x)!=n or len(y)!=n+2*RATE:raise ValueError("Short mix window")
        size=1<<(len(y)-1).bit_length()
        full=np.fft.rfft(y,size)*np.conj(np.fft.rfft(x,size))
        corr=np.fft.irfft(full,size)[:len(y)-n+1]
        peak=int(np.argmax(corr))
        scale=np.sqrt(np.mean(x*x)*np.mean(y[peak:peak+n]**2))
        measurements.append((peak-RATE,float(corr[peak]/max(1e-8,n*scale))))
    good=[offset for offset,confidence in measurements if confidence>.054]
    if len(good)<2 or max(good)-min(good)>4:
        raise ValueError(f'No consistent master in the game mix: {measurements}')
    return round(float(np.median(good))),round(float(np.median([v for _,v in measurements])),3)


def print_mix(entry,check):
    code,track,classic=entry
    score=decode(AUDIO/(code+'.ogg'),2)
    folder=OUTPUT if check else STAGE/'render'
    path=folder/(code+'.ogg')
    if not check:
        folder.mkdir(parents=True,exist_ok=True)
        raw=decode(verify(*entry),2)
        lag,confidence=locate(raw,score,(4,10,18))
        start=START*RATE-lag
        cut=raw[start:start+RATE*LENGTH].copy()
        if len(cut)!=LENGTH*RATE:raise ValueError(f'{code}: cut outside take')
        edge=np.sin(np.linspace(0,np.pi/2,round(.055*RATE)))[:,None]**2
        cut[:len(edge)]*=edge
        cut[-len(edge):]*=edge[::-1]
        # Leave the game's levels, stereo panning and dynamics intact.
        cmd=['ffmpeg','-nostdin','-v','error','-y','-f','f32le','-ar',str(RATE),'-ac','2',
             '-i','pipe:0','-c:a','libvorbis','-q:a','5.4','-metadata','title='+code,str(path)]
        subprocess.run(cmd,input=cut.astype('<f4').tobytes(),check=True)
    clip=decode(path,2)
    if abs(len(clip)-LENGTH*RATE)>1 or not np.isfinite(clip).all():
        raise ValueError(f'{code}: invalid race clip')
    offset,agreement=locate(clip,score[START*RATE:],(2,8,15))
    peak=float(np.abs(clip).max())
    level=float(np.sqrt(np.mean(clip*clip)))
    if abs(offset)>4 or not .018<level<.24 or peak>=1:
        raise ValueError(f'{code} alignment {offset} peak {peak} rms {level}')
    return f'{code} lag {offset:+d} samples corr {agreement:.3f} peak {peak:.3f} rms {level:.3f}'


def publish(selected):
    # Do not expose a failed print to the album.
    import shutil
    OUTPUT.mkdir(exist_ok=True,parents=True)
    for code,_,_ in selected:
        src=STAGE/'render'/(code+'.ogg')
        temp=OUTPUT/(code+'.ogg.partial')
        shutil.copyfile(src,temp)
        if temp.read_bytes()!=src.read_bytes():raise IOError(temp)
        temp.replace(OUTPUT/src.name)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    task=parser.add_mutually_exclusive_group(required=True)
    task.add_argument('--capture',action='store_true')
    task.add_argument('--print-mixes',action='store_true')
    task.add_argument('--check',action='store_true')
    parser.add_argument('--jobs',type=int,choices=(1,2,3,4),default=1)
    parser.add_argument('--godot',default='godot_console')
    parser.add_argument('--resume',action='store_true',help='Use verified recordings from the interrupted run')
    parser.add_argument('songs',nargs='*')
    args=parser.parse_args()
    full=list(entries())
    codes={e[0] for e in full}
    if len(full)!=len(codes) or len(full)!=71:raise ValueError("Invalid calendar")
    if set(args.songs)-codes:parser.error('Unknown song')
    selected=[e for e in full if not args.songs or e[0] in args.songs]
    STAGE.mkdir(exist_ok=True,parents=True)
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        if args.capture:
            work=[pool.submit(capture,e,args.godot,args.resume) for e in selected]
        else:
            work=[pool.submit(print_mix,e,args.check) for e in selected]
        for i,job in enumerate(as_completed(work),1):
            print(i,job.result(),flush=True)
    if args.print_mixes:
        publish(selected)
    print(len(selected),'race samples OK')


if __name__=='__main__':main()
