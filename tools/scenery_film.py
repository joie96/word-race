"""Stream lossless Movie Maker frames directly into FFmpeg for gameplay.ps1.

Run inside the private, newly-created capture workspace from gameplay.ps1.
The only files removed here are our own completed, successfully piped frames.
The PowerShell owner checks and retires the whole workspace in its finally block.
"""
from pathlib import Path
import argparse
import contextlib
import json
import re
import struct
import subprocess
import sys
import time
import wave

BASE = Path(__file__).resolve().parents[1]
SIZE = (3840, 2160)
FPS = 60
SAMPLES = 48000 // FPS
CUT = re.compile(r'^CUT (\d+) (\d+) (.+)$', re.M)


def check(test, why):
    if not test:
        raise RuntimeError(why)


def read_png(path, directory):
    check(not path.is_symlink() and path.resolve(strict=True).parent == directory, 'Unexpected frame path')
    data = path.read_bytes()
    check(data[:8] == b'\x89PNG\r\n\x1a\n' and data[12:16] == b'IHDR' and
          struct.unpack_from('>2I', data, 16) == SIZE and data[-8:] == b'IEND\xaeB`\x82', 'Invalid frame ' + path.name)
    return data


def chapters(script, preview):
    rows = re.search(r'const STOPS := (\[.*?\n\])', script.read_text(encoding="utf-8-sig"), re.S)
    plan = json.loads(re.sub(r',\s*\]', ']', rows[1]))
    check(len({row[0] for row in plan}) == 15, 'Missing course in recording')
    beats = 1 if preview else sum(row[3] for row in plan)
    return (1 if preview else len(plan)), int(beats * FPS * 60 / 132 + .5)


@contextlib.contextmanager
def isolated_recording(command, output):
    # The runner owns a kill-on-close Win32 job. If encoding fails, close
    # only this invocation before any unchecked frames can accumulate.
    with subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT) as runner:
        try:
            yield runner
        finally:
            if runner.poll() is None:
                runner.terminate()
            runner.wait()


def capture(project, folder, ffmpeg, preview):
    script = "res://tests/scenery_drive.gd"
    count, frames = chapters(project/'tests/scenery_drive.gd', preview)
    log = folder/'scenery.log'
    report = folder/'isolation.out'
    video = folder/'scenery.mp4'
    area = folder/'stream'
    area.mkdir()
    godot = [sys.executable, str(BASE/'tools/render_windows.py'), '--path', str(project),
             '--resolution', '3840x2160', '--verbose', '--log-file', str(log),
             '--write-movie', str(area/'frame.png'), '--fixed-fps', str(FPS), '--quit-after', str(frames + 90),
             '--script', script, '--', '--test', '--4k']
    if preview:
        godot.append('--preview')
    fades = '' if preview else f',fade=in:n=12,fade=out:s={frames-36}:n=36'
    encode = [ffmpeg, '-nostdin', '-hide_banner', '-v', 'error', '-xerror', '-framerate', str(FPS),
              '-threads', '2', '-f', 'image2pipe', '-c:v', 'png', '-i', 'pipe:0', '-an',
              '-filter_threads', '2', '-vf', 'scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p' + fades,
              '-c:v', 'libx264', '-threads', '6', '-preset', 'fast', '-crf', '16', '-g', '90',
              '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709',
              '-fps_mode', 'passthrough', '-video_track_timescale', '60000', str(video)]
    checkpoint = time.monotonic()
    with report.open("xb") as out, subprocess.Popen(encode, stdin=subprocess.PIPE) as encoder:
        try:
            with isolated_recording(godot, out) as runner:
                for i in range(frames):
                    check(not (area/f'frame{i+60:08d}.png').exists(), 'Encoder over one second behind')
                    path = area/f'frame{i:08d}.png'
                    following = area/f'frame{i+1:08d}.png'
                    # Wait for the next image to be opened or for a clean exit.
                    # This avoids racing a writer still assembling an IDAT.
                    deadline = time.monotonic() + 180
                    while not following.exists() and runner.poll() is None:
                        check(time.monotonic() < deadline, 'Movie Maker stopped producing frames')
                        time.sleep(.025)
                    check(runner.poll() in (None, 0) and path.is_file(), f'Recording interrupted at frame {i}')
                    data = read_png(path, area)
                    check(encoder.stdin.write(data) == len(data), 'Incomplete pipe write')
                    path.unlink()
                    del data
                    if i % 120 == 0:
                        print('Streamed', i+1, '/', frames, 'frames. Pending', len(list(area.glob('frame*.png'))),
                              'elapsed', round(time.monotonic()-checkpoint, 1), 's', flush=True)
                check(runner.wait() == 0, 'Renderer stopped with an error')
        finally:
            with contextlib.suppress(BrokenPipeError):
                encoder.stdin.close()
        check(encoder.wait() == 0, 'Encoding failed')
    status = report.read_text(encoding='utf-8', errors='replace')
    print(status, flush=True)
    check('Foreground samples occupied by the game: 0/' in status and
          'Verified removal of test desktop' in status, 'Isolation check failed')
    body = log.read_text(encoding='utf-8-sig', errors='replace')
    check(not re.search(r'^(SHADER |SCRIPT )?ERROR:', body, re.M), 'Error in the capture log')
    check(re.search(r'recording movie in 3840.2160 @ 60 FPS', body) and
          re.search(fr'^Recorded {frames} frames, \d+ beats, 0 failures\.$', body, re.M), 'Incomplete take')
    cuts = [(int(a), int(b), title) for a,b,title in CUT.findall(body)]
    check(len(cuts) == count and cuts[0][0] == 0 and cuts[-1][1] == frames, 'Unexpected shot list')
    check(all(a < b and (not n or cuts[n-1][1] == a) for n,(a,b,title) in enumerate(cuts)), 'Gap in footage')
    return cuts, video, area/'frame.wav'


def mux(cuts, video, audio, project, encoder, version):
    frames = cuts[-1][1]
    samples = frames * SAMPLES
    folder = video.parent
    meta = folder/'scenery.ffmetadata'
    metadata = [';FFMETADATA1', 'title=World Race · 15 racing worlds', f'comment=Version {version} · Godot 4.8 · 4K 60 fps']
    for start, end, title in cuts:
        metadata.extend(['[CHAPTER]', 'TIMEBASE=1/60', f'START={start}', f'END={end}', 'title='+title])
    meta.write_text('\n'.join(metadata)+'\n', encoding='utf-8')
    with wave.open(str(audio), 'rb') as sound:
        check((sound.getnchannels(),sound.getframerate(),sound.getsampwidth()) == (2,48000,4)
              and sound.getnframes() >= samples, 'Game audio is incomplete')
    fade = min(60000, samples // 3)
    mix = (f'[1:a]atrim=end_sample={samples},asetpts=N/SR/TB[engine];'
           '[2:a]aresample=48000,volume=0.25[music];'
           '[engine][music]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.927:level=false:latency=true,'
           f'afade=in:ns={min(fade,12000)},afade=out:ss={samples-fade}:ns={fade}[mix]')
    output = folder/'worlds.mp4'
    subprocess.run([encoder, '-nostdin', '-hide_banner', '-v', 'error', '-xerror', '-i', video, '-i', audio,
                    '-stream_loop','-1','-i', project/'assets/audio/score1.ogg','-f','ffmetadata','-i',meta,
                    '-filter_complex',mix,'-map','0:v','-map','[mix]','-map_metadata','3','-map_chapters','3',
                    '-c:v','copy','-video_track_timescale','60000','-c:a','aac','-b:a','224k',
                    '-movflags','+faststart',output],check=True)
    probe = json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_chapters',
                                                '-of','json',output]))
    v,a = [next(s for s in probe['streams'] if s['codec_type']==k) for k in ('video','audio')]
    check(int(v['nb_frames'])==frames and (v['width'],v['height'])==SIZE and v['avg_frame_rate']=='60/1'
          and v['codec_name']=='h264' and a['channels']==2 and a['sample_rate']=='48000'
          and abs(float(a['duration'])-frames/FPS)<.022,'Incomplete 4K stream')
    check(len(cuts)==len(probe['chapters']),'Chapter count')
    for ch,(start,end,title) in zip(probe['chapters'],cuts):
        check(abs(float(ch['start_time'])-start/FPS)<.0011 and abs(float(ch['end_time'])-end/FPS)<.0011
              and ch['tags']['title']==title, 'Chapter mismatch')
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('project',type=Path)
    parser.add_argument('--encoder',default='ffmpeg.exe')
    parser.add_argument('--preview',action='store_true')
    args=parser.parse_args()
    project=args.project.resolve(strict=True)
    folder=project.parent
    check(folder.parent==BASE/'Build' and re.fullmatch('Capture-[a-f0-9]{32}',folder.name)
          and project.name=='Game', 'Use tools/gameplay.ps1 -Part scenery')
    text=(project/'project.godot').read_text(encoding='utf-8-sig')
    version=re.search(r'^config/version="([0-9.]+)-',text,re.M)[1]
    cuts,video,audio=capture(project,folder,args.encoder,args.preview)
    output=mux(cuts,video,audio,project,args.encoder,version)
    print('Verified',cuts[-1][1],'frames,',len(cuts),'chapters,',output.stat().st_size,'bytes',flush=True)
    if not args.preview:
        published=BASE/'Build'/f'WorldRace-Scenery-{version}-4K.mp4'
        output.replace(published)
        print(published)


if __name__=='__main__':
    main()
