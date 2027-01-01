"""Audit the entire timber yard, including its driven shafts and log carriers.

Run with Blender in background mode. Read the actual delivered models and
placements. Joint tests cover pairs of mesh levels because the renderer
can simplify a trunk independently of the adjacent supporting machinery.
"""
from pathlib import Path
import sys
import numpy as np

HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]
from clearance import parse,driving_zone,mesh,RES
from roads import Graph,UP
from mill_sites import racks,cutters
from setting import Setting,OUT,read
from audit_footings import connected,clusters,portions
from mesh_table import MeshTable


def wheel(m):
    # A closed solid of revolution for the nut, hub and cutting circle.
    # Allow for polygon chord error plus clearance beyond the tooth tips.
    radii=[(0.,1.78),(2.42,1.78),(2.42,1.4),(4.33,1.4),(4.33,.63),(14.03,.63)]
    profile=np.array([(-q,r) for r,q in radii]+[(q,r) for r,q in radii[::-1]])
    v=np.array([[r*np.cos(w),r*np.sin(w),z] for z,r in profile for w in np.arange(72)*np.pi/36.])
    f=np.array([[i*72+j,i*72+(j+1)%72,(i+1)*72+j] for i in range(len(profile)-1) for j in range(72)])
    g=np.array([[(i+1)*72+(j+1)%72,i*72+(j+1)%72,(i+1)*72+j] for i in range(len(profile)-1) for j in range(72)])
    return mesh(v@m[:3]+m[3],np.vstack([f,g]).tolist())


def transform(p,scale,d):
    return np.vstack([np.asarray([np.cross(d,UP),UP,-d])*scale,p])


def agree(poses,expected):
    assert poses.shape==np.shape(expected) and np.max(np.abs(poses-expected))<.00012


def covers(scene):
    data,raw=read(OUT/'vj1.decor')
    offset=0
    for name,(count,*_) in data["models"].items():
        if name=="RipHousing":
            fitted=raw[offset:offset+12*count].reshape(-1,4,3)
            agree(fitted,scene.anchors('SawMotor')[[0,1,3]])
            return fitted
        offset+=12*count
    raise AssertionError("Missing drive covers")


def check_feet(scene,v,faces):
    parts=list(portions(v,faces))
    tags=clusters(parts)
    feet=[]
    for i,(piece,_,low,high) in enumerate(parts):
        if low[1]<-60.:
            assert high[1]>45.
            for stride in (1,2):
                floor=scene.land.heights(piece[:,[0,2]],stride)
                assert np.min(piece[:,1]-floor)<-.02,("floating column",stride,low,high)
            feet.append(tags[i])
    assert len(feet)==94 and set(tags)==set(feet),("disconnected mill element",len(feet),len(set(tags)))
    print(len(parts),"pieces in",len(set(tags)),"grounded groups with",len(feet),"posts")


def check():
    world=MeshTable(RES/"Scenery/Worlds.glb")
    detail=MeshTable(OUT/"Orchard.glb")
    scene=Setting("vj1",{})
    links=Graph('vj1').links
    for key in ("Ripsaw","SawMotor"):
        agree(scene.anchors(key),[transform(*item) for item in cutters(links)])
    for key,index in (("LogRollers",1),("Lumber",0)):
        agree(scene.anchors(key),[transform(pair[index],*pair[2:]) for pair in racks(links)])
    head,raw=parse(RES/'roads/vj1.road')
    v,t=driving_zone(head,raw.reshape(-1,15).astype(float))[:2]
    road=mesh(v,t)
    wheels=[wheel(m) for m in scene.anchors('Ripsaw')]
    hulls=covers(scene)

    def geometry(name,level,m):
        book=detail if name=="RipHousing" else world
        points,f=book.geometry(name+('_Form'+str(level) if level else ''))
        p=points@m[:3]+m[3]
        b=mesh(p,f.tolist())
        assert not b.overlap(road),("road conflict",name,level,m[3])
        return b,p,f

    def collisions(b):
        return [i for i,w in enumerate(wheels) if b.overlap(w)]
    for i,w in enumerate(wheels):
        assert not w.overlap(road) and not any(w.overlap(near) for near in wheels[:i])
    covers_by_motor={}
    for i,m in zip((0,1,3),hulls):
        cap=geometry("RipHousing",0,m)[0]
        assert not collisions(cap),("blade enters cover",i)
        covers_by_motor[i]=cap

    structure=scene.anchors("Sawmill")[0]
    roof=geometry("MeshCeiling",0,structure)[0]
    assert not collisions(roof)
    halls=[]
    bodies=[]
    stands=[]
    drives=[]
    blades=[]
    for level in range(4):
        print("Mill detail",level)
        for name in ('LogRollers','SawMotor','Ripsaw'):
            key=name+('_Form'+str(level) if level else '')
            v,f=world.geometry(key)
            connected(v,f,key)
            if name=="Ripsaw":
                r=np.linalg.norm(v[:,:2],axis=1)
                z=np.abs(v[:,2])
                assert 13.82<r.max()<13.86
                assert z.max()<1.74 and z[r>2.36].max()<1.36 and z[r>4.26].max()<.58
        hall,p,f=geometry("Sawmill",level,structure)
        check_feet(scene,p,f)
        assert not collisions(hall) and roof.overlap(hall)
        halls.append(hall)
        bodies.append([])
        stands.append([])
        for i,(b,r) in enumerate(zip(scene.anchors("Lumber"),scene.anchors("LogRollers"))):
            logs,p,f=geometry("Lumber",level,b)
            support=geometry("LogRollers",level,r)[0]
            assert not collisions(support),("cutting metal",level,i)
            assert collisions(logs)=={6:[0],7:[2],8:[2]}.get(i,[]),("wood cutting",level,i,collisions(logs))
            group=[piece for _,piece,_,_ in portions(p,f)]
            assert len(group)==4 and not any(g.overlap(h) for j,g in enumerate(group) for h in group[:j]),("timber",level,i)
            bodies[-1].append(group)
            stands[-1].append(support)
        drives.append([])
        blades.append([])
        for i,m in enumerate(scene.anchors("SawMotor")):
            motor,p,f=geometry("SawMotor",level,m)
            for stride in (1,2):
                assert np.min(p[:,1]-scene.land.heights(p[:,[0,2]],stride))<-.02
            assert collisions(motor)==[i],("drive interference",i,level)
            for j,cap in covers_by_motor.items():
                assert bool(cap.overlap(motor))==(i==j),("shroud",i,j,level)
            drives[-1].append(motor)
            blades[-1].append(geometry("Ripsaw",level,m)[0])
    contacts=0
    for a in range(4):
        for b in range(4):
            for i,stand in enumerate(stands[b]):
                assert stand.overlap(halls[a]),("detached conveyor",i,a,b)
                for log in bodies[a][i]:
                    assert log.overlap(stand) and not log.overlap(halls[b]),("unsupported log or obstructed portal",i,a,b)
                    contacts+=1
                for m in drives[a]:
                    assert not stand.overlap(m)
            for i,spindle in enumerate(drives[a]):
                assert spindle.overlap(blades[b][i]),("staff",i,a,b)
                assert not any(spindle.overlap(other) for other in drives[b][:i])
    assert contacts==36*16
    print(contacts,"supported logs across 16 LOD pairings, 4 swept blades, both terrain grids clear")


if __name__=="__main__":
    check()
