"""Snow-capped peaks in the gaps between flying neighbourhoods.
Read the complete road, the scenery on both detail levels and the swept
envelopes of the final passenger timetable. Distances are in metres.
"""
import json, math, sys
import numpy as np
from climate import Survey
from sky_lanes import ASSETS, streets, flight_path

TARGETS = {
    # Metre of the reveal, target height above road, trail length to the peak.
    'w04':[(2250,157,690)],
    'w06':[(1327,155,657),(4167,164,607)],
    'w09':[(961,186,646),(6560,122,704)],
    'w10':[(7037,184,827)],
}
GAME=ASSETS.parent
# The conical support function below is convex. Checking the source vertices
# includes the faces and each native cut. The extra 4 m cover quantization.
TOP=717.
EDGE=43.
SPREAD=2.15


def occupied(key):
    _,lo,hi,xyz=streets(key)
    flight=(GAME/'world/flight_plan.gd').read_text(encoding='utf8')
    data=flight.split('"'+key+'":[',1)[1].split('\n\t]',1)[0].strip().rstrip(',')
    low=[lo]
    high=[hi]
    for lane in json.loads('['+data+']'):
        path,pad=flight_path(lane)
        i=np.arange(0,len(path),9)
        low.append(np.minimum.reduceat(path,i,axis=0)-pad)
        high.append(np.maximum.reduceat(path,i,axis=0)+pad)
    lo=np.vstack(low)
    hi=np.vstack(high)
    return lo,hi,(xyz[:,1].min()+xyz[:,1].max())*.5-205.


def visible(lo,hi,origin,q):
    # The companion ridge may be seen under a viaduct. Only reward views
    # with a clear sightline to the summit from both sides of the lead-in.
    t=q-origin
    inv=np.where(abs(t)>.00001,t,.00001)**-1
    a,b=(lo-origin)*inv,(hi-origin)*inv
    entry=np.maximum(.057,np.min([a,b],axis=0).max(1))
    leave=np.minimum(.97,np.max([a,b],axis=0).min(1))
    return not (entry<leave).any()


def design(key):
    survey=Survey(key)
    lo,hi,deck=occupied(key)
    # The lower apron disappears into the opaque body of the clouds.
    # Only the part above the bottom of the bank is visible.
    mask=hi[:,1]>deck-36.
    lo,hi=lo[mask],hi[mask]
    bottom=np.maximum(lo[:,1],deck-36.)
    result=[]
    rng=np.random.default_rng(1263+int(key[1:]))
    for d,height,reach in TARGETS[key]:
        candidates=[]
        for m in np.arange(max(40,d-740),min(survey.length-48.,d+731),26.):
            i=int(np.searchsorted(survey.stations,m))
            if i>=len(survey.frames) or survey.closed[i]:continue
            f=survey.frames[i]
            if f[7]<.67 or abs(f[4])>.28 or survey.links[survey.ids[i]]['air']:continue
            eye=f[:3]+f[6:9]*5.4-f[3:6]*8.
            heading=math.atan2(f[5],f[3])
            for side in (-1,1):
                for yaw in [.218,.312,.411,.505,.61]:
                    a=heading+yaw*side
                    for length in (reach-80,reach,reach+110,reach+225,reach+340,reach+460):
                        x,z=eye[::2]+length*np.array([math.cos(a),math.sin(a)])
                        if any(math.hypot(x-p[0],z-p[2])<430. for p in result):continue
                        y=eye[1]+height+length*np.clip(f[4],-.095,.086)*.73
                        # Keep the entire footprint below the bottom plane.
                        sy=(y-deck+134.)/714.
                        y0=y-TOP*sy
                        delta=np.maximum(0.,np.maximum(lo[:,0]-x,x-hi[:,0]))**2+np.maximum(0.,np.maximum(lo[:,2]-z,z-hi[:,2]))**2
                        intrusion=(np.sqrt(delta)-9.)/(EDGE+SPREAD*np.maximum(0.,y-bottom)/sy)
                        sx=min(.624,sy*.86,np.min(intrusion[bottom<y+3.]))
                        if sx<.19 or sx/sy<.39:continue
                        score=(sx/sy)**.93*772./length-.144*abs(m-d)/740.-.17*abs(yaw-.34)
                        candidates.append((score,m,i,eye,x,y,z,y0,sy,sx))
        if not candidates:raise ValueError((key,d,'no free shoulder'))
        candidates.sort(reverse=True,key=lambda v:v[0])
        score,m,i,eye,x,y,z,y0,sy,sx=candidates[0]
        best=-1.
        for value in candidates[:110]:
            weight,metre,at,_,xx,yy,zz,_,_,_=value
            if weight+.41<best:break
            for offset in (-21,-9,0,9,21):
                row=survey.frames[(at+offset)%len(survey.frames)]
                q=row[:3]+row[6:9]*5.4-row[3:6]*8.
                # Ignore the glass, rails and road immediately around the eye.
                if visible(lo,hi,q,np.array([xx,yy-43.,zz])):weight+=.082
            if weight>best:
                best=weight
                score,m,i,eye,x,y,z,y0,sy,sx=value
        angle=rng.uniform(-math.pi,math.pi)
        result.append([round(float(v),5) for v in (x,y0,z,angle,sx,sy,deck,m)])
        print(key,round(m),'top',np.round([x,y,z]),'reach',round(np.linalg.norm(eye-[x,y,z])),'scale',round(sx,3),round(sy,3),'view',round((best-score)/.082),len(candidates),flush=True)
    validate(key,result)
    return result


def validate(key,placed):
    lo,hi,deck=occupied(key)
    best=1.e6
    for x,y,z,yaw,sx,sy,water,m in placed:
        assert abs(deck-water)<.01 and sx/sy>=.389
        # A box entering a summit must overlap its widest section at the
        # bottom of the box. Road, banks and traffic are accounted for in
        # the boxes. Ignore triangles discarded below the moving cloud sheet.
        bottom=np.maximum(lo[:,1],deck-36.)
        mask=(hi[:,1]>deck-36.) & (bottom<y+TOP*sy+2.)
        delta=np.maximum(0.,np.maximum(lo[:,0]-x,x-hi[:,0]))**2+np.maximum(0.,np.maximum(lo[:,2]-z,z-hi[:,2]))**2
        pad=(EDGE+SPREAD*np.maximum(0.,TOP-(bottom-y)/sy))*sx
        gap=(np.sqrt(delta)-pad)[mask].min()
        assert gap>8.,(key,gap)
        best=min(best,gap)
    print(key,len(lo),'obstacle bounds, minimum reserve',round(best,2),'m')


if __name__=='__main__':
    dest=GAME/'world/skyline.gd'
    data={key:design(key) for key in TARGETS}
    s='extends RefCounted\n## Generated by Art/Tour/skyline.py. Placement, yaw, horizontal and vertical scale, deck, reveal.\nconst PEAKS := '+json.dumps(data,indent='\t')+'\n'
    if '--check' in sys.argv:
        assert dest.read_text(encoding='utf8')==s,'Stale alpine placements'
    elif not dest.exists() or dest.read_text(encoding='utf8')!=s:
        dest.write_text(s,encoding='utf8',newline='\n')
