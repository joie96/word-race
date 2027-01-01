"""Tileable packed shader inputs. R: five octave turbulence, G: wisps, B: grain."""
from pathlib import Path
import numpy as np
from PIL import Image

rng=np.random.default_rng(1284)
def noise(n, dim=1024):
    p=np.arange(dim)*(n/dim)
    f=p%1
    f=f*f*(3-2*f)
    samples=rng.normal(size=(n,n))
    for _ in range(2):
        samples=(samples[:,p.astype(int)]*(1-f)+samples[:,(p.astype(int)+1)%n]*f).T
    return samples

layers=[noise(4*2**i) for i in range(9)]
def fractal(first,end):
    signal=sum(layers[i]*.57**(i-first) for i in range(first,end))
    return np.clip(128+signal*47,0,255)
pixels=np.stack([fractal(0,7),fractal(3,9),fractal(8,9)],axis=-1)
Image.fromarray(pixels.astype('uint8')).save(Path(__file__).resolve().parents[1]/'Game/assets/data/fields.png')
