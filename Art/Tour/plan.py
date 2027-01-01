"""Independent survey of the eight championships. Metres, +Y up, +Z down the map.
No game files required. Draw and check the itinerary before compiling a road.
"""
from pathlib import Path
from dataclasses import dataclass
import json
import math
import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / 'Build'
RACES_PER_CUP=7
CLASSIC_CUP="Highway 35"
# Profiles describe a series, independently of opponent strength or rewards.
CLASSIC_PROFILE="Wildcard"
CUP_PROFILES={
    "Rookie":   dict(ink="81f4bd",hint="Easy to learn"),
    "Pro":      dict(ink="65e5ff",hint="For experienced drivers"),
    "Elite":    dict(ink="ff9066",hint="High difficulty"),
    "Wildcard": dict(ink="dcb1ff",hint="Mixed difficulty"),
}
# One colour per level, independent of the chosen calendar and the AI.
COURSE_INKS=["7bf2bd","65d6ff","ffdf64","ff9d51","ff6672"]
# Whole calendar gates, shared by the game's generated data and the atlas.
# Each locked cup has exactly one qualifying result. Course numbers are
# physical IDs, not positions. A cup result refers to the final standings.
QUALIFIERS={
    2:dict(kind='tracks',count=3),
    4:dict(kind='race',track=63,place=1),
    5:dict(kind='trial',track=44,seconds=465),
    6:dict(kind='race',track=19,place=3),
    7:dict(kind='cup',series=1,place=6),
    8:dict(kind='cup',series=5,place=3),
}
CLASSIC_ORDER=[1,2,3,0,*range(4,15)]  # The cup starts on Nimbus Rise. Missions use physical IDs.
STYLES = 'clng vc2 sp2 vc1 sp1 om1 vj2 sc2 ed1 ic2 om2 ed2 sc1 ic1 vj1'.split()
CLASSIC = ["Volt Vault","Nimbus Rise","Relay City","Cirrus Heights","Orbit Break","Mistfall Pass",
           "Jade Caldera","Abyss Run","Sphinx Sands","Frostfall Rim","Magma Switch","Pyramid Dash",
           "Sunken Grid","Polar Towers","Wildwood"]
FEATURES = dict(s='Ramp',h='High route',b='Shortcut',B='Shortcut · Fire wheel',l='Left wall ride',
                r='Right wall ride',L='Left wall ride · Fire wheel',R='Right wall ride · Fire wheel',t='Gallery',q='Corkscrew',
                i='Inverted section',z='Vertical shaft',n='Bottleneck')
SCALE = {0:16,1:21,3:24,2:17,4:19,5:18,10:14,8:15,11:21,6:16,14:20,9:18,13:23,7:24,12:22}
WATER = {5:-88,6:-48,7:-11,9:-33,10:-54,12:-28,13:-30,14:-40}
UP = np.array([0.,1.,0.])

def norm(v):
    return np.linalg.norm(v,axis=-1)

def unit(v):
    return v / np.maximum(1e-8,norm(v))[...,None]

def smooth(a,b,v):
    x=np.clip((v-a)/(b-a),0.,1.)
    return x*x*(3.-2.*x)

def interp(x,y,t):
    return np.stack([np.interp(t,x,j) for j in y.T],axis=-1)

@dataclass
class Cup:
    code: str
    name: str
    color: str
    styles: list
    title: str
    number: int

@dataclass
class Route:
    cup: Cup
    number: int
    style: int
    size: int
    name: str
    events: list
    hint: str
    vertices: list
    runways: dict
    survey: object=None

    @property
    def key(self):
        return self.cup.code+f'{self.number:02d}'

    @property
    def uid(self):
        return 15+(self.cup.number-1)*10+self.number-1

    @property
    def seed(self):
        return self.uid*104729+3083

def load():
    from switchbacks import read
    plans=read()
    lines=iter(l.strip() for l in (HERE/'routes.txt').read_text(encoding='utf-8-sig').splitlines()
               if l.strip() and not l.startswith('#'))
    routes=[]
    cups=[]
    for row in lines:
        if row.startswith('@'):
            code,title,color,original,slogan=row[1:].split('|')
            cup=Cup(code,title,color,list(map(int,original.split())),slogan,len(cups)+1)
            cups.append(cup)
            number=0
            continue
        style,length,title,events,tip=row.split('|')
        number+=1
        verts=[]
        for item in next(lines).split():
            x,z,*h=map(float,item.split(','))
            verts.append([x,h[0] if h else 0.,z])
        ev=[]
        runways={}
        for i,event in enumerate(events.split()):
            mark,sep,approach=event.partition('+')
            if sep:
                assert mark[0] in 'sh' and 20<=int(approach)<=122,event
                runways[i]=int(approach)
            ev.append((mark[0],int(mark[1:])*.01))
        assert all(t in FEATURES for t,p in ev) and all(a[1]<b[1] for a,b in zip(ev,ev[1:]))
        route=Route(cup,number,int(style),int(length),title,ev,tip,verts,runways)
        assert route.style in cup.styles and number<=10 and route.uid==15+len(routes)
        if route.key in plans:
            route.survey=plans[route.key]
            assert len(route.survey.forks)==sum(t in 'bB' for t,_ in route.events)
        routes.append(route)
    assert len(routes)==len(set(r.name for r in routes))==len(set(r.key for r in routes))==80
    assert {s for c in cups for s in c.styles}==set(range(15))
    return routes

@dataclass(frozen=True)
class Series:
    code: str
    name: str
    color: str
    profile: str
    number: int
    keys: tuple


def championships():
    result=[]
    for row in (HERE/'lineup.txt').read_text('utf-8-sig').splitlines():
        if not row.strip() or row.lstrip().startswith('#'):continue
        code,name,color,profile,entries=row.split('|')
        assert profile in CUP_PROFILES, (name, profile)
        result.append(Series(code,name,color,profile,len(result)+1,tuple(entries.split())))
    assert len(result)==len({c.code for c in result})==8
    return result


def families(routes=None):
    """Physical art and score family, independent of any cup schedule."""
    if routes is None:routes=load()
    index={r.key:r.cup.code for r in routes}
    for r in routes:
        for i in r.cup.styles:index[STYLES[i]]=r.cup.code
    return index


def calendar(routes=None):
    """A distinct landscape on each stop, with all classic courses retained."""
    if routes is None:routes=load()
    library=STYLES+[r.key for r in routes]
    assert len(set(CLASSIC+[r.name for r in routes]))==len(library)==len(set(library))
    cups=championships()
    family=families(routes)
    result=[]
    for cup in cups:
        assert len(cup.keys)==RACES_PER_CUP==len({family[k] for k in cup.keys}),cup.code
        result.append([library.index(k) for k in cup.keys])
    ids=[i for group in result for i in group]
    assert len(set(ids))==RACES_PER_CUP*len(cups)
    assert sorted(i for i in ids if i<15)==list(range(15))
    assert len({family[cup.keys[-1]] for cup in cups})==len(cups)
    assert len(set([CLASSIC_CUP]+[c.name for c in cups]))==9
    available=set(range(len(cups)+1))-QUALIFIERS.keys()
    assert available=={0,1,3}
    # Follow prerequisites from a clean profile. A circular reference or
    # a retired course must fail here rather than blocking a player.
    while len(available)<=len(cups):
        reachable=set(CLASSIC_ORDER).union(*(result[i-1] for i in available if i))
        before=len(available)
        for series,rule in QUALIFIERS.items():
            kind=rule['kind']
            if kind=='tracks':
                assert rule['count']>0
                valid=rule['count']<=len(reachable)
            elif kind=='cup':
                assert 1<=rule['place']<=6
                valid=rule['series'] in available
            else:
                assert kind in ('race','trial')
                assert 1<=rule['place']<=3 if kind=='race' else rule['seconds']>0
                valid=rule['track'] in reachable
            if valid:available.add(series)
        assert before<len(available),'Unreachable championship'
    return result


def qualifier_label(rule,routes,cups):
    kind=rule['kind']
    if kind=='tracks':
        return f"Finish {rule['count']} different tracks."
    if kind=='cup':
        name=([CLASSIC_CUP]+[c.name for c in cups])[rule['series']]
        return f"Complete the {name} cup." if rule['place']==6 else f"Finish in the top {rule['place']} in the {name} cup."
    name=(CLASSIC+[r.name for r in routes])[rule['track']]
    if kind=='trial':
        minutes,secs=divmod(rule['seconds'],60)
        return f"Complete the Time Trial on the {name} track in {minutes}:{secs:02d} min or less."
    return f"Win on the {name} track." if rule['place']==1 else f"Finish in the top {rule['place']} on the {name} track."


def fixed_arrangements():
    """Fixed menu choices remain playable after their old race is retired."""
    data=(ROOT/'Game/core/playlist.gd').read_text(encoding='utf-8')
    names=json.loads(data.split('const FIXED := ',1)[1].splitlines()[0])
    return [s.removeprefix('cups/') for s in names if s.startswith('cups/')]


def selected_routes(keys=()):
    """Build the current calendar by default, with named designs for individual runs."""
    routes=load()
    active={i for group in calendar(routes) for i in group}
    unknown=set(keys)-{r.key for r in routes}
    if unknown:
        raise ValueError('Unknown course keys: '+', '.join(sorted(unknown)))
    if keys:return [r for r in routes if r.key in keys]
    return [r for r in routes if r.uid in active]


def soften(p,w,count=3):
    for _ in range(count):
        q=np.pad(p,[(w+1,w)]+[(0,0)]*(p.ndim-1),mode='wrap').cumsum(axis=0)
        p=(q[w*2+1:]-q[:-w*2-1])/(w*2+1)
    return p

def arclength(p):
    return np.r_[0.,norm(np.diff(p,axis=0)).cumsum()]

def polygon(r):
    # The controllers are hand drawn. Vary radius in metres, not in number of
    # controls. Three box splines on a periodic polygon keep straights straight.
    if r.survey:
        from switchbacks import trace
        path=trace(r)
    else:
        v=np.array(r.vertices+[r.vertices[0]])
        v[:,1]*=SCALE[r.style]
        horizon=arclength(v[:,[0,2]])
        radius=[89,84,78,73,69,65,61,58,56,54][r.number-1]
        length=r.size
        for _ in range(5):
            d=np.arange(int(length),dtype=float)
            p=interp(horizon/horizon[-1]*length,v,d)
            p[:,[0,2]]*=length/horizon[-1]
            p[:,[0,2]]=soften(p[:,[0,2]],radius)
            p[:,1]=soften(p[:,1],max(radius+25,104))
            loop=np.vstack((p,p[0]))
            arc=arclength(loop)
            length*=r.size/arc[-1]
        path=interp(arc,loop,np.linspace(0,arc[-1],r.size+1))
    path-=path[0].copy()
    water=WATER.get(r.style,-1000)
    if r.style in (7,12):
        # The research port is at the surface. The ruined city is already
        # under water. Keep all ramps of the submerged circuits below it.
        y=path[:,1]
        if r.style==12:
            y+=water-87-y.max()
        else:
            y+=24 if r.key=="u05" else 10
    else:
        path[:,1]+=max({1:75,3:35}.get(r.style,4),water+43-path[:,1].min())
    return path

@dataclass
class Event:
    kind: str
    at: int
    a: int
    b: int
    side: int
    index: int
    # a..b includes the apron on either end. 'at' is the actual takeoff,
    # fork nose or entrance, not the midpoint of the reserved space.
    run: int=0
    gap: int=0

def layout(r,path):
    # Ordered minimum-cost interval allocation. Targets come from the design.
    # An expensive local optimum must not force a bad landing on the next jump.
    m=r.size
    marks=np.arange(0,m,6)
    f=unit(np.gradient(path,axis=0))
    h=unit(f*[1.,0.,1.])
    grad=f[:,1]
    curl=np.sum(np.gradient(h,axis=0)*np.cross(h,UP),axis=1)
    rng=np.random.default_rng(r.seed)
    layers=[]
    branch=0
    for i,(tag,fraction) in enumerate(r.events):
        t=tag.lower()
        run=gap=0
        split=anchor=None
        if t in 'sh':
            run=int(rng.choice([140,148,156,164,172,184]))
            gap=int(rng.choice([42,48,54,60]))
            left=88
            right=run+(274 if t=='h' else 78)
        else:
            left=18
            right={'b':352,'l':310,'r':310,'t':182,'q':388}[t]+int(rng.integers(-2,4))*10
            if t=='b' and r.survey:
                split,right,anchor=r.survey.forks[branch]
                branch+=1
        x=marks
        cost=((x-m*fraction)/(m*.048))**2
        def at(y):
            return np.clip(y,0,m)
        def spread(y,z,n=10):
            return np.linspace(at(x+y),at(x+z),n).astype(int)
        if t in 'sh':
            window=spread(-38,run+40,13)
            # A jump needs a clean chord, horizontal landing and sky above.
            angles=norm(h[window]-h[at(x+run//2)])
            cost+=23.*np.max(angles,axis=0)**2+15.*np.max(abs(grad[window]),axis=0)**2
            end=at(x+run)
            cost+=np.square((path[end,1]-path[x,1])/48.)
            if r.style==7:
                # A continuous tube crosses the surface, never an air link.
                cost+=20.*(np.min(path[window,1],axis=0)<-11)*(np.max(path[window,1],axis=0)>-40)
            if t=='h':cost+=4.*np.max(abs(curl[spread(run,right)]),axis=0)**2*110**2
        elif t=='b':
            chord=norm(path[at(x+right)]-path[x])
            cost+=((chord/right-.865)*12.)**2
            cost+=np.square(np.max(abs(curl[spread(0,right)]),axis=0)*76.)
        else:
            section=spread(0,right)
            cost+=np.max(abs(curl[section]),axis=0)**2*(154 if t=='q' else 88)**2
            if t in 'lr':
                # Prefer the outside wall of a turn.
                cost+=1.3*(np.sign(np.sum(curl[section],axis=0))==(1 if t=='r' else -1))
            if t=='q':cost+=10*np.max(abs(grad[section]),axis=0)**2
        if r.survey:
            # Protect the arc from shortcut deformation and keep the last
            # 80 m before a ramp and the runout straight enough to aim.
            def sharp(y,z):
                return np.max(abs(curl[spread(y,z,max(6,(z-y)//11))]),axis=0)
            if t in 'sh':
                cost+=48*np.max(norm(h[spread(-85,run+84,23)]-h[at(x+run//2)]),axis=0)**2
                cost+=48*(sharp(-91,run+87)>.0125)
                if t=='h':cost+=54*(sharp(run,right)>.012)
            elif t=='b':
                cost+=np.square(sharp(-26,right+26)*232.)
                cost+=95*(sharp(-16,right+16)>.014)
                cost+=np.square((sharp(-24,92)+sharp(right-92,right+24))*78.)
                cost+=120.*(chord/right<.73)
                cost+=np.square((path[at(x+right),1]-path[x,1])/(right*.12))
            elif t in 'lrq':
                cost+=np.square(sharp(-34,right+43)*178)
                cost+=48*(sharp(-32,right+32)>.013)
        if r.survey:anchor=r.survey.anchors.get(i,anchor)
        if anchor is not None:cost[x!=anchor]=np.inf
        cost[(x-left<194)|(x+right>m-137)]=np.inf
        back=np.zeros_like(x)
        if layers:
            prev,span=layers[-1][0:2]
            cumulative=np.minimum.accumulate(prev)
            best=np.maximum.accumulate(np.where(prev==cumulative,np.arange(len(x)),0))
            look=x.searchsorted(x-left-span-38,side='right')-1
            cost+=np.where(look>=0,cumulative[look],np.inf)
            back=best[look]
        layers.append((cost,right,back,left,run,gap,split))
    j=layers[-1][0].argmin()
    assert math.isfinite(layers[-1][0][j]),r.key
    result=[]
    rolls=0
    for i in reversed(range(len(layers))):
        _,right,back,left,run,gap,split=layers[i]
        tag=r.events[i][0]
        x=int(marks[j])
        side={'l':-1,'r':1}.get(tag.lower(),0)
        if tag in 'bBh':
            window=curl[x+run:x+right]
            side=1 if window.sum()>0 else -1
        if tag=='q':
            side=1 if (r.uid+rolls)%2 else -1
            rolls+=1
        result.append(Event(tag,x,x-left,x+right,side,i,run,gap))
        if split:result[-1].split=split
        j=back[j]
    return result[::-1]

def survey(r):
    p=polygon(r)
    events=layout(r,p)
    return p,events

def crossings(p,step=9):
    q=p[:-1:step]
    i,j=np.triu_indices(len(q),k=math.ceil(95/step))
    sel=(j-i<len(q)-math.ceil(95/step))&(np.abs(q[i,0]-q[j,0])<52)&(np.abs(q[i,2]-q[j,2])<52)
    i,j=i[sel],j[sel]
    dist=norm((q[i]-q[j])*[1.,.86,1.])
    if len(dist):
        k=dist.argmin()
        return dist[k],i[k]*step,j[k]*step
    return 999,0,0

if __name__=='__main__':
    from collections import Counter
    routes=load()
    print(Counter(t for r in routes for t,_ in r.events))
    for r in routes:
        p,events=survey(r)
        dist,a,b=crossings(p)
        curvature=norm(np.gradient(unit(np.gradient(p,axis=0)),axis=0))
        if dist<39 or curvature.max()>.035 or abs(np.gradient(p[:,1])).max()>.54:
            print(r.key,'gap %.1f at %.1f/%.1f%%, bend %.3f at %.1f, grade %.2f'%(dist,100*a/r.size,100*b/r.size,curvature.max(),100*curvature.argmax()/r.size,abs(np.gradient(p[:,1])).max()))
