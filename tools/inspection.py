"""Read-only comparison with a locally supplied PC disc. Development use only."""
from pathlib import Path
from struct import unpack_from
import re, json, math
from xml.etree import ElementTree as ET
import numpy as np
from functools import lru_cache

root = Path(__file__).resolve().parents[1]
src = root / 'Original/Extracted/app'
directory = (src / 'harchive.bah').read_bytes()
index = directory.lower()

@lru_cache(maxsize=24)
def read(name, after=0):
    cursor = after
    with (src / 'harchive.bad').open('rb') as f:
        while True:
            pos = index.index(name.lower().encode()+b'\0', cursor)
            cursor = pos+1
            offset, n, size = unpack_from('<III',directory,pos-16)
            if not (8<=n<=40000000 and 0<size<=40000000): continue
            f.seek(offset)
            b = f.read(n)
            if len(b)==n and unpack_from('<II',b) in ((0,size),(1,size)): break
    if not b[0]: return b[8:8+size]
    data = bytearray()
    cursor = 8
    while len(data)<size:
        flag = b[cursor]
        cursor += 1
        for bit in range(8):
            if len(data)>=size: break
            if (flag>>bit)&1:
                data.append(b[cursor])
                cursor+=1
            else:
                x,y = b[cursor:cursor+2]
                cursor += 2
                d = (len(data)+4078-x-((y&240)<<4))%4096 or 4096
                for _ in range((y&15)+3): data.append(data[-d] if d<=len(data) else 0)
    return bytes(data[:size])
def xml(name,after=0):
    return ET.fromstring(read(name,after))
def names(pattern):
    return [s.decode() for s in re.findall(rb'[0-9._a-zA-Z()-]{3,}(?=\x00)',index) if re.search(pattern,s.decode(),re.I)]

KEYS = [t.get('internal_name') for t in list(xml('track_info.xml'))[:15]]
TITLES = ["Volt Vault","Nimbus Rise","Relay City","Cirrus Heights","Orbit Break","Mistfall Pass","Jade Caldera","Abyss Run","Sphinx Sands","Frostfall Rim","Magma Switch","Pyramid Dash","Sunken Grid","Polar Towers","Wildwood"]
def vec(a):
    return np.array([float(a.get(t)) for t in 'XYZ'])
def length(x):
    return np.linalg.norm(x,axis=-1)
def unit(x):
    x=np.array(x)
    return x/np.maximum(np.expand_dims(length(x),-1),1e-8)
class Survey:
    def __init__(self,k):
        self.k=k
        data=read(k+'.aid')
        self.size=unpack_from('<I',data,12)[0]
        self.meta=[data[16+i*120:48+i*120].split(b'\0')[0].decode('latin1').strip() for i in range(self.size)]
        raw=np.frombuffer(data,'<i',offset=16).reshape((-1,30))[:,8:]
        self.raw=v=raw.view('<f').astype(np.float64)
        self.p=v[:,:3]
        self.f=v[:,3:6]
        self.u=v[:,6:9]
        self.l=v[:,9:11]
        self.pr=[[int(k) for k in row if k>=0] for row in raw[:,12:16]]
        self.nx=[[int(k) for k in row if k>=0] for row in raw[:,16:20]]
        self.starts=np.array([vec(el) for el in xml(k+'_start_boxes.xml').iter('Pos')])
        self.origin=self.starts.mean(0)
        self.zero=int(length(self.p-self.origin).argmin())
        self.gaps=[[vec(el) for el in node.iter('Pos')] for node in xml(k+'_jump.xml')]
        self.boost=[vec(n) for n in xml(k+'_boost.xml').iter('Pos')]
    def walk(self,path=None,alt=0):
        ids=[self.zero] if path is None else list(path)
        while True:
            x=self.nx[ids[-1]][min(alt,len(self.nx[ids[-1]])-1)]
            if x in ids:
                return np.array(ids),ids.index(x)
            ids.append(x)
    def nearest(self,pos):
        return int(length(self.p-pos).argmin())


def landmarks(k):
    """Report extents by material for authoring scenery against the PC reference.
    Terrain chunks without triangle lists and dynamic objects are omitted.
    For inspection only. Never save a mesh, normals, indices or UVs.
    """
    from collections import defaultdict
    b=read(k+'.row')
    n=unpack_from('<I',b,16)[0]
    tags=[b[56+i*140:56+140*i+32].split(b'\0')[0].decode('latin1').lower() for i in range(n)]
    found=defaultdict(list)
    for m in re.finditer(rb'[\x00-\xff][\x04\x14\x24\x44\x84]\x00\x00.\x00\x00\x00',b,flags=re.S):
        off=m.start()
        if off+48>len(b): continue
        flags,t,sub,q,tri,nv,_,more=unpack_from('<8i',b,off)
        if not (0<=t<n and 1<=tri<10000 and 3<=nv<30000 and -1<=q<n and -1<=sub<n):continue
        pos=off+48+12*tri
        if pos+nv*52>len(b):continue
        a=np.frombuffer(b,dtype='<f',count=nv*13,offset=pos).reshape((-1,13))
        if not np.all(np.abs(a[:,:3])<10000) or not np.all(np.abs(a[:,3:6])<1.002):continue
        found[tags[t]].append(a[:,:3].copy())
    return {m:np.vstack(a)*[-1.,1.,1.] for m,a in found.items()}

def boxes(points,eps=32,atleast=3):
    """Coarse landmark clusters. Not an original mesh importer."""
    cells=np.floor(points/eps).astype(int)
    chunks={}
    for i,cell in enumerate(cells):chunks.setdefault(tuple(cell),[]).append(i)
    out=[]
    while chunks:
        q=next(iter(chunks))
        todo=[q]
        cluster=[]
        while todo:
            x,y,z=todo.pop()
            if (x,y,z) not in chunks:continue
            cluster.extend(chunks.pop((x,y,z)))
            todo.extend((x+a,y+b,z+c) for a in [-1,0,1] for b in [-1,0,1] for c in [-1,0,1] if (x+a,y+b,z+c) in chunks)
        if len(cluster)<atleast:continue
        p=points[cluster]
        out.append((len(cluster),.5*(p.min(0)+p.max(0)),np.ptp(p,axis=0)))
    return sorted(out,reverse=True,key=lambda row:row[0])
