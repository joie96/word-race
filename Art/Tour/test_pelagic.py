"""Read the actual GPU meshes written by test_pressure.gd --samples.
Check both native swim clips and the three large animated encounters against
the exterior of all road, fork, wall, ramp and flight envelopes.
"""
from pathlib import Path
import numpy as np
import json
from plan import ROOT,selected_routes,norm
from ribbon import Ribbon
from pressure import LOCKS,spans
from hulls import seeds

SRC=ROOT/'Build/Review320/Divers'

def bend(q,i,j,theta,cx=0.,cy=0.):
    x,y=q[:,i]-cx,q[:,j]-cy
    c,s=np.cos(theta),np.sin(theta)
    q[:,i]=cx+c*x-s*y
    q[:,j]=cy+s*x+c*y

def animate(kind,p,uv,t,sheet,clip):
    q=p.copy()
    if kind=='Humpback':
        bend(q,1,2,uv[:,0]*.342*np.sin(1.56*t+p[:,2]*2.83),.03,-.21)
        fin=(.15*np.sin(t*1.03+p[:,0]*.39)+.106)*uv[:,1]*np.sign(p[:,0])
        bend(q,0,1,fin,.17*np.sign(p[:,0]),-.03)
    elif kind=='Kraken':
        breath=np.sin(t*1.57-.67*p[:,1])
        phase=p[:,0]*3.3+p[:,2]*2.8+t*1.8-3.1*p[:,1]
        q[:,0]*=1.+.037*breath*uv[:,1]
        q[:,2]*=1.+.037*breath*uv[:,1]
        q[:,1]+=.023*breath*uv[:,1]
        q[:,0]+=uv[:,0]*.041*np.sin(phase)
        q[:,2]+=uv[:,0]*.072*np.cos(phase)
        q[:,1]+=uv[:,0]*.087*np.sin(phase*1.16)
    else:
        species,frames,period,w,h=clip
        frames=int(frames)
        phase=(.271*species+.175)%1.
        rate=(.74+.39*phase) if species==1 else (.591 if species==3 else (.68 if species==20 else .794))
        cycle=(phase+t*rate/period)%1.
        x,z=np.rint(uv).astype(int).T
        y=z*(frames+1)+int(cycle*frames)
        q[:]=sheet[y,x]+(sheet[y+1,x]-sheet[y,x])*((cycle*frames)%1.)
        clock=t*.51+phase*2.*np.pi
        if species==3:
            clock*=.358
            q+=[.39*np.cos(clock*.81),1.24*np.sin(clock)+.18*np.sin(cycle*2.*np.pi),.49*np.sin(clock*.71)]
        else:
            bend(q,0,2,np.sin(.873*clock)*(.113 if species==1 else .018))
            q+=np.array([.31*np.cos(clock*.74),.33*np.sin(clock),.58*np.sin(clock*.71)])*(1. if species==1 else .235)
    return q

def proximity(q,centres,drift=None):
    """Minimum distance to every sphere near this body. Motion of the four
    coiled arms is linear in two sine waves. Project onto the entire swept
    line per vertex so even the unsampled worst relative phases are covered.
    """
    maximum=1. if drift is not None else 0.
    qmin=q.min(axis=0)-maximum
    qmax=q.max(axis=0)+maximum
    dist=norm(np.maximum(centres[:,:3]-qmax,np.maximum(qmin-centres[:,:3],0.)))-centres[:,3]
    best=2000.
    if drift is not None:den=np.maximum(.00001,(drift*drift).sum(axis=1))
    for j in np.argsort(dist):
        if dist[j]>best:break
        row=centres[j]
        d=q-row[:3]
        if drift is not None:
            k=np.clip((d*drift).sum(axis=1)/den,-.922,.922)
            d-=drift*k[:,None]
        best=min(best,float(np.sqrt(np.einsum('ij,ij->i',d,d).min())-row[3]))
    return best

def check_fittings(key,p,drift):
    """Cover both directions of arm motion between every pair of frames.
    The housing and its raised rivets fit inside the circumscribed cylinder.
    Work in local fitting coordinates including its non-unit scale.
    """
    from sky_lanes import layout
    centres=p.mean(0)
    reach=norm(p-centres).max()+24.
    checked=0
    reserve=1000.
    for name,rows,box in layout(key):
        if name not in ('SealClamp','Pressure'):continue
        for m in rows[norm(rows[:,3]-centres)<reach]:
            inv=np.linalg.inv(m[:3])
            local=(p-m[3])@inv
            delta=norm(drift@inv)*.922
            radius=18.0 if name=='SealClamp' else 16.4
            height=max(abs(box[:,2]))
            axial=abs(local[:,2])-height
            radial=norm(local[:,:2])-radius
            gap=float((np.maximum(axial,radial)-delta).min())
            if gap<6.:checked+=1
            reserve=min(gap,reserve)
    print(key,checked,'nearby fittings, conservative arm reserve',round(reserve,3),'m')
    return checked>=3 and reserve>.4


def check(route):
    key=route.key
    rb=Ribbon(route);g=rb.build()
    plan=spans(rb,g)
    seed,_=seeds(rb,g,plan)
    with (SRC/(key+'.swim')).open('rb') as f:
        kind,n,period,clip=json.loads(f.readline())
        vertices=np.fromfile(f,'<f4',n*3).reshape(-1,3)
        uv=np.fromfile(f,'<f4',n*2).reshape(-1,2)
        rgba=np.fromfile(f,'<f4',n*4).reshape(-1,4)
        matrices=np.fromfile(f,'<f4').reshape(-1,4,3)
    sheet=None
    if clip:
        sheet=np.fromfile(SRC/(kind+'.frames'),'<f2').reshape(clip[-1],clip[-2],3).astype('f4')
    gap=5000.;top=-5000.
    if kind=='Coils':
        m=matrices[0]
        drift=(2.*rgba[:,:3]-1.)@m[:3]
        p=vertices@m[:3]+m[3]
        gap=proximity(p,seed,drift)
        assert check_fittings(key,p,drift)
        top=float((p[:,1]+.922*abs(drift[:,1])).max())
    else:
        for i,m in enumerate(matrices):
            t=period*i/(len(matrices)-1)
            p=animate(kind,vertices,uv,t,sheet,clip)@m[:3]+m[3]
            top=max(top,float(p[:,1].max()))
            gap=min(gap,proximity(p,seed))
    depth=plan['level']-top
    print(key,kind,n,'vertices /',round(gap,3),'m from hull /',round(depth,2),'m minimum depth',flush=True)
    return gap>.06 and depth>1.3

if __name__=='__main__':
    ok=[check(route) for route in selected_routes() if route.key in LOCKS]
    assert all(ok)
