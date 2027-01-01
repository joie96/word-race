"""Reproduce the atlas photos with drive_view.gd and keep the original 4K bytes."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
from typing import NamedTuple

from plan import HERE, ROOT, STYLES, selected_routes, load

GALLERY = 'Scenes-3.3.0'


class View(NamedTuple):
    key: str
    uid: int
    metres: int
    edge: int
    filename: str
    title: str
    mode: str
    car: int

    @property
    def mark(self):
        return f'{self.metres}@{self.edge}'

    def source(self):
        return f'uhd-check-{self.uid}-{self.car}-{self.mark}.jpg'


def views():
    ids = {key: i for i, key in enumerate(STYLES)}
    ids.update({r.key: r.uid for r in selected_routes()})
    seen = set()
    known = set(STYLES + [r.key for r in load()])
    for line in (HERE/'views.txt').read_text(encoding='utf-8-sig').splitlines():
        if not line or line.startswith('#'):
            continue
        key, distance, edge, mode, car, filename, title = line.split('|')
        if key not in known:
            raise ValueError(f'Unknown course {key}')
        if key not in ids:
            continue
        if not re.fullmatch(r'[A-Za-z0-9-]+\.jpg', filename) or filename.casefold() in seen:
            raise ValueError(filename)
        if mode not in ('solo', 'race') or not title:
            raise ValueError(line)
        seen.add(filename.casefold())
        yield View(key, ids[key], int(distance), int(edge), filename, title, mode, int(car))


def arguments(mode):
    groups = {}
    for item in views():
        if item.mode == mode:
            groups.setdefault((item.uid, item.car), []).append(item.mark)
    for (uid, car), marks in groups.items():
        print(f'{uid},{car},' + ','.join(marks))


def verify(folder, source):
    from PIL import Image
    digests = {}
    for item in views():
        path = source/item.source() if source else folder/item.filename
        with Image.open(path) as image:
            if image.format != 'JPEG' or image.size != (3840, 2160):
                raise ValueError(f'{path} is not a native 4K JPEG')
            image.load()
        digest = hashlib.sha256(path.read_bytes()).digest()
        if digest in digests:
            raise ValueError(f'Duplicate photograph of {digests[digest][1]} at {path}')
        digests[digest] = path, item.filename
    if source:
        folder.mkdir(parents=True, exist_ok=True)
        for digest, (path, filename) in digests.items():
            dest = folder/filename
            shutil.copyfile(path, dest)
            if hashlib.sha256(dest.read_bytes()).digest() != digest:
                raise IOError(dest)
    print(f'{len(digests)} distinct 3840 × 2160 photographs verified in {folder}')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--folder', type=Path, default=ROOT/'Build'/GALLERY)
    action = cli.add_mutually_exclusive_group(required=True)
    action.add_argument('--args', choices=('solo', 'race'))
    action.add_argument('--gather', type=Path, help='Read original images here, then copy to --folder')
    action.add_argument('--check', action='store_true', help='Check all existing photos in --folder')
    options = cli.parse_args()
    if options.args:
        arguments(options.args)
    else:
        verify(options.folder, options.gather)
