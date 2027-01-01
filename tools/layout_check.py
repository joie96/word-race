"""Compare compiled road centre lines with the user's local PC reference.

Read-only. Match each route by its topology before measuring 3D distances.
A crossing on a different road or an adjacent shortcut cannot improve a result.
The extra wall guide is tested against the vertical shoulder, not the flat lane.
"""
import struct
import json
import numpy as np
import sys
from inspection import KEYS, Survey, root, vec, xml, length, unit
from survey import MIRROR, WALLS, series
sys.path.insert(0,str(root))
from Art.roads import WALL_RADIUS,WALL_BASE,WALL_TRAVEL


def reference(k):
    s = Survey(k)
    cp = next(vec(n.find('.//Pos')) for n in xml(k+'_checkpoints.xml')
              if n.get('Attributes')=='checkpoint2')
    s.zero = s.nearest(cp)
    s.p[s.zero] += s.f[s.zero]*float((cp-s.p[s.zero]).dot(s.f[s.zero]))
    jumps = {i for i,ns in enumerate(s.nx) if len(ns)>1 and 'TN_JUMP' in s.meta[i]}
    ends = {s.nx[a][0] for i in jumps for a in s.nx[i]}
    ends.update(i for i in range(s.size) if len(s.nx[i])!=1 or len(s.pr[i])!=1)
    ends.add(s.zero)
    result = []
    walls = WALLS.get(k,{})
    nodes = [s.zero]
    for i in nodes:
        for a in s.nx[i]:
            if a==walls.get(i): continue
            if i in jumps:
                chain = [i,s.nx[a][0]]
                sign = 1 if 'GOOD' in s.meta[a] else -1
            else:
                chain = [i,a]
                while chain[-1] not in ends:
                    chain.append(s.nx[chain[-1]][0])
                sign = 0
            extra = series(s,i,walls[i])[1:-1] if i in walls and not sign else []
            result.append((sign,chain,extra))
            if chain[-1] not in nodes: nodes.append(chain[-1])
    assert ends==set(nodes)
    return s,result


def compiled(k):
    b = (root/'Game/assets/roads'/(k+'.road')).read_bytes()
    assert b[:4]==b'WRG2'
    start = struct.unpack_from('<I',b,4)[0]+8
    meta = json.loads(b[8:start])
    for link in meta['links']:
        count = link['count']
        link['frame'] = np.frombuffer(b,'<f',count*15,start).reshape((count,15)).astype(float)
        start += count*15*4
    assert start==len(b)
    return meta['links']


def project(x,frames):
    p = frames[:,:3]
    d = np.diff(p,axis=0)
    t = np.clip(((x-p[:-1])*d).sum(1)/np.maximum((d*d).sum(1),1.e-9),0.,1.)
    i = length(p[:-1]+t[:,None]*d-x).argmin()
    return frames[i]+t[i]*(frames[i+1]-frames[i])


def shoulder_distance(x,frame):
    # The wall is a quarter-circle followed by the vertical return.
    p, right, up = frame[:3], unit(np.cross(frame[3:6],frame[6:9])), unit(frame[6:9])
    w, bank = frame[9:11]
    r = WALL_RADIUS
    side = right*np.sign(bank)
    flat = w-WALL_BASE*abs(bank)
    dx,dy = (x-p)@side-flat,(x-p)@up
    span = (WALL_TRAVEL+WALL_BASE)*abs(bank)
    a = min(span/r,np.pi/2,max(0.,np.arctan2(dx,r-dy)))
    arc = r*a
    if dy>r: arc = min(span,np.pi*r/2+dy-r)
    offset = np.clip(dx,-.001-flat,0) if a==0 else r*np.sin(a)
    h = r*(1-np.cos(a))+max(0.,arc-np.pi*r/2)
    return length(p+side*(flat+offset)+up*h-x)


def measure(k):
    survey,ref = reference(k)
    routes = compiled(k)
    assert len(routes)==len(ref)
    position = survey.p*MIRROR
    starts = [c[0] for _,c,_ in ref]
    samples,landings,wall = {},[],[]
    for i,(road,(sign,chain,extra)) in enumerate(zip(routes,ref)):
        line = road['frame']
        assert np.sign(road['air'])==sign
        assert set(road['after'])=={j for j,n in enumerate(starts) if n==chain[-1]}
        if sign:
            landings.extend(length(position[chain]-line[[0,-1],:3]))
            continue
        for n in chain:
            q = project(position[n],line)
            err = position[n]-q[:3]
            sample = (length(err),int(n),i,err[1])
            if n not in samples or samples[n][0]<sample[0]:
                samples[n] = sample
        for n in extra:
            x = position[n]
            wall.append((shoulder_distance(x,project(x,line)),n,i))
    return sorted(samples.values(),reverse=True),landings,wall


def summary(label,values):
    p = np.percentile(values,[50,95,100]) if len(values) else [0]*3
    return '%-9s %5d   %.3f  %.3f  %.3f'%(label,len(values),*p)


def main():
    all_points,all_lips,all_wall = [],[],[]
    print('metres        n  median    p95    max      worst point, link')
    for k in KEYS:
        points,lips,wall = measure(k)
        errors = [p[0] for p in points]
        print(summary(k,errors),'    ',points[0][1:3])
        all_points.extend(errors)
        all_lips.extend(lips)
        all_wall.extend(e[0] for e in wall)
    print(summary('Deck',all_points))
    print(summary('Jump ends',all_lips))
    print(summary('Wall',all_wall))


if __name__=='__main__':
    main()
