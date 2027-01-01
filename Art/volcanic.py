"""Basalt lava spring and a continuous river. Local origin is the plunge pool.
The second UV pair records the actual distance along each spur, in metres."""
from worlds import *

def rivers():
    rr=random.Random(27191)
    g=Model()
    def basalt(p,radius,depth,top,bottom=-28.):
        n=rr.choice([5,6,7])
        twist=rr.uniform(-.24,.24)
        points=[(az(i*tau/n+twist)*rr.uniform(.88,1.12)) for i in range(n)]
        shear=v(rr.uniform(-.09,.09),rr.uniform(.02,.076),0)
        levels=[(bottom,1.4),(.05,1.21),(top*.61,1.06),(top-1.6,1.),(top,.83)]
        if top<3.:levels=[(bottom,1.27),(top-1.13,1.13),(top,.81)]
        rings=[]
        for h,w in levels:
            rings.append([p+v(a.x*radius*w,a.y*depth*w,h+rr.uniform(-.5,.5))+shear*h for a in points])
        g.rings(rings,rr.choice([rock,ash,granite]))
    # A warped colonnade. Eroded outer columns expose smaller hexagonal cores.
    for j in range(3):
        for x in range(-4,5):
            if j==0 and abs(x)<2:continue
            a=abs(x)/4.
            basalt(v(x*5.22,8.+j*7.3+2.*a,0),rr.uniform(3.21,6.45),rr.uniform(4.2,6.7),
                   (36.+j*13.8-23.*a*a)*rr.uniform(.86,1.25))
    for k in (-1,1):
        for j in range(9):
            h=10.+j*3.67
            p=v(k*rr.uniform(6.7,12.31),j*1.78+1.,0.)
            basalt(p,rr.uniform(2.,3.7),rr.uniform(2.24,4.52),h*rr.uniform(.72,1.12))
    for j in range(18):
        t=tau*j/18.
        basalt(v(cos(t)*11.,sin(t)*8.55,0),rr.uniform(2.3,4.44),rr.uniform(2.68,4.41),rr.uniform(-.56,1.29))
    g.ellipsoid(v(0,.3,-1.84),(12.47,10.03,2.1),amber,31,9)
    g.ground_offsets=[(0.,0.)]*len(g.vertices)
    def fall(cross,depth,width,thick):
        # A rounded rectangular cross-section replaces a flat, one-sided card.
        last=0.
        path=[]
        tex=[]
        for i,(y,z) in enumerate(depth):
            if i:last+=(v(y,z)-v(*depth[i-1])).length
            u=i/(len(depth)-1.)
            drift=.61*sin(8.*u)+.29*sin(18.*u)
            w=width*(.69+.41*u+.14*cos(u*12.1))
            section=[]
            for j in range(28):
                a=j*tau/28
                x=cos(a)
                q=math.copysign(abs(sin(a))**.45,sin(a))
                thickness=thick*(1.+.21*cos(4.4*x+u)+.073*sin(x*23.+u*4.))
                section.append(v(cross+drift+w*x,y+thickness*q,z))
                tex.append((x,last))
            path.append(section)
        g.rings(path[::-1],sun)
        for t in range(len(path)-1,-1,-1):g.ground_offsets+=tex[t*28:(t+1)*28]
        assert len(g.ground_offsets)==len(g.vertices)
    fall(0.,[(22,50),(16,50),(13.2,49.2),(11.,47.),(9.5,44.),(8.7,41.),
             (8.,36.),(7.,30.),(5.3,24.),(4.8,22.),(3.53,19.),(2.2,14.),(1.,8.),(.16,2.),(-1.,-3.)],6.,2.83)
    fall(-5.3,[(18.,41.),(12.,40.),(9.,37.),(6.82,32.),(6.2,24.),(3.3,17.),(1.48,4.),(1.04,-3.)],1.26,.91)
    fall(6.2,[(16.,31.),(11.,29.),(7.5,26.2),(5.,21.),(3.3,14.),(2.,9.),(1.,5.),(.4,-2.)],.75,.71)
    g.obj("Cataract",{sun,amber})
