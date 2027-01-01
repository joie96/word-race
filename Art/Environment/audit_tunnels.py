"""Identify rock triangles that break through the lining above the road."""
import sys
import numpy as np
from pathlib import Path
art=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(art))
sys.path.insert(0,str(art/'Environment'))
from clearance import lib,mesh,strip,parse,RES,tunnel_shell,driving_zone,OUTCROP
from audit_specimens import stream,arrangements,FOLDER
from habitat import Library

def landscape_models(key,meta,src):
    # The native atlas meshes have different proportions and LODs from the
    # original Blender rocks. Test the final transforms after slope fitting.
    native=arrangements()
    entries=sorted(p for p in FOLDER.glob(key+"-*.poses")
                   if p.stem.split('-',1)[1] in native)
    assert entries or key not in ('clng','ed1','ed2','om1'),"Run test_specimens.gd --specimen-layout first"
    stamps=0
    # A crown on a suitable ledge replaces one original shape without
    # moving its anchor. Discard its former mesh for this test only.
    crests={"SnowCrest":"Moraine","CoolColumns":"BasaltOrgan"}
    skipped={}
    for path in entries:
        name=path.stem.split('-',1)[1]
        asset,roles,_=native[name]
        if roles!=["stone"]:continue
        placed=np.fromfile(path,dtype='<f4').reshape(-1,4,3)
        if name in crests:
            # Compare numbers. Multiplication by the identity when reading a
            # batch can turn negative zero into positive zero.
            skipped[crests[name]]={tuple(p.ravel()) for p in placed}
            assert len(skipped[crests[name]])==len(placed)
        else:
            stamps+=len(placed)
        levels=stream(asset+"-stone")[1]
        yield name,placed,levels,set()
        if name in ("SandSlabs","GneissBank"):
            coarse=np.fromfile(path.with_suffix(".coarse"),dtype='<f4').reshape(-1,4,3)
            assert len(coarse)==len(placed)
            yield name+" low",coarse,levels,set()
    shapes={"clng":("Scree","Tor","Boulder"),"ed1":("Scree","Tor","Boulder"),"ed2":("Scree","Tor","Boulder"),"om1":("Scree",)}
    assert stamps==sum(meta["table"].get(t,0) for t in shapes.get(key,())),key+" stale native placements"
    offset=0
    for name,count in meta["table"].items():
        instances=src[offset:offset+count*12].reshape(-1,4,3)
        offset+=count*12
        if name in shapes.get(key,()):continue
        if name not in OUTCROP and name not in ("Spires","Scree","Palm","Canopy","Banana","RainTree","Kapok","HighAlbizia","HighKapok","Strangler","Bore"):continue
        yield name,instances,[lib[name]],set()
    # Detailed crystals and lava columns are separate .decor placements.
    # Check every LOD against the lining, even the one used by a far view.
    props,raw=parse(RES/"Scenery"/"Detail"/(key+".decor"))
    kit=Library(RES/"Scenery"/"Detail"/(props["kit"]+".glb"))
    offset=0
    for name,row in props["models"].items():
        instances=raw[offset:offset+row[0]*12].reshape(-1,4,3)
        offset+=row[0]*12
        if name not in ("Serac","Moraine","ChalkLedge","BasaltOrgan","ReefPlinth","ChimneySponge",
                        "WetBank","Acacia","NileAgave","ShaleSteps","CometLily","SolarLily"):continue
        originals=[name]+[name+"_Form"+str(x) for x in range(1,4)]
        forms=[kit.geometry(n) for n in originals if n in kit.shapes]
        assert len(forms) in (1,4),name
        excluded=set()
        if name in crests.values():
            assert name in skipped,"Run test_specimens.gd --specimen-layout after changing the ledges"
            excluded={i for i,pose in enumerate(instances) if tuple(pose.ravel()) in skipped[name]}
            assert len(excluded)==len(skipped[name]),key+"/"+name+" stale crest placements"
        yield name,instances,[(v,f.tolist()) for v,f in forms],excluded


def arcades(meta,src):
    # The orange portals lie over several lanes. The road tube records
    # do not describe them. Their actual side walls and ceiling are the
    # first four panels per span of the hand-modelled arcade.
    offset=0
    for name,count in meta["table"].items():
        rows=src[offset:offset+count*12].reshape(-1,4,3)
        offset+=count*12
        if name not in ("IceArcade","IceArcadeEast"):continue
        v,f=lib[name]
        # Filter out the feet buried below ground and all trim. Inside
        # panels have a span of 4.7 m and run from road height to ceiling.
        tri=v[np.asarray(f)]
        bounds=np.ptp(tri,axis=1)
        panels=(bounds[:,2]>4.69)&(bounds[:,2]<4.71)&(bounds[:,0]>3.7)
        assert np.count_nonzero(panels)==19*8,(name,np.count_nonzero(panels))
        faces=np.asarray(f)[panels].tolist()
        # A peak can enter beside the guardrail from below, missing both
        # side panels. Close the swept profile at their foot as well.
        bottom=tri[panels].reshape(-1,3)
        bottom=np.unique(bottom[np.abs(bottom[:,1]+1.43)<.01],axis=0)
        bottom=bottom[np.lexsort((bottom[:,0],np.round(bottom[:,2],3)))]
        assert len(bottom)==40 and np.all(bottom[::2,0]<0.) and np.all(bottom[1::2,0]>0.),name
        faces.extend((np.array(strip(20,2))+len(v)).tolist())
        v=np.vstack((v,bottom))
        for row in rows:
            corners=v@row[:3]+row[3]
            yield name,corners.min(axis=0),corners.max(axis=0),mesh(corners,faces),row


def tubes(links,meta):
    hulls=[]
    for e,first,last,mode in meta['tubes']:
        p,n,shell=tunnel_shell(links,e,first,last,mode)
        # Match the wall above the road and the visible shoulders. The
        # undercroft below a solid deck is often deliberately backfilled.
        up=links[e][1][first:last+1]
        height=np.sum((shell.reshape(-1,n+1,3)-p[:,None,:])*up[:,None,:],axis=2)
        faces=np.array(strip(len(p),n+1),dtype=np.int32)
        ids=np.where(height.ravel()[faces].max(axis=1)>-.33)[0]
        if len(ids)==0:continue
        hollow=mesh(shell,faces[ids].tolist())
        hulls.append((e,first,last,mode,shell.min(axis=0),shell.max(axis=0),hollow,ids//(2*n),p,up))
    return hulls

def check(key):
    meta,src=parse(RES/"Scenery"/(key+".scape"))
    arches=list(arcades(meta,src))
    if not meta["tubes"] and not arches:return []
    head,raw=parse(RES/"roads"/(key+".road"))
    _,_,links,_=driving_zone(head,raw.reshape(-1,15).astype(float))
    walls=tubes(links,meta)
    reports=[]
    for name,instances,forms,omitted in landscape_models(key,meta,src):
        points=np.vstack([v for v,t in forms])
        a,b=points.min(axis=0),points.max(axis=0)
        for i,m in enumerate(instances):
            if i in omitted:continue
            center=(a+b)*.5@m[:3]+m[3]
            span=(b-a)*.5@np.abs(m[:3])
            for gate,lo,hi,hull,frame in arches:
                if np.any((lo>center+span)|(hi<center-span)):continue
                for level,(v,f) in enumerate(forms):
                    w=v@m[:3]+m[3]
                    hits=mesh(w,f).overlap(hull)
                    if not hits:continue
                    xyz=w[np.asarray(f)[[a for a,_ in hits]]].mean(axis=1)-frame[3]
                    depth=-float((xyz@frame[2]).mean())
                    reports.append([key,name,i,level,gate,round(depth,2),len(hits),m[3].round(1).tolist()])
                    break
            for e,first,last,mode,lo,hi,hull,edges,p,up in walls:
                # The second entrance on the far side is a freestanding
                # framework that intentionally shares sections with the rock.
                if name=="Bore" and mode!=14:continue
                if np.any((lo>center+span)|(hi<center-span)):continue
                for level,(v,f) in enumerate(forms):
                    w=v@m[:3]+m[3]
                    hits=mesh(w,f).overlap(hull)
                    if not hits:continue
                    k=[edges[j]for i2,j in hits]
                    indices=np.array([i2 for i2,j in hits])
                    vtx=w[np.asarray(f)[indices]].mean(axis=1)
                    height=((vtx-p[k])*up[k]).sum(axis=1)
                    link=head['links'][e]
                    pos=link['begin']+(link['end']-link['begin'])*(first+np.mean(k))/(link['count']-1)
                    reports.append([key,name,i,level,e,mode,int(pos),len(hits),round(float(max(height)),2),m[3].round(1).tolist()])
                    break
    return reports

def recess(key,collisions):
    """Lower only the offending clusters at their existing horizontal anchor.
    Test the whole shape in each form against every wall and road. Leave
    other props, placement order and all route data intact.
    """
    import struct
    from setting import Setting
    eligible={(name,i) for _,name,i,*_ in collisions if name in ("Serac","BasaltOrgan")}
    if not eligible:return
    path=RES/"Scenery"/"Detail"/(key+".decor")
    buf=bytearray(path.read_bytes())
    cursor=8+struct.unpack_from("<I",buf,4)[0]
    props,raw=parse(path)
    kit=Library(path.parent/(props["kit"]+".glb"))
    meta,src=parse(RES/"Scenery"/(key+".scape"))
    head,rays=parse(RES/"roads"/(key+".road"))
    _,_,links,_=driving_zone(head,rays.reshape(-1,15).astype(float))
    obstacles=[g[3] for g in arcades(meta,src)]+[d[6] for d in tubes(links,meta)]
    geometry={}
    scene=Setting(key,geometry)
    for name,(count,size,mode,shadow) in props["models"].items():
        poses=np.frombuffer(buf,dtype="<f4",count=count*12,offset=cursor).reshape(-1,4,3)
        cursor+=count*48
        if not any(n==name for n,i in eligible):continue
        labels=[name]+[name+"_Form"+str(x) for x in range(1,4)]
        parts=[s for s in labels if s in kit.shapes]
        for s in parts:
            v,f=kit.geometry(s)
            geometry[s]=v,f,size,mode,shadow
        def clear(pose):
            for s in parts:
                v,f=geometry[s][:2]
                surface=mesh(v@pose[:3]+pose[3],f.tolist())
                if any(surface.overlap(obstacle) for obstacle in obstacles):return False
                if not scene.safe(s,pose):return False
            return True
        for index,pose in enumerate(poses):
            if (name,index) not in eligible:continue
            base=float(pose[3,1])
            for step in range(1,33):
                pose[3,1]=base-step*.25
                if not clear(pose):continue
                pose[3,1]-=.19
                if not clear(pose):continue
                print(key,name,index,"lowered by",round(base-float(pose[3,1]),2),"m")
                break
            else:raise ValueError((key,name,index,"needs manual check"))
    assert cursor==len(buf) and path.read_bytes()[cursor-raw.nbytes:]==raw.tobytes()
    # Make the replacement only when all candidates passed the checks.
    target=path.with_suffix(".fitting")
    with target.open("xb") as file:file.write(buf)
    target.replace(path)


if __name__=="__main__":
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    keys=[key for key in args if not key.startswith("--")]
    failures=[]
    for key in keys or sorted(p.stem for p in (RES/'roads').glob('*.road')):
        hits=check(key)
        if hits and "--fit" in args:
            recess(key,hits)
            hits=check(key)
        for row in hits:print('WALL',*row,flush=True)
        print(key,len(hits),'wall intrusions',flush=True)
        failures.extend(hits)
    if '--strict' in args:assert not failures,len(failures)
