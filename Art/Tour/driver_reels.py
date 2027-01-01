"""Reproduce the silent onboard videos and their positions on the offline atlas."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

from driver_views import GALLERY, views
from plan import HERE, ROOT, selected_routes
from race_lines import road

BOOK = HERE/'films.json'
FOLDER = ROOT/'Build'/GALLERY


def digest(path):
    with path.open('rb') as binary:
        return hashlib.file_digest(binary, 'sha256').digest()


def entries():
    ids = {x.key:x.uid for x in selected_routes()}
    photos = {x.filename for x in views()}
    table = json.loads(BOOK.read_text(encoding='utf-8-sig'))
    seen = set()
    for key, items in table.items():
        for item in items:
            name = item['file']
            if not re.fullmatch(r'[A-Za-z0-9-]+\.mp4', name) or name in seen:
                raise ValueError(f'Bad or duplicate clip name {name}')
            if item['poster'] not in photos or not item['capture']:
                raise ValueError(f'Bad source for {name}')
            seen.add(name)
            yield key, ids[key], item


def check_stream(folder, item):
    path = folder/item['file']
    # Count decoded frames to catch a premature EOF or an interrupted write.
    meta = subprocess.run(['ffprobe','-v','error','-count_frames','-show_entries',
        'stream=codec_name,width,height,avg_frame_rate,nb_read_frames','-of','json',str(path)],
        check=True, capture_output=True, text=True)
    stream, = json.loads(meta.stdout)['streams']
    expected = ('h264',1920,1080,'60/1',str(item['frames']))
    if meta.stderr or tuple(stream[x] for x in
            ('codec_name','width','height','avg_frame_rate','nb_read_frames')) != expected:
        raise ValueError((path,stream,meta.stderr))
    return path


def check_flight(folder, key, item):
    path = (folder/item['file']).with_suffix('.json')
    frames = json.loads(path.read_text(encoding='utf-8-sig'))
    name = item['file']
    if len(frames)!=item['frames']:raise ValueError((name,len(frames)))
    if any(b[1]<=a[1] for a,b in zip(frames,frames[1:])):
        raise ValueError(f'Trajectory interrupted in {name}')
    if list(dict.fromkeys(f[0] for f in frames))!=item['route']:
        raise ValueError(f'Wrong branch in {name}')
    sample = [v[1] for v in frames[:-1:6]]+[frames[-1][1]]
    if any(abs(x-y)>.06 for x,y in zip(sample,item['metres'],strict=True)):
        raise ValueError(f'Gallery timing changed in {name}')
    if 'ice' in item:
        if item['lane']!=[f[4] for f in frames]:
            raise ValueError(f'Line changed in {name}')
        if item['ice']!=[[round(f[5]*100),abs(f[6])] for f in frames]:
            raise ValueError(f'Contact or sideslip changed in {name}')
    # Confirm that every frame is still on the same road in the current build.
    h, _ = road(ROOT/'Game/assets/roads',key)
    for j,d,*_ in frames:
        part = h['links'][j]
        if not part['begin']-.05<=d<=part['end']+.05:
            raise ValueError((name,j,d))
    return len(frames)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    run = parser.add_mutually_exclusive_group(required=True)
    run.add_argument('--args',action='store_true',help='Arguments for drive_reel.gd')
    run.add_argument('--check',action='store_true',help='Verify the published video streams')
    run.add_argument('--audit',type=Path,help='Verify only distance and road telemetry')
    run.add_argument('--gather',type=Path,help='Check the rendered takes, then publish beside the stills')
    parser.add_argument('keys',nargs='*')
    opts = parser.parse_args()
    chosen = set(opts.keys)
    shots = [(k,i,x) for k,i,x in entries() if not chosen or k in chosen]
    missing = chosen-{k for k,i,x in shots}
    if missing:parser.error('No recordings for '+str(missing))
    if opts.args:
        for _, uid, item in shots:
            car,code,begin,end,*boost = item['capture']
            print(','.join(map(str,[uid,car,code,begin,end,Path(item['file']).stem,*boost])))
        return
    total=0
    transfer=[]
    for key,_,item in shots:
        if opts.gather or opts.audit:
            check_flight(opts.gather or opts.audit,key,item)
        if opts.gather or opts.check:
            path=check_stream(opts.gather or FOLDER,item)
            if opts.gather:transfer.append((path,FOLDER/path.name))
        total+=item['frames']
    for src,dst in transfer:
        # Keep the last working video available until the new one is complete.
        staging = dst.with_suffix('.mp4.partial')
        shutil.copyfile(src,staging)
        if digest(staging)!=digest(src):raise IOError(staging)
        staging.replace(dst)
    print(len(shots),'clips,',total,'frames, all checks passed')


if __name__=='__main__':main()