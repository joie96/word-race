"""Tileable volumetric cloud field and light transmittance for the sky cities.
Creates one RGB8 3D texture. Z points to the top of the atmosphere. The two
light channels approximate the different solar directions on the courses.
"""
from pathlib import Path
import numpy as np
from struct import pack

N,H=144,72
rng=np.random.default_rng(34910)
def smooth(t):
    x=np.clip(t,0.,1.)
    return (3.-2.*x)*x*x

def noise(n):
    m=max(3,n//2)
    a=rng.random((m,n,n),dtype=np.float32)
    for count in (N,N,H):
        s=np.arange(count,dtype='f')*(a.shape[-1]/count)
        i=s.astype('i')
        t=smooth(s-i)
        a=np.moveaxis(a[...,i]*(1.-t)+a[...,(i+1)%a.shape[-1]]*t,-1,0).astype('f')
    return a

def cells(n):
    # Distances to jittered points. The coarsest field approximates lobes
    # of rising air, finer octaves erode the silhouette.
    m=max(3,n//2)
    g=rng.random((m,n,n,3),dtype=np.float32)*.85+.075
    d,z,x=np.ogrid[:H,:N,:N]
    a,b,c=(d*m/H).astype('f'),(z*n/N).astype('f'),(x*n/N).astype('f')
    i,j,k=a.astype('i'),b.astype('i'),c.astype('i')
    a-=i;b-=j;c-=k
    best=np.ones((H,N,N),'f')*2.
    for u,v,w in np.ndindex(3,3,3):
        q=g[(i+u-1)%m,(j+v-1)%n,(k+w-1)%n]
        dist=(q[...,0]-a+u-1)**2+(q[...,1]-b+v-1)**2+(q[...,2]-c+w-1)**2
        np.minimum(best,dist,out=best)
    return 1.-np.sqrt(best)

def transmit(shape,dx,dz):
    # Continuous offsets, up to 17 voxels between the sample and cloud rim.
    mask=smooth((shape-.482)/.187)
    total=np.zeros_like(mask)
    for step in (1,2,3,4,6,9,13,17,23):
        shadow=np.roll(mask[step:],(-round(dz*step),-round(dx*step)),axis=(1,2))
        total[:-step]+=shadow*.319
    return np.exp(-total)

def build():
    field=(.286*noise(4)+.241*noise(9)+.126*noise(21)+.063*noise(44)+.023*noise(92)
          +.174*cells(7)+.096*cells(23)+.049*cells(48))
    t=np.arange(H,dtype='f')[:,None,None]/H
    field=.521+(field-.519)*1.32
    field-=.26*(1.-smooth(t/.36))+.37*smooth((t-.591)/.395)
    data=np.stack((field,transmit(field,-.8,-.49),transmit(field,.26,1.5)),axis=-1)
    data=np.clip(np.rint(data*255.),0.,255.).astype('uint8')
    path=Path(__file__).resolve().parents[1]/'Game/assets/data/cloud.vap'
    path.write_bytes(pack('<4s3I',b'VAP1',N,N,H)+data.tobytes())
    print(path,data.shape,data.mean((0,1,2)))

if __name__=='__main__':build()
