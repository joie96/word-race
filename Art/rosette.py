"""Individually folded forest fern fronds from the five Fern 02 scans.

The first three levels of each blade share the same curved rachis. The
final mesh keeps that arch but releases the crosswise fold. All stems
start in the same tuft. UV2.y maps to the vertical distance to the next
patch, using the same four ranges as the palms.
"""
from pathlib import Path
import math
import json

# Source crop in the Poly Haven 4K sheet and a seed on the basal stem.
FRONDS=[
    [349,438,631,3451,688,3878],
    [1274,92,604,3040,1678,3118],
    [2072,101,636,1957,2485,2040],
    [2089,2082,492,1874,2364,3945],
    [2915,433,520,3241,3269,3660]
]
WIDTH=.176
BASE=.954
LENGTH=.921


def archive(p):
    data=dict(scans=FRONDS,width=WIDTH,base=BASE,length=LENGTH)
    p.write_text(json.dumps(data,separators=(",",":"))+"\n",encoding="utf-8")


def tuft(g,origin,axis,side,arch,index):
    from worlds import Z,sin,cos,pi
    # The five poses reproduce the spread of the old rosette but now
    # each individual frond can curl up at the tip and fold at its rib.
    fan=[(.021,.997,.293),(.254,.865,.243),(-.465,.507,.233),
         (.467,.554,.219),(-.263,.812,.268)]
    for scan,(dx,span,width) in enumerate(fan):
        left,_,size,_,stem,_=FRONDS[scan]
        pivot=(stem-left)/size
        phase=index*2.39+scan*7.37
        depth=math.hypot(dx,span)
        tip=axis*(span*(.985+.046*sin(phase)))+side*(2.*dx+.047*cos(phase))
        vein=(side*(2.*span)-axis*dx)*(width/depth)
        bow=arch*(.876+.183*cos(phase*1.53))
        size=vein.length
        turn=.21*cos(phase-1.42)
        point=.27*sin(phase*.89)
        def height(t,x):
            w=(x-pivot)
            arc=bow*sin(t*span*pi)
            lift=t*t*point
            fold=size*(.35+.27*t)*abs(w)*(.74+.52*abs(w))
            tilt=size*turn*w*sin(t*3.13+phase)
            return arc+lift+tilt-fold
        center=(scan+.5)/len(FRONDS)
        grades=(12,6,3,3)
        crease=(0.,pivot,1.)
        lines=((0.,pivot*.5,pivot,.5+pivot*.5,1.),crease,crease,(0.,1.))
        def target(t,x,k):
            # Approximate the next patch at the same UV. The two
            # horizontal components are affine and never need to change.
            s=t*grades[k]
            j=min(grades[k]-1,int(s))
            col=0 if x<=pivot or k==3 else 1
            a,b=lines[k][col:col+2]
            mix=(x-a)/(b-a)
            def row(i):
                w=i/grades[k]
                return (1.-mix)*height(w,a)+mix*height(w,b)
            return row(j)*(1.-s+j)+row(j+1)*(s-j)
        for k,model in enumerate(g.forms):
            if not hasattr(model,"skin"):model.skin={}
            base=len(model.vertices)
            stride=len(lines[k])
            for i in range(grades[k]+1):
                t=i/grades[k]
                for x in lines[k]:
                    h=height(t,x)
                    p=origin+tip*t+vein*(x-pivot)+Z*h
                    lift=target(t,x,k+1)-h if k<3 else 0.
                    assert abs(lift)<.99,(h,lift)
                    j=len(model.vertices)
                    model.vertices.append(p)
                    u=center+(x-.5)*WIDTH
                    model.card_uv[j]=-1.-u,1.-(BASE-t*LENGTH)
                    model.skin[j]=(t,.25*(k+.5+.5*lift))
            for i in range(grades[k]):
                for j in range(base+i*stride,base+(i+1)*stride-1):
                    model.face([j,j+1,j+stride+1,j+stride],39)


if __name__=="__main__":
    archive(Path(__file__).with_name("Environment")/"rosette.json")
