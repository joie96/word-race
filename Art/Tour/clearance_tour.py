"""Blender background audit for the tour. Include both per-track detail kits."""
from pathlib import Path
import sys, json, functools
import numpy as np
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent),str(HERE.parent/'Environment')]
from plan import load, calendar
from mesh_table import MeshTable
import clearance as cl  # opens Worlds.blend and accounts for animated props

@functools.lru_cache(None)
def component(kit,names):
    glb=MeshTable(cl.RES/'Scenery'/'Detail'/(kit+'.glb'))
    pieces=[]
    faces=[]
    base=0
    for name in names:
        vs,fs=glb.geometry(name) if name in glb.shapes else cl.lib[name]
        pieces.append(vs)
        faces.append(np.asarray(fs,dtype=np.int32)+base)
        base+=len(vs)
    vs=np.vstack(pieces)
    return vs,np.vstack(faces).tolist(),np.stack([vs.min(0),vs.max(0)])

def detail(path,sightlines=()):
    head,raw=cl.parse(path)
    rows=raw.reshape(-1,15).astype(float)
    verts,tris,links,meta=cl.driving_zone(head,rows,sightlines)
    zone=cl.mesh(verts,tris)
    low=rows[:,:3].copy()
    margin=np.where(rows[:,10:11]!=0.,40.,np.maximum(rows[:,9:10]+7.,19.))
    upper=low+margin
    low-=margin
    if sightlines:
        points=cl.sight_centres(sightlines)
        low=np.vstack((low,points-9.))
        upper=np.vstack((upper,points+9.))
    # Include the actual two detail layers of the new roof meshes, not a
    # box around them. The rideable areas and landing camera traces pass
    # through their interiors, sometimes with a second lane above.
    import arcades
    for room,index,vs,fs in arcades.read(path.stem,True,sweep=True)[1]:
        collisions=cl.mesh(vs,fs.tolist()).overlap(zone)
        areas={}
        for _,k in collisions:
            i,j,area=meta[k]
            areas.setdefault((i,area),[]).append(j)
        for (i,area),samples in areas.items():
            e=head['links'][i]
            d=[round(e['begin']+float(s)/(e['count']-1)*(e['end']-e['begin']),1)
               for s in (min(samples),max(samples))]
            yield dict(name=room['title'],index=index,link=i,area=area,begin=d[0],end=d[1],
                       pos=room['origin'],layer='Passes')
    for ext in ('.decor','-collection.decor'):
        info,nums=cl.parse(cl.RES/'Scenery'/'Detail'/(path.stem+ext))
        offset=0
        for model,fields in info['models'].items():
            count=fields[0]
            source='Tour' if model in info.get('annex',[]) else info['kit']
            vs,fs,bounds=component(source,tuple(info.get('finishes',{}).get(model,[model])))
            centre=bounds.mean(0)
            radius=bounds[1]-centre
            group=nums[offset:offset+12*count].reshape(-1,4,3)
            offset+=12*count
            for index,a in enumerate(group):
                if model=='Orrery':
                    # The occupied sphere contains every orientation between
                    # animation frames, even against a narrow landing sightline.
                    radius_all=np.linalg.norm(vs,axis=1).max()*np.linalg.norm(a[:3],ord=2)
                    assert zone.find_nearest(tuple(a[3]),float(radius_all+.05))[0] is None,(path,model,index)
                p=centre@a[:3]+a[3]
                w=radius@abs(a[:3])
                if not ((upper[:,0]>p[0]-w[0])&(low[:,0]<p[0]+w[0])&
                        (upper[:,1]>p[1]-w[1])&(low[:,1]<p[1]+w[1])&
                        (upper[:,2]>p[2]-w[2])&(low[:,2]<p[2]+w[2])).any():continue
                hits=cl.mesh(vs@a[:3]+a[3],fs).overlap(zone)
                if not hits:continue
                sections={}
                for _,k in hits:
                    i,j,area=meta[k]
                    sections.setdefault((i,area),[]).append(j)
                for (i,area),samples in sections.items():
                    e=head['links'][i]
                    d=[round(e['begin']+float(s)/(e['count']-1)*(e['end']-e['begin']),1)
                       for s in (min(samples),max(samples))]
                    yield dict(name=model,index=index,link=i,area=area,begin=d[0],end=d[1],
                               pos=np.round(a[3].astype(float),1).tolist(),layer=ext)
        assert offset==len(nums)

if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    selected=[a for a in args if not a.startswith('--')]
    out=cl.OUT/'Review320'
    out.mkdir(exist_ok=True)
    sight=json.loads((out/'sight.json').read_text(encoding='utf-8')) if '--sightlines' in args else None
    report={}
    routes=load()
    active={i for row in calendar(routes) for i in row}
    for route in routes:
        if selected and route.key not in selected:continue
        if not selected and route.uid not in active:continue
        path=cl.RES/'roads'/(route.key+'.road')
        lines=sight[route.key] if sight is not None else []
        if sight is not None:
            record,_=cl.parse(path)
            assert len(lines)==2*sum(e['action']=='ramp' for e in record['links']),route.key
        hits=[] if '--only-live' in args else cl.check(path,sightlines=lines)+list(detail(path,lines))
        if '--live' in args or '--only-live' in args:
            from live_meshes import verify
            scene,raw=cl.parse(path)
            verts,tris,links,meta=cl.driving_zone(scene,raw.reshape(-1,15).astype(float),lines)
            hits.extend(verify(out/'MeshSurvey',route.key,scene,verts,tris,meta))
        report[route.key]=hits
        print(route.key,len(hits),sorted(set(h['name'] for h in hits)),flush=True)
        (out/'clearance.json').write_text(json.dumps(report,indent=2))
    assert report and (not selected or set(selected)==set(report))
    print(len(report),'tracks /',sum(map(len,report.values())),'intersections')
    if any(report.values()) and '--strict' in args:raise RuntimeError('Unresolved scenery conflicts')
