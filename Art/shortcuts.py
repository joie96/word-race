"""Race switches, in metres on the finished splines. Independent of game files.

Source link, station, lane, protected entrance, cut-off in seconds.
The air targets float just above the upper trajectory. Some of the original
wheel markers occur above a splice up to 30 m beyond the end of our parabola.
Pull them back onto the approach, so a good jump can always touch them.
"""
from heapq import heappop, heappush

WHEELS = {
    'clng': [(4,141,4.3,7,20)],
    'vc2': [],
    'sp2': [(1,177,-28,4,28)],
    'vc1': [(3,393,-.6,5,20)],
    'sp1': [],
    'om1': [(36,193,-26.4,1,25),(11,137,.3,15,11),
            (18,142,-.2,24,12),(32,142,0,36,9)],
    'vj2': [(30,109,.6,2,18),(11,65,.2,16,13),
            (24,706,-1,25,16),(17,178,-.3,28,9)],
    'sc2': [(1,92,1.8,5,8),(15,67,.6,21,11),(21,158,26.4,24,8)],
    'ed1': [(34,228,-5.6,1,25),(11,138,0,16,30),(25,160,0,27,5)],
    'ic2': [(35,207,0,2,12),(7,72,6.4,6,7),(11,112,.3,21,20),(19,863,-4.1,28,10)],
    'om2': [(8,122,0,11,22),(24,104,0,28,6),
            (29,348,5.6,32,11),(33,107,-4.9,36,5)],
    'ed2': [(32,147,.4,1,24),(3,501,6.7,4,14),(4,169,28,7,8),
            (16,199,-6.6,19,11),(12,151,.2,23,15),(19,246,0,22,11)],
    'sc1': [(37,181,.4,2,18),(10,176,.4,22,6),(25,104,.2,26,10)],
    # Polar Towers has a redundant AI trigger on the parallel, open wall.
    # The last two wheels release the next two forks (factory and exit).
    'ic1': [(43,138,-.7,2,17),(5,151,.3,12,14),
            (12,230,.1,16,15),(18,136,4.6,22,13)],
    'vj1': [(51,190,3.2,1,11),(12,135,0,16,18),(16,158,-27.5,18,13),
            (28,144,-.5,32,15),(43,27,-.4,51,9)],
}


def entries(e):
    # The same gate can be approached by two simultaneous splits. Preserve
    # a free exit on each and put the field on the corresponding on-ramp.
    if e.wall or all(len(p.after)>1 for p in e.before):
        return [e]
    return e.before


def shortest(graph, start, station, target):
    pending=[(-station,start)]
    seen=set()
    while pending:
        dist,n=heappop(pending)
        if n==target: return dist
        if n in seen: continue
        seen.add(n)
        road=graph.links[n]
        for branch in road.after:
            heappush(pending,(dist+road.length,branch.id))
    raise ValueError(f'No path {start}->{target}')


def build(graph):
    result=[]
    locked=set()
    for origin,s,x,target,window in WHEELS[graph.key]:
        src=graph.links[origin]
        gates=entries(graph.links[target])
        assert 0<s<src.length
        rows=[origin,s,x,window,[e.id for e in gates]]
        for gate in gates:
            assert gate.wall or (not gate.air and all(p.action=='fork' for p in gate.before))
            assert gate.id not in locked
            locked.add(gate.id)
        metres=min(shortest(graph,origin,s,e.id) for e in gates)
        assert 0<metres<window*83, (graph.key,rows,metres,window)
        result.append(rows)
    for e in graph.links:
        if e.action=='fork':
            assert any(n.id not in locked for n in e.after)
    return result
