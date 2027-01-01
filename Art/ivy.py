"""Trailing ivy on the existing Marina fascia, in four geometric levels.

Each blade follows a measured ambientCG outline. The root, spine, bend and
texture coordinates are shared across levels. No alpha-blended planes.
"""
from functools import lru_cache
import random
from worlds import BASE, v, X, Y, Z, leaf, green, sin, cos, pi, tau


@lru_cache(None)
def plates():
    import bpy
    import numpy as np
    # Pixel coordinates of the petiole and the main vein's endpoint in
    # ambientCG Leaf Set 017. Omit the heavily damaged lower left blade.
    anatomy=(((926,1308),(980,68)),((3058,1194),(3028,218)),
             ((938,2610),(890,1511)),((3174,2464),(3061,1619)),((3104,3913),(3196,2829)))
    path=BASE/"Environment"/"Leaves"/"LeafSet017_4K-JPG_Opacity.jpg"
    image=bpy.data.images.load(str(path),check_existing=False)
    try:
        assert tuple(image.size)==(4096,4096)
        image.colorspace_settings.name='Non-Color'
        pixels=np.empty(4096*4096*4,dtype=np.float32)
        image.pixels.foreach_get(pixels)
        mask=pixels.reshape(4096,4096,4)[::-1,:,0]>.5
    finally:
        bpy.data.images.remove(image)
    steps=720
    angle=np.arange(steps)*tau/steps
    raw=np.column_stack([np.cos(angle),np.sin(angle)])
    tables=[]
    for base,tip in anatomy:
        vein=np.subtract(tip,base)
        length=np.linalg.norm(vein)
        forward=vein/length
        side=np.array([-forward[1],forward[0]])
        center=base+vein*.301
        direction=raw@np.stack([forward,side])
        sample=center+direction[:,None,:]*np.arange(1140)[None,:,None]
        u,w=np.moveaxis(np.clip(sample.astype(int),0,4095),2,0)
        # Ignore isolated pinholes so they never become radial slits.
        outside=np.cumsum(~mask[w,u],axis=1)
        extent=np.argmax(outside[:,17:]-outside[:,:-17]==17,axis=1)+1
        assert extent.min()>112 and extent.max()<1122,(base,extent.min(),extent.max())
        rim=center+direction*(extent-3)[:,None]
        rim[0]=tip
        rim[steps//2]=base
        # Always keep the petiole, tip and both lateral lobes. Grow a
        # nested outline by splitting the chord with the greatest error.
        kept=[0,180,360,540,720]
        lod=[]
        for count in (9,17,26,38):
            while len(kept)-1<count:
                distance,split=-1,None
                for j,k in zip(kept,kept[1:]):
                    if k-j<=2:continue
                    line=rim[k%steps]-rim[j]
                    normal=np.array([-line[1],line[0]])/np.linalg.norm(line)
                    delta=np.abs((rim[j+1:k]-rim[j])@normal)
                    best=int(delta.argmax())
                    if delta[best]>distance:
                        distance,split=delta[best],j+best+1
                kept.append(split)
                kept.sort()
            rows=[]
            for point in (center,*rim[kept[:-1]]):
                q=(point-base)/length
                rows.append((float(q@forward),float(q@side),float(point[0]/4096.),float(point[1]/4096.)))
            lod.append(rows)
        tables.append(lod[::-1])
    return tables


def blade(g,chart,root,spine,roll,width,age,level):
    lateral=v(-spine.z,0.,spine.x).normalized()
    across=lateral*cos(roll)+spine.normalized().cross(lateral)*sin(roll)
    crest=spine.cross(across).normalized()
    def vertex(entry):
        t,f,u,w=entry
        # Central raised vein, cupped lobes, and a drooping terminal point.
        ridge=.141*sin(pi*t)-.218*abs(f)+.098*f*f+.11*sin(t*4.8)*f-.128*t*t*t
        p=root+spine*t+spine.length*(across*(f*width)+crest*ridge)
        i=len(g.vertices)
        g.ivy_uv[i]=(u+age,w)
        g.vertices.append(p)
        return i
    rings(g, chart, level, leaf, vertex)


def rings(g, chart, level, finish, vertex):
    """Nested, curved blades usable on both balcony vines and jungle climbers."""
    center=chart[0]
    crown=vertex(center)
    prev=None
    for radius in ((.33,.704,1.),(.594,1.),(1.,),(1.,))[level]:
        ring=[vertex(tuple(a+(b-a)*radius for a,b in zip(center,edge))) for edge in chart[1:]]
        for k,r in enumerate(ring):
            if prev is None:g.face((crown,ring[k-1],r),finish)
            else:g.face((prev[k-1],ring[k-1],r,prev[k]),finish)
        prev=ring


def stem(g,path,radii,sides):
    rings=[]
    for i,(p,w) in enumerate(zip(path,radii)):
        along=(path[min(len(path)-1,i+1)]-path[max(0,i-1)]).normalized()
        a=along.cross(X if abs(along.x)<.94 else Z).normalized()
        b=along.cross(a)
        row=[p+w*(a*cos(j*tau/sides)+b*sin(j*tau/sides)) for j in range(sides)]
        rings.append(row)
    start=len(g.vertices)
    g.rings(rings,green)
    for i in range(start,len(g.vertices)):g.ivy_uv[i]=(-1.,0.)


def curtain(g,level):
    """62 trailing stems, each with eight leaves. Uneven cascades leave
    the five white stars and the two illuminated signs unobscured."""
    g.ivy_uv={}
    rng=random.Random(631)
    atlas=plates()
    for i in range(62):
        x=-26.72+.876*i+rng.uniform(-.135,.135)
        phase=rng.random()*tau
        length=2.23+.82*sin(i*.486)+.51*sin(1.256*i)+rng.uniform(-.56,.68)
        length=max(1.28,length)
        for star in range(-2,3):
            off=abs(x-5.96*star)
            if off<2.4:length=min(length,1.76+.49*off)
        sink=rng.uniform(.412,.823)
        side=rng.uniform(-.361,.361)
        curl=rng.uniform(-.254,.254)
        # Root inside the channel at y=-19.34, z=17.05. Arch over the rim.
        path=[v(x,-19.09,16.91),v(x,-19.285,17.221),v(x,-19.556,17.272)]
        radius=[.059,.063,.056]
        twist=1 if rng.random()<.5 else -1
        for j in range(8):
            f=(j+1+rng.uniform(-.241,.177))/8.
            ripple=sin(f*5.1+phase)
            a=x+side*f+curl*sin(3.96*f)
            p=v(a,-19.55-sink*f+.086*ripple,17.24-length*f)
            age=max(0,min(7,round(4.71*f+rng.uniform(-1.28,2.51))))
            r=rng.uniform(.543,.947)*(.85+.26*sin(pi*f))*(.83 if length<1.6 else 1.)
            twist=-twist
            pitch=rng.uniform(.312,1.05)+.431*f
            delta=v(twist*cos(pitch),-rng.uniform(.016,.619),-sin(pitch)).normalized()
            spine=delta*r
            root=p+delta*rng.uniform(.095,.217)-Y*rng.uniform(.046,.137)
            curve=(p+root)*.5+Z*.048
            path.append(p)
            radius.append(.052-.032*f)
            tip=root+(root-(curve if level<2 else p)).normalized()*.021
            if level<2:
                stem(g,[p,curve,tip],[.024,.019,.014],6 if level==0 else 4)
            else:
                stem(g,[p,tip],[.026,.018],3)
            kind=rng.choice((0,0,0,1,2,2,2,3,3,4))
            roll=rng.uniform(-.83,.77)+.171*ripple
            blade(g,atlas[kind][level],root,spine,roll,rng.uniform(.743,.972),age,level)
        stem(g,path,radius,(8,6,4,3)[level])
