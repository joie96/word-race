"""Print the project's offline 71-track player, grouped by the sound of each world.
No copy of the music or the atlas photos is necessary. The small envelope
for the scrubber comes from the same decoded Vorbis file as the game.
"""
from pathlib import Path
import json
import subprocess
import sys
import numpy as np

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path[:0]=[str(ROOT/'Art/Tour'),str(ROOT/'Art')]
from plan import CLASSIC, STYLES, CLASSIC_ORDER, CLASSIC_CUP, championships, families, selected_routes
from driver_views import GALLERY, views
from tracklist import TRACKS, MIX_FOLDER, MIX_START, MIX_LENGTH

MIXES = ROOT/'Build'/GALLERY/MIX_FOLDER

THEMES={
    's': ('Desert','ffb860','Oud, woodwinds, and dry drums'),
    'u': ('Ocean','58d8fd','Spacious beats and flowing bass lines'),
    'j': ('Jungle','8ee67c','Syncopated percussion, woodblocks, and horns'),
    'w': ('Clouds','8ceafa','Open chords, piano, and high strings'),
    'e': ('Ice','c1cfff','Glassy attacks and fast breakbeats'),
    'v': ('Volcano','ff815e','Distorted strings and heavy drums'),
    'c': ('Canyon','ff9e7f','Electric guitars, synths, and metallic percussion'),
    'o': ('Space','cdacff','Airy pads and pulsing sequences'),
    'h': (CLASSIC_CUP,'ffdf60','Dedicated race mixes for the 15 classics')
}

def envelope(path):
    b=subprocess.run(['ffmpeg','-nostdin','-v','error','-i',str(path),'-vn',
        '-ac','1','-ar','12000','-f','f32le','-'],capture_output=True,check=True)
    if b.stderr:raise ValueError((path,b.stderr))
    x=np.frombuffer(b.stdout,dtype='<f4')
    bins=180
    mean_square=np.mean(x[:(len(x)//bins)*bins].reshape(bins,-1)**2,axis=1)
    # Display relative energy above -23 dB, preserve quiet intros.
    levels=np.clip(10*np.log10(mean_square/mean_square.max()+1.e-10)/23+1.,0.,1.)
    return round(len(x)/12000,2),np.rint(levels*94+5).astype(int).tolist()


def album():
    art={v.key:v for v in reversed(list(views()))}
    names=dict(zip(STYLES,CLASSIC))
    names.update((r.key,r.name) for r in selected_routes())
    family=families()
    def entry(cup,key,slot,group):
        code=group+key
        view=art[key]
        image=GALLERY+'/'+view.filename
        if not (ROOT/'Build'/image).is_file():
            image=f'../Game/assets/Tracks/preview{view.uid}.jpg'
        assert (ROOT/'Build'/image).is_file(),image
        title,bpm,voice=TRACKS[code]
        length,peaks=envelope(ROOT/f'Game/assets/audio/cups/{code}.ogg')
        return dict(code=code,artist=cup,race=names[key],n=slot,voice=voice,
                    title=title,bpm=bpm,art=image,
                    seconds=length,levels=peaks)
    songs=[entry(c.name,k,i+1,family[k]) for c in championships() for i,k in enumerate(c.keys)]
    songs.extend(entry(CLASSIC_CUP,STYLES[j],i+1,'h') for i,j in enumerate(CLASSIC_ORDER))
    assert len({x['code'] for x in songs})==71
    assert len({x['title'] for x in songs})==71
    groups={k:dict(name=name,accent='#'+accent,sound=voice) for k,(name,accent,voice) in THEMES.items()}
    for key in groups:
        rows=[x for x in songs if x['code'][0]==key]
        assert len(rows)==(15 if key=='h' else 7)
    races=None
    available=[(MIXES/(song["code"]+'.ogg')).is_file() for song in songs]
    if all(available):
        races=dict(start=MIX_START,seconds=MIX_LENGTH,base=MIXES.relative_to(ROOT/'Build').as_posix()+'/')
        for song in songs:
            seconds,peaks=envelope(MIXES/(song['code']+'.ogg'))
            assert abs(seconds-MIX_LENGTH)<.01 and 3*960./song['bpm']<=MIX_START+MIX_LENGTH
            song['mix']=peaks
    elif any(available):
        raise ValueError(f'Only {sum(available)}/{len(songs)} race clips. Complete race_samples.py before publishing.')
    return dict(groups=groups,tracks=songs,races=races)


def main():
    data=album()
    plain=json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')
    render=(HERE/'album.html.in').read_text(encoding="utf-8-sig").replace('/*RECORDS*/',plain)
    dest=ROOT/'Build/RaceMusic-3.3.0.html'
    dest.parent.mkdir(parents=True,exist_ok=True)
    temp=dest.with_suffix('.html.partial')
    temp.write_text(render,encoding='utf-8')
    temp.replace(dest)
    print(len(data['tracks']),'tracks',round(sum(x['seconds'] for x in data['tracks'])/60,1),'minutes',dest)


if __name__=='__main__':main()
