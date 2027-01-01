"""Reproducible tour build. Authoring sources, survey and tests are kept out of the game."""
from plan import *
from ribbon import Ribbon
from survey_check import inspect
import argparse, json, sys, struct
import glaciers, pressure, succession, split_ramps, turn_pads

# Materials are shared with the team's original city / terrain / undersea set.
# Base, contrasting surface on bridges, thermal joints, glass or ice shortcuts.
PAVING = [(5,0,4,0),(1,4,0,1),(1,8,1,8),(1,0,4,1),(8,1,8,1),
          (0,4,2,1),(6,2,0,2),(0,1,2,1),(0,7,8,1),(0,9,4,1),
          (0,2,4,1),(0,8,4,1),(0,2,9,1),(0,9,2,1),(6,2,0,2)]

def design(r):
    rb=Ribbon(r)
    g=rb.build()
    issues=inspect(rb,g)
    if issues:raise ValueError((r.key,issues))
    return rb,g

def pave(rb,g):
    ground,over,thermal,glass=PAVING[rb.route.style]
    roof={a[-1] for a in rb.alt}
    table={}
    for e in g.links:
        if e.air:continue
        choice=rb.special.get(e.id)
        kind=ground
        if e.id in rb.inverted:kind=1
        elif choice=='gallery':kind=1 if rb.route.style not in (9,13) else 8
        elif e.id in roof:kind=glass
        elif choice in ('q','t','upper'):kind=over
        elif e.wall:kind=thermal
        elif e.id not in rb.incomplete and e.length>250 and (e.id+rb.route.uid)%3==1:
            kind=over
        switches=[[0,kind]]
        if e.length>530 and not choice:
            inset=thermal if thermal!=kind else glass
            if inset!=kind:switches.extend([[round(e.length*.29),inset],[round(e.length*.71),kind]])
        if e.id in rb.necks and e.id not in glaciers.BANDS.get(rb.route.key,{}):
            # The seams in the metal or glass line up with the actual deck,
            # so the visible bridge begins as the outer rails converge.
            a,b=rb.necks[e.id]
            inset=1 if rb.route.style not in (9,13) and kind!=1 else (8 if kind!=8 else 4)
            switches=[[0,kind],[a-32,inset],[b+32,kind]]
        if e.action=='ramp' and switches[-1][1]!=ground and e.length-switches[-1][0]>108:
            switches.append([round(e.length-68),ground])
        table[str(e.id)]=switches
    return table

# Relays used on the final common approach are a strategic choice for the
# next lap. They only lock the raised wall. The road always stays open.
OVER_LINE={'w08':5,'u06':5,'s03':6,'v03':5}
# One pickup can provide both a wall run and a shortcut, or two consecutive
# racing lines. Both targets must be reached before the common timer expires.
SHARED_WHEELS={'w10':(13,16),'e10':(8,11),'j10':(5,8),'c09':(15,18),'o10':(15,18)}


def relay_pairs(key,g,switches):
    if key not in SHARED_WHEELS:return
    early,late=SHARED_WHEELS[key]
    first,second=[next(v for v in switches if v[-1]==[i]) for i in [early,late]]
    src,station=first[:2]
    beyond=g.links[late]
    d=beyond.start+.55*beyond.length-g.links[src].start-station*g.links[src].ratio
    assert 85.<d<2040.
    first[-1].append(late)
    first[3]=max(first[3],int(math.ceil(d/46.))+4)
    switches.remove(second)


def stations(rb,g):
    r=rb.route
    rng=rb.rng
    ordinary=[]
    # Distinct item lanes on the two paths. Positions are always local metres,
    # including the wall's curved shoulder, and never distance in plan view.
    alt={i for row in rb.alt for i in row}|set(rb.thirds.values())
    alt.update(i for _,route,_ in rb.branches.values() for i in route)
    base_road={i for i in rb.main if i not in rb.incomplete}
    air=[]
    rings=[]
    pads=[]
    markers=[]
    switches=[]
    def progress(item):
        s,lane,i=item
        return g.links[i].start+s*g.links[i].ratio
    def put(store,e,s,lane):
        store.append([round(float(s),3),round(float(lane),2),e.id])
    def room(e,a,b):
        zone=e.width[(e.metric>=a-2.)&(e.metric<=b+2.)]
        return zone.min()
    def blind(e,s):
        if e.id in rb.tricks:
            _,a,b=rb.tricks[e.id]
            if a-70.<s<b+72.:return True
        return False

    def approach_wheel(gate):
        # A player must still have a through lane after missing the wheel.
        # Prefer the last shared deck. This includes the short bridges
        # of a double fork, reachable from either landing or on the ground.
        e,=gate.before
        assert e.action=='fork' and e.id in base_road
        if e.wall or e.id in rb.inverted or e.length<88.:return None
        # A short last connector with a single entry is still part of a
        # long common road. Use its upstream straight, before the squeeze.
        if e.length<170. and len(e.before)==1:
            owner=e.before[0]
            if owner.id in base_road and not owner.action and not owner.wall and owner.length>180.:
                return None
        landing=any(other.air for other in e.before)
        # A car landing in the middle needs time to load the tyres again
        # and move across to the wheel, especially after the high flight.
        first=118. if e==g.first else 26.
        if landing:
            # On longer landings keep the aiming zone itself on the ground.
            first=max(first,139. if e.length>=230. else 79.)
            if r.key=='v10':first=max(first,181.) # clear the reverse camber
        elif e.length<170.:
            # A wall can also feed this link. Wait for the return to
            # floor level before asking for the inside or outside line.
            first=min(92. if any(other.wall for other in e.before) else 62.,e.length-43.)
        # The red wall is another 60-80 m beyond the fork. Leave time to
        # turn away, and never put a wheel on the widening fork itself.
        # Borealis Bay's short bridge follows a reverse curve. Allow both
        # lines to settle after landing on the faster, outside approach.
        late_entry=r.key=='e07' and len(e.before)>1 and e.length<130.
        if late_entry:first=e.length-31.
        target=min(240.+(r.number%4)*19.,e.length-first)
        if e.length<170.:target=e.length-first
        options=[]
        ice=glaciers.BANDS.get(r.key,{}).get(e.id)
        gap=42. if e.length<170. and not landing else (46. if landing else 58.)
        if late_entry:gap=30.
        for s in np.arange(first,e.length-gap,6.):
            if blind(e,s) or any(o==e.id and abs(v-s)<100. for o,v,*_ in switches):continue
            if ice and ice[0]-33.<s<ice[1]+24.:continue
            at=int(e.metric.searchsorted(s))
            if e.width[at]<8.5 or e.up[at,1]<.81:continue
            before,after=np.maximum(0,e.metric.searchsorted([s-29.,s+20.])-1)
            curve=1.-float(e.forward[before]@e.forward[after])
            options.append((abs(e.length-s-target)+max(0.,curve)*138.,s))
        if not options:return None
        _,s=min(options)
        return (e.id,float(s),(e.length-s)*e.ratio)
    def span(e):
        a,b=20.,e.length-19.
        if e==g.first:a=118.
        if e==g.last:b-=94.
        if e.action=='ramp':b-=42.
        if e.action=='fork':b-=42.
        if any(parent.action=='fork' for parent in e.before):a=136. if len(e.before[0].after)==3 else 101.
        if len(e.after[0].before)>1:b-=116. if len(e.after[0].before)==3 else 83.
        if any(parent.air for parent in e.before):a=max(a,62.)
        if e.wall:a,b=64,e.length-64
        return a,b
    shared=[]
    for e in g.links:
        if e.air<0 or e.id in rb.incomplete:continue
        if e.air>0:
            air.append(e)
            continue
        a,b=span(e)
        if b>a:
            ordinary.append((e,a,b))
            if e.id in base_road and e.action!='fork' and rb.special.get(e.id) not in ('upper','b','B','q','i') and not e.wall:
                shared.append((e,a,b))
    # Wheel before the gate, on a common stretch which both landing paths
    # feed. Never require a particular jump or a second closed gate to open it.
    crossing_gate=OVER_LINE.get(r.key,-1)
    gated=[entry for entry in rb.gated if entry[0]!=crossing_gate]
    if crossing_gate>=0:
        assert g.links[crossing_gate].wall
        gated.append((crossing_gate,g.links[crossing_gate].wall))
    for index,side in gated:
        gate=g.links[index]
        goal=gate.start+(g.length if index==crossing_gate else 0.)
        picks=[]
        for e,a,b in shared:
            s=np.arange(a,b,13.)
            at=e.start+s*e.ratio
            valid=(goal-at)>103.
            if not np.any(valid):continue
            for v,dist in zip(s[valid],goal-at[valid]):
                if blind(e,v) or e.id in rb.inverted:continue
                if any(o==e.id and abs(v-z)<80 for o,z,*_ in switches):continue
                picks.append((abs(dist-(232+11*r.number)),e.id,float(v),dist))
        if not picks:
            # One close sequence can begin just after a fork. The common
            # approach before that fork is still accessible from either path.
            for e in g.path:
                if e.air or e.wall or rb.special.get(e.id) in ('upper','b','B','q','i'):continue
                for s in np.arange(70.,e.length-44,10.):
                    if blind(e,s) or any(o==e.id and abs(s-z)<80 for o,z,*_ in switches):continue
                    dist=goal-e.start-s*e.ratio
                    if dist>85.:picks.append((abs(dist-252),e.id,float(s),dist))
        near=approach_wheel(gate) if index in rb.halves else None
        if near:
            src,station,dist=near
        else:
            assert picks,(r.key,index)
            _,src,station,dist=min(picks)
        # On a long bypass allow the leader to reach the central marker
        # while the gate is open. Do not bait the driver into a last-second
        # lane change across a ramp when a relay must be placed on it.
        lane=side*(1.9+r.number*.22)
        source=g.links[src]
        if index in rb.halves and source.action!='ramp':
            # A centre-line car should pass beside the pickup. Put it
            # on the side of the ramp so no late lane switch is required.
            lane=side*(4.75+.17*(r.number%5))
        lane=np.clip(lane,-source.width.min()+2.85,source.width.min()-2.85)
        crossing=0.
        if r.survey:
            if source.action=='ramp' and source.length-station<125:lane=0.
            if not gate.wall:crossing=gate.length*.55
        switches.append([src,round(station,2),round(lane,2),
                         max(8,int(math.ceil((dist+crossing)/46))+4),[index]])
    relay_pairs(r.key,g,switches)
    def conflict(e,s,limit):
        return any(o==e.id and abs(s-pos)<limit for o,pos,*_ in switches)
    # Road strips reward taking the outside or the wall. Keep the centre
    # available for overtaking and protect all junction / landing clearances.
    for e,a,b in ordinary:
        if e.wall:
            pos=e.length*.48
            put(pads,e,pos,e.wall*(24.5 if r.number>2 else 20.))
        elif b-a>80:
            for j in range(1+int((b-a)/540)):
                phase=(.23+.46*rng.random()+j)/(1+int((b-a)/540))
                s=a+phase*(b-a)
                if conflict(e,s,26) or blind(e,s):continue
                i=round(s/e.length*(e.count-1))
                lane=e.width[i]*rng.choice([-.52,-.30,.30,.52])
                if e.id in alt:lane*=.66
                # On a short opening bend the line of rings, pad and lip
                # should agree. A late lane change here survives into flight.
                if e.id==0 and r.key in ('u04','u06','c06'):
                    lane=0.
                # A pad immediately after a merge should not draw cars
                # sharply across the shared deck at the next take-off.
                if e.action=='ramp':
                    if len(e.before)>1 and s<90 and e.length-s<142:continue
                    # A strip on the final approach must not ask the driver
                    # to cross five metres and then unwind just before the lip.
                    # Retain the outside-line reward on a longer approach.
                    lane*=smooth(115.,212.,e.length-s)
                # In Pressure Point the field at the tunnel mouth feeds a fast
                # downhill ramp. Leave a line that can unwind before the lip.
                if r.key=='u10' and e.id==1:lane=2.5
                put(pads,e,s,lane)
    # Obstacles are read consecutively per road by Course._share().
    slots=[]
    for e,a,b in ordinary:
        if e.wall or rb.special.get(e.id) in ('i','q','gallery') or b-a<46:continue
        for s in np.arange(a+21.,b-21,24):
            if conflict(e,s,55) or any(o==e.id and abs(s-pos)<42 for pos,_,o in pads):continue
            if blind(e,s) or room(e,s-42.,s+55.)<9.3:continue
            if np.interp(s,e.metric,e.up[:,1])<.84:continue
            slots.append((e,float(s)))
    rng.shuffle(slots)
    placed=[]
    for e,s in slots:
        ice=glaciers.BANDS.get(r.key,{}).get(e.id)
        if ice and min(abs(s-ice[0]),abs(s-ice[1]))<32.:continue
        if len(placed)>=1+int(r.number**1.24):break
        if any(other==e and abs(s-pos)<124 for other,pos in placed):continue
        placed.append((e,s))
        side=rng.choice([-1,1])
        magnitude=rng.uniform(3.2,6.1)
        if ice and ice[0]<s<ice[1]:
            # Preserve the continuous line between pools. The remaining
            # tread, not the centre of the road, determines the safe side.
            crown=glaciers.ridge(r.key,e.id,np.array([s-ice[0]]))[0]
            if abs(side*magnitude-crown)<3.35:side=-side
        x=side*magnitude
        # On the last bend leave a straight sightline to the ramp. The
        # inner cone of a pair previously forced the ring string aside.
        final_bend=e.action=='ramp' and e.length-s<154
        if r.number>4 and rng.random()<.30 and room(e,s-11.,s+11.)>=9.65:
            inner=side*4.05 if final_bend else x*.47
            for lane in (inner,inner+side*3.35):
                markers.append([e.id,round(s,2),round(lane,2),1])
        else:
            if final_bend:x=side*max(4.05,abs(x))
            markers.append([e.id,round(s,2),round(x,2),int(rng.random()>.35)])
    markers.sort()
    # Ring strings are coherent lines, with a bias to entrances, outer
    # walls and branch rewards. Groups are apportioned by real path length.
    for e in air:
        count=4 if e.length<156 else 5
        for s in np.linspace(.21*e.length,.79*e.length,count):put(rings,e,s,0.)
    spans=[]
    for e,a,b in ordinary:
        if e.wall:
            for s in np.linspace(a-12,b+12,7):
                x=(s-a+12)/(b-a+24)
                put(rings,e,s,e.wall*(14.2+11.5*math.sin(math.pi*x)))
            continue
        # The lower lane stays valuable as a place to rebuild charge.
        if b-a>18:
            spans.append((e,a,b,max(1.,b-a)*(1.55 if e.id in alt else 1.)))
    assert spans
    used=[0]*len(spans)
    for j in range(100-len(rings)):
        best=max(range(len(spans)),key=lambda i:spans[i][3]/(used[i]+.67) if
                 (spans[i][2]-spans[i][1])/(used[i]+1)>9 else 0)
        used[best]+=1
    for (e,a,b,_),n in zip(spans,used):
        if not n:continue
        strings=math.ceil(n/5.)
        for k,part in enumerate(np.array_split(np.arange(n),strings)):
            mid=a+(b-a)*(k+.5)/strings
            half=min(13.75*(len(part)-1)*.5,(b-a)*.39/strings)
            lanes=rng.permutation([0.,-3.85,3.85,-5.7,5.7])
            space=room(e,mid-half-32.,mid+half+32.)
            if space<8.05:lanes=np.clip(lanes*.61,-space+3.06,space-3.06)
            def score(v):
                score=0
                # Point the last string towards the landing line. A tempting
                # outside pickup at 300 km/h used to provoke a full-width
                # correction just as the tyres lost contact. Enough margin
                # remains for an obstacle or a switch to take precedence.
                if e.action=='ramp' and mid+half>e.length-174.:
                    score-=abs(v)*.48
                if space<7.7 or blind(e,mid):score-=abs(v)*.24
                for j,pos,lane,_ in markers:
                    if e.id==j and abs(pos-mid)<half+31 and abs(lane-v)<3.7:score-=10
                for j,pos,lane,*_ in switches:
                    if e.id==j and abs(pos-mid)<half+20 and abs(lane-v)<3.:score-=7
                for pos,lane,j in pads:
                    if e.id==j and abs(mid-pos)<half+54 and abs(v-lane)<2.:score+=1.
                return score
            x=max(lanes,key=score)
            for s in np.linspace(mid-half,mid+half,len(part)):put(rings,e,s,x)
    assert len(rings)==100,(r.key,len(rings))
    g.rings=sorted(rings,key=progress)
    for lip in split_ramps.LANDING_PADS.get(r.key,()):
        _high,_low,apron,tail=rb.halves[lip]
        lane=g.links[apron]
        put(pads,lane,lane.length*.55,0.)
        # After the drop on Spiral Pair both paths can catch a strip
        # on the bottom of the dip, safely beyond the airborne section.
        if r.key=='o09':put(pads,g.links[tail],58.,-1.6)
    turn_pads.place(rb,g,pads)
    g.pads=sorted(pads,key=progress)
    return markers,switches

def export(r):
    rb,g=design(r)
    markers,relays=stations(rb,g)
    edges=[]
    actual=0.
    # Survey stations in the atlas use the measured main path rather than
    # the least-squares race coordinate at a split.
    d={}
    for e in g.path:
        d[e.id]=actual
        actual+=e.length
    for event,i in rb.table:
        e=g.links[i]
        edges.append([event.kind,round(d[i]),round(d[i]+succession.distance(rb,g,i)),int(event.side)])
    tour=dict(id=r.uid,style=r.style,events=edges,features=[[e.kind,i] for e,i in rb.table],
              alt=rb.alt,number=r.number,cup=r.cup.number)
    if rb.sequences:tour["series"]=[[i,*parts] for i,parts in rb.sequences.items()]
    if rb.branches:tour["nested"]=[[i,*parts] for i,parts in rb.branches.items()]
    if rb.halves:tour["half"]=[[i,*row] for i,row in rb.halves.items()]
    if rb.thirds:tour["thirds"]=[[i,j] for i,j in rb.thirds.items()]
    if rb.necks:tour["necks"]=[[i,a,b] for i,(a,b) in rb.necks.items()]
    if rb.inverted:tour["inverted"]=rb.inverted
    if rb.tricks:
        tour["tricks"]=[[k,i,round(x,2),round(y,2)] for i,(k,a,b) in rb.tricks.items()
                        for x,y in rb.loop_parts.get(i,[(a,b)])]
    if rb.visits:
        for name,i,a,b in rb.visits:
            assert 0<=a<b<=g.links[i].length+.04,(r.key,name,i,a,b,g.links[i].length)
        tour["visits"]=[[name,i,round(a,2),round(b,2)] for name,i,a,b in rb.visits]
    if r.key in glaciers.BANDS:tour['frost']=glaciers.bake(rb,g)
    if r.key in pressure.LOCKS:tour["pressure"]=pressure.spans(rb,g)
    return g.export(paving=pave(rb,g),furniture=markers,switches=relays,tour=tour,strict=True)

def relabel(route):
    # A name change must not resample the road or invalidate a saved ghost.
    path=ROOT/f'Game/assets/roads/{route.key}.road'
    raw=path.read_bytes()
    assert raw[:4]==b'WRG2',path
    size=struct.unpack_from('<I',raw,4)[0]
    meta=raw[8:8+size]
    header=json.loads(meta)
    assert header['tour']['id']==route.uid and header['tour']['style']==route.style
    if header['name']==route.name:return
    prefix=b'{"name":'+json.dumps(header['name']).encode()
    assert meta.startswith(prefix+b','),path
    data=b'{"name":'+json.dumps(route.name).encode()+meta[len(prefix):]
    assert json.loads(data)==dict(header,name=route.name)
    tmp=path.with_suffix('.road.tmp')
    tmp.write_bytes(b'WRG2'+struct.pack('<I',len(data))+data+raw[8+size:])
    tmp.replace(path)


def omit_from_export(routes,active):
    # Keep retired designs editable without packaging unused 4K images,
    # light fields and scenery. Preserve unrelated manual export settings.
    def files(r):
        key=r.key
        return [f'assets/roads/{key}.road',f'assets/Scenery/{key}.scape',
                f'assets/Scenery/Survey/{key}.wth',
                *([f'assets/Scenery/Shore/{key}.shore'] if key in ('s03','s04','s05','s07') else []),
                f'assets/Scenery/{key}.light',f'assets/Scenery/Pressure/{key}.scape',f'assets/Scenery/Passes/{key}.scape',f'assets/Scenery/Detail/{key}.decor',
                f'assets/Scenery/Detail/{key}-collection.decor',
                f'assets/audio/cups/{r.cup.code}{key}.ogg',f'assets/Tracks/guides/{key}.svg',f'assets/Tracks/radar/{key}.svg',
                f'assets/Tracks/guides/{r.uid}.tres',f'assets/Tracks/preview{r.uid}.jpg']
    preset=ROOT/'Game/export_presets.cfg'
    source=preset.read_text('utf-8')
    rule=next(l for l in source.splitlines() if l.startswith('exclude_filter='))
    candidates={f for r in routes for f in files(r)}
    manual=[s for s in json.loads(rule.split('=',1)[1]).split(',') if s and s not in candidates]
    fixed={f'assets/audio/cups/{name}.ogg' for name in fixed_arrangements()}
    reserve=[s for r in routes if r.uid not in active for s in files(r) if s not in fixed]
    new='exclude_filter='+json.dumps(','.join(manual+reserve),ensure_ascii=False)
    if new!=rule:preset.write_text(source.replace(rule,new,1),encoding='utf-8',newline="\n")


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    mode=parser.add_mutually_exclusive_group()
    mode.add_argument('--catalog',action='store_true',help='Only refresh titles and calendars')
    mode.add_argument('--lineup',action='store_true',help='Only build the menu and export list, never rewrite a road')
    parser.add_argument('keys',nargs='*')
    args=parser.parse_args()
    if (args.catalog or args.lineup) and args.keys:parser.error('Calendar updates use the entire roster')
    errors=[]
    for r in ([] if args.lineup else selected_routes(args.keys)):
        try:
            if args.catalog:relabel(r)
            else:export(r)
        except Exception as error:
            import traceback
            traceback.print_exc()
            print(r.key,str(error))
            errors.append(r.key)
    if errors:sys.exit('Rejected '+','.join(errors))

def index():
    # Keep the exported calendar in a preloaded resource. The main menu
    # needs no road graphs when building a list of buttons.
    from scenes import LOOK
    from challenge import stages
    routes=load()
    groups=calendar(routes)
    active=[i for group in groups for i in group]
    omit_from_export(routes,set(active))
    first=next(iter(routes))
    assert first.uid==15
    series=championships()
    family=families(routes)
    order='wuesjovc'
    values={"CODES":[c.code for c in series],"FAMILY":[order.index(family[k]) for k in STYLES],
            "FINALS":[14]+[group[-1] for group in groups],"CLASSIC":CLASSIC_ORDER,"ACTIVE":active,"EXTRAS":[i for i in active if i>=15],
            "CUPS":[CLASSIC_CUP]+[c.name for c in series],
            "ACCENTS":["ffc650"]+[c.color for c in series],
            "PROFILES":[CLASSIC_PROFILE]+[c.profile for c in series],
            "DEMAND":stages(),
            "NAMES":[r.name for r in routes],"KEYS":[r.key for r in routes],
            "SPIRALS":[r.uid for r in routes if r.survey and any(t[0]=='screw' for t in r.survey.bends.values())],
            "WORLDS":[r.style for r in routes],"HINTS":[r.hint for r in routes],
            "LIGHT":[[LOOK[r.key][v] for v in ('sun','tint','fog')] for r in routes]}
    text=['extends RefCounted','## Generated from plan.py, routes.txt and lineup.txt. Physical IDs and menu rows are independent.',
          'const FIRST := 15',f'const COUNT := {RACES_PER_CUP}']
    for name,value in values.items():
        size=1 if name in ('HINTS','DEMAND') else 5
        text.append('const '+name+' := [')
        for i in range(0,len(value),size):
            text.append('\t'+json.dumps(value[i:i+size],ensure_ascii=False)[1:-1]+',')
        text.append(']')
    text.append('const COURSE_INKS := '+json.dumps(COURSE_INKS))
    text.append('const CUP_PROFILES := {')
    for profile,details in CUP_PROFILES.items():
        text.append(f'\t"{profile}": {json.dumps(details,ensure_ascii=False)},')
    text.append('}')
    text.append('const QUALIFIERS := {')
    for cup_id,rule in QUALIFIERS.items():
        data=dict(rule,label=qualifier_label(rule,routes,series))
        text.append(f'\t{cup_id}: {json.dumps(data,ensure_ascii=False)},')
    text.append('}')
    text.extend([f'const TOTAL := FIRST + {len(routes)}  # Stable ID space, including retired slots.',
        'const CATALOG := CLASSIC + ACTIVE','','',
        'static func world(track: int) -> int:',
        '\treturn track if track<FIRST else WORLDS[track-FIRST]','','',
        'static func series(row: int) -> int:',
        '\treturn 0 if row<FIRST else 1+(row-FIRST)/COUNT','','',
        'static func offset(cup: int) -> int:',
        '\treturn 0 if cup==0 else FIRST+(cup-1)*COUNT','','',
        'static func row_for(track: int, previous: int) -> int:',
        '\tif previous>=0 and previous<CATALOG.size() and CATALOG[previous]==track: return previous',
        '\treturn maxi(0,CATALOG.find(track))',''])
    (ROOT/'Game/core/world_tour.gd').write_text('\n'.join(text),encoding='utf-8',newline='\n')

if __name__=='__main__':index()
