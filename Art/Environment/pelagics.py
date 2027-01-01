"""Preserve both CC0 meshes and add the skinning weights in UV2.
The whale swims along +Z and flexes dorsoventrally from the tail stock.
The octopus breathes from the mantle while each free arm moves out of phase.
"""
import numpy as np
from mint_surface import surface
from tyrant import export


def smooth(a, b, x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def prepare(key, asset):
    v,n,uv,triangles=surface(key,asset)
    x,y,z = v.T
    if key=='humpback-whale':
        # The supplied static pose banks steeply toward the surface.
        ang=.365
        rot=np.array([[1.,0.,0.],[0.,np.cos(ang),-np.sin(ang)],[0.,np.sin(ang),np.cos(ang)]])
        v,n=v@rot.T,n@rot.T
        x,y,z = v.T
        tail = smooth(-.04,-.96,z)
        weight = smooth(.24,.62,abs(x))*smooth(-.28,.01,z)*smooth(.69,.33,z)
    else:
        tail = smooth(.29,-.68,y)+smooth(.42,.85,abs(x))*smooth(.61,.11,y)
        tail = np.minimum(1.,tail)
        weight = smooth(.0,.63,y)
    print(asset, v.min(0).round(3), v.max(0).round(3))
    export(np.column_stack((v,n,uv,tail,weight)),triangles,asset,asset,'pelagics.py')


if __name__=='__main__':
    prepare('humpback-whale','Humpback')
    prepare('tentacled-sea-monster','Kraken')
