"""Crossovers on two-way exits. Paths separate to their original sides
before crossing in height. Preserve the two actual merge tangents but trade
their positions. Narrow lanes stay on the driver's original choice.
"""
from functools import lru_cache
import numpy as np
from plan import HERE,arclength
from interlace import frame,draw


@lru_cache(maxsize=1)
def read():
    result={}
    for line in (HERE/'crossovers.txt').read_text(encoding='utf-8-sig').splitlines():
        if not line or line.startswith('#'):continue
        station,*ways=line.split('|')
        k,i,start,end=station.split()
        paths=[]
        for way in ways:
            name,*knots=way.split()
            paths.append((name,np.array([list(map(float,p.split(','))) for p in knots])))
        assert len(paths)==2 and k not in result,k
        result[k]=int(i),int(start),int(end),paths
    return result


def connect(rb,index,first,last,paths):
    pair=(index,index+1)
    a,b=[np.array(rb.lines[i]['stations']) for i in pair]
    assert len(a)==len(b) and index in rb.main and [index+1] in rb.alt
    origin=a[0,:3]
    basis=frame(a[0],a[-1])
    for i,source,target,(label,knots) in zip(pair,(a,b),(b,a),paths):
        # The width profile follows the chosen lane. A car that took the
        # shorter line stays on it even as it crosses under the wider road.
        row=source.copy()
        row[-last-1:,:9]=target[-last-1:,:9]
        arc=draw(row[first:len(row)-last],origin+knots@basis)
        begin=arclength(source[:first+1,:3])[-1]
        end=begin+arclength(arc[:,:3])[-1]
        made=np.concatenate([source[:first],arc,row[-last:]])
        rb.lines[i]['stations']=made.tolist()
        rb.visits.append((label,i,begin,end))


def apply(rb):
    site=read().get(rb.route.key)
    if site:connect(rb,*site)
