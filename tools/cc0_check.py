"""Check the artist's CC0 manifests and all local inputs, without network I/O."""
from collections import defaultdict
from csv import DictReader
from hashlib import sha256
from pathlib import Path
import struct
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / 'Art/Environment'
SHEETS = ('models', 'surfaces', 'leaves', 'specimens', 'reef', 'lava', 'ice', 'plates', 'architecture', 'moss', 'seabed', 'encounters', 'wetland')
CHANNELS = {'surfaces': {'albedo', 'normal', 'arm'}, 'specimens': {'0', '1', '2'},
            'seabed': {'model', 'pigment', 'relief_map', 'gloss'}}


def check(condition, message):
    if not condition:
        raise ValueError(message)


def verify_entry(row):
    name = row['file']
    path = (ROOT / name).resolve(strict=True)
    check(path.is_relative_to(ROOT / 'Game/assets') or path.is_relative_to(ASSETS), name)
    check(row['artist'] and row['license'] == 'CC0-1.0', 'Missing CC0 entry for ' + name)
    for link in ('source', 'url'):
        if link in row:
            url = urlparse(row[link])
            check(url.scheme == 'https' and url.netloc, 'Invalid source link for ' + name)
    if 'bytes' in row:
        check(path.stat().st_size == int(row['bytes']), 'Size changed for ' + name)
    digest = sha256()
    with path.open('rb') as stream:
        if path.suffix == '.glb':
            magic, version, size = struct.unpack('<4sII', stream.read(12))
            check((magic, version, size) == (b'glTF', 2, int(row['bytes'])), 'Invalid GLB ' + name)
            stream.seek(0)
        for block in iter(lambda: stream.read(1048576), b''):
            digest.update(block)
    check(digest.hexdigest() == row['sha256'], 'Unexpected contents in ' + name)
    return path


def verify():
    sources = set()
    for sheet in SHEETS:
        assets = defaultdict(dict)
        count = 0
        with (ASSETS / (sheet + '.csv')).open(encoding='utf-8-sig', newline='') as stream:
            for row in DictReader(stream):
                path = verify_entry(row)
                check(path not in sources, 'Duplicate file ' + str(path))
                sources.add(path)
                asset = row.get('asset') or row['material']
                channel = row.get('lod', row.get('channel', row['file']))
                check(channel not in assets[asset], 'Duplicate channel ' + channel + ' on ' + asset)
                assets[asset][channel] = row
                count += 1
        check(count > 0, 'Empty ' + sheet)
        for asset, files in assets.items():
            if sheet in CHANNELS:
                check(set(files) == CHANNELS[sheet], 'Missing channel on ' + asset)
            if sheet == 'specimens':
                levels = [int(files[str(i)]['triangles']) for i in range(3)]
                check(levels[0] > levels[1] > levels[2] > 0, 'Unexpected LOD order on ' + asset)
        print(f'{sheet}: {len(assets)} assets, {count} local inputs')
    for folder in ('Models', 'Specimens', 'Leaves', 'Watermeadow'):
        for path in (ASSETS / folder).rglob('*'):
            if path.suffix.lower() in {'.gltf', '.glb', '.bin', '.ktx2', '.jpg', '.png'}:
                check(path in sources, 'Unlisted source ' + str(path))
    print(f'{len(sources)} checksums verified.')


if __name__ == '__main__':
    verify()
