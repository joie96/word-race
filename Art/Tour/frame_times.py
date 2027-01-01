"""Check 4K High graphics logs against the current calendar.

A sector run renders equal numbers of frames on each track. A lap run instead
counts every frame from the start to the finish, including long frames.
Never average FPS arithmetically or pool different split-screen layouts.
"""
import argparse
from collections import defaultdict
from dataclasses import dataclass
import json
from pathlib import Path
import re
from statistics import harmonic_mean

from plan import CLASSIC, load, calendar


@dataclass(frozen=True)
class Result:
    course: int
    fps: float
    p95: float
    p99: float
    frames: int=0
    elapsed_ms: float=0
    late: int=0
    stalls: int=0


def check(condition,message):
    if not condition:raise ValueError(message)


def parse(text,active,complete=False):
    """Read an unmodified --timings log, rejecting partial or resized runs."""
    check(text.count('Benchmark complete')==1 and 'ERROR:' not in text,'Incomplete graphics run')
    check('Output verified (3840, 2160)' in text and 'Resolution (3840, 2160) quality 2 VSync mode 0' in text,
          'Expected 4K High, VSync off')
    settings=re.findall(r'^Options (.*)$',text,re.M)
    check(len(settings)==1 and set(json.loads(settings[0]).values())=={0},'Modified display options')
    views=re.findall(r'^Render extent \(\d+, \d+\) x 1\.0 MSAA 1 views ([1-4])$',text,re.M)
    check(views and len(views)==len(set(views)),'Expected unique full-resolution views and 2x MSAA')
    runs={int(n):{} for n in views}
    times={}
    sectors=defaultdict(dict)
    for line in text.splitlines():
        p=line.split()
        if not p or p[0] not in ('course','lap','stretch') or line.startswith('lap render '):continue
        i,n=int(p[1]),int(p[3])
        key=n,i
        check(n in runs and i in active,f'Unexpected view or inactive course {key}')
        if p[0]=='course':
            check(i not in runs[n],f'Duplicate result {key}')
            fps,median,a,b=(float(p[j]) for j in (4,7,10,13))
            check(0<fps<10000 and 0<median<=a<=b<100000,f'Invalid timings {key}')
            runs[n][i]=Result(i,fps,a,b)
        elif p[0]=='lap':
            check(key not in times,f'Duplicate lap {key}')
            times[key]=int(p[4]),float(p[7]),int(p[-4]),int(p[-1])
        else:
            metre=int(p[5])
            check(metre not in sectors[key] and int(p[7])>0 and float(p[10])>0,f'Invalid sector {key}')
            sectors[key][metre]=int(p[7]),float(p[10])
    check(set(sectors)==set(times),'Lap and sector lists differ')
    if times:
        check(set(times)=={(n,i) for n,rows in runs.items() for i in rows},'Missing lap data')
        for (n,i),(count,ms,late,stalls) in times.items():
            r=runs[n][i]
            samples=sectors[n,i].values()
            check(count==sum(f for f,t in samples) and abs(ms-sum(t for f,t in samples))<.1,
                  f'Sector sums do not match lap {n,i}')
            check(0<=stalls<=late<=count and abs(1000*count/ms-r.fps)<.11,f'Lap counters disagree {n,i}')
            runs[n][i]=Result(i,r.fps,r.p95,r.p99,count,ms,late,stalls)
    for n,rows in runs.items():
        check(rows and (not complete or set(rows)==set(active)),f'Incomplete calendar for {n} views')
    return runs


def mean_rate(rows):
    if not rows[0].frames:return harmonic_mean(r.fps for r in rows)
    return 1000*sum(r.frames for r in rows)/sum(r.elapsed_ms for r in rows)


def join_batches(parts,active,complete=False,*,sectors=False):
    """Combine non-overlapping batches of the same kind, device and settings."""
    groups={}
    previous=None
    for label,text in parts:
        runs=parse(text,active)
        settings=tuple(line for line in text.splitlines() if
            'Using Device #' in line or line.startswith(('Godot Engine','Output verified ',
                'Resolution ','Options ','Render extent ','Sun atlas ','Measured frames per track ')))
        if sectors:
            sizes=re.findall(r'^Measured frames per track (\d+)$',text,re.M)
            check(len(sizes)==1 and int(sizes[0]) in (180,360),f'{label} – missing sector sample count')
            total=sum(len(rows) for rows in runs.values())
            check(len(re.findall(r'^worst frame ',text,re.M))==total,f'{label} – missing timing records')
        check(any('Using Device #' in row for row in settings),f'{label} – missing device information')
        check(previous is None or settings==previous,f'{label} – different device, split or graphics settings')
        previous=settings
        for n,index in runs.items():
            rows=groups.setdefault(n,{})
            for i,result in index.items():
                if sectors:
                    check(result.frames==0,f'{label} – expected sector samples')
                else:
                    check(result.frames>0,f'{label} – expected --lap --timings')
                check(i not in rows,f'{label} – repeated result for track {i} and {n} views')
                rows[i]=result
    check(groups,'No measurements to combine')
    for n,rows in groups.items():
        check(not complete or set(rows)==set(active),f'Incomplete calendar for {n} views')
        groups[n]={i:rows[i] for i in active if i in rows}
    return groups


def join_laps(parts,active,complete=False):
    return join_batches(parts,active,complete)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logs',nargs='+',type=Path)
    parser.add_argument('--all',action='store_true',help='Require every scheduled track for each player count')
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--join',action='store_true',help='Combine full laps recorded in separate batches')
    mode.add_argument('--join-sectors',action='store_true',help='Combine equal-length sector tests from separate batches')
    parser.add_argument('--table',action='store_true',help='Print FPS and 95th / 99th percentile frame times for each track')
    args=parser.parse_args()
    routes=load()
    active=[i for group in calendar(routes) for i in group]
    names=CLASSIC+[r.name for r in routes]
    parts=[(path.name,path.read_text(encoding='utf-8-sig')) for path in args.logs]
    try:
        if args.join or args.join_sectors:
            reports=[('Zusammen',join_batches(parts,active,args.all,sectors=args.join_sectors))]
        else:
            reports=[(name,parse(text,active,args.all)) for name,text in parts]
    except (ValueError,IndexError) as error:
        parser.error(str(error))
    for label,runs in reports:
        for n,index in runs.items():
            rows=list(index.values())
            slow=min(rows,key=lambda r:r.fps)
            mode='Laps' if rows[0].frames else 'Sections'
            print(f'{label} · {n} players · {mode} · {len(rows)} tracks · {mean_rate(rows):.1f} FPS')
            print(f'  Niedrigster Mittelwert  {names[slow.course]}  {slow.fps:.1f} FPS')
            for title,new in [('Classic',False),('New tracks',True)]:
                subset=[r for r in rows if (r.course>=len(CLASSIC))==new]
                if subset:print(f'  {title}  {len(subset)}  {mean_rate(subset):.1f} FPS')
            if rows[0].frames:
                print(f'  {sum(r.frames for r in rows)} frames, {sum(r.late for r in rows)} over 16.67 ms, including {sum(r.stalls for r in rows)} over 33.33 ms')
            if args.table:
                print('  Track                    Ø FPS     p95/ms   p99/ms')
                for r in rows:print(f'  {names[r.course]:24} {r.fps:6.1f}    {r.p95:6.1f}   {r.p99:6.1f}')


if __name__=='__main__':main()
