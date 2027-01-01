"""Special stretches of an actual lap. Convert to each driver's odometer,
not just a fraction of the lap (which would move the loop after a fork).
"""
import numpy as np
from plan import norm
from pressure import SWIMMERS
from skyline import TARGETS
from track_catalog import road_features
from track_study import runs
from steep import COMPACT

LIFE={
    'GreenTurtle':'Sea turtle','MoonRay':'Manta ray','NightBells':'Glowing jellyfish',
    'Humpback':'Humpback whale','Coils':'Tentacles on the glass','Kraken':'Octopus'
}


def spirals(r,centreline):
    """Match each prescribed pitch to a full turn of the final centreline.
    Reject vertical loops (a yaw reversal) and turns at the wrong altitude.
    """
    if not r.survey:return
    steps=[(rad,h) for _,(form,rad,h) in sorted(r.survey.bends.items()) if form=='screw']
    if not steps:return
    tangent=np.gradient(centreline,axis=0)
    angle=np.unwrap(np.arctan2(tangent[:,2],tangent[:,0]))
    vertical=np.cumsum(norm(tangent[:,::2])<.7)
    last=-1
    for radius,rise in steps:
        # A woven ascent can start far to one side of the original
        # centre and finish straight under its own entry. Use its actual
        # swept angle and rise, not the circumference of the design circle.
        ideal=int(np.hypot(2.*np.pi*radius,rise))
        path=np.r_[0.,np.cumsum(np.abs(np.degrees(np.diff(angle))))]
        best=None
        for length in range(int(.72*ideal),int(2.32*ideal),3):
            turns=np.abs(np.degrees(angle[length:]-angle[:-length]))
            climb=centreline[length:,1]-centreline[:-length,1]
            steep=vertical[length:]-vertical[:-length]
            counter=path[length:]-path[:-length]-turns
            # Total minus net heading counts a corrective turn twice.
            # A single reverse sweep of up to 60° can occur mid-climb.
            valid=(steep==0)&(np.abs(turns-360)<4.)&(np.abs(climb-rise)<18.)&(counter<2.*60.)
            if last>=0:valid[:last+1]=False
            where=np.flatnonzero(valid)
            if not len(where):continue
            cost=abs(turns[where]-360.)+1.5*abs(climb[where]-rise)+.46*counter[where]+abs(length-ideal)*.049
            i=int(cost.argmin())
            start=int(where[i])
            trial=(cost[i],start,start+length,counter[start])
            if best is None or trial<best:best=trial
        assert best is not None,(r.key,radius,rise)
        cost,start,last,reversal=best
        title='Climbing spiral' if rise>0 else 'Descending spiral'
        if reversal>22.:title+=' with a reverse curve'
        yield title,start,last,'spiral'


def maneuvers(header, poses, world):
    """Locate uncommon lines on both the original and new tracks."""
    links=header['links']
    features=road_features(header,poses,world)
    for i in features['sideways']:
        data=poses[i]
        step=links[i]['length']/(len(data)-1)
        for a,b in runs((np.abs(data[:,7])<.25)&(np.abs(data[:,4])<.42)):
            if (b-a)*step>=70:
                yield i,'Sideways section',float(a*step),float(min(links[i]['length'],b*step)),'sideways'
    for i in features['fork']:
        entry=links[i]['length']
        names=[]
        if i in features['ramp_pair']:names.append('Twin ramps')
        if i in features['tilted_fork']:names.append('Banked')
        if i in features['sloped_fork']:names.append('Uphill' if poses[i][-1,4]>0 else 'Downhill')
        if i in features['triple']:names.append('Three ways')
        if i in features['upside_fork'] and not header.get('tour'):names.append('Inverted')
        if names:
            title=' · '.join(names)
            if 'Twin ramps' not in names and 'Three ways' not in names:
                title='Fork · '+title
            yield i,title,max(0.,entry-62.),entry,'junction'
    for i,_,_,_ in header.get('tour',{}).get('nested',[]):
        length=links[i]['length']
        if i not in features['upside_fork']:
            yield i,'Second fork',max(0.,length-62.),length,'junction'


def survey(r,header,world,centreline):
    roads=header['links']
    base=header['path']
    odometer=np.cumsum([0.]+[roads[i]['length'] for i in base])
    progress=[0.]+[roads[i]['end'] for i in base]
    # Some landmarks span both lanes. Others are attached to a specific
    # ribbon and must disappear when the selected route bypasses them.
    across=[]
    along=[]
    for label,a,b,tag in spirals(r,centreline):
        across.append((label,*np.interp([a,b],odometer,progress),tag))
    tricks=header['tour'].get('tricks',[])
    for kind,i,a,b in tricks:
        titles={'loop':'Loop','mirror':'Inverted','cliff':'Upward vertical hairpin',
                'well':'Downward vertical hairpin','lift':'Steep climb','dive':'Dive shaft'}
        title=titles[kind]
        if kind in ('cliff','well') and COMPACT.get(r.key,(-1,))[0]==i:
            title='Tight vertical hairpin '+('upward' if kind=='cliff' else 'downward')
        if kind=='loop':
            pair=sorted(x for tag,j,x,y in tricks if tag=='loop' and i==j)
            if len(pair)>1:title=f'Tight double loop · {pair.index(a)+1}'
        along.append((title,i,a,b,kind))
        if kind=='mirror':
            lower=next(path for path in header['tour']['alt'] if path[0]==i+1)
            scale=sum(roads[j]['length'] for j in lower)/roads[i]['length']
            progress=0.
            for j in lower:
                x=max(0.,a*scale-progress)
                y=min(roads[j]['length'],b*scale-progress)
                if x<y:along.append(('Under the elevated track',j,x,y,kind))
                progress+=roads[j]['length']
    for i,a,b in header['tour'].get('necks',[]):
        along.append(('Bottleneck',i,a,b,'narrows'))
    for i in header['tour'].get('inverted',[]):
        along.append(('Inverted fork',i,0.,roads[i]['length'],'inverted'))
    locks={i for *_,exits in header['switches'] for i in exits}
    for i,*landing in header['tour'].get('half',[]):
        name='Half ramp · Fire wheel' if i in locks else 'Half ramp · Open'
        along.append((name,i,0.,roads[i]['length'],'lip'))
    for i,a,b,row in header['tour'].get('frost',{}).get('links',[]):
        along.append(('Ice patches',i,a,b,'ice'))
    for at,h,d in TARGETS.get(r.key,[]):
        across.append(('Mountain peak',at,at+130.,'view'))
    if 'sandstone' in world:
        at=world['sandstone']['station']
        across.append(('Rock arch',at-40.,at+26.,'view'))
    if 'spring' in world:
        at=world['spring'][-1]
        across.append(('Frozen lake' if r.key.startswith('e') else 'Oasis shore',at-70.,at+70.,'view'))
    if 'calderas' in world:
        at=next(x for name,x in world['landmarks'] if name=='Vulcan')
        across.append(('Volcano',at-120.,at+65.,'view'))
    if 'hunt' in world:
        i=world['hunt']['air']
        across.append(('T. rex',roads[i]['begin'],roads[i]['end'],'wild'))
    if r.key in SWIMMERS:
        species,at,*_=SWIMMERS[r.key]
        across.append((LIFE[species],at-125.,at+16.,'wild'))
    if 'special_dive' in world:
        animal=world['special_dive']
        i=animal['road']
        at=roads[i]['begin']+(roads[i]['end']-roads[i]['begin'])*animal['metre']/roads[i]['length']
        if animal['model']=='Coils':
            across.append((LIFE['Coils'],at,roads[i]['end'],'wild'))
        else:
            across.append((LIFE[animal['model']],at-90.,at+24.,'wild'))

    return across,along
