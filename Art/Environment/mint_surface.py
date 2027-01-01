"""Read the documented CC0 sources in encounters.csv. These static
models use a single material on the surface that will be animated.
"""
import csv
import hashlib
import json
from pathlib import Path
import numpy as np
from tyrant import DEST

SOURCE = Path(__file__).parent


def surface(key, asset, terrain=False):
    with (SOURCE/'encounters.csv').open(encoding='utf-8-sig', newline='') as fp:
        record = next(row for row in csv.DictReader(fp) if row['asset']==key)
    raw = (SOURCE/'Models'/(key+'.glb')).read_bytes()
    assert hashlib.sha256(raw).hexdigest()==record['sha256']
    size = int.from_bytes(raw[12:16], 'little')
    info = json.loads(raw[20:20+size])
    expected=2 if terrain else 1
    assert len(info['meshes'])==len(info['nodes'])==expected
    if terrain:assert info['nodes'][0]['name']=='Terrain'
    primitive = info['meshes'][0]['primitives'][0]

    def channel(index):
        a = info['accessors'][index]
        view = info['bufferViews'][a['bufferView']]
        n = dict(VEC2=2,VEC3=3,SCALAR=1)[a['type']]
        dtype = np.dtype({5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']])
        offset = 28+size+view.get('byteOffset',0)+a.get('byteOffset',0)
        stride = view.get('byteStride',n*dtype.itemsize)
        return np.ndarray((a['count'],n),dtype=dtype,buffer=raw,offset=offset,strides=(stride,dtype.itemsize)).copy()

    for image in info['images'][:1 if terrain else 3]:
        v = info['bufferViews'][image['bufferView']]
        a = 28+size+v['byteOffset']
        prefix = 'flows' if terrain else {'diffuse':'scales','orm':'material','normal':'normal'}[image['name']]
        out = DEST/(asset+'-'+prefix+'.jpg')
        assert image['mimeType']=='image/jpeg' and raw[a:a+2]==b'\xff\xd8'
        out.write_bytes(raw[a:a+v['byteLength']])
        template = DEST/('tyrant-'+('scales' if terrain else prefix)+'.jpg.import')
        target = out.with_suffix('.jpg.import')
        if not target.exists():
            params = template.read_text().split('[params]')[1]
            target.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+params,encoding='utf-8')
    attr=primitive['attributes']
    v,n,uv = [channel(attr[name]) for name in ('POSITION','NORMAL','TEXCOORD_0')]
    triangles=channel(primitive['indices']).reshape(-1,3)
    return v,n,uv,triangles
