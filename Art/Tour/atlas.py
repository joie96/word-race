"""Offline route book. First draw from surveys, then replace the map with the actual ribbons."""
from plan import *
import base64,json,sys,re
from functools import lru_cache
from atlas_features import survey as highlights
from race_lines import road
from driver_views import GALLERY, views as driving_views

ZONES={
    'abyss':'Deep sea','arc':'Electric arcs','aurora':'Aurora','blossom':'Blossom drift',
    'caustic':'Underwater light','comet':'Comet shower','corona':'Solar corona','crystal':'Ice sparkle',
    'eclipse':'Solar eclipse','embers':'Flying sparks','falls':'Spray','fog':'Fog bank',
    'hunt':'T. rex jump','induction':'Magnetic field','lagoon':'Lagoon','magma':'Lava rain',
    'night':'Night forest','oasis':'Oasis','plasma':'Plasma clouds','rays':'Sunbeams',
    'rift':'Black hole','sand':'Sandstorm','shoal':'Glowing reef','snow':'Blizzard',
    'squall':'Rain front','sunbreak':'Break in the clouds','tempest':'Storm front','thermal':'Hot springs',
    'twin':'Twin suns','vortex':'Dust whirlwind','wisps':'Cloud veil'
}

@lru_cache(maxsize=1)
def districts():
    # Resolve road keys against the same physical centres used in the race.
    raw=(ROOT/'Game/world/district_plan.gd').read_text(encoding='utf8').split('const EVENTS := ')[1]
    numeric=re.sub(r'Vector3\(([^)]*)\)',r'[\1]',raw)
    numeric=re.sub(r'\.(?=,)', '.0', numeric)
    return json.loads(re.sub(r',(\s*[}\]])',r'\1',numeric))

REGIONS=dict(zip('wuesjovc',('Clouds','Ocean','Ice','Desert','Jungle','Space','Volcano','Canyon')))


def arrangements(cups):
    sys.path.insert(0,str(ROOT/'Art/Audio'))
    from tracklist import TRACKS
    wanted={r["family"]+r["key"] for c in cups for r in c["routes"]}|{"h"+k for k in STYLES}
    scores={}
    for name,(title,bpm,_) in TRACKS.items():
        if name not in wanted:continue
        assert (ROOT/f'Game/assets/audio/cups/{name}.ogg').is_file(),name
        scores[name]=[title,bpm]
    assert set(scores)==wanted and len(wanted)==len(STYLES)+RACES_PER_CUP*len(cups)
    return scores


def mapsheet(r):
    path,events=survey(r)
    stations=[]
    alternates=[]
    for e in events:
        a=e.at
        b=e.at+e.run if e.run else e.b
        stations.append([e.kind,a,b,e.side])
        if e.kind in 'bBh':
            p=path[b:e.b+1] if e.kind=='h' else path[a:e.b+1]
            side=unit(np.cross(np.gradient(p,axis=0),UP))
            offset=e.side*(36 if e.kind!='h' else -34)
            alt=p+offset*side*np.sin(np.linspace(0,np.pi,len(side)))[:,None]**2
            alternates.append(alt)
    return encode(path,stations,alternates)

def encode(path,stations,alternates):
    def pack(a):
        return np.vstack((a[:-1:9],a[-1])).round(1).tolist()
    return dict(m=len(path)-1,p=pack(path),e=stations,alt=[pack(a) for a in alternates])

# Read the four reference points from the playable landscape. Distance here
# is the shared course progress, so a shortcut needs its own odometer scale.
PLACES={
    'turbines':'Turbine park','terraces':'Sky gardens','airport':'Flight terminal',
    'sails':'Airships','harbour':'Cloud harbor','marina':'Harbor',
    'shoal':'Shallow reef','vault':'Research station','shelf':'Reef edge',
    'locks':'Pressure lock','chimneys':'Reef chimneys','ruins':'Ruins','rig':'Offshore rig',
    'lift':'Glacier lift','floes':'Ice floes','firs':'Fir slope',
    'observatory':'Observatory','mill':'Sawmill','avenue':'Colonnade',
    'statues':'Guardian statues','palace':'Palace','oasis':'Oasis',
    'blossom':'Blossom grove','vines':'Vines','orchard':'Tropical garden',
    'roots':'Giant trees','canopy':'Canopy','falls':'Cascades',
    'garden':'Orbital gardens','orbit':'Orbit','relay':'Relay station',
    'reactor':'Reactor','terminal':'Spaceport','kiln':'Furnaces',
    'foundry':'Foundry','lanterns':'Lantern path','vents':'Steam vents',
    'rapids':'Rapids','ravine':'Gorge','quarry':'Quarry',
    'testbay':'Test hall','cliffs':'Cliffs','intake':'Ventilation system',
    'conductors':'Coil towers','pylons':'Power pylons'
}


def driver_frames(folder):
    """Match the optional on-disk gallery to race positions, never menu rows."""
    photos={}
    if folder is None:return photos
    root=folder/GALLERY
    for v in driving_views():
        with (root/v.filename).open('rb') as image:
            if image.read(3)!=b'\xff\xd8\xff':raise ValueError(v.filename)
        photos.setdefault(v.key,[]).append(dict(title=v.title,src=root.name+'/'+v.filename,
                                                metres=v.metres,edge=v.edge,at={}))
    return photos


@lru_cache(maxsize=1)
def moments():
    out={}
    active={r.key for r in selected_routes()}
    known={r.key for r in load()}
    for line in (HERE/'moments.txt').read_text(encoding='utf-8-sig').splitlines():
        if not line or line.startswith('#'):continue
        key,kind,a,left,b,right=line.split('|')
        if key in known and key not in active:continue
        if key in out or a==b or kind not in ('fork','scene'):
            raise ValueError(f'Bad photo pair for {key}')
        out[key]=(kind,[(a,left),(b,right)])
    if set(out)!=active:
        raise ValueError('Expected one photo pair per active custom course')
    return out


def landmarks(key,info,views):
    # Store filenames in the edit list. A new picture in views.txt should
    # never silently move a caption to another road.
    kind,picks=moments()[key]
    photos={Path(v['src']).name:n for n,v in enumerate(views)}
    pair=[]
    for file,title in picks:
        i=photos[file]
        pair.append(dict(shot=i+1,name=title))
    if kind=='fork':
        # The alternate arm may itself start with an optional jump. Walk
        # back through the ramp and make sure the photo is after the merge
        # of its two landings. Label the actual entrances in driving order.
        edges=info['links']
        goals=[views[x['shot']-1]['edge'] for x in pair]
        match=[]
        for j,r in enumerate(edges):
            if r['action']!='fork' or len(r['after'])!=2:continue
            def reaches(i,goal):
                if i==goal:return True
                if edges[i]['action']!='ramp':return False
                return all(edges[n]['after']==[goal] or
                           (len(edges[n]['after'])==1 and edges[edges[n]['after'][0]]['after']==[goal])
                           for n in edges[i]['after'])
            if all(reaches(i,g) for i,g in zip(r['after'],goals)):match.append(j)
        if len(match)!=1 or edges[goals[0]]['after']!=edges[goals[1]]['after']:
            raise ValueError((key,'wrong fork or reversed camera views',goals))
        return dict(pair=pair,fork=match[0])
    return dict(pair=pair)


@lru_cache(maxsize=1)
def passage_plans():
    from arcades import routes
    return routes()


def route_layers(key,info,poses,book):
    """Metres on each arm, so a change of lane updates both deck positions."""
    from weave_check import passages
    from arcades import read
    parts=[]
    for p in passages(info,poses):
        if not p['continuous'] or info['links'][p['bottom']]['air']:continue
        parts.append([p[k] for k in ('top','deck','bottom','floor','head','jump')])
    book['bridges']=parts
    if key in STYLES:return
    # Read names from the current plan. The shipped geometry still carries
    # the labels used when the scenery was first baked.
    book['rooms']=[]
    for site,room in zip(passage_plans()[key],read(key)['rooms'],strict=True):
        if (site.kind,site.view,site.lamp)!=(room['kind'],room['window'],room['glow']):
            raise ValueError(f'Passage plan does not match the scenery for {key}')
        book['rooms'].append([site.title,room['branch'],room['stacked'],room['intervals'],room['glow']])


def local_weather(key,poses,book):
    """Do not label the far side of a fork with the other exit's weather.
    Test the whole 3-D volume, including roads that visit the same place
    much later on their way back, using the game's attenuation function.
    """
    for tag,centre,front,radius,at,edge,*options in districts()[key]:
        for i,item in enumerate(book['roads']):
            if i==edge:
                station=(at-item['a'])/(item['b']-item['a'])*item['m']
                item.setdefault('places',[]).append([ZONES[tag],round(station,3),tag])
                continue
            points=poses[i][:,:3]
            v=points-centre
            d=norm(v)/radius
            if tag in ('tempest','squall','wisps') or len(options)>1:
                transverse=v-np.outer(v@front,front)
                widths=(72. if tag=='tempest' else 58.) if len(options)<2 else np.array([1.72,1.,1.72])*options[1]
                d=np.maximum(d,norm(transverse/widths))
            if 'sea' in book:
                depth=(points[:,1]-book['sea'])*(1. if tag in ('sunbreak','rays') else -1.)
                d[depth<8.]=10.
            j=int(d.argmin())
            if d[j]>.58 or j==0 or j+1==len(d):continue
            station=item['m']*j/(len(d)-1)
            item.setdefault('places',[]).append([ZONES[tag],round(station,3),tag])


def ice_charts(key,info,poses):
    """Unroll each strip by local road metres. Use the actual signed field
    embedded in the race data, including any full-width crossings."""
    import zlib
    from glaciers import ridge
    meta=info.get('tour',{}).get('frost')
    if not meta:return []
    w,rate=meta['width'],meta['rate']
    assert rate%2==0 and abs(w/meta['span']-10)<.00001
    grid=np.frombuffer(zlib.decompress(base64.b64decode(meta['deflate'])),np.uint8).reshape(-1,w)
    result=[]
    for j,a,b,row in meta['links']:
        # A cross-section every half metre, measured at the middle of
        # that strip. Preserve islands and small dry gaps within a row.
        step=rate//2
        frozen=grid[row+step//2:row+(b-a)*rate:step]>=128
        y=np.nonzero(np.diff(np.pad(frozen,((0,0),(1,1))),axis=1))
        cuts=[[] for _ in range(len(frozen))]
        for idx,col in zip(*y):cuts[idx].append(int(col)-w//2)
        assert all(len(edges)%2==0 for edges in cuts)
        link=info['links'][j]
        frame=poses[j]
        metre=np.linspace(0,b-a,int(np.ceil((b-a)/2))+1)
        widths=np.interp(metre+a,np.linspace(0,link['length'],len(frame)),frame[:,9])
        centre=ridge(key,j,metre)
        # Mark the continuous part that reaches both rails at full grip
        # loss. Render the other islands at their 50% shoreline as before.
        local=(np.arange((b-a)*rate)+.5)/rate
        section=grid[row:row+len(local)]
        border=np.interp(local+a,np.linspace(0,link['length'],len(frame)),frame[:,9])
        x=((np.arange(w)+.5)/w-.5)*meta['span']
        covered=((section>=153)|(abs(x)>=border[:,None]+.05)).all(axis=1)
        full=round(float(covered.sum())/rate,1)
        result.append(dict(edge=j,a=a,b=b,cuts=cuts,half=np.rint(widths*10).astype(int).tolist(),
                           line=np.rint(centre*10).astype(int).tolist(),full=full))
    return result


def graph(key,info,poses,views=None):
    """Common network reader for a measured original or an authored ribbon.

    Keep each link once, including both touchdown points and all three exits
    at a triple fork. A compact suffix count in driving order gives every
    physically distinct start-to-finish lap its own stable URL.
    """
    links=info['links']
    start,end=info['first'],info['last']
    assert links[end]['after']==[start]
    roads=[]
    tour=info.get('tour',{})
    depth=WATER.get(STYLES.index(key)) if key in ['sc1','sc2'] else tour.get('pressure',{}).get('level')
    for j,(l,raw) in enumerate(zip(links,poses,strict=True)):
        m=l['length']
        pts=interp(np.linspace(0,m,len(raw)),raw[:,:3],np.linspace(0,m,math.ceil(m/4)+1))
        exits=l['after'] if j!=end else []
        r=dict(m=m,p=pts.round(2).tolist(),to=exits,main=l['preferred'],a=l['begin'],b=l['end'])
        if l['wall']:r['wall']=l['wall']
        if l['air']:r['air']=1 if l['air']>0 else -1
        if l['action']=='ramp':r['jump']=True
        assert j==end or len(exits) in (1,2,3)
        assert len(exits)<=1 or l['action'] in ('fork','ramp')
        # Locate the waterline from the actual position on each branch.
        # Tunnels often extend some distance beyond both mouths.
        if depth is not None:
            wet=raw[:,1]<depth
            crossing=[]
            for n in np.where(wet[:-1]!=wet[1:])[0]:
                begin,finish=raw[n:n+2,1]
                crossing.append(round(float(m*(n+(depth-begin)/(finish-begin))/(len(raw)-1)),3))
            r['water']=[bool(wet[0]),crossing]
        if 'jump' in r and m<=170 and raw[-1,9]<6.6:
            entries=[j]+[k for k in l['before'] if not links[k]['air'] and
                       not links[k]['action'] and links[k]['length']+m<=170.]
            if any(links[b]['action']=='fork' for entry in entries for b in links[entry]['before']):
                r['half']=True
        if not tour and not l['air']:
            for name,flag,span,tag in [('Inverted',raw[:,7]<-.75,70,'mirror'),
                                        ('Bottleneck',raw[:,9]<7.6,42,'narrows')]:
                if tag=='narrows' and r.get('half'):continue
                for a,b in np.flatnonzero(np.diff(np.r_[False,flag,False].astype(int))).reshape(-1,2):
                    x,y=np.clip(np.array([a-.5,b-.5])/(len(raw)-1),0.,1.)*m
                    if y-x>=span:r.setdefault('spots',[]).append([name,round(float(x),2),round(float(y),2),tag])
        roads.append(r)
    from atlas_features import maneuvers
    for i,label,a,b,category in maneuvers(info,poses,STYLES.index(key) if not tour else tour['style']):
        roads[i].setdefault('spots',[]).append([label,a,b,category])
    visiting=set()
    def count(j):
        if 'ways' in roads[j]:return roads[j]['ways']
        assert j not in visiting
        visiting.add(j)
        n=sum(count(q) for q in roads[j]['to']) if j!=end else 1
        visiting.remove(j)
        roads[j]['ways']=n
        return n
    ways=count(start)
    assert all(r.get('ways') for r in roads)
    main=info['path']
    assert all(roads[j]['to'][roads[j]['main']]==n for j,n in zip(main,main[1:]))
    assert abs(sum(roads[j]['m'] for j in main)-info['length'])<.001
    for origin,at,lane,seconds,targets in info['switches']:
        assert 0<=at<=roads[origin]['m']
        for target in targets:roads[target]['gate']=True
    book=dict(start=start,end=end,roads=roads,ways=ways,switches=info['switches'])
    if depth is not None:book['sea']=depth
    if 'frost' in tour:book['pools']=ice_charts(key,info,poses)
    route_layers(key,info,poses,book)
    if views:
        for photo in views:
            road=roads[photo['edge']]
            assert road['a']<=photo['metres']<road['b'],(key,photo,road['a'],road['b'])
        # Compare addresses via the path, not bit changes. One branch
        # can skip an entire subsequent decision, or contain extra ones.
        def visit(j,rank,total):
            road=roads[j]
            for photo in views:
                if j==photo['edge']:
                    t=(photo['metres']-road['a'])/(road['b']-road['a'])
                    for n in range(rank,rank+road['ways']):photo['at'][n]=round(total+t*road['m'],4)
            for k in sorted(road['to'],key=lambda x:x!=road['to'][road['main']]):
                visit(k,rank,total+road['m'])
                rank+=roads[k]['ways']
        visit(start,0,0.)
        assert all(v['at'] for v in views)
    return book


def compiled(r,views=None):
    info,poses=road(ROOT/'Game/assets/roads',r.key)
    links=info['links']
    tour=info['tour']
    book=graph(r.key,info,poses,views)
    rows=book['roads']
    with (ROOT/f'Game/assets/Scenery/{r.key}.scape').open('rb') as f:
        assert f.read(4)==b'WRS2'
        world=json.loads(f.read(int.from_bytes(f.read(4),'little')))
    assert len(world['regions'])==4
    indices=info['path']
    odometer=np.cumsum([0.]+[links[j]['length'] for j in indices])
    assert abs(odometer[-1]-info['length'])<.01
    pts=np.vstack([poses[i][:-1,:3] for i in indices]+[poses[indices[-1]][-1:,:3]])
    dist=np.r_[np.concatenate([np.linspace(odometer[n],odometer[n+1],len(poses[i]))[:-1]
                               for n,i in enumerate(indices)]),odometer[-1]]
    centre=interp(dist,pts,np.linspace(0,odometer[-1],round(odometer[-1])+1))
    book['across'],along=highlights(r,info,world,centre)
    for label,i,a,b,tag in along:
        assert -.01<=a<b<=rows[i]['m']+.015,(r.key,i,a,b,rows[i]['m'])
        rows[i].setdefault('spots',[]).append([label,float(a),float(b),tag])
    for i,_,_,_,_ in tour.get('half',[]):
        assert rows[i].get('half'),(r.key,i)
    # The four landscape regions follow course progress. Local effects
    # are only labelled on branches that enter the actual world volume.
    book['places']=[[PLACES[tag],at] for tag,at in world['regions']]
    local_weather(r.key,poses,book)
    extras=iter(tour['alt'])
    for (kind,i),event in zip(tour['features'],tour['events'],strict=True):
        if kind in 'qtniz':rows[i]['feature']=[kind,event[3]]
        if kind not in 'bBh':continue
        side=next(extras)
        if kind=='h':continue
        # Include the airborne arc *and* the run after the landing.
        run=[i]
        for land,high,low,apron,tail in tour.get('series',[]):
            if i==land:run.extend((high,tail))
        saving=sum(rows[j]['m'] for j in run)-sum(rows[j]['m'] for j in side)
        assert saving>0,(r.key,saving)
        rows[side[0]]['saving']=round(saving)
    assert next(extras,None) is None
    sheet=dict(m=info['length'],graph=book)
    if views:
        sheet['views']=views
        sheet['landmarks']=landmarks(r.key,info,views)
    return sheet


# An original race can have a ramp on a fork, three exits or a second
# junction before its branches meet. Ship every road exactly once. The
# number of suffixes lets the viewer address each complete lap by rank.
TIPS={
    "clng":"The first jump leads to a fork. The fire wheel before it opens the right lane for 20 seconds.",
    "vc2":"One jump, two landing zones. Use the elevation profile to compare where the short and long jumps meet the road.",
    "sp2":"The fire wheel on the left wall opens the right fork. It saves about 80 meters on this lap.",
    "vc1":"After the first jump, the fire wheel opens the left fork. Another ramp lies on that side.",
    "sp1":"The ramp sends the two lines far apart. The upper lane is slightly shorter to the finish.",
    "om1":"The first forks wrap around the mountain in fog. Grab the fire wheel on the second long jump to open the left wall.",
    "vj2":"Two forks follow each other along the crater rim. On the way back, grab the fire wheel in midair to open the left wall.",
    "sc2":"The middle section has three jumps. The third fire wheel opens the right wall, where another wheel awaits.",
    "ed1":"Climb the first wall on the right. You can avoid all jumps on the main line. The side routes lead to five ramps.",
    "ic2":"Two quick decisions follow the jump. Your choice of lane can change the distance by half a kilometer.",
    "om2":"After the first forks, the route crosses lava. Look for the fire wheels for both walls in the second half.",
    "ed2":"Two right wall rides flank the ramp. Collect the fire wheel during the jump for the second wall.",
    "sc1":"There are three forks before the first long jump. Set up your line to catch the fire wheel in midair.",
    "ic1":"The track splits repeatedly in the ice city. The main route finishes with two jumps in quick succession.",
    "vj1":"After the left wall the track reaches a three-way fork. Compare left, center, and right in the elevation profile.",
}

def classic(i,views=None):
    key=STYLES[i]
    info,poses=road(ROOT/'Game/assets/roads',key)
    assert info['name']==CLASSIC[i],key
    sheet=dict(name=CLASSIC[i],tip=TIPS[key],key=key,classic=True,m=info['length'],graph=graph(key,info,poses,views))
    if views:sheet['views']=views
    return sheet


def match_examples(cups,comparison):
    # A standalone atlas is also useful while making the pictures. Only
    # create links on builds that have a companion gallery.
    if not comparison:return
    from showcase import CASES,REFERENCES
    if not comparison.is_file():raise FileNotFoundError(comparison)
    cases=[k for k,m,desc in CASES]
    for cup in cups:
        examples=[r for r in cup['routes'] if r['key'] in cases]
        for row in cup['routes']:
            if not examples:continue
            classic=next((x for x in examples if REFERENCES[x['key']][0]==row['key']),None)
            chosen=classic or min(examples,key=lambda x:abs(x['rank']-row['rank']))
            suffix='/classic' if classic else ''
            row['example']=[comparison.name+'#'+chosen['key']+suffix,chosen['name']]


def material_links(cups, directory):
    # Only link to a comparison when the pair really belongs to this track.
    # A later regeneration with --reuse-photos can use the published file.
    path = directory / 'SurfaceComparison-3.1.0.html'
    if not path.is_file():
        return
    with path.open(encoding='utf-8') as stream:
        pages = json.loads(stream.read().split('<script id="pairs" type="application/json">', 1)[1].split('</script>', 1)[0])
    keys = {p["key"] for p in pages if p["group"] == 0}
    for cup in cups:
        for row in cup['routes']:
            if row['key'] in keys:
                row['example']=[path.name+'#'+row['key'],row['name']]


def existing_photos(path):
    # Rebuild UI and itineraries even after the original render folder
    # has been removed. Reuse JPEGs by stable physical ID, never by row.
    doc=Path(path).read_text(encoding="utf-8-sig")
    payload=doc.split("const data=",1)[1].split(";\nconst $=id=>",1)[0]
    rows=[row for c in json.loads(payload)["cups"] for row in c["routes"]]
    result={(r["id"],r["name"]):r["photo"] for r in rows}
    assert len(result)>=RACES_PER_CUP*len(calendar()) and all(x.startswith("data:image/jpeg;base64,/9j/") for x in result.values())
    return result

def menu_path(name,box):
    """Embed the same paths used by Godot so the atlas also works offline."""
    from xml.etree import ElementTree
    art=ElementTree.parse(ROOT/'Game/ui/cups'/f'{name.lower()}.svg').getroot()
    assert art.get('viewBox')==box and len(art)==1
    path=art[0].attrib['d']
    assert re.fullmatch(r'[MmLlHhVvCcZz., 0-9-]+',path)
    if name in CUP_PROFILES:assert art[0].get('fill-rule')=='evenodd'
    return path


def export(final=False,photos=False,destination=None,comparison=None,reuse=None,driving=False):
    out=Path(destination) if destination else OUT/'TrackAtlas.html'
    if driving and not (final and (photos or reuse)):raise ValueError("Driving photos need the rendered road atlas.")
    shots=driver_frames(out.parent if driving else None)
    if photos and reuse:raise ValueError("Choose either --photos or --reuse-photos.")
    images=existing_photos(reuse) if reuse else {}
    cups=[]
    routes=load()
    replacements={}
    active={i for ids in calendar(routes) for i in ids}
    region=families(routes)
    if final:
        from challenge import ratings,grade
        levels=ratings()
    for r in routes:
        if r.uid in active:continue
        pool=[other for other in routes if other.cup==r.cup and other.uid in active]
        replacements[r.key]=min(pool,key=lambda other:abs(other.number-r.number)).key
    lineup=championships()
    for c,ids in zip(lineup,calendar(routes),strict=True):
        cup=dict(name=c.name,code=c.code,color='#'+c.color,profile=c.profile,routes=[])
        if c.number in QUALIFIERS:
            rule=QUALIFIERS[c.number]
            cup["qualifier"]=dict(rule,label=qualifier_label(rule,routes,lineup))
        cups.append(cup)
        for rank,i in enumerate(ids,1):
            if i<15:
                sheet=classic(i,shots.pop(STYLES[i],None))
            else:
                r=routes[i-15]
                sheet=compiled(r,shots.pop(r.key,None)) if final else mapsheet(r)
                sheet.update(name=r.name,tip=r.hint,key=r.key)
            sheet["family"]=region[sheet["key"]]
            sheet["region"]=REGIONS[sheet["family"]]
            if final:sheet['demand']=grade(levels[sheet["key"]])
            if images:
                sheet['photo']=images[i,sheet['name']]
            elif photos:
                frame=OUT/f'Review320/view-{i}.jpg'
                sheet['photo']='data:image/jpeg;base64,'+base64.b64encode(frame.read_bytes()).decode('ascii')
            cup['routes'].append(dict(id=i,rank=rank,**sheet))
        assert len(cup["routes"])==RACES_PER_CUP
    if shots:raise ValueError("Photos from retired roads: "+str(list(shots)))
    match_examples(cups,comparison)
    if final and not comparison:
        material_links(cups, out.parent)
    dataset=dict(cups=cups,scores=arrangements(cups) if final else {},main=CLASSIC_CUP,classic=CLASSIC_ORDER,features=FEATURES,final=final,replacements=replacements)
    badges={name:{**profile,'path':menu_path(name,'0 0 24 20')} for name,profile in CUP_PROFILES.items()}
    dataset.update(classicProfile=CLASSIC_PROFILE,badges=badges,inks=COURSE_INKS,chevron=menu_path('chevron','0 0 12 16'))
    dataset['steering']=bool(final and (out.parent/'SteeringComparison-3.3.0.html').is_file())
    if driving and (HERE/'films.json').is_file():
        clips=json.loads((HERE/'films.json').read_text(encoding='utf-8-sig'))
        # MP4s are an optional illustration. A standalone course plan or
        # a gallery with just stills must keep working without the movies.
        active={r['key'] for c in cups for r in c['routes']}
        dataset['films']={k:v for k,v in clips.items() if k in active and all(
            (out.parent/GALLERY/item['file']).is_file() for item in v)}
    page=(HERE/'atlas.html.in').read_text(encoding='utf-8-sig').replace('/*ROUTES*/',json.dumps(dataset,ensure_ascii=False,separators=(',',':')))
    temp=out.with_suffix('.html.part')
    temp.write_text(page,encoding='utf-8')
    temp.replace(out)
    print(out,len(page),'characters',sum(len(r['routes']) for r in cups),'routes')
if __name__=='__main__':
    gallery=OUT/'Environments-2.9.1.html' if '--comparison' in sys.argv else None
    reuse=OUT/'TrackAtlas.html' if '--reuse-photos' in sys.argv else None
    export('--roads' in sys.argv,'--photos' in sys.argv,comparison=gallery,reuse=reuse,
           driving='--driving-photos' in sys.argv or bool(reuse and (OUT/GALLERY).is_dir() and '--roads' in sys.argv))
