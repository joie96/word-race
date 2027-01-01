"""Articulate the CC0 Grab3D tyrannosaurus for the three jungle jumps.

The original mesh, including its fine scales and UV seams, stays at LOD0.
The seam follows the lip. Each intersected triangle is bisected once, with
two coincident edges for the hinge, and closed with two separate palates.
UV2 holds jaw rotation weight and tissue type, also used in shadow passes.
"""
from pathlib import Path
import math, json, struct, hashlib
import numpy as np
from mesh_table import ASSETS,MeshTable

SOURCE=Path(__file__).parent/'Models/t-rex.glb'
DEST=ASSETS/'Specimens'
# z (along snout), y (up), obtained from the side silhouette of the CC0 mesh
LIP=np.asarray([(3.58,2.77),(3.86,3.91),(4.08,4.355),(4.33,4.36),(4.5,4.297),
                (4.72,4.208),(4.93,4.226),(5.07,4.185),(5.23,4.086),
                (5.36,3.96),(5.49,3.91),(5.67,3.901),(5.83,3.95),
                (5.95,4.02),(6.05,4.1)])
CENTRE=.044


def lip(z):
    return np.interp(z,*LIP.T,left=-4.)


def unit(v):
    return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1.e-9)


def source():
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()=='8447182d7e767b990eedf63c1f87a5ae52d9168cb5e6f69737d6c8aab1377651'
    g=MeshTable(SOURCE)
    with SOURCE.open('rb') as src:
        src.seek(12)
        n,_=struct.unpack('<I4s',src.read(8))
        doc=json.loads(src.read(n))
        assert doc['nodes'][0]['extras']['license']=='CC0-1.0'
        for i,name in enumerate(('scales','normal','material')):
            b=g.buffers[doc['images'][doc['textures'][i]['source']]['bufferView']]
            src.seek(g.start+b['byteOffset'])
            path=DEST/('tyrant-'+name+'.jpg')
            path.write_bytes(src.read(b['byteLength']))
            imp=path.with_suffix('.jpg.import')
            if not imp.exists():
                template=DEST/('agave-rosette-leaves-'+['pigment','relief_map','gloss'][i]+'.png.import')
                params=template.read_text().split('[params]')[1]
                imp.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+params,encoding='utf-8')
    v=g.buffers[g.arrays[0]['bufferView']]
    assert v['byteStride']==32
    data=np.fromfile(SOURCE,'<f4',count=g.arrays[0]['count']*8,offset=g.start+v['byteOffset']).reshape(-1,8)
    return data,g.table(3)


def split(data,triangles):
    signed=data[:,1]-lip(data[:,2])
    below=signed<0.
    # Avoid ambiguities at a vertex lying exactly on the cutting plane.
    signed=np.where(abs(signed)>1.e-7,signed,np.where(below,-1.e-7,1.e-7))
    outside=np.all(below[triangles]==below[triangles[:,0,None]],axis=1)
    original=np.c_[data,below.astype(np.float32),np.zeros(len(data),np.float32)]
    extra=[]
    faces=[]
    edges={}
    cut=[]

    def append(row):
        extra.append(row)
        return len(data)+len(extra)-1

    def sever(i,j):
        key=tuple(sorted((i,j)))
        if key not in edges:
            t=signed[i]/(signed[i]-signed[j])
            p=data[i]*(1.-t)+data[j]*t
            p[3:6]=unit(p[3:6])
            edges[key]=[append([*p,jaw,0.]) for jaw in (0.,1.)]
        return edges[key]

    for face in triangles[~outside].tolist():
        a,b,c=face
        if below[a]==below[b]:a,b,c=c,a,b
        elif below[a]==below[c]:a,b,c=b,c,a
        part=int(below[a])
        i,j=sever(a,b),sever(a,c)
        faces.extend(((a,i[part],j[part]),(i[1-part],b,c),(i[1-part],c,j[1-part])))
        cut.append((extra[i[0]-len(data)][:3],extra[j[0]-len(data)][:3]))
    # Match the cut edges exactly. A slightly recessed centreline gives
    # both the roof and the mandible their thickness when the jaw opens.
    for a,b in cut:
        if max(a[2],b[2])<4.065:continue  # no rotation behind the hinge
        for jaw in [0,1]:
            sign=1 if jaw else -1
            base=len(data)+len(extra)
            for x,y,z in [a,b]:
                depth=max(0.,min(1.,(z-3.85)/.55,(6.-z)/.33))
                for u in [0.,.3,1.]:
                    p=[x+(CENTRE-x)*u,y-sign*.065*depth*min(1.,u*2.),z]
                    normal=unit(np.array([(CENTRE-x)*.35,sign,.02]))
                    append([*p,*normal,abs(x-CENTRE)*(1.-u),z-4.,jaw,.25])
            for i in [base,base+1]:
                faces.extend(((i,i+3,i+4),(i,i+4,i+1)))
    print('Split',len(cut),'triangles')
    return np.vstack((original,extra)),np.vstack((triangles[outside],faces))


def anatomy(data,triangles):
    extra=[]
    faces=[]

    def surface(n,m,kind,fn):
        base=len(data)+len(extra)
        rows=[fn(i/(n-1),j/(m-1)) for i in range(n) for j in range(m)]
        p=np.array([row[0] for row in rows]).reshape(n,m,3)
        normal=unit(np.cross(np.gradient(p,axis=0),np.gradient(p,axis=1)))
        for i in range(n):
            for j in range(m):
                idx=i*m+j
                extra.append([*p[i,j],*normal[i,j],i/(n-1),j/(m-1),rows[idx][1],kind])
                if i and j:
                    v=base+idx
                    faces.extend(((v-m-1,v-1,v),(v-m-1,v,v-m)))
    # Close the cut along the original, sculpted rows of uneven tooth
    # sockets. A single tapered horseshoe follows the ridge of each jaw.
    # This leaves the bone-coloured tooth roots in tissue instead of
    # projecting end caps across little notches in the lip.
    ridge=np.array([(4.05,.514),(4.28,.553),(4.56,.566),(4.75,.584),(4.85,.558),
                    (4.95,.463),(5.05,.375),(5.15,.326),(5.27,.303),
                    (5.39,.309),(5.56,.302),(5.7,.286),(5.76,.263),(5.81,.23),
                    (5.86,.193),(5.91,.145),(5.95,.104),(5.975,.071),(5.99,.0)])
    for upper in (False,True):
        sign=-1. if upper else 1.
        def rim(a,b):
            z=4.05+1.94*math.sin(math.pi*a)
            w=np.interp(z,*ridge.T)
            # Round from the outer skin over the crest and end inside
            # the recessed palate. The two bands nest in the closed bite.
            side=1. if a<.5 else -1.
            u=np.interp(b,[0.,.16,.33,.60,1.],[.74,1.03,1.008,.77,.24])
            v=np.interp(b,[0.,.15,.32,.49,.69,1.],[-.103,-.041,-.008,.012,.008,-.096])
            seal=np.clip((z-4.1)/.4,0.,1.)
            y=lip(z)+sign*(v-.0028*math.sin(66.*z)*seal)
            return [CENTRE+side*w*u,y,z],float(not upper)
        surface(167,20,.594,rim)
    # A velvet tongue and two folds of cheek keep the palate closed.
    def tongue(a,b):
        z=4.17+1.57*a
        u=b*2.-1.
        bulge=math.sin(math.pi*a)**.62
        return [CENTRE+.224*u*bulge,lip(z)-.049+bulge*(.098-.077*u*u-.015*math.exp(-40*u*u)),z],1.
    surface(43,27,.51,tongue)
    for sign in [-1,1]:
        def cheek(a,b):
            z=4.+.55*a-.065*math.sin(math.pi*b)
            x=CENTRE+sign*(.234+.105*a-.047*math.sin(math.pi*b))
            return [x,lip(z)+(.5-b)*.19,z],b
        surface(17,14,.36,cheek)

        for jaw in [0,1]:
            for i in range(13):
                a=(i+.24*jaw)/13.
                z=4.655+1.23*a
                # Taper the tooth row to the rounded nose of the animal.
                gap=np.interp(z,[4.6,4.83,5.04,5.28,5.62,5.8,5.9],[.374,.407,.316,.257,.244,.203,.137])
                x=CENTRE+sign*(gap-.066*jaw-.024)
                radius=.042+.009*math.sin(1.38*i+.4)
                size=(.158+.044*math.sin(i*1.83)+.049*math.sin(math.pi*a))*(.80 if jaw else 1.1)
                def fang(t,b):
                    angle=b*math.tau
                    r=radius*(1.-t**1.45)**.73+.0006
                    return [x+math.sin(angle)*r-sign*t*.024,lip(z)+(1 if jaw else -1)*(size*t-.055),
                            z+math.cos(angle)*r-.049*t*t],jaw
                surface(9,13,.75,fang)
    return np.vstack((data,extra)),np.vstack((triangles,faces))

def export(rows,tris,asset='CanopyKing',node='Predator',tool='tyrant.py'):
    blocks=[]
    access=[]
    views=[]
    cursor=0

    def add(data,indices=False):
        nonlocal cursor
        size=1 if indices else data.shape[1]
        chunk=data.astype('<u4' if indices else '<f4').tobytes()
        slot=len(blocks)
        blocks.append(chunk)
        views.append(dict(buffer=0,byteLength=len(chunk),byteOffset=cursor,target=34963 if indices else 34962))
        cursor+=len(chunk)
        desc=dict(bufferView=slot,count=data.size//size,type='SCALAR' if indices else 'VEC%d'%size,componentType=5125 if indices else 5126)
        if slot==0:
            desc.update(min=data.min(0).tolist(),max=data.max(0).tolist())
        access.append(desc)
        return slot
    assert np.isfinite(rows).all() and tris.min()==0 and tris.max()==len(rows)-1
    bad=np.linalg.norm(rows[:,3:6],axis=1)<.01
    rows[bad,3:6]=[0.,1.,0.]
    layout=dict(POSITION=add(rows[:,:3]),NORMAL=add(rows[:,3:6]),TEXCOORD_0=add(rows[:,6:8]),TEXCOORD_1=add(rows[:,8:10]))
    model=dict(name=asset,primitives=[dict(attributes=layout,indices=add(tris))])
    scene=dict(asset=dict(version='2.0',generator='World Race • '+tool),scene=0,scenes=[dict(nodes=[0])],
               nodes=[dict(name=node,mesh=0)],meshes=[model],accessors=access,bufferViews=views,buffers=[dict(byteLength=cursor)])
    header=json.dumps(scene,separators=(',',':')).encode('utf-8')
    header+=b' '*(-len(header)%4)
    name=DEST/(asset+'.glb')
    with name.open('wb') as out:
        out.write(struct.pack('<4sIII4s',b'glTF',2,28+len(header)+cursor,len(header),b'JSON'))
        out.write(header)
        out.write(struct.pack('<I4s',cursor,b'BIN\0'))
        for chunk in blocks:out.write(chunk)
    print(name,len(rows),'vertices',len(tris),'triangles')


if __name__=='__main__':
    export(*anatomy(*split(*source())))
