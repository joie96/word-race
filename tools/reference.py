"""Inspect Challenge material placement offline. No game assets are exported."""
from pathlib import Path
from struct import unpack_from
from collections import defaultdict
import json
import math
import io
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
app = root / 'Original/Extracted/app'


def asset(name):
    index = (app / 'harchive.bah').read_bytes()
    catalog = index.lower()
    start = catalog.index(b'clng.aid\0')
    end = catalog.index(b'hightex\0', start)
    if name.endswith('.bog'):
        start, end = end, catalog.index(b'lowtex\0', end)
    with (app / 'harchive.bad').open('rb') as stream:
        while True:
            pos = catalog.find(name.lower().encode() + b'\0', start, end)
            if pos < 0:
                raise KeyError(name)
            start = pos + 1
            offset, packed, size = unpack_from('<III', index, pos - 16)
            if not 0 < size <= 4000000 or not 8 <= packed <= 4000008:
                continue
            stream.seek(offset)
            block = stream.read(packed)
            if len(block) == packed and unpack_from('<II', block) in ((1, size), (0, size)):
                break
    if not block[0]:
        return block[8:8 + size]
    result = bytearray()
    cursor = 8
    while len(result) < size:
        flags = block[cursor]
        cursor += 1
        for bit in range(8):
            if len(result) >= size:
                break
            if flags & (1 << bit):
                result.append(block[cursor])
                cursor += 1
            else:
                low, high = block[cursor:cursor + 2]
                cursor += 2
                back = (len(result) + 4078 - low - ((high & 240) << 4)) % 4096 or 4096
                for _ in range((high & 15) + 3):
                    result.append(result[-back] if back <= len(result) else 0)
    return result


def survey():
    route = json.loads((root / 'Art/Tracks/route.json').read_text())
    row = asset('clng.row')
    output = root / 'Build/Previews'
    output.mkdir(exist_ok=True, parents=True)
    for slot in range(43):
        name = row[56 + slot * 140:88 + slot * 140].split(b'\0')[0].decode()
        try:
            texture = asset(name + '.bog')
        except KeyError:
            print('Not in Challenge hightex:', name)
            continue
        with Image.open(io.BytesIO(texture[56:])) as source:
            print(f'{slot} {name} {source.width}x{source.height}')
    plan = Image.new('RGB', (1100, 1300), '#101826')
    draw = ImageDraw.Draw(plan)
    palette = {16:'#3183ff',24:'#506394',32:'#a1acba',29:'#535e71',30:'#92663b',33:'#ffffff',26:'#00dafa',21:'#ff3fa1',22:'#ff3fa1',5:'#e7cf17'}
    cursor = 11376
    groups = defaultdict(list)
    roofs = defaultdict(set)
    patches = defaultdict(int)
    while cursor + 48 <= len(row):
        slot, triangles, vertices, sentinel = unpack_from('<I8xII8x16s', row, cursor + 4)
        count = unpack_from('<I', row, cursor + 28)[0]
        if (slot < 43 and row[cursor] & 1 and not triangles and not vertices
                and 0 < count < 256 and sentinel == b'\xff' * 16 and cursor + 48 + count * 604 <= len(row)):
            cursor += 48
            for _ in range(count):
                values = unpack_from('<48f', row, cursor + 12)
                points = list(zip(values[:16], values[16:32], values[32:]))
                if slot in palette:
                    boundary = [0, 1, 2, 3, 7, 11, 15, 14, 13, 12, 8, 4]
                    draw.polygon([(900 - points[idx][0], 410 + points[idx][2]) for idx in boundary], fill=palette[slot])
                patches[slot] += 1
                cursor += 604
            continue
        start = cursor + 48 + triangles * 12
        end = start + vertices * 52
        if slot > 42 or not triangles or not vertices or end > len(row) or sentinel != b'\xff' * 16:
            cursor += 4
            continue
        if max(unpack_from(f'<{triangles * 3}I', row, cursor + 48)) >= vertices:
            cursor += 4
            continue
        coords = [unpack_from('<fff', row, offset) for offset in range(start, end, 52)]
        if slot in palette:
            indices = unpack_from(f'<{triangles * 3}I', row, cursor + 48)
            projected = [(900 - point[0], 410 + point[2]) for point in coords]
            for offset in range(0, len(indices), 3):
                draw.polygon([projected[idx] for idx in indices[offset:offset + 3]], fill=palette[slot])
        bounds = [(min(values), max(values)) for values in zip(*coords)]
        center = [-sum(bounds[0]) / 2, -sum(bounds[2]) / 2]
        nearest = min(range(len(route)), key=lambda idx: math.dist(route[idx][1:3], center))
        groups[slot].append((nearest, round(bounds[1][1] - route[nearest][3]), round(max(b-a for a,b in bounds))))
        if slot in (29, 30, 32, 34):
            for offset in range(cursor + 48, start, 12):
                face = [coords[idx] for idx in unpack_from('<III', row, offset)]
                if max(point[1] for point in face) - min(point[1] for point in face) > 5:
                    continue
                for sample_idx in range(0, len(route), 3):
                    sample = route[sample_idx]
                    if not 5 < face[0][1] - sample[3] < 27:
                        continue
                    sides = [(second[0]-first[0]) * (-sample[2]-first[2]) - (second[2]-first[2]) * (-sample[1]-first[0]) for first, second in zip(face, face[1:] + face[:1])]
                    if max(sides) < 0 or min(sides) > 0:
                        roofs[slot].add(sample_idx * 2)
        cursor = end
    print('Patches by slot:', dict(patches))
    print('Overheads in metres:', dict(roofs))
    draw.line([(900 + sample[1], 410 - sample[2]) for sample in route], '#ffda42', 2)
    for index, (name, color) in enumerate([('Remake', '#ffda42'), ('track_blue', '#3183ff'), ('alpha_arrow', '#506394'), ('Beton', '#a1acba'), ('Licht', '#ff3fa1')]):
        draw.text((15, 10 + 18 * index), name, fill=color)
    plan.save(output / 'layout.png')
    for slot in sorted(groups):
        key = row[56 + slot * 140:88 + slot * 140].split(b'\0')[0].decode()
        print(key, sorted({idx // 50 for idx, height, span in groups[slot]}), sorted(groups[slot])[:6] if slot in (4, 16, 32, 33, 35, 38, 40) else '')


if __name__ == '__main__':
    survey()
