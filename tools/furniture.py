"""Survey trackside construction markers on the provided PC version.

Only station, side offset and object category are retained, in the coordinates
of our own splines. Neither geometry nor the old collision hulls are used.
"""
from inspection import *
import sys
sys.path.insert(0,str(root/'Art'))
from roads import Graph


def survey(key,debug=False):
    graph=Graph(key)
    b=read(key+'_instances.loo')
    count=unpack_from('<i',b,12)[0]
    assert len(b)==16+128*count
    samples=[(e,j) for e in graph.links if not e.air for j in range(e.count)]
    xyz=np.stack([e.xyz[j]for e,j in samples])
    up=np.stack([e.up[j]for e,j in samples])
    width=np.array([e.width[j]for e,j in samples])
    rows=[]
    for i in range(16,len(b),128):
        obj=b[i+32:i+64].split(b'\0')[0]
        big=obj==b'barrier.clm'
        assert big or obj==b'cone.clm'
        pos=np.array(unpack_from('<3f',b,i+64))*[-1,1,1]
        d=pos-xyz
        radius=np.linalg.norm(d,axis=1)
        high=np.sum(d*up,axis=1)
        j=np.argmin(radius*.34+np.maximum(0,radius-width-.3)+2*np.abs(high-.52))
        edge,k=samples[j]
        dx=d[j]@edge.right[k]
        over=abs(dx)-width[j]
        s=edge.metric[k]+d[j]@edge.forward[k]
        if debug and (over>1.5 or abs(high[j]-.52)>1.65 or s<-1. or s>edge.length+1.):
            print(key,int(big),edge.id,round(s,1),round(dx,1),round(over,1),round(high[j],1))
        s=min(max(.5,s),edge.length-.5)
        # Keep the paired barriers on the same side of the solid divider,
        # with a vehicle-wide passage between the two cabinets.
        if key=='vc1' and edge.id==6 and 96<s<99:
            dx=(7.97 if dx>5. else 5.08) if dx>0 else (-1.29 if dx>-6. else -4.15)
        side=1 if dx>0 else 0
        available=np.interp(s,edge.metric,edge.width-edge.clip[:,side])
        rim=available-(1.4 if big else .64)
        dx=float(np.clip(dx,-rim,rim))
        rows.append([edge.id,round(float(s),1),round(dx,1),int(big)])
    return sorted(rows)


if __name__=='__main__':
    data={k:survey(k,'--debug' in sys.argv)for k in KEYS}
    print('Sites',sum(map(len,data.values())),'stops',sum(sum(i[-1] for i in entries) for entries in data.values()))
    dest=root/'Art/furniture.json'
    dest.write_text(json.dumps(data,separators=(',',':')).replace('],"','],\n"')+'\n',encoding='utf-8')
