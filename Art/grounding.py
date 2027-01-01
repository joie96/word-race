"""Foundations and ground occlusion. All calculations use metre units."""
import numpy as np

OUTCROP={'Saddle','Massif','Cirque','Schist','Shiver','Crust','Iceberg','Shelf','Butte','Stack','Basalt','Ridge','Karst',
         'Crag','Boulder','Tor','Plateau','Mesa','Horn','Col'}
TREES={'Fir':4.,'Canopy':9.,'RainTree':9.,'Kapok':10.,'Bush':3.,'Palm':6.}
BUILDINGS={'DomeBase':16.,'Truss':5.,'Lift':4.,'Research':18.,'Temple':27.,
           'Sphinx':21.,'Rampart':9.,'Obelisk':5.,'Torii':12.,'Pagoda':21.,
           'Pyramid':36.,'Totem':7.,'TempleHome':14.,'Collector':8.,'Petro':14.,
           'Pedestal':1.,'Blade':4.,'Idol':12.,'Column':3.,'Guardian':9.,'Auger':7.,'Pharaoh':10.,'Jackal':11.,'SunCourt':21.,'SunWall':6.,'Abydos':12.,'Lotus':3.5}

class Landscape:
    def __init__(self,scene,data):
        n=scene['size']
        self.n=n
        self.step=scene['step']
        self.corner=np.asarray(scene['origin'])
        self.ground=data[-n*n:].reshape(n,n) if n else None

    def heights(self,points,stride=1):
        # The two Godot PlaneMesh triangles meet on the (1,0)-(0,1) diagonal.
        grid=(points-self.corner)/(self.step*stride)
        grid=np.clip(grid,0.,(self.n-1)/stride-1.e-6)
        indices=np.floor(grid).astype(np.int32)
        s,t=(grid-indices).T
        x,y=(indices*stride).T
        p=self.ground
        a=p[y,x];b=p[y,x+stride];c=p[y+stride,x];d=p[y+stride,x+stride]
        return a+(b-a)*s+(c-a)*t+(d+a-b-c)*np.maximum(0.,s+t-1.)

    def attach(self,positions,body):
        # Plant *all* the bottom rims of compound rock formations below
        # the two LODs, even when a large cornice projects from a steep bank.
        # Scale about the upper edge to preserve the outline of each crest.
        base=body[body[:,1]<.027]
        if not self.n or not len(base):return
        for m in positions:
            if m[1,1]<=0. or abs(m[1,0])+abs(m[1,2])>.01:continue
            w=base@m[:3]+m[3]
            uv=w[:,[0,2]]
            h=np.minimum(self.heights(uv),self.heights(uv,2))
            excess=np.max((w[:,1]-h+.75)/(1.-base[:,1]))
            if excess>.001:
                m[1,1]+=excess
                m[3,1]-=excess

    def horizon(self):
        # At each height sample measure how much of the upper hemisphere
        # is occupied by nearby terrain. Use a slope-relative horizon so
        # that a flat inclined surface doesn't occlude itself.
        field=self.ground
        step=self.step
        sy,sx=np.gradient(field,step)
        norm=np.sqrt(sx*sx+sy*sy+1)
        occlusion=np.zeros_like(field)
        for x,y in [(1,0),(-1,0),(0,1),(0,-1),(1,1),(-1,-1),(-1,1),(1,-1)]:
            distance=np.hypot(x,y)*step
            normal=(x*sx+y*sy)*step
            horizon=np.zeros_like(field)
            for k in (1,2,4,7,12,19):
                h=np.roll(field,(-k*y,-k*x),axis=(0,1))-field
                cosine=(h-k*normal)/(norm*np.sqrt(h*h+(k*distance)**2))
                np.maximum(horizon,(cosine-.046)/(1.+k*distance*.0068),out=horizon)
            occlusion+=horizon
        return np.maximum(.44,1.-occlusion*.135)

    def bake(self,groups,roads):
        if not self.n:return 0,b''
        factor=4
        size=(self.n-1)*factor+1
        pix=self.step/factor
        shade=self.horizon()
        a=np.arange(size)/factor
        lo=np.minimum(self.n-2,a.astype(int))
        u=(a-lo).astype('f')
        for _ in range(2):
            shade=(shade[:,lo]*(1.-u)+shade[:,lo+1]*u).T
        density=np.zeros_like(shade)
        def stamp(p,radius,depth):
            x,y=(p[[0,2]]-self.corner)/pix
            k=max(1.13,radius/pix)
            left=max(0,int(x-k*2.7));right=min(size,1+int(x+k*2.7))
            top=max(0,int(y-k*2.7));bottom=min(size,1+int(y+k*2.7))
            if left>=right or top>=bottom:return
            row,col=np.ogrid[top:bottom,left:right]
            d2=((col-x)**2+(row-y)**2)/(k*k)
            density[top:bottom,left:right]+=depth*np.exp(-d2*.9)
        for name,matrices in groups.items():
            if name in OUTCROP or name in ('Spires','Scree'):
                if name in ('Horn','Col','Massif','Saddle'):continue
                for m in matrices:
                    radius=np.sqrt(np.linalg.norm(m[0])*np.linalg.norm(m[2]))
                    if radius<65.:
                        stamp(m[3],radius*1.03,.86 if name not in ('Spires','Scree') else .61)
            elif name in TREES or name in BUILDINGS:
                radius=TREES.get(name,BUILDINGS.get(name))
                for m in matrices:
                    size_m=radius*np.linalg.norm(m[0])
                    stamp(m[3],size_m,.665)
                    if name in TREES:stamp(m[3],size_m*.46,1.12)
        # Occlusion cast by the elevated deck loses definition and strength
        # with clearance. Skip trick-only air routes.
        for samples in roads:
            h=samples[:,1]-self.heights(samples[:,[0,2]])
            for p,y in zip(samples,h):
                if 0.<y<92.:stamp(p,9.3+.39*y,.37/(1.+(.071*y)**2))
        shade*=.21+.79*np.exp(-density)
        packed=np.rint(np.clip(shade,.13,1.)*255.).astype('uint8')
        return size,packed.tobytes()
