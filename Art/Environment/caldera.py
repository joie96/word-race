"""Shape a volcanic island from Mint's CC0 terrain and drop the diorama
side walls. A round lip and two skirt weights in UV2 let each instance fit
both versions of the hillside without substituting a simplified model.
"""
import numpy as np
from mint_surface import surface
from tyrant import export


def smooth(a,b,x):
    r=np.clip((x-a)/(b-a),0.,1.)
    return r*r*(3.-2.*r)


def prepare():
    v,_,uv,tri=surface('volcano-with-lava-streams','Caldera',terrain=True)
    # Map the square to a disc. This preserves orientation, keeps the
    # radial drainage patterns, and gives every boundary point radius 1.
    x,y,z=v.astype(float).T
    a,b=x/.95,z/.95
    u,w=a*np.sqrt(1.-b*b*.5),b*np.sqrt(1.-a*a*.5)
    r=np.hypot(u,w)
    az=np.arctan2(w,u)
    n=(y-.119)/.501
    # Eroded flanks, staggered shelves and a depressed throat. Leave the
    # central pool horizontal so the lava stays seated in the depression.
    shoulder=smooth(.08,.27,r)*smooth(.92,.56,r)
    ridge=np.cos(13.*az+1.6*n+.25*np.sin(23.*r))
    corrugation=.048*ridge+.054*np.sin(6.*az+1.2*n)+.042*np.cos(5.*az-2.9*n)
    n+=shoulder*corrugation+.032*np.sin(n*36.)*smooth(.0,.63,r)
    n+=.027*(np.sin(8.*az)+.46*np.cos(17.*az))*smooth(.084,.11,r)*smooth(.35,.15,r)
    n-=.106*smooth(.104,.07,r)
    band=1.+shoulder*(.086*np.sin(5.*az+n*4.)+.074*ridge)
    xyz=np.column_stack((u*band,n,w*band))*50.
    rim=smooth(.29,.82,r)
    skirt=smooth(.80,.97,r)
    # The source contains a single top patch. Check the real topology
    # before relying on a closed rim at the mountain's foot.
    sides=np.sort(np.vstack((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]])),axis=1)
    edges,hits=np.unique(sides,axis=0,return_counts=True)
    assert hits.max()==2
    border=np.unique(edges[hits==1])
    assert np.min(skirt[border])>.999 and np.max(np.hypot(*xyz[:,::2].T))<50.001
    faces=xyz[tri]
    normal=np.cross(faces[:,1]-faces[:,0],faces[:,2]-faces[:,0])
    rows=np.zeros_like(xyz)
    for i in range(3):np.add.at(rows,tri[:,i],normal)
    rows/=np.maximum(1e-8,np.linalg.norm(rows,axis=1,keepdims=True))
    assert np.mean(rows[:,1])>.35
    print(len(border),'seam vertices. Summit',round(xyz[:,1].max(),2),'m.')
    export(np.column_stack((xyz,rows,uv,rim,skirt)),tri,'Caldera','Volcano','caldera.py')


if __name__=='__main__':prepare()
