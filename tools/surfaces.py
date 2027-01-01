"""Development survey of surface types along the hand-authored racing graph.

Only material *locations* are used here, against the supplied PC installation.
Do not export control grids, colours, triangles, UVs, textures or other artwork.
Output gives approximate intervals in our own local track metres for review.
"""
from inspection import *
from collections import defaultdict, Counter
import sys
sys.path.insert(0,str(root/'Art'))
from roads import Graph

def patches(k):
    b=read(k+'.row')
    n=unpack_from('<I',b,16)[0]
    tags=[b[56+i*140:56+140*i+32].split(b'\0')[0].decode('latin1').lower() for i in range(n)]
    for m in re.finditer(rb'[\x01\x03\x05\x07\x09\x0b\x0d\x0f].[\x00-\x0f]\x00.\x00\x00\x00',b,flags=re.S):
        off=m.start()
        if off+48>len(b): continue
        flags,t,sub,q,tri,nv,_,more=unpack_from('<8i',b,off)
        if not (flags>=0 and 0<=t<n and 1<=more<=2200 and 0<=tri<10000 and 0<=nv<30000 and -1<=q<n and -1<=sub<n):continue
        pos=off+60+12*tri+52*nv
        if pos+(more-1)*604+192>len(b):continue
        xyz=np.ndarray((more,3,16),dtype='<f',buffer=b,offset=pos,strides=(604,64,4))
        for x in xyz:
            if np.isfinite(x).all() and np.max(np.abs(x))<5000 and np.ptp(x,axis=1).max()<600:
                yield tags[t], x.T.astype(float)*[-1.,1.,1.]

def census(k):
    counts=Counter()
    for name,p in patches(k):counts[name]+=1
    print(k,' '.join(m+':'+str(a) for m,a in counts.most_common(100) if 'trackside' not in m and (a>37 or re.search('alpha|track|glass|road|raster|perspex',m))),flush=True)

def map_materials(k):
    g=Graph(k)
    links=[e for e in g.links if not e.air]
    p=np.vstack([e.xyz for e in links])
    f=np.vstack([e.forward for e in links]);u=np.vstack([e.up for e in links])
    a=np.cross(f,u)
    tags=np.full(len(p),'-',dtype=object)
    best=np.full(len(p),1e3)
    for name,q in patches(k):
        a0,a1,b0,b1=q[[0,3,12,15]]
        short=length(a1-a0);long=length(b0-a0)
        if max(short,long)<6. or min(short,long)<3.15 or max(short,long)>96.:continue
        origin=q.mean(0)
        delta=p-origin
        radius=long*.64+short*.64+4.
        ok=(np.sum(delta*delta,axis=1)<radius*radius)
        if not np.any(ok):continue
        indices=np.where(ok)[0]
        if short>long:
            a1,b0=b0,a1
            short,long=long,short
        width=unit(a1-a0+b1-b0)
        span=unit(b0-a0+b1-a1)
        if abs(width.dot(span))>.58:continue
        dy=abs(np.sum(delta[ok]*u[ok],axis=1))
        side=abs(np.sum(delta[ok]*a[ok],axis=1))
        forward=abs(np.sum(delta[ok]*f[ok],axis=1))
        horizontal=abs(a[ok]@width)
        slope=abs(f[ok]@span)
        extent=abs(f[ok]@width)*short*.5+slope*long*.5
        valid=(dy<2.1)&(side<9.5)&(forward<extent+1.4)&((slope>.81)|(horizontal<.38))
        weights=dy+side*.173+forward*.028+np.maximum(0.,forward-extent)*.2
        update=valid&(best[ok]>weights)
        tags[indices[update]]=name
        best[indices[update]]=weights[update]
    j=0
    print(k,round(np.mean(tags!='-')*100),'%',' '.join(m+':'+str(a) for m,a in Counter(tags).most_common(15)),flush=True)
    records={}
    from itertools import groupby
    for e in links:
        series=[]
        begin=0
        for name,group in groupby(tags[j:j+e.count]):
            n=len(list(group))
            if name!='-' and n>2:
                series.append([round(e.metric[begin]),round(e.metric[begin+n-1]),name])
            begin+=n
        records[e.id]=series
        j+=e.count
    (root/'Build'/'Work2'/('surface-'+k+'.json')).write_text(json.dumps(records,indent=1))

def paint(tag,key):
    # These are categories for our own shaders. Transparent ink in the old
    # renderer can mean a decal, so only assign glass to confirmed panels.
    if tag.startswith('track_blue'):return 5
    if tag.startswith('track_transition'):return 4
    if tag.startswith('cloudtrax_alpha'):return 1
    if tag=='space_track02':return 8
    if tag=='space_track01':return 1
    if tag=='wu_trax_orange_perspex':return 3
    if 'perspex_nohole_arro' in tag:return 1
    if 'dark_perspex' in tag:return 2
    if 'nochev' in tag:return 4
    if 'dark_plastic' in tag:return 0
    if tag.startswith('no_dirt_track'):return 6
    if tag.startswith('alphatrack'):return 0 if 'solid' in tag else 2
    if tag=='new_track_tunnel':return 7
    if tag in ['new_track4','new_track2']:return 8
    if tag in ['new_track','track_chevron','track_chevron_reflection_4bit','crossroads']:return 0
    if tag in ['underboosts','subcity-grill']:return 9
    if tag in ['alpha_track_arrows_4bit','alpha_trackarrow2_4bit']:return 1
    if tag in ['wutang_alpha_track','iced_alpha_track_4bit','alpha_road_piece']:return 2
    if tag in ['alpha_arrow_4bit','alpha_arrow2_4bit']:return 0 if key=='clng' else 1
    if 'node_concrete' in tag:return 4
    return -1

def draft(key):
    source=json.loads((root/'Build'/'Work2'/('surface-'+key+'.json')).read_text())
    out={}
    fallback=6 if key in ['vj1','vj2'] else 0
    for i,spans in source.items():
        choices=[]
        for a,b,tag in spans:
            kind=paint(tag,key)
            if kind<0 or b-a<10:continue
            if choices and choices[-1][2]==kind:
                choices[-1][1]=b
            else:
                choices.append([a,b,kind])
        if not choices:choices=[[0,1,fallback]]
        # Neighbouring anchors bound small breaks in the survey. Round the
        # hand-off to five metres to remove apparent sub-metre precision.
        points=[[0,choices[0][2]]]
        for j,c in enumerate(choices[1:]):
            start=round((choices[j][1]+c[0])/10)*5
            if start-points[-1][0]<10:continue
            if c[2]!=points[-1][1]:points.append([start,c[2]])
        out[i]=points
    return out

if __name__=="__main__":
    if '--draft' in sys.argv:
        data={k:draft(k) for k in KEYS}
        print('Bands',sum(len(m) for record in data.values() for m in record.values()))
        text="{\n"+",\n".join('  '+json.dumps(k)+': '+json.dumps(v,separators=(',',':')) for k,v in data.items())+"\n}\n"
        (root/'Build/Work2/paving-draft.json').write_text(text)
        sys.exit(0)
    for key in KEYS:
        if len(sys.argv)>1 and key not in sys.argv[1:]: continue
        map_materials(key)
