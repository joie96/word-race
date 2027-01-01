"""Read numeric design references from the user's local PC game.
No meshes, textures, sounds or generated game data are written. Units are
metres relative to the original centre of gravity unless otherwise noted.
"""
from inspection import read,xml,unpack_from
import re,sys
import numpy as np

def models():
    for car in xml("car_info.xml"):
        data=car.attrib
        if "speed" in data: yield data["internal_name"],data

def field(raw,key,default=0.):
    pair=re.search(r"\b"+key+r"\s+([-\d\.]+)",raw,re.I)
    return float(pair[1]) if pair else float(default)

def bounds(key,part):
    try:
        data=read(key+'_'+part+'.rom')
        assert data[:3]==b'ROM'
        return np.array(unpack_from('<6f',data,48)).reshape(2,3)
    except ValueError:
        return np.zeros((2,3))

def marker(key):
    data=read(key+'.pts')
    anchors={}
    for i in range(20,len(data),80):
        k=data[i:i+32].split(b"\0")[0].decode('latin1')
        p=np.array(unpack_from('<3f',data,i+32))
        anchors.setdefault(k,[]).append(p)
    return anchors

def specs(key):
    raw=read(key+'.params').decode('latin1')
    raw=' '.join(s.split('//')[0] for s in raw.splitlines())
    data=[field(raw,j) for j in ('ENGINETORQUEMAX','CORNERINGFORCEMAX','BOOSTBYPLAYERTIME',
          'INAIRGRAVSCALEUP','INAIRGRAVSCALEDOWN','INAIRGRAVSCALEUPSHORT','INAIRGRAVSCALEDOWNSHORT')]
    dims=np.array(re.findall(r'WHEELOFFSET\s+([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)',raw,re.I),float)
    radius=np.array(re.findall(r'WHEELRADIUS\s+([\d.]+)',raw,re.I),float)
    rim=np.array(re.findall(r'WHEELWIDTH\s+([\d.]+)',raw,re.I),float)
    return data,dims,radius,rim

def elevations(key):
    """Measure roof, wing, bonnet and nose heights in the PC drawing.

    Only the coarse longitudinal stations are reported. Do not copy
    topology, positions, textures or other content into a model or export.
    """
    _,axles,radii,_=specs(key)
    origin=np.median(radii-axles[:,1])
    model=read(key+'_med.rom')
    if not model.startswith(b'ROM 1.27'):raise ValueError(key)
    nodes,_,markers=unpack_from('<3I',model,12)
    off=72+140*nodes+44*markers
    header=unpack_from('<13i',model,off)
    if header[0]!=64:raise ValueError(key)
    start=off+52+12*header[5]
    points=np.frombuffer(model,offset=start,dtype='<f4',count=header[8]*14).reshape(-1,14)
    height=points[:,1]+origin
    along=points[:,2]
    if abs(max(height)-bounds(key,'med')[1,1]-origin)>.31:raise ValueError(key)
    result=[]
    for z in np.arange(-2.25,2.51,.25):
        slice_y=height[abs(along-z)<=.158]
        result.append(round(max(slice_y),2) if len(slice_y) else 0.)
    return result

def design(key,mode):
    if mode=='elevations':return elevations(key)
    d,b,r,w=specs(key)
    shape=bounds(key,"med")
    flat=shape[1]-shape[0]
    origin=np.median(r-b[:,1])
    if mode=='silhouette':
        return list(flat)+[origin+shape[1,1],shape[1,2],-shape[0,2]]
    if mode=='rolling':
        return list(np.abs(b[::2,2]))+list(np.abs(b[::2,0]))+list(r[::2])+list(w[::2])
    if mode=='lights':
        bright=marker(key)
        if 'lefttaillight' not in bright:return []
        l=bright['lefttaillight'][0]
        u=bounds(key,"brakelights_high")
        return [abs(l[0]),l[1]+origin,-l[2],u[1,0],u[1,1]-u[0,1]]
    if mode=='stunt':
        plasma=bounds(key,"plasmaring")
        nose=bounds(key,"nosecone")
        a=bounds(key,"combo1_ring1")
        return [(plasma[1,0]-plasma[0,0])*.5,(plasma[1,1]-plasma[0,1])*.5,plasma[:,1].mean()+origin,
                plasma[0,2]-shape[1,2],nose[1,2]-nose[0,2],nose[1,0],a[1,0]]
    return d

if __name__=="__main__":
    for key,car in models():
        mode=sys.argv[1] if len(sys.argv)>1 else 'driving'
        if len(sys.argv)>2 and key not in sys.argv[2:]:continue
        print(key," ".join(str(round(float(x),3)) for x in design(key,mode)))
