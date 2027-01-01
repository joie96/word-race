"""Bake the fir's 16,994 individual needles into three more distant meshes.

The close-up comes directly from the source model. The first step keeps
every needle as a short ribbon. At distance each real twig gets two fixed,
bent ribbons with coverage baked from its own needles. Far away we use
straight chords of the same twig. Nothing turns to face a camera.
"""
from collections import defaultdict
import struct
import zlib
import numpy as np
from mathutils.kdtree import KDTree


def components(points, faces):
    parent = list(range(len(points)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    for a,b,c in faces:
        parent[find(a)] = parent[find(b)] = find(c)
    groups=defaultdict(list)
    for i in range(len(points)):
        groups[find(i)].append(i)
    needles = np.asarray([v for v in groups.values() if len(v)==10])
    branches = [np.asarray(v) for v in groups.values() if len(v)!=10]
    assert len(needles)==16994 and len(branches)==151
    return needles,branches


def coarse(points, normals, uv, faces, needles):
    # The original segmented strips taper quickly near both ends. Retain
    # a fitted width and use the exact texture and direction of each leaf.
    subset = np.ones(len(points),bool)
    subset[needles] = False
    indices = np.flatnonzero(subset)
    map_to = np.cumsum(subset) - 1
    trunk = map_to[faces[subset[faces[:,0]]]]
    # Sort pairs from the base to the tip, then choose a representative
    # direction for the normal and width. Avoid cracks at the cut ends.
    order = np.argsort(uv[needles,1],axis=1)
    pairs = np.take_along_axis(needles,order,axis=1).reshape(-1,5,2)
    flip = uv[pairs[:,:,0],0] < uv[pairs[:,:,1],0]
    pairs[flip]=pairs[flip,::-1]
    stems = points[pairs]
    lateral = (stems[:,1:4,1]-stems[:,1:4,0]).mean(axis=1)
    lower = stems[:,0].mean(axis=1)
    upper = stems[:,4].mean(axis=1)
    p = np.stack((lower-lateral*.52,lower+lateral*.52,upper-lateral*.318,upper+lateral*.318),axis=1)
    # Choose the widest part of the texture to avoid sampling the empty
    # strip beside the needle. The shorter geometry still follows the curve.
    a = uv[pairs[:,1]].copy()
    b = uv[pairs[:,3]].copy()
    v = np.concatenate((a,b),axis=1)
    n = normals[pairs[:,[1,3]]].reshape(-1,3)
    ix = np.arange(len(needles))[:,None,None]*4 + np.array([[0,1,3],[0,3,2]]) + len(indices)
    return (np.vstack((points[indices],p.reshape(-1,3))), np.vstack((normals[indices],n)),
            np.vstack((uv[indices],v.reshape(-1,2))), np.vstack((trunk,ix.reshape(-1,3))))


def bake(xy,faces,values,width,height):
    # Rasterise true projected geometry in batches. R is coverage, G and
    # B are premultiplied sun exposure and reflected light respectively.
    xy = xy[faces]
    low = np.maximum(0,np.floor(xy.min(axis=1)).astype(int))
    high = np.minimum([width,height],np.ceil(xy.max(axis=1)).astype(int))
    extent = (high-low).clip(min=0)
    count = extent[:,0]*extent[:,1]
    which = np.repeat(np.arange(len(count)),count)
    offset = np.arange(len(which))-np.repeat(np.cumsum(count)-count,count)
    x = low[which,0]+offset%extent[which,0]
    y = low[which,1]+offset//extent[which,0]
    q = np.stack((x,y),axis=1)+.5
    a,b,c=xy.transpose(1,0,2)

    def edge(p,r):
        return p[:,0]*r[:,1]-p[:,1]*r[:,0]

    det = edge(b-a,c-a)
    sign = np.sign(det[which])
    inside = (np.abs(det[which])>1.e-9)
    for v,w in [(a,b),(b,c),(c,a)]:
        inside &= edge((w-v)[which],q-v[which])*sign>=0
    layer = np.zeros((height,width,3),np.float32)
    np.maximum.at(layer,(y[inside],x[inside]),values[which[inside]])
    return layer.reshape(height//2,2,width//2,2,3).mean(axis=(1,3))


def png(path,image):
    # Deterministic RGB8 coverage data. No colour transform, no transparency.
    def chunk(key,payload):
        return struct.pack(">I",len(payload))+key+payload+struct.pack(">I",zlib.crc32(key+payload))
    h,w,_=image.shape
    data=b"".join(b"\0"+row.tobytes() for row in image)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">2I5B",w,h,8,2,0,0,0))
                      +chunk(b"IDAT",zlib.compress(data,9))+chunk(b"IEND",b""))


def branch_clusters(points,uv,needles,branches,faces):
    # Assign the base of each needle to the closest woody stem.
    index = KDTree(sum(len(b) for b in branches))
    group = np.zeros(len(points),np.int32)
    for i,branch in enumerate(branches):
        for v in points[branch]: index.insert(v,i)
        group[branch]=i
    index.balance()
    roots = needles[np.arange(len(needles)),np.argmin(uv[needles,1],axis=1)]
    group[needles] = np.asarray([index.find(p)[1] for p in points[roots]])[:,None]
    order = np.argsort(group[faces[:,0]])
    counts = np.bincount(group[faces[:,0]],minlength=len(branches))
    return np.split(faces[order],np.cumsum(counts)[:-1])


def unit(d):
    return d/max(np.linalg.norm(d),1.e-7)


def ribbons(points,normals,uv,faces,needles,branches,atlas):
    batch = branch_clusters(points,uv,needles,branches,faces)
    image=np.zeros((2048,2048,3),dtype=np.uint8)
    width,height=186,72
    levels=[([],[],[],[]) for j in range(2)]
    for i,(stem,tris) in enumerate(zip(branches,batch)):
        # Principal direction and a local frame independent of the camera.
        ends = points[stem]
        origin = ends.mean(axis=0)
        axis = np.linalg.eigh((ends-origin).T@(ends-origin))[1][:,-1]
        if axis[np.argmax(abs(axis))]<0:axis=-axis
        side = unit(np.cross(axis,[0.,1.,0.] if abs(axis[1])<.98 else [1.,0.,0.]))
        front = np.cross(side,axis)
        idx,inv = np.unique(tris.reshape(-1),return_inverse=True)
        local = inv.reshape(-1,3)
        v = points[idx]-origin
        x = v@axis
        length = max(np.ptp(x),.01)
        start = x.min()-.018
        end = x.max()+.018
        steps = min(7,max(2,int(length/.29+.5)))
        centres=np.linspace(start,end,steps+1)
        samples=(ends-origin)@axis
        curve = []
        for u in centres:
            weights = np.exp(-((samples-u)/max(.125,length*.192))**2)
            centre = np.average(ends-origin,axis=0,weights=weights)
            curve.append(centre+axis*(u-np.dot(centre,axis)))
        curve=np.asarray(curve)
        # Interpolate centreline for both planes. The same bent branch
        # can become a straight two-triangle ribbon in the distance.
        normal = normals[tris].mean(axis=1)
        bark = np.isin(tris[:,0],stem)
        color = np.stack((np.ones(len(tris)),(.5+.47*normal[:,1]).clip(0,1),
                          np.where(bark,.09,.63+.25*normal[:,0])),axis=1)
        origin_x = (x-start)/(end-start)
        for k,wide in enumerate((side,front)):
            line = curve@wide
            across = v@wide-np.interp(x,centres,line)
            lo,hi = across.min()-.014,across.max()+.014
            coords = np.stack((origin_x*(width-5)+2,(across-lo)/(hi-lo)*(height-5)+2),axis=1)
            tile = bake(coords*2.,local,color,2*width,2*height)
            px,py = (2*i+k)%11*width,(2*i+k)//11*height
            image[py:py+height,px:px+width] = (tile*255.+.5).clip(0,255).astype(np.uint8)
            for level,(p,n,t,f) in enumerate(levels):
                values=np.arange(steps+1) if level==0 else np.asarray([0,steps])
                for j,u in enumerate(values):
                    offset = len(p)
                    for sign,e in enumerate((lo,hi)):
                        p.append(origin+curve[u]+e*wide)
                        n.append(unit(.56*wide*(2*sign-1)+np.array([.0,.76,0.])+.33*axis))
                        # UV.x marks the separately baked region. The model
                        # atlas uses the original glTF texture convention.
                        t.append([3.+(px+2+u*(width-5)/steps)/2048.,
                                  1.-(py+2+sign*(height-5))/2048.])
                    if j: f.extend([[offset-2,offset-1,offset+1],[offset-2,offset+1,offset]])
    png(atlas,image)
    return [tuple(np.asarray(array) for array in lod) for lod in levels]


def bake_fir(points,normals,uv,faces,atlas):
    needles,branches=components(points,faces)
    match=coarse(points,normals,uv,faces,needles)
    medium,far=ribbons(points,normals,uv,faces,needles,branches,atlas)
    return match,medium,far
