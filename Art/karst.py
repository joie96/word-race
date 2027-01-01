"""Excavated limestone. A dual-grid surface fits several bores into one hill.

The centre-line stays fixed. A chamber profile controls the horizontal radius,
roof and floor above each chainage. Independent arms blend before meshing so
the player can look through a fork from either lane.
"""
import numpy as np


def gallery(x, y, z, link, schedule):
    # Find the projection onto each segment in plan only. Construct the
    # vertical section after picking the closest segment, not at every cell.
    d=np.linspace(0.,link.length,len(link.xyz))
    profile=np.array(schedule)
    stations=np.unique(np.r_[d[::7],d[-1],profile[:,0]])
    stations=stations[(stations>=profile[0,0])&(stations<=profile[-1,0])]
    path=np.array([np.interp(stations,d,k) for k in link.xyz.T]).T
    dist=np.full(np.broadcast(x,y).shape,1e9,dtype='f')
    metre=np.zeros_like(dist)
    for j in range(len(path)-1):
        p,q=path[j:j+2]
        dx,dy=q[0]-p[0],q[2]-p[2]
        h=max(1e-6,dx*dx+dy*dy)
        a,b=x-p[0],y-p[2]
        t=np.clip((a*dx+b*dy)/h,0.,1.)
        s=(a-dx*t)**2+(b-dy*t)**2
        update=s<dist
        np.copyto(dist,s,where=update)
        np.copyto(metre,stations[j]+t*(stations[j+1]-stations[j]),where=update)
    width,top,base=[np.interp(metre,profile[:,0],p).astype('f') for p in profile[:,1:].T]
    h=np.interp(metre,d,link.xyz[:,1]).astype('f')
    q=(top-base)*.5
    v=np.abs(z-h-top+q)/q
    return (1.-((dist/width**2)**1.331+v**2.662)**.37566)*np.minimum(q,width)


def excavate(graph,name,centre,bounds,hills,lines,finish,step=3.12):
    from undercroft import basalt_mesh,union
    rx,ry,base,peak=bounds
    def function(x,y,z):
        x=x+centre[0]
        y=centre[1]-y
        mass=-1000.
        for cx,cy,r,d,top in hills:
            a=(x-cx)/r
            b=(y-cy)/d
            h=top-13.*a*a-14.*b*b
            h+=np.cos(x*.071+y*.053)*5.97+np.cos(y*.122-x*.059)*2.21
            radius=1.+.043*np.cos(z*.123-y*.027)+.067*np.sin(z*.068+x*.042)
            skin=(radius-(np.abs(a)**3.1+np.abs(b)**3.1)**.32258)*min(r,d)
            mass=union(mass,-union(-skin,z-h,15.),11.)
        opening=-1000.
        for edge,profile in lines:
            opening=union(opening,gallery(x,y,z,graph.links[edge],profile),7.3)
        return union(-mass,opening,4.7)
    basalt_mesh(name,(-rx,rx),(-ry,ry),(base,peak),function,finish,step,sky_fraction)


# Positions are X and Z in the game. The mesh remains local to each hill.
MIST={
    'Limestone': (152.,213.),
    'TwinBluff': (11.,733.),
    'BlueDivide': (-672.,671.),
    'SlateBridge': (-775.,176.),
    'FlueRidge': (-237.,-335.),
    'FumeArch': (238.,430.)
}


def mountain():
    from roads import Graph
    from worlds import rock
    refinery_cut()
    graph=Graph('om1')
    def form(name,bounds,hills,lines,step=3.12):
        excavate(graph,name,MIST[name],bounds,hills,lines,rock,step)

    form('TwinBluff',(167.,109.,-114.,121.),[
        (82.,715.,51.,65.,74.),(24.,740.,83.,63.,98.),(-61.,747.,53.,53.,72.)
    ],[
        (13,[(0.,19.,16.,-16.),(41.,20.,17.,-13.),(87.,27.,28.,-19.),
             (113.,26.,29.,-23.),(147.,19.,15.,-14.),(180.,18.,15.,-13.)]),
        (14,[(0.,18.,15.,-13.),(62.,18.,17.,-13.),(144.,21.,18.,-16.)]),
        (15,[(0.,18.,15.,-13.),(67.,18.,17.,-15.),(108.,24.,22.,-18.)]),
        (17,[(0.,24.,22.,-18.),(59.,23.,21.,-18.)]),
        (18,[(0.,24.,22.,-18.),(64.,23.,21.,-18.)])
    ])

    form('BlueDivide',(177.,161.,-109.,158.),[
        (-602.,727.,51.,72.,86.),(-681.,708.,88.,68.,112.),
        (-748.,665.,64.,78.,128.),(-755.,593.,57.,53.,102.)
    ],[
        (16,[(0.,23.,17.,-16.),(80.,18.5,17.,-14.),(132.,19.,16.,-14.),
             (160.,21.,22.,-17.),(206.,26.,29.,-18.)]),
        (28,[(63.,21.,21.,-19.),(118.,21.,20.,-19.)]),
        (29,[(72.,22.,22.,-21.),(147.,22.,21.,-20.)]),
        (33,[(0.,21.,20.,-19.),(30.,22.,21.,-20.)]),
        (34,[(0.,22.,21.,-20.),(34.,24.,27.,-23.),(101.,26.,29.,-18.),(123.,26.,29.,-18.)]),
        (19,[(0.,26.,29.,-18.),(44.,23.,24.,-16.),(94.,20.,21.,-16.),
             (153.,19.,16.,-14.),(191.,21.,24.,-17.),(222.,23.,23.,-19.)]),
        (22,[(0.,23.,23.,-19.),(52.,22.,28.,-20.)]),
        (23,[(0.,23.,23.,-19.),(52.,22.,28.,-20.)])
    ],3.04)

    form('SlateBridge',(111.,169.,-118.,122.),[
        (-762.,234.,62.,60.,82.),(-747.,171.,46.,63.,96.),
        (-774.,135.,62.,65.,73.),(-790.,78.,53.,46.,59.)
    ],[
        (26,[(0.,21.,17.,-16.),(92.,18.6,15.,-12.),(182.,18.,15.,-12.),
             (245.,19.,15.,-13.),(344.,20.,16.,-14.),(397.,20.,18.,-16.)]),
        (27,[(0.,22.,23.,-16.),(42.,20.,16.,-13.),(126.,19.,15.,-13.),
             (187.,20.,17.,-14.),(222.,23.,21.,-17.)]),
        (31,[(0.,23.,21.,-17.),(104.,21.,21.,-17.)]),
        (32,[(0.,23.,21.,-17.),(113.,21.,23.,-17.)])
    ])

    form('FlueRidge',(344.,199.,-124.,143.),[
        (-434.,-386.,63.,71.,85.),(-370.,-378.,59.,63.,113.),
        (-271.,-381.,88.,56.,86.),(-212.,-356.,61.,93.,106.),
        (-96.,-320.,126.,112.,94.),(-15.,-245.,66.,78.,68.)
    ],[
        (37,[(0.,24.,21.,-15.),(44.,19.5,19.,-15.),(83.,19.,20.,-15.),
             (152.,19.5,22.,-14.),(227.,18.,19.,-16.),(284.,19.5,18.,-15.),
             (329.,20.,20.,-16.),(359.,29.,28.,-34.),(401.,49.,44.,-42.),
             (438.,54.,51.,-42.),(473.,54.,46.,-42.),(521.,38.,32.,-35.),
             (553.,25.,28.,-22.),(580.,20.,23.,-16.),(609.,19.,17.,-16.),
             (646.,21.,16.,-16.),(680.,29.,23.,-17.)]),
        (36,[(291.,34.,42.,-26.),(343.,34.,46.,-28.),(375.,26.,24.,-18.)])
    ],3.46)

    form('FumeArch',(118.,132.,-119.,131.),[
        (253.,393.,66.,47.,101.),(245.,444.,78.,45.,89.)
    ],[
        (5,[(939.,25.,24.,-27.),(999.,33.,36.,-29.),(1052.,24.,26.,-23.),
            (1090.,19.,16.,-17.)]),
        (8,[(0.,19.,16.,-17.),(26.,22.,24.,-19.),(117.,27.,28.,-19.)]),
        (9,[(0.,19.,16.,-17.),(48.,21.,23.,-19.),(89.,24.,26.,-18.)]),
        (11,[(0.,24.,26.,-18.),(45.,26.,24.,-20.)]),
        (12,[(0.,24.,26.,-18.),(45.,26.,24.,-20.)])
    ])

def sky_fraction(field,axes,verts,step):
    """Irradiance occlusion at two scales. Cast sixteen quasi-uniform rays
    into the upper hemisphere. Their total visible solid angle estimates
    the skylight available to each point. A ray that reaches the boundary
    of the hill grid is clear. The short integral leaves colour in alcoves.
    """
    base=np.array([v[0] for v in axes])
    grid=np.array(field.shape)-1
    pos=((verts-base)/step).astype("f")
    index=np.clip(np.rint(pos).astype("i"),1,grid-1)
    ns=[]
    for v in np.eye(3,dtype="i"):
        ns.append(field[tuple((index+v).T)]-field[tuple((index-v).T)])
    normal=np.array(ns,dtype='f').T
    normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),.001)
    eyes=pos+normal*.638
    total=np.zeros(len(verts),dtype='f')
    sky=np.zeros_like(total)
    soft=np.zeros_like(total)
    for i in range(18):
        t=i*2.39996323
        z=(i+.44)/18.
        r=np.sqrt(1.-z*z)
        d=np.array([r*np.cos(t),r*np.sin(t),z],dtype="f")
        weight=np.maximum(0.,np.sum(normal*d,axis=1))+.091
        total+=weight
        clear=np.ones(len(eyes),dtype='f')
        for s in (1.,2.,3.,4.5,6.,8.5,12.,16.,21.,27.,35.,44.,58.):
            p=np.rint(eyes+d*s).astype('i')
            ok=np.all((p>=0)&(p<=grid),axis=1)
            q=np.clip(p,0,grid)
            v=field[tuple(q.T)]
            np.minimum(clear,np.clip(.601+v/(step*(.75+.114*s)),0.,1.),out=clear,where=ok)
            if s==3.:soft+=weight*clear
        sky+=weight*clear
    return np.column_stack((sky/total,-soft/total)).tolist()


def refinery_cut():
    from roads import Graph
    from worlds import rock
    from undercroft import basalt_mesh,union
    e=Graph("om1").links[2]
    # Follow the outer edge, well behind the towers. The cap descends
    # before the lava fall to keep the stream visible from the bend.
    def cut(x,y,z):
        x=x+MIST["Limestone"][0]
        y=MIST["Limestone"][1]-y
        mass=-1000.
        for s in range(124,433,24):
            j=round((e.count-1)*s/e.length)
            x0,h,y0=e.xyz[j]
            f=e.forward[j]*[1.,0.,1.]
            f/=np.linalg.norm(f)
            u=np.cross(f,[0.,1.,0.])
            r=29. if s<278. else 22.
            near=27. if s<288. else 15.
            t=(x-x0)*f[0]+(y-y0)*f[2]
            w=(x-x0)*u[0]+(y-y0)*u[2]-r-near
            skin=r*(1.-((t/32.)**2+(w/r)**2)**.5)
            skin=skin+1.6*np.cos(z*.27+y*.081+x*.156)+.91*np.sin(z*.43+x*.099)
            top=np.interp(s,[124.,198.,288.,350.,398.,432.],[24.,54.,42.,58.,33.,1.])
            cap=z-top+.41*w*w/r+.43*t*t/32.
            mass=union(mass,-union(-skin,cap,12.),11.)
        return -mass
    basalt_mesh('Limestone',(-175,178),(-136,146),(-148,91),cut,rock,2.85,sky_fraction)

CANOPY={"CanopyCut":(-579.,367.)}
JUNGLE={"CrownVault":(35.,-839.),"WildBridge":(134.,-557.)}


def rainforest():
    from roads import Graph
    from worlds import rock
    graph=Graph('vj2')
    # The upper road is inverted. Negative z offsets therefore open the
    # camera side of that passage. The middle of the loop and the lower
    # road should be visible through each other's roof here.
    excavate(graph,'CrownVault',JUNGLE['CrownVault'],(186.,207.,-119.,131.),[
        (-39.,-951.,55.,62.,64.),(-13.,-884.,34.,24.,67.),
        (74.,-783.,62.,56.,86.),(118.,-738.,43.,46.,79.),
        (93.,-863.,31.,71.,57.)],[
        (15,[(605.,33.,36.,-47.),(697.,21.,13.,-22.),(812.,27.,18.,-31.),
             (953.,24.,13.,-28.),(1015.,37.,19.,-29.),(1050.,19.,13.,-24.),
             (1123.,18.,16.,-21.),(1151.,19.,18.,-18.),(1216.,18.,21.,-13.),
             (1310.,24.,24.,-16.)]),
        (24,[(0.,24.,18.,-13.),(147.,23.,21.,-11.),(195.,21.,19.,-10.),
             (247.,20.,18.,-12.),(337.,17.,16.,-11.),(392.,19.,17.,-11.),
             (470.,28.,21.,-16.)])],rock,2.77)
    excavate(graph,'WildBridge',JUNGLE['WildBridge'],(148.,134.,-131.,97.),[
        (108.,-569.,63.,53.,47.),(124.,-489.,61.,53.,33.),
        (187.,-538.,42.,64.,31.)],[
        (24,[(833.,38.,41.,-36.),(887.,28.,28.,-24.),(906.,25.,23.,-19.),(958.,19.,17.,-15.),(1042.,18.,19.,-13.),
             (1107.,21.,19.,-12.),(1180.,19.,21.,-13.),(1268.,21.,21.,-15.),
             (1320.,29.,24.,-12.)]),
        (17,[(0.,35.,31.,-23.),(175.,33.,31.,-23.)]),
        (18,[(0.,35.,27.,-23.),(136.,33.,32.,-21.)])],rock,2.93)
    # Both the upper and lower arms sit below the vertical return on the
    # right of this pass. The eastern spur stops short of the drop.
    graph=Graph('vj1')
    excavate(graph,'CanopyCut',CANOPY['CanopyCut'],(174.,157.,-99.,163.),[
        (-598.,355.,66.,58.,125.),(-556.,387.,51.,53.,92.),
        (-538.,411.,37.,31.,87.)],[
        (19,[(370.,32.,33.,-19.),(421.,18.,22.,-12.),(492.,17.,23.,-11.),
             (575.,18.,24.,-13.),(631.,23.,22.,-12.)]),
        (22,[(0.,25.,23.,-14.),(104.,21.,21.,-13.)]),
        (23,[(0.,25.,23.,-14.),(109.,22.,19.,-13.)]),
        (25,[(0.,24.,22.,-15.),(134.,23.,20.,-13.)]),
        (25,[(252.,25.,21.,-15.),(336.,19.,21.,-11.),(398.,28.,21.,-16.)])],rock,2.76)
