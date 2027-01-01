"""Publish the offline inspection map from validated game logs.

Example in Art/README.md. Supply --gallery when the individual race shots
are present. No screenshots, thumbnails or service URLs are embedded.
"""
import argparse
import json
import math
import re
import struct
from pathlib import Path
from vegetation_check import GAME, KEYS, SAMPLES, STRUCTURES, export, require, route, survey

LABELS = {
    'Acacia': 'Acacias', 'Agave': 'Agave leaves', 'NileAgave': 'Agave flowers',
    'AlpineFir': 'Alpine firs', 'Banana': 'Banana plants', 'BracketFungus': 'Bracket fungi',
    'Bromeliad': 'Bromeliads', 'Calathea': 'Calatheas', 'Canopy': 'Leaf canopies',
    'CapeBudA': 'Flower buds', 'CapeGoldA': 'Golden flowers', 'ChimneySponge': 'Tube sponges',
    'CloudShrub': 'Mountain shrubs', 'CometLily': 'Comet lilies', 'CurledFernA': 'Curled ferns',
    'FanCoral': 'Fan corals', 'Ferns': 'Fern fronds', 'FigGarden': 'Fig trees',
    'Fir': 'Firs', 'FlameGinger': 'Torch ginger', 'FlameLily': 'Flame lilies',
    'HighAlbizia': 'Tall silk trees', 'HighKapok': 'Tall kapoks',
    'IslandBorder': 'Planted borders', 'IslandMaple': 'Island maples', 'Kapok': 'Kapoks',
    'LaceLeafA': 'Skeleton leaves', 'Liana': 'Vines', 'Orchid': 'Orchids',
    'OrchidSpray': 'Orchid sprays', 'Palm': 'Palms', 'PrayerPlantA': 'Prayer plants',
    'QuiverTreeA': 'Quiver trees A', 'QuiverTreeB': 'Quiver trees B',
    'RainTree': 'Rain trees', 'Raincrown': 'Jungle canopies', 'RedMaple': 'Red maples',
    'Reef': 'Reef coral', 'RockLily': 'Rock lilies', 'RoundLeafA': 'Round leaves',
    'ShellGinger': 'Shell ginger', 'SilverReeds': 'Silver reeds', 'Sisal': 'Sisal',
    'SolarLily': 'Sun lilies', 'SpearFernA': 'Spear ferns', 'SplitLeaf': 'Monstera leaves',
    'SpruceA': 'Spruces A', 'SpruceB': 'Spruces B', 'Starvine': 'Star vines',
    'StonePine': 'Stone pines', 'Tangles': 'Kelp', 'TreeFern': 'Tree ferns',
    'Trumpet': 'Trumpet flowers', 'WallFern': 'Wall ferns', 'Winterberry': 'Winterberries',
}


def geometry(index, edges):
    """Same oblique projection as the course picker, including altitude."""
    paths, vertices = [], []
    with (GAME / 'assets/roads' / (KEYS[index] + '.road')).open('rb') as f:
        signature, meta = struct.unpack('<4sI', f.read(8))
        require(signature == b'WRG2', 'Unknown road')
        f.seek(8 + meta)
        for link in edges:
            points = []
            for x, y, z, *_ in struct.iter_unpack('<15f', f.read(link['count'] * 60)):
                require(all(math.isfinite(a) for a in (x, y, z)), 'Non-finite point')
                points.append((x, z * .79 - y * .66))
            require(len(points) == link['count'] >= 2, 'Truncated geometry')
            vertices.extend(points)
            paths.append(points)
        require(not f.read(), 'Road not fully read')
    x, y = zip(*vertices)
    ox, oy = (min(x) + max(x)) / 2, (min(y) + max(y)) / 2
    scale = min(780 / (max(x) - min(x)), 418 / (max(y) - min(y)))
    return [[(420 + (a - ox) * scale, 236 + (b - oy) * scale) for a, b in path] for path in paths]


def point(points, t):
    fraction = min(1., max(0., t)) * (len(points) - 1)
    i = min(len(points) - 2, int(fraction))
    return [round(a + (b - a) * (fraction - i), 2) for a, b in zip(points[i], points[i + 1])]


def gallery(index, full, photos):
    """Use a numbered alternate link only if supplied in the frame name."""
    result = []
    for path in sorted(photos):
        match = re.fullmatch(r'check-(\d+)-(\d+)-(\d+(?:\.\d+)?)(?:@(\d+))?\.jpg', path.name)
        if not match or int(match[1]) != index:
            continue
        d = float(match[3]) % full['length']
        if match[4] is not None:
            e = int(match[4])
        else:
            e = next(n for n in full['path'] if full['links'][n]['begin'] <= d < full['links'][n]['end'])
        link = full['links'][e]
        require(link['begin'] - .11 <= d <= link['end'] + .11, str(path))
        result.append([e, d, path.name])
    return result


def pack(i, rows, pictures):
    full = route(i)
    edges = full['links']
    paths = geometry(i, edges)
    markers, routes = [], []
    for e, (edge, path) in enumerate(zip(edges, paths)):
        current = [r for r in rows if r.link == e]
        require(current, 'Missing a link')
        ends = [*point(path, 0), *point(path, 1)]
        routes.append([int(current[0].primary), int(current[0].air), *ends])
        for r in current:
            x, y = point(path, r.offset / edge['length'])
            tags = []
            for name, value in r.tags.most_common():
                if name not in STRUCTURES:
                    tags.extend([name, value])
            require(sum(tags[1::2]) == r.visible, 'Incomplete chart')
            markers.append([e, round(r.progress, 2), x, y, r.visible, *tags])
    images = gallery(i, full, pictures)
    require(not pictures or images, f'No photograph for {KEYS[i]}')
    require(len(markers) == len(rows), 'Missing positions')
    return dict(name=full['name'], key=KEYS[i], routes=routes, dots=markers,
                images=images, meters=round(sum(x['length'] for x in edges), 3),
                start=point(paths[full['first']], 0))


def publish(paths, destination, gallery_folder=None):
    data = survey(paths)
    images = []
    parent = destination.resolve().parent
    if gallery_folder:
        images = list(gallery_folder.glob('check-*.jpg'))
        require(images, 'Empty gallery')
    root = gallery_folder.resolve().relative_to(parent).as_posix() + '/' if images else ''
    result = [pack(i, rows, images) for i, rows in data.items()]
    labels = sorted({key for rows in data.values() for r in rows for key in r.tags if key not in STRUCTURES})
    info = dict(courses=result, samples=SAMPLES, labels={k: LABELS.get(k, k) for k in labels}, root=root)
    require(sum(len(r['images']) for r in result) == len(images), 'Unknown pictures in gallery')
    text = Path(__file__).with_suffix('.html').read_text(encoding='utf-8')
    content = json.dumps(info, separators=(',', ':'), ensure_ascii=False).replace('<', '\\u003c')
    require(text.count('__SURVEY_DATA__') == 1, 'Unexpected template')
    text = text.replace('__SURVEY_DATA__', content)
    parent.mkdir(exist_ok=True, parents=True)
    export(destination.with_suffix('.csv'), data)
    text = text.replace('__SURVEY_CSV__', destination.with_suffix('.csv').name)
    destination.write_text(text, encoding='utf-8', newline='\n')
    print(len(result), 'tracks,', sum(len(t['dots']) for t in result),
          'stations,', len(images), 'reference frames,', destination)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('logs', nargs='+', type=Path)
    p.add_argument('--gallery', type=Path)
    p.add_argument('--out', required=True, type=Path)
    a = p.parse_args()
    publish(a.logs, a.out, a.gallery)
