"""Verify the high preset visibility survey made by Art/Environment/survey.gd.

Only the original, unedited game route files and the four GPU logs are needed.
Each material of a multi-part tree can have its own ID. Sum visible samples by
family, never count IDs as trees. The test keeps geometry, cut-outs and depth
testing, but disables fog and postprocessing to preserve the two ID buffers.
"""
import argparse
import csv
import json
import math
import re
import struct
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path

GAME = Path(__file__).resolve().parents[1] / 'Game'
KEYS = json.loads(re.search(r'^const KEYS := (\[.*\])$',
                 (GAME / 'race/course.gd').read_text(encoding='utf-8'), re.M)[1])
SAMPLES = (3840 // 5) * (2160 // 5)
STEP = 7
# Mixed scenery, trunk/roots and stone basins are outside the plant metric.
STRUCTURES = set('Lotus Marina Strangler LoopRoot ForkRoot WingRoot GrowBed Buttress Loam'.split())
REEF = set('Reef ChimneySponge FanCoral'.split())


def require(condition, message):
    if not condition:
        raise ValueError(message)


def route(index):
    with (GAME / 'assets/roads' / (KEYS[index] + '.road')).open('rb') as f:
        signature, size = struct.unpack('<4sI', f.read(8))
        require(signature == b'WRG2', 'Unknown road format')
        return json.loads(f.read(size))


@dataclass
class Station:
    index: int
    link: int
    number: int
    offset: float
    progress: float
    primary: bool
    air: bool
    tags: Counter = field(default_factory=Counter)

    @property
    def plants(self):
        return sum(n for kind, n in self.tags.items() if kind not in STRUCTURES | REEF)

    @property
    def coral(self):
        return sum(n for kind, n in self.tags.items() if kind in REEF)

    @property
    def visible(self):
        return self.plants + self.coral


def read_log(path):
    active = None
    ids, stations, result = {}, [], {}
    link = -1
    count = seq = 0
    start = end = False
    for line_no, line in enumerate(path.read_text(encoding='utf-8-sig').splitlines(), 1):
        where = f'{path.name}:{line_no}'
        if not line:
            continue
        if line.startswith(('ERROR:', 'WARNING:', 'SCRIPT ERROR:', 'SHADER ERROR:')):
            raise ValueError(f'{where} {line}')
        name = line.partition(' ')[0]
        if name == 'SURVEY':
            require(not start and line == f'SURVEY (3840, 2160) stride 5 spacing {STEP}.0', where)
            start = True
        if name not in {'SEED', 'BEDS', 'LINK', 'PATCH', 'RELEASED', 'COMPLETE'}:
            continue
        require(start and not end, where)
        if name == 'COMPLETE':
            expected = (len(result), sum(len(route(i)['links']) for i in result),
                        sum(map(len, result.values())))
            require(active is None and not ids and result and
                    line == 'COMPLETE %d tracks %d links %d positions' % expected, where)
            end = True
            continue
        data = line.split(' ', 8)
        index = int(data[1])
        require(0 <= index < len(KEYS), where)
        if name == 'SEED':
            require(active is None and int(data[2]) == len(ids) and len(ids) < 10648, where)
            require(all(math.isfinite(float(x)) for x in data[4:7]), where)
            ids[int(data[2])] = (index, data[3])
            continue
        if name == 'BEDS':
            require(active is None and index not in result and int(data[2]) > 0, where)
            require(int(data[4]) == len(ids) and all(t == index for t, _ in ids.values()), where)
            active, link, count, seq = index, -1, 0, 0
            graph = route(index)
            stations = []
            continue
        require(index == active, where)
        if name == 'LINK':
            require(seq == count and int(data[2]) == link + 1, where)
            link += 1
            r = graph['links'][link]
            primary = link in graph['path']
            require(int(data[3]) == int(primary) and abs(float(data[4])-r['length']) < 1e-4, where)
            count = max(1, math.ceil(r['length'] / STEP))
            require(count == int(data[5]), where)
            seq = 0
        elif name == 'RELEASED':
            require(link + 1 == len(graph['links']) and seq == count, where)
            result[index] = stations
            active, ids = None, {}
        elif name == 'PATCH':
            require(0 <= seq < count and int(data[2]) == link and seq == int(data[3]), where)
            offset, progress = map(float, data[4:6])
            f = (seq + .5) / count
            require(abs(offset - f * r['length']) < 1e-4, where)
            require(abs(progress - r['begin'] - f * (r['end']-r['begin'])) < 1e-4, where)
            row = Station(index, link, seq, offset, progress, primary, bool(r['air']))
            last = -1
            for key, n, x, y in json.loads(data[8]):
                require(last < key < len(ids) and type(n) is int and n >= 3, where)
                require(0 <= x < 3840 and 0 <= y < 2160, where)
                row.tags[ids[key][1]] += n
                last = key
            require(sum(row.tags.values()) == int(data[6]) <= int(data[7]) == SAMPLES, where)
            seq += 1
            stations.append(row)
    require(end, f'{path} incomplete')
    return result


def survey(paths, complete=True):
    result = {}
    for path in paths:
        group = read_log(Path(path))
        require(not result.keys() & group.keys(), f'Duplicate track in {path}')
        result.update(group)
    if complete:
        require(set(result) == set(range(len(KEYS))), 'At least one course missing')
    return dict(sorted(result.items()))


def summary(data):
    counts = Counter()
    for i, rows in data.items():
        d = route(i)
        peak = max(rows, key=lambda row: row.visible)
        n = len(d['links'])
        main = len(d['path'])
        points = len(rows)
        hits = sum(row.visible > 0 for row in rows)
        counts.update(links=n, main=main, positions=points, visible=hits,
                      secondary=sum(not row.primary for row in rows),
                      air=sum(row.air for row in rows))
        print(f'{KEYS[i]:4} {main:2}+{n-main:2} links, '
              f'{hits:4}/{points:4} positions with plants or reef, '
              f'peak {100*peak.visible/SAMPLES:5.2f}% on {peak.link} at {peak.progress:.1f} m')
    print(f'{len(data)} tracks', dict(counts))
    return counts


def export(path, data):
    with path.open('w', encoding='utf-8', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(['course', 'link', 'primary', 'air', 'station_m', 'progress_m',
                         'plant_samples', 'reef_samples', 'total_samples', 'by_tag'])
        for i, rows in data.items():
            for r in rows:
                tags = ' '.join(f'{k}={n}' for k, n in r.tags.most_common() if k not in STRUCTURES)
                writer.writerow([KEYS[i], r.link, int(r.primary), int(r.air), round(r.offset, 4),
                                 round(r.progress, 4), r.plants, r.coral, SAMPLES, tags])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('logs', nargs='+', type=Path)
    parser.add_argument('--partial', action='store_true', help='allow missing courses in a trial run')
    parser.add_argument('--csv', type=Path)
    args = parser.parse_args()
    measured = survey(args.logs, complete=not args.partial)
    summary(measured)
    if args.csv:
        export(args.csv, measured)
