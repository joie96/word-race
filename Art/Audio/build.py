"""Rebuild or check the offline game audio. No service or account required."""
import argparse
import collections
import hashlib
import subprocess
import sys
import wave
import numpy as np
from dsp import HERE, OUT, RATE, SOURCES, ELEVEN, decode, db, rms
import engines
import foley
import locations
import canopy
import score

LOOPS = set('mesh rail road scrub slide spool tread voltage wind'.split())
LOOPS.update(f'{stem}{i}' for i in range(len(engines.ENGINES)) for stem in ('idle','motor','intake','header'))
PICKUPS = {'ring':.196, 'chain':.132, 'chain_alt':.132, 'rush':.082, 'rush_alt':.082}
BODY = {'brush','bump','crumple'}
HITS = canopy.TAKES | set(PICKUPS) | BODY | {f'{key}_side' for key in BODY} | set(('barrier boost bypass clutch count crackle crash dive down fall field finish go land '
            'lap launch link move ok back adjust locked section pass pulse pylon quickshift release settle shift strip surge tap thud trick wheel').split())
BEDS = {f'habitat{i:02}' for i in range(len(locations.WORLDS))} | {f'site{i}' for i in range(10)}
MUSIC = {f'score{i}' for i in range(1+len(score.CUTS))}


def check(condition, message):
    if not condition:
        raise ValueError(message)


def verify_sources():
    directory = (HERE / 'Higgsfield').resolve()
    inputs = []
    for key, entry in SOURCES.items():
        src = (directory / entry['file']).resolve()
        check(src.parent == directory and src.is_file(), f'Missing source {key}')
        check(src.stat().st_size > 24000, f'Incomplete source {key}')
        inputs.append(src)
    check(len(set(inputs)) == len(SOURCES), 'Duplicate source recording')
    directory = (HERE / 'ElevenLabs').resolve()
    ids = set()
    for key, entry in ELEVEN.items():
        src = (directory / entry['file']).resolve()
        check(src.parent == directory and src.is_file(), f'Missing ElevenLabs source {key}')
        check(hashlib.sha256(src.read_bytes()).hexdigest()==entry['sha256'], f'Changed take: {key}')
        ids.add(entry['generation_id'])
    required = set('v8 turbo ten six truck idle drift boost shift airbox pipes flux motes prism fender bumper chassis tick sweep'.split())
    check(required<=ELEVEN.keys() and len(ids)==len(ELEVEN), 'Missing or duplicate ElevenLabs recording')
    print(f'{len(ids)} local ElevenLabs SFX sources verified')
    for file, digest in foley.PLATES.items():
        path = HERE / 'Kenney' / file
        check(path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==digest,
              f'Invalid Kenney CC0 source: {file}')
    print(f'{len(foley.PLATES)} CC0 metal impacts verified')
    print('Local inputs:', dict(collections.Counter(s['model'] for s in SOURCES.values())))


def read_pcm(path):
    with wave.open(str(path),'rb') as clip:
        check(clip.getframerate() == RATE and clip.getsampwidth() == 2, f'Expected 44.1 kHz PCM16: {path}')
        return np.frombuffer(clip.readframes(clip.getnframes()),'<i2').reshape(-1,clip.getnchannels())/32768.


def verify():
    hashes = {}
    worst = (0.,'')
    expected = {key+'.wav' for key in LOOPS | HITS} | {key+'.ogg' for key in BEDS | MUSIC}
    actual = {f.name for f in OUT.iterdir() if f.suffix in ('.wav','.ogg')}
    check(actual == expected, f'Unexpected or missing game assets: {actual ^ expected}')
    for name in sorted(expected):
        path = OUT / name
        key = path.stem
        x = decode(path,2) if path.suffix=='.ogg' else read_pcm(path)
        peak = np.max(np.abs(x))
        check(np.isfinite(x).all() and .015 < peak < 1., f'Peak or number error {name}: {peak}')
        check(rms(x) > .003 and abs(x.mean()) < .004, f'Silence or DC {name}')
        sig = hashlib.sha256(x.tobytes()).hexdigest()
        check(sig not in hashes, f'Identical signals {name}, {hashes.get(sig)}')
        hashes[sig] = name
        if key in PICKUPS or key.removesuffix('_side') in BODY:
            mono = x.mean(axis=1)
            energy = abs(np.fft.rfft(mono))**2
            hz = np.fft.rfftfreq(len(mono), 1/RATE)
            energy /= energy.sum()
            check(x.shape[1]==2 and np.corrcoef(x.T)[0,1]>.62, f'Check mono downmix: {key}')
            check(np.max(abs(mono[:round(.01*RATE)]))>.1*peak, f'Late contact: {key}')
            if key in PICKUPS:
                # Klarspur H keeps the same two pitches at each speed.
                check(abs(len(x)/RATE-PICKUPS[key])<.0001, f'Pickup duration: {key}')
                check(.50<energy[(hz>1120)&(hz<1390)].sum()<.67, f'Pickup lead: {key}')
                check(.31<energy[(hz>1730)&(hz<2060)].sum()<.50, f'Pickup body: {key}')
                check(energy[hz>3000].sum()<.005 and energy[hz>8300].sum()<.001, f'Harsh pickup: {key}')
                check(.16<np.argmax(abs(mono))/len(x)<.22, f'Wrong pickup timing: {key}')
                check(abs(hz[energy.argmax()]-1896.)<8., f'Wrong pickup pitch: {key}')
                print(f'{name:17s} {1000*len(x)/RATE:6.1f} ms  strongest partial {hz[energy.argmax()]:.1f} Hz')
            else:
                # Single Impact B keeps the initial strike and removes its delayed repeat.
                check(energy[hz<560].sum()>.67, f'Insufficient impact weight: {key}')
                check(.002<energy[hz>1300].sum()<.085, f'Body panel detail: {key}')
                check(energy[hz>5400].sum()<.01, f'Harsh impact: {key}')
                delay = {'brush':.078,'bump':.102,'crumple':.127}[key.removesuffix('_side')]
                start = round(delay*RATE)
                width = round(.070*RATE)
                check(rms(mono[start:start+width])<.51*rms(mono[:width]), f'Second strike: {key}')
                if key.endswith('_side'):
                    front = read_pcm(OUT/(key.removesuffix('_side')+'.wav'))
                    check(len(x)>len(front), f'Missing scrape tail: {key}')
        if key in ('move','adjust','ok','back','locked','section'):
            # The menu set uses 108% of each base duration. Compare integral
            # sample frames, not rounded milliseconds (move is 95.04 ms).
            base = {'move':.088,'adjust':.067,'ok':.218,'back':.193,'section':.279,'locked':.244}
            check(peak<.59 and len(x)==round(base[key]*1.08*RATE), f'Wrong menu transient: {key}')
            if key in ('move','adjust'):
                check(rms(x[-round(.03*RATE):])<.16*rms(x),
                      f'Navigation overlaps next step: {key}')
        if key in ('count','go'):
            tone = x.mean(axis=1)
            freq = np.fft.rfftfreq(len(tone),1/RATE)
            pitch = freq[abs(np.fft.rfft(tone)).argmax()]
            check(abs(pitch-(1080. if key=='count' else 1620.))<4., f'Incorrect countdown frequency: {key}')
        if key in HITS:
            check(np.max(np.abs(x[[0,-1]]))<.0001, f'Unfaded event {key}')
            continue
        if key in LOOPS:
            check(len(x)==RATE*4, f'Incorrect loop length {key}')
        if key.startswith(('idle','motor','intake','header')):
            mono = x.mean(1)
            env = db(np.sqrt(np.mean(mono.reshape(50,-1)**2,axis=1)))
            check(peak<.67, f'Engine outside linear headroom: {key}')
            if key.startswith(('motor','intake','idle')):
                power = np.abs(np.fft.rfft(mono))**2
                freq = np.fft.rfftfreq(len(mono), 1/RATE)
                clarity = power[(freq>1000)&(freq<6000)].sum()/power.sum()
                lo,hi = ((.009,.095) if key.startswith('motor') else
                         (.23,.82) if key.startswith('intake') else (.0008,.029))
                # The turbine has a continuously turning compressor at rest.
                if key=='idle5': lo,hi = .03,.092
                check(lo<clarity<hi, f'Unexpected engine presence: {key} {clarity:.5f}')
            check(np.ptp(env)<6.0, f'Sudden level change in {key}')
            check(x.shape[1]==(1 if key.startswith('motor') else 2), f'Engine channels {key}')
            if x.shape[1]==2:
                check(np.corrcoef(x.T)[0,1]>.58, f'Check engine mono downmix: {key}')
        if key in MUSIC | BEDS:
            check(x.shape[1]==2 and -.2 < np.corrcoef(x.T)[0,1] < .9998, f'Stereo image {key}')
        # Compare the joint on decoded, shipping audio to the loudest
        # normal sample differences in the same recording.
        step = np.abs(np.diff(x,axis=0))
        ref = max(1.e-4,np.quantile(step,.9999))
        gap = np.max(np.abs(x[-1]-x[0]))/ref
        worst = max(worst,(gap,key))
        check(gap<1.38, f'Check loop click in {key}, relative step {gap:.2f}')
        if key=='score0':
            bars = np.sqrt(np.mean(x.reshape(score.MENU_BARS,-1,2)**2, axis=(1,2)))
            check(np.ptp(db(bars))<4.2 and np.corrcoef(x.T)[0,1]>.29, 'Uneven or out of phase menu')
        if key in MUSIC:
            index = int(key[5:])
            bpm, bars = score.CUTS[index-1][1:3] if index else (score.MENU_BPM, score.MENU_BARS)
            check(abs(len(x)/RATE-bars*240/bpm)<.005, f'Music drift: {key}')
            print(f'{name:17s} {len(x)/RATE:7.3f}s  peak {db(peak):6.2f} dBFS  RMS {db(rms(x)):6.2f}')
    print(f'{len(hashes)} unique assets, {len(expected)-len(HITS)} loops. Largest relative seam step {worst[0]:.2f} on {worst[1]}.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Validate current audio without writing new files.')
    args = parser.parse_args()
    verify_sources()
    if not args.check:
        OUT.mkdir(exist_ok=True,parents=True)
        engines.all_engines()
        foley.all_fx(include_originals=False)
        locations.all_locations()
        canopy.print_takes()
        score.songs()
    # The first choice provides the original A takes for the second
    # comparison and the eight still active sounds. Then apply 2.8.7.
    for script in (HERE/'Auswahl'/'favoriten.py', HERE/'Feinwahl'/'uebernehmen.py'):
        command = [sys.executable,'-B','-X','utf8',str(script)]
        subprocess.run(command+(['--check'] if args.check else []),check=True)
    verify()
