"""Audit plants, reefs, machinery and mountain ledges near the race.

Open the exported GLBs, not the in-memory Blender drafts. Test the original
placements, wind excursion, folded contours and every explicit index buffer.
The separate motion sheets and attached trees are checked by audit_specimens.
"""
from pathlib import Path
import sys
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from habitat import Library
from setting import COURSES, OUT, Setting, read


def rotating_parts(name,v,f,chart):
    # The blades spin inside the stationary throat. Enclose their entire
    # path by a cylinder circumscribed about the tips. Its two caps also
    # catch a road passing through the housing along the axis.
    faces=f.tolist()
    points=v.tolist()
    pivots=np.unique(chart,axis=0)
    assert len(pivots)==(2 if name=="VortexCap" else 3)
    assert (np.ptp(chart[f],axis=1)==0.).all(),name+" mixed axes"
    n=32
    for pivot in pivots:
        if np.all(pivot==0.):continue
        rotating=v[(chart==pivot).all(1)]
        flat=name=="VortexCap"
        plane=(0,2) if flat else (0,1)
        along=1 if flat else 2
        origin=np.zeros(2) if flat else pivot
        maximum=np.linalg.norm(rotating[:,plane]-origin,axis=1).max()
        radius=(maximum+.013)/np.cos(np.pi/n)
        lo=rotating[:,along].min()-.012
        hi=rotating[:,along].max()+.012
        k=len(points)
        for z in (lo,hi):
            for i in range(n):
                t=i*2*np.pi/n
                x,y=origin+radius*np.array([np.cos(t),np.sin(t)])
                points.append([x,z,y] if flat else [x,y,z])
        for i in range(n):
            a,b=k+i,k+(i+1)%n
            faces.extend([[a,b,b+n],[b+n,a+n,a]])
            if 0<i<n-1:faces.extend([[k,b,a],[k+n,a+n,b+n]])
    return np.asarray(points),np.asarray(faces)


def review(key,kit,selected,library):
    models={}
    scene=Setting(key,models)
    info,raw=read(OUT/(key+'.decor'))
    assert info['course']==key and info['kit']==kit
    poses=raw.reshape(-1,4,3)
    checks=cursor=0
    issues=[]
    for name,(count,size,mode,shadow) in info["models"].items():
        group=poses[cursor:cursor+count]
        cursor+=count
        if name not in selected:continue
        for level in range(1 if name in {"GardenIsland","GrowBed","GreenhousePot","SkyGarden"} else 4):
            label=name+("_Form"+str(level) if level else "")
            v,f=library.geometry(label)
            assert np.isfinite(v).all() and len(f)>0 and f.max()<len(v)
            if name in ("CometLily","SolarLily","ChimneySponge"):
                chart=library.table(library.shapes[label]["attributes"]["TEXCOORD_1"])
                assert np.isfinite(chart).all() and np.allclose(chart.min(0),0.,atol=.001)
                assert np.allclose(chart.max(0),1.,atol=.001)
                if name=="ChimneySponge":
                    # The normal map must not be stretched backwards at the seam.
                    assert np.ptp(chart[f,0],axis=1)[(chart[f,1].max(1)<.999)].max()<=.126
            if name in ("HeatExchanger","VortexCap","PortalIntake"):
                chart=library.table(library.shapes[label]["attributes"]["TEXCOORD_1"])
                v,f=rotating_parts(name,v,f,chart)
            models[label]=v,f,size,mode,shadow
            for index,pose in enumerate(group):
                checks+=1
                if not scene.safe(label,pose.astype(float)):
                    issues.append((key,label,index))
    expected=selected-{"vc2":{"GardenIsland"},"vj2":{"GreenhousePot"},"vj1":{"SkyGarden"}}.get(key,set())
    assert cursor==len(poses) and expected==selected.intersection(models)
    print(key,checks,"clearance checks,",len(issues),"issues",flush=True)
    for problem in issues:print(problem,flush=True)
    return issues


if __name__=="__main__":
    problems=[]
    for group,names in [('sunbird',{'NileAgave'}),
                        ('orchard',{'GreenhousePot','GrowBed','SkyGarden'}),
                        ('voyager',{'CometLily','SolarLily'}),
                        ('zephyr',{'GardenIsland','PortalIntake'}),
                        ('reactor',{'HeatExchanger','VortexCap'}),
                        ('tundra',{'Serac','Moraine'}),
                        ('summit',{'BasaltOrgan'}),
                        ('pelagic',{'ChimneySponge','ReefPlinth'})]:
        kit=group.title()
        parts=Library(OUT/(kit+'.glb'))
        for code in COURSES[group]:
            if group=='summit' and code!='om2':continue
            problems+=review(code,kit,names,parts)
    if problems:raise RuntimeError(f"Geometry crossed the race envelope {problems[:12]}")
