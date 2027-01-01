"""Folded palm blades and their matching distant fronds.

The four quarters of PalmLeaf hold three different compound fronds and
eight narrow scans. All four viewing ranges share these coordinates.
Run --layout once to author new plants. Blender and boughs.gd use the
same approved pattern when rebuilding the model or the texture.
"""
from pathlib import Path
import math
import json


LAYOUT=Path(__file__).with_name("Environment")/"pinnae.json"


def pattern():
    import random
    arts=[]
    for k,count in enumerate((24,26,21)):
        rng=random.Random(2865+51*k)
        leaves=[]
        for j in range(count):
            t=j/(count-1)
            for sign in (-1,1):
                if (k,j,sign) in ((0,8,-1),(1,12,1),(1,16,1),(2,6,-1),(2,14,1)):continue
                origin=.899-.774*t+.004*sign+rng.uniform(-.004,.004)
                reach=(.22+.222*math.sin(math.pi*(.081+.906*t))**.61)
                reach*=rng.uniform(.898,1.036)*(1.-.711*t*t*t)
                if k==1:reach*=.917
                if k==2:reach*=1.01
                height=(.022+.123*t+.072*math.sin(math.pi*t))*rng.uniform(.81,1.32)
                if k==2:height*=1.27
                height=min(height,origin-.042)
                width=rng.uniform(.041,.062)*(1.-.416*t*t)
                if k==1:width*=.937
                if k==2:width*=1.15
                tip=rng.uniform(.63,.98)
                young=rng.uniform(.128,.76)*(.84+.19*k)
                leaves.append([.5,origin,sign*reach,-height,width,rng.choice([0,2,3,5,6,7]),tip,young])
        leaves.extend([[.5,.148,-.037,-.121,.031,3,.764,.68],[.5,.141,.032,-.122,.027,6,.779,.79]])
        arts.append([[round(x,6) if isinstance(x,float) else x for x in leaf] for leaf in leaves])
    return {"fronds":arts}


# Rectangles measured on the 2K atlas. Their endpoints are in the same
# places on the 4K scan, including the attachment at the cut petiole.
ISLAND=[
    [740,65,248,674,846], [1060,102,269,640,1218],
    [338,42,352,760,560], [1422,42,248,805,1541],
    [34,42,263,1003,125], [36,1290,336,758,165],
    [445,1182,281,866,650], [866,1235,283,813,1008]
]


def archive():
    arts=pattern()
    arts["charts"]=ISLAND
    arts["margin"]=.018
    arts["width"]=.104
    arts["length"]=.895
    arts["end"]=.951
    LAYOUT.write_text(json.dumps(arts,indent=None,separators=(",",":")).replace("],[","],\n[")+"\n",encoding="utf-8")


def approved():
    if not hasattr(approved,"layout"):
        approved.layout=json.loads(LAYOUT.read_text(encoding="utf-8"))
    return approved.layout


def panel(model,rows,points,build):
    start=len(model.vertices)
    for r in rows:
        for i,k in enumerate(points):
            xyz,u,v,reach,lift=build(r,i,k)
            j=len(model.vertices)
            model.vertices.append(xyz)
            model.card_uv[j]=-1.-u,1.-v
            # UV2.x measures the distance along the entire compound
            # frond. Sudden motion at a leaflet socket is avoided.
            model.skin[j]=(reach,lift)
    stride=len(points)
    for k in range(len(rows)-1):
        for j in range(start+k*stride,start+(k+1)*stride-1):
            model.face([j,j+1,j+stride+1,j+stride],39)


def grow(g,start,axis,side,arch,index):
    from worlds import Z, az, pi, sin, cos, jade
    data=approved()
    handed=az(index*2.39+.5*pi)
    roll=sin(index*1.973)
    quadrant=index%3
    x0,z0=quadrant%2,quadrant//2
    margin=data["margin"]
    span=1.-2.*margin

    def profile(t):
        curve=sin(t*pi)
        tip=t*t
        center=start+axis*t+Z*(arch*curve-.299*tip*tip)
        center+=handed*(.361*roll*curve)
        wing=side+Z*(.37*roll*sin(4.5*t+index))
        drop=side.length*(.181+.307*t+.041*cos(7.*t+.58*index))
        return center,wing,drop

    def surface(x,y):
        t=min(1.,max(.0,1.-y))
        center,wing,drop=profile(t)
        k=2.*x-1.
        return center+wing*k-Z*(abs(k)*(.79+.21*abs(k))*drop)

    def tex(x,y):
        return ((x0+margin+span*x)*.5,(z0+margin+span*y)*.5)

    # Move curled tips towards the corresponding patch on the next
    # frond before LOD changes. Only the vertical offset is needed:
    # curve and fold are vertical, and stalk sway stays common.
    counts=(0,12,6,3)
    ribs=(-1.,0.,1.)
    edges=((),(-1.,-.51,0.,.51,1.),ribs,ribs)
    grids=[[[surface(.5+.5*k,1.-r/count).z for k in bands]
            for r in range(count+1)] for count,bands in zip(counts,edges)]
    def settle(x,y,xyz,level=0):
        # Pack one of the four ranges and a signed lift in UV2.y.
        if level==3:return .875
        bands=edges[level+1]
        grid=grids[level+1]
        steps=counts[level+1]
        z=max(0.,min(float(steps),steps*(1.-y)))
        r=min(int(z),steps-1)
        z-=r
        k=2.*x-1.
        col=0
        while col+2<len(bands) and bands[col+1]<k:col+=1
        u=(k-bands[col])/(bands[col+1]-bands[col])
        def row(i):
            return grid[i][col]*(1.-u)+grid[i][col+1]*u
        target=row(r)*(1.-z)+row(r+1)*z
        lift=target-xyz.z
        assert abs(lift)<.99,(lift,x,y)
        return (level+.5+lift*.5)*.25

    model=g.forms[0]
    # The centre vein and the leaflet petioles touch at their roots.
    def rib(t,j,k):
        x=.5+.0116*k*(1.-t*.775)
        y=1.-t
        u,v=tex(x,y)
        xyz=surface(x,y)
        return xyz,u,v,t,settle(x,y,xyz)
    # Add a full cross section for every petiole. Independent UV
    # islands share an exact 3D point and the same wind coordinate.
    joints={1.-leaf[1] for leaf in data["fronds"][quadrant]}
    knots=sorted(joints|{0.,.048,.884})
    panel(model,knots,(-1.,0.,1.),rib)
    for b,(x,y,dx,dy,width,scan,tip,young) in enumerate(data["fronds"][quadrant]):
        left,_,size,_,stem=data["charts"][scan]
        pivot=(stem-left)/size
        length=math.hypot(dx,dy)
        a,bend=-dy/length,dx/length
        phase=index*2.237+b*1.216
        bow=.048+.053*cos(phase)
        turn=.044*sin(phase+2.1)
        curl=(tip-.69)*.613+.079*roll
        # The same chart bends appear in the far atlas. Deflect the
        # free ends above and below the profile in the detailed mesh.
        def blade(t,j,k):
            s=(0.,pivot,1.)[j]
            shift=(s-pivot+(.21+young*.215)*t*(1.-t)*3.3)*width
            x1=x+t*dx+a*shift
            y1=y+t*dy+bend*shift
            height=(bow*sin(pi*t)-curl*t*t+turn*t*k-.034*abs(k)*sin(pi*t))
            xyz=surface(x1,y1)+Z*(height*side.length)
            u=.5+.5*((scan+.5)/8.+(s-.5)*data["width"])
            v=.5+.5*(data["end"]-t*data["length"])
            return xyz,u,v,max(.0,min(1.,1.-y1)),settle(x1,y1,xyz)
        panel(model,(0.,.177,.456,.749,1.),(-1.,0.,1.),blade)

    for level,model in enumerate(g.forms):
        if level:
            count=counts[level]
            steps=[j/count for j in range(count+1)]
            sides=edges[level]
            def whole(t,j,k):
                x=.5+.5*k
                u,v=tex(x,1.-t)
                xyz=surface(x,1.-t)
                return xyz,u,v,t,settle(x,1.-t,xyz,level)
            panel(model,steps,sides,whole)
        if level<=1:
            points=[profile(t)[0] for t in (0.,.064,.128,.202,.287)]
            model.cable(points,[.118,.102,.069,.043,.017],jade,6 if level==0 else 4)


if __name__=="__main__":
    import sys
    if "--layout" in sys.argv:archive()
