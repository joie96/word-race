"""Cross-bedded rock, ice and roots around an open race corridor."""
import numpy as np
from plan import UP, norm, unit, smooth, arclength
from arcade_mesh import Mesh
from arcade_architecture import STONE, STONE2, FLOW, LAMP, GLASS, TRIM, IRON, PAINT


class Grotto:
    def __init__(self,line,rng):
        self.line=line
        self.rand=rng
        self.kind=line.spec.kind
        self.mode=line.spec.view
        self.mesh=Mesh()
        self.cold=self.kind in ('ice','sapphire')
        self.green=self.kind in ('gorge','roots')
        self.hot=self.kind in ('rift','basalt')
        self.sunk=self.kind in ('reef','vent')
        self.striped=self.kind in ('mesa','wadi')
        self.phase=rng.uniform(-np.pi,np.pi)
        self.buttresses={-1:[],1:[]}

    def exposed(self,side):
        return self.mode in ('both','sky') or self.mode==('left' if side<0 else 'right')

    def spine(self,root,along,radius,coat=STONE,detail=0,steps=8,drift=None):
        # Angular blocks, icicles and stalactites keep a hard taper even
        # when the whole formation is viewed in silhouette against the sky.
        length=norm(along)
        axis=unit(along)
        r=unit(np.cross(axis,[1.,0.,.31]))
        f=unit(np.cross(axis,r))
        angle=np.linspace(0.,2*np.pi,steps+1)+self.rand.uniform(-1.,1.)
        rim=np.outer(np.cos(angle),r)+np.outer(np.sin(angle),f)
        if drift is None:drift=np.zeros(3)
        if self.hot or self.striped:
            at=np.array([0.,.53,.91,1.])
            scale=np.array([.88,1.,.98,.75])
        else:
            at=np.array([0.,.22,.67,.91,1.])
            scale=np.array([1.,.89,.44,.17,.02])
        path=root+np.outer(at,along)+np.outer(np.sin(at*np.pi),drift)
        grain=self.rand.uniform(.81,1.16,size=(len(at),steps+1))
        grain[:,-1]=grain[:,0]
        pts=path[:,None,:]+radius*rim[None,:,:]*(scale[:,None]*grain)[:,:,None]
        # Close off the outer end of the basalt columns.
        if self.hot or self.striped:
            pts=np.concatenate([pts,pts[-1:]*.006+path[-1]*.994])
        self.mesh.strip(pts,coat,np.linspace(.54,1.,len(pts))[:,None],detail)

    def fascia(self,side):
        # Weathered ribs grow out of the relief either side of the road.
        # Leave the designated rim at least twelve metres over a window.
        line=self.line
        wall=not self.exposed(side)
        for i,s in enumerate(line.grid(self.rand.uniform(11.,16.))):
            p,r,w,h=line.section(s)
            f=np.cross(UP,r)
            near=min(s-line.a,line.b-s)
            if not wall and near>19. and i%4!=0:continue
            u=self.rand
            size=1.28 if near<6. else 1.
            cold=self.cold
            pillar=p+side*r*(w+5.3*size)
            # Erode the bases in steps. At a window leave the side ribs
            # standing rather than continuing an opaque tube.
            base=-(13. if self.sunk else 22.)
            self.buttresses[side].append(s)
            a=pillar+UP*base
            b=pillar+UP*(h+u.uniform(2.4,6.6))+f*u.uniform(-2.8,2.8)
            self.spine(a,b-a,u.uniform(5.5,7.3)*size,STONE2 if cold else STONE)
            if self.striped:
                for j in range(3):
                    a=pillar-side*r*u.uniform(.7,1.7)+UP*(h*(j/3.)-5.)
                    self.spine(a,UP*u.uniform(5.5,9.),size*u.uniform(5.75,7.6),STONE2 if j==2 else STONE,1,9)
            if cold:
                for j in range(3):
                    root=p+side*r*(w+u.uniform(.5,4.4))+f*u.uniform(-5.,5.)-UP*u.uniform(5.,10.)
                    self.spine(root,UP*u.uniform(12.,24.)+f*u.uniform(-2.,2.)-side*r*2.7,
                               u.uniform(1.7,3.8),GLASS,0 if j==0 else 1,6)
            if self.hot:
                for j in range(3):
                    root=p+side*r*(w+u.uniform(-.26,4.4))+f*u.uniform(-6.,6.)-UP*12.
                    self.spine(root,UP*u.uniform(9.,22.)+f*1.1,u.uniform(1.35,3.42),
                               FLOW if self.kind=='rift' and j==1 else STONE,0 if j==0 else 1,6)
            if self.green:
                self.roots(s,side)
            if self.sunk:
                for j in range(3):
                    a=p+side*r*(w+u.uniform(-.52,2.5))+f*u.uniform(-5.,5.)-UP*9.
                    self.spine(a,UP*u.uniform(9.3,18.3)+f*u.uniform(-3.,3.),u.uniform(1.4,2.6),
                               FLOW if self.kind=='vent' else GLASS,1,6)

    def foliage(self,root,height,normal,along,side):
        # A fan of folded blades growing directly from the carrier root.
        # The four source leaves are on the existing CC0 Calathea scan.
        rng=self.rand
        for j in range(5):
            phi=.51*(j-2)+rng.uniform(-.24,.24)
            radial=normal*np.cos(phi)+np.sin(phi)*along
            right=np.cross(UP,radial)
            y=np.linspace(0.,1.,7)[:,None]
            x=np.linspace(-1.,1.,5)[None,:]
            v=np.sin(y*np.pi)
            chord=height*rng.uniform(.72,1.17)
            centre=root+np.outer(y[:,0],radial*chord)+np.outer((v*.28+y*rng.uniform(-.52,.28))[:,0],UP*chord)
            width=.024+.31*v**.57
            blade=centre[:,None,:]+right*(width*x)[:,:,None]*chord
            blade+=((.086*(x*x)-.034)*v)[:,:,None]*UP*chord
            # Keep the central rib and the outer rim of the scanned leaf.
            u=.233+.174*x*width/.334
            uv=np.stack([u,.429-.397*y+x*0.],axis=2)
            uv[:,:,1]+=.493*(j%2)
            self.mesh.strip(blade,14,.91+.2*y,1,uv=uv)
            stem=centre[1]
            self.mesh.bar(root,stem,.063,.071,STONE2,UP,.84,1)

    def roots(self,s,side):
        p,r,w,h=self.line.section(s)
        f=np.cross(UP,r)
        u=self.rand
        i=int(abs(self.depth-s).argmin())
        step=1 if side<0 else -1
        rim=0 if side<0 else self.underside.shape[1]-1
        # The web starts inside the actual ceiling. At an opening the
        # same curved ribs become the separate buttress roots.
        for j in range(3):
            offset=(j-1)*1.75
            a=self.underside[i,rim+step*(5+j)]+UP*1.12+f*offset*.24
            b=p+side*r*(w+1.86)+f*offset
            t=np.linspace(0.,1.,17)
            y=t[:,None]
            bend=np.sin(t*np.pi)
            arc=b+UP*(h-5.3)+f*u.uniform(-1.6,1.6)
            stop=b+UP*7.1+f*u.uniform(-1.6,1.6)
            floor=b+side*r*3.-UP*14.
            centres=a*(1-y)**3+arc*3.*y*(1.-y)**2+stop*3.*(1.-y)*y**2+floor*y**3
            centres+=np.outer(bend*np.sin(t*8.+s),f)*1.54
            centres+=np.outer(bend*np.sin(t*6.+1.52),r*side)*1.96
            z=unit(np.gradient(centres,axis=0))
            right=unit(np.cross(z,f))
            along=unit(np.cross(right,z))
            radius=u.uniform(.91,1.54)*(1.12+.31*np.cos(5.42*t+j))
            spin=np.linspace(0.,np.pi*2.,11)
            grain=1.+.117*np.sin(spin*4.-t[:,None]*2.1)
            grid=centres[:,None,:]+(radius[:,None]*grain)[:,:,None]*(
                np.sin(spin)[None,:,None]*along[:,None,:]+np.cos(spin)[None,:,None]*right[:,None,:])
            self.mesh.strip(grid,STONE2,.75+.24*t[:,None],0 if j==0 else 1)
            if j==1:
                spot=np.argmin(abs(centres[:,1]-p[1]-u.uniform(3.2,10.6)))
                self.foliage(centres[spot]-r*side*(radius[spot]*.85),u.uniform(2.46,3.55),-side*r,f,side)
        # Hanging runners emerge from the underside. Offset roots along
        # the column so no two tips end at the same height.
        for j in range(5):
            m=int(u.integers(4,10))
            index=int(np.clip(i+j-2,0,len(self.underside)-1))
            root=self.underside[index,rim+step*m]+UP*.67
            length=min(root[1]-p[1]-9.,u.uniform(4.5,13.))
            if length<1.6:continue
            self.spine(root,-UP*length+r*side*1.07,u.uniform(.18,.44),STONE2,1,7,f*1.26)

    def vault(self):
        line=self.line
        x=line.grid(2.67 if self.cold else 2.92)
        p,r,w,h=line.section(x)
        n=27
        # Follow the bend as an arch, with a different lower edge on
        # either side. A lip widens towards daylight at both portals.
        u=np.linspace(-1.,1.,n)[None,:]
        s=(x-line.a)[:,None]
        a=u*np.pi*.5
        t=np.cos(a)
        v=np.sin(a)
        if self.line.spec.twin>=0:
            # The maximum width has to remain available all the way up
            # to the inverted road in the upper half of the same vault.
            v=np.sign(v)*np.power(np.abs(v),.62)
            t=np.power(np.maximum(0.,t),.53)
        phase=self.phase
        grain=(np.sin(s*.108+u*5.4+phase)*1.28+np.sin(.201*s-u*8.+phase)*.91
               +np.cos(s*.26+u*14.25)*.56+np.cos(s*.036-u*29.+phase)*.91)
        if self.cold:grain=np.abs(grain)*1.1-1.
        if self.striped:grain=np.round(grain*1.52)*.68
        noise=self.rand.uniform(-.51,.51,grain.shape)
        margin=smooth(22.,0.,np.minimum(s,line.length-s))
        # Left and right rock faces end at different heights over an
        # overlook. The roof itself is never pierced above a junction.
        left,right=[self.exposed(sign) for sign in (-1,1)]
        reveal=np.where(u<0.,float(left),float(right))
        spring=-6.1+(17.6+1.5*np.sin(s*.126+phase))*reveal
        if self.sunk:spring+=4.
        shell=w[:,None]+2.9+grain+margin*2.2+noise
        height=h[:,None]+1.8+1.46*grain+noise
        width=v*shell
        y=spring+(height-spring)*t
        skin=p[:,None,:]+r[:,None,:]*width[:,:,None]+y[:,:,None]*UP
        # Pull irregular lips beyond the entrance. Relief on the rim
        # continues across the outer rock so there is no paper edge.
        d=unit(np.cross(UP,r))
        skin+=d[:,None,:]*((np.sin(u*10.+phase)*3.1+noise*2.)*margin)[:,:,None]
        self.underside=skin
        self.depth=x
        rise=t*(5.2+np.sin(u*13.+s*.05)*1.31)
        rind=skin+v[:,:,None]*r[:,None,:]*4.4+rise[:,:,None]*UP
        ao=np.clip(.75+.19*t-.068*grain,.57,1.18)
        mode=FLOW if self.kind in ('rift','vent') else GLASS if self.kind=='sapphire' else STONE
        self.mesh.strip(skin,mode,ao)
        self.mesh.strip(rind,STONE2 if self.cold else STONE,.94)
        for j in (0,-1):
            self.mesh.strip(np.stack([skin[j],rind[j]]),STONE,1.02)
            self.mesh.strip(np.stack([skin[:,j],rind[:,j]]),STONE,.71)
            if not (left if j==0 else right):
                skirts=np.stack([rind[:,j],rind[:,j]-UP*(13. if self.sunk else 18.)])
                self.mesh.strip(skirts,STONE,.67)
        # Spires grow off the measured underside, not a second approximate
        # surface. Keep the centre framing open for the jump or the fork.
        for i in range(len(x)):
            if self.striped or self.green:continue
            if (self.sunk or self.hot) and i%2==1:continue
            j=self.rand.choice([5,6,7,8,18,19,20,21])
            pos=skin[i,j]
            clear=pos[1]-p[i,1]
            limit=clear-(20. if self.sunk else 11.)-max(0.,h[i]-32.)
            if limit<2.:continue
            for k in range(3 if self.cold else 1):
                length=max(1.,min(limit,self.rand.uniform(4.,12.)))
                a=pos+UP*(1.46 if k==0 else 2.66)+d[i]*k*.61
                tint=GLASS if self.cold else STONE
                if k==1:length*=.52
                thrust=min(1.,.091*length)*r[i]*(1 if j<13 else -1)
                self.spine(a,-UP*length+thrust,self.rand.uniform(.31,1.33),tint,0 if k==0 else 1,7)
        for j in (0,-1):
            for i in range(3,n-3,3):
                root=rind[j,i]-d[j]*(3.2 if j else -3.2)-UP*2.
                self.spine(root,UP*self.rand.uniform(4.5,10.)+d[j]*2.,self.rand.uniform(1.67,3.54),STONE2 if self.cold else STONE,0,9)

    def build(self):
        self.vault()
        for side in (-1,1):
            self.fascia(side)
        # Low guide lamps read as part of the track. Use the same palette
        # at a distance and keep any high frequency hardware away from the lip.
        line=self.line
        if not self.sunk:
            for j,x in enumerate(line.grid(28.)):
                p,r,w,h=line.section(x)
                f=np.cross(UP,r)
                if j%2==1:self.mesh.lights.append([*np.round(p+UP*8.,3),1.27 if self.hot else .81])
                for side in (-1,1):
                    if self.exposed(side):continue
                    root=p+side*r*(w-.8)
                    self.mesh.bar(root-UP*8.,root+UP*4.,1.43,1.53,IRON,r)
                    self.mesh.bar(root+UP*3.1,root+UP*4.4,1.64,1.8,PAINT,r)
                    self.mesh.bar(root+UP*3.4,root+UP*4.,1.72,1.91,LAMP,r)
                    self.mesh.bar(root+UP*4.4,root+UP*4.8,1.9,1.93,TRIM,r,detail=1)
        return self.mesh
