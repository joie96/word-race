"""Architectural sections for the eight championships.
Dimensions depend on the actual fork and never on the number of players.
"""
import numpy as np
from plan import UP, norm, unit
from arcade_mesh import Mesh


# Indices into arcade.gdshader. A change of pigment need not split a draw.
STONE,PLATE,IRON,PAINT,LAMP,VENT,CARVING,GLASS,FLOW,TRIM,STRIP,WALL,WINDOW,STONE2=range(14)


class Arcade:
    def __init__(self,line,rng):
        self.line=line
        self.rand=rng
        self.kind=line.spec.kind
        self.mode=line.spec.view
        self.mesh=Mesh()
        self.rib_step=18.
        self.canopy=True

    def exposed(self,side):
        return self.mode in ('both','sky') or self.mode==('left' if side<0 else 'right')

    def deck(self):
        # A shallow service pit beneath the racing surface rather than a
        # flush slab. The cut between branches and the drains remain visible.
        line=self.line
        grid=line.grid(4.5)
        mesh=self.mesh
        for sign in (-1,1):
            lip=sign
            profile=[(0.,0.,0.,-5.),(lip,sign*1.,0.,-5.),(lip,sign*1.,0.,-6.7),(0.,0.,0.,-6.7)]
            mesh.strip(line.swept(grid,profile),IRON,.65)
            for x in (line.a,line.b):
                p,r,w,h=line.section(x)
                mesh.bar(p-UP*5.87,p+lip*r*w-UP*5.87,1.15,1.78,PLATE)
        for side in (-1,1):
            self.rail(grid,side,-.3,1.5,.85,0,PLATE)
            self.rail(grid,side,-1.27,1.44,.14,0,LAMP)

    def rail(self,x,side,dr,y,rise,upper,kind,detail=0):
        line=self.line
        p=line.swept(x,[(side,dr*side,upper,y),(side,dr*side,upper,y+rise)])
        self.mesh.strip(p,kind,1.,detail)

    def shell(self,x,profile,kind,tone=1.,detail=0):
        grid=self.line.swept(x,profile)
        # Separate skins on sharp changes of direction. Do not bend the
        # normal of a flat plate across the corner.
        for j in range(len(profile)-1):
            self.mesh.strip(grid[:,j:j+2],kind,tone,detail)

    def ticks(self,x,side,y,n,angle=0.,coat=TRIM):
        p,r,w,h=self.line.section(x)
        f=np.cross(UP,r)
        for j in range(n):
            base=p+side*(w-1.11)*r+UP*y+f*((j-(n-1)*.5)*.81)
            self.mesh.bar(base,base+UP*1.52+f*angle,.32,.11,coat,r,1.,1)

    def light(self,p,h,scale=1.):
        self.mesh.lights.append([*np.round(p+UP*min(h*.58,11.4),3),round(scale,2)])

    def build(self):
        if self.kind in ('tomb','sun','ruins','sanctuary'):self.temple()
        elif self.kind in ('relay','airlock','coil','reactor'):self.chamber()
        else:self.hall()
        return self.mesh

    def hall(self):
        line,mesh,kind=self.line,self.mesh,self.kind
        forge=kind in ('foundry','mine')
        ridge=kind in ('snowbreak','station')
        quay=kind in ('dock','quay')
        high=kind in ('terminal','atrium','dock')
        pitch=21.5 if high else 17.6 if not forge else 15.8
        rib=line.grid(pitch)
        x=line.grid(4.5)
        # At the port the *player* is already inside a glass tube.
        # Keep the dock floor outside its entire swept bore.
        if kind!='quay':self.deck()
        from arcade_roofs import crown as roof_frame
        roof_frame(self,rib)
        for side in (-1,1):
            wide=side
            openwall=self.exposed(side)
            if not openwall:
                self.shell(x,[(wide,side,.0,-6.),(wide,side,1.,-3.8),(wide,side*2.,1.,-3.2),
                              (wide,side*2.,0.,-6.)],WALL if not forge else PLATE,.83)
                self.rail(x,side,.72,2.4,5.2,0.,WINDOW if high or ridge or quay else VENT)
                self.rail(x,side,.51,7.88,.8,0.,PAINT)
                self.rail(x,side,.44,8.94,.11,0.,LAMP)
            else:
                self.shell(x,[(wide,side*1.,0.,2.12),(wide,side*1.,0.,-6.5),
                              (wide,-side*.75,0.,-6.5),(wide,-side*.75,0.,2.12),
                              (wide,side*1.,0.,2.12)],PLATE)
                self.rail(x,side,-.91,1.67,.43,0.,TRIM)
            self.rail(x,side,-1.27,-5.27,.55,1.,PAINT)
            self.rail(x,side,-1.35,-4.71,.16,1.,LAMP)
            # A high carrier rail mounted on the external face.
            self.shell(x,[(wide,side*3.0,1.,-6.),(wide,side*3.0,1.,-2.5),
                          (wide,-side*1.,1.,-2.5)],IRON if not ridge else PLATE)
            self.rail(x,side,3.04,-5.3,.52,1.,PAINT)
            self.rail(x,side,3.08,-4.87,.12,1.,LAMP)
        for j,v in enumerate(rib):
            end=j in (0,len(rib)-1)
            p,r,w,h=line.section(v)
            f=np.cross(UP,r)
            span=2.5 if end else 1.28
            if j%2==0:self.light(p,h,1.15 if not high else .87)
            for side in (-1,1):
                foot=p+r*side*(w-.32)
                inner=foot-side*r
                col=foot-UP*6.97
                crown=foot+UP*(h-5.)
                mesh.bar(col,crown,span,2.43 if end else 1.35,PLATE,r)
                mesh.bar(col-r*side*.17,inner+UP*2.28,span+.52,2.56,IRON,r)
                mesh.bar(foot+UP*2.08,foot+UP*2.58,span+.3,2.62,PAINT,r)
                if end or j%3==1:
                    mesh.bar(inner+UP*3.08-r*side*.68,inner+UP*(h-5.8)-r*side*.68,.48,.48,LAMP,r)
                if end:
                    along=f*(-1. if not j else 1.)
                    port=foot+along*1.28
                    mesh.bar(port-UP*6.9,port+UP*(h-5.),2.79,1.38,TRIM,along)
                    mesh.bar(port+UP*2.42+along*.74,port+UP*(h-5.92)+along*.74,1.16,.19,VENT,along)
                if j==len(rib)-1:continue
                following,direction,width2,rise=line.section(rib[j+1])
                remote=following+direction*side*(width2-.32)
                night=remote+UP*(rise-5.)
                if forge or quay or ridge:
                    if j%2==0:mesh.bar(crown,remote+UP*2.52,1.09,.83,TRIM,f)
                    else:mesh.bar(foot+UP*2.51,night,1.09,.83,TRIM,f)
                if not self.exposed(side):
                    self.ticks((v+rib[j+1])*.5,side,9.40,4,.72,TRIM if forge else PAINT)
                if forge:
                    for m in range(2):
                        st=inner+UP*(5.1+m*1.9)
                        stop=remote-side*direction+UP*(5.1+m*1.9)
                        mesh.bar(st,stop,1.04,1.04,TRIM if m else IRON)
                        for a1 in (.28,.72):
                            middle=st*(1.-a1)+stop*a1
                            d=unit(stop-st)*.24
                            mesh.bar(middle-d,middle+d,1.46,1.46,PAINT,detail=1)

    def chamber(self):
        line,mesh,kind=self.line,self.mesh,self.kind
        pulse=kind in ('coil','reactor')
        self.deck()
        x=line.grid(4.3)
        rib=line.grid(15.8 if pulse else 22.)
        # Vaults in a launch facility or a power station. The lower
        # opening stays rectangular for level gates and side launches.
        n=8
        angles=np.linspace(-np.pi*.5,np.pi*.5,n+1)
        cx=np.sin(angles)
        cy=.46+.64*np.cos(angles)
        for side in (-1,1):
            self.shell(x,[(side,2.*side,0.,1.64),(side,2.*side,0.,-5.8),
                          (side,-.15*side,0.,-5.8),(side,-.15*side,0.,1.64),(side,1.9*side,0.,1.64)],IRON)
            self.rail(x,side,-.2,1.1,.44,0.,PAINT)
            if not self.exposed(side):
                self.shell(x,[(side,1.3*side,0.,1.6),(side,1.3*side,.5,0.)],VENT if pulse else WINDOW)
        for j,t in enumerate(rib):
            p,r,w,h=line.section(t)
            portal=j in (0,len(rib)-1)
            f=np.cross(UP,r)
            frame=p+np.outer(cx*w,r)+np.outer(cy*h,UP)
            if j%2==0:self.light(p,h,1.22)
            size=2.44 if portal or (pulse and j%2==0) else 1.13
            material=TRIM if portal else PAINT if j%3==1 else IRON
            for y in range(n):
                a,b=frame[y:y+2]
                mesh.bar(a,b,size,1.8,material,f)
                gap=unit(b-a)*.4
                outward=unit(.5*(a+b)-p-UP*h*.46)
                if portal or y in (1,6) or pulse:
                    mesh.bar(a+gap-outward*(.56*size),b-gap-outward*(.56*size),.24,.42,LAMP,f)
                if portal:
                    mesh.bar(a+f*1.14,b+f*1.14,3.8,.67,IRON,f)
                    mesh.bar(a-f*1.14,b-f*1.14,3.8,.67,IRON,f)
                    mesh.bar(a+f*1.68+gap,b+f*1.68-gap,1.33,.4,PAINT,f)
                    mesh.bar(a-f*1.68+gap,b-f*1.68-gap,1.33,.4,PAINT,f)
                if j==len(rib)-1:continue
                if (y in (0,1) and self.exposed(-1)) or (y in (6,7) and self.exposed(1)):continue
                if self.mode=='sky' and y in (3,4):continue
                slots=np.linspace(t+.24,rib[j+1]-.24,5)
                for amt,skin in [(1.02,PLATE if y not in (0,7) else VENT),(1.105,IRON)]:
                    a0=[(cx[z]*amt,0.,(cy[z]-.46)*amt+.46,0.) for z in [y,y+1]]
                    self.shell(slots,a0,skin,.85)
            for side in (-1,1):
                top=p+UP*(h*.46)+side*r*w
                base=p-UP*6.+side*r*w
                mesh.bar(base,top,2.38,size+.52,material,f)
                mesh.bar(base+UP*7.-side*r*1.57,top-side*r*1.57,.3,.44,LAMP,f)
                if j+1==len(rib):continue
                z=1 if side<0 else n-1
                near,far=t,rib[j+1]
                reach=np.linspace(near,far,6)
                step=side*1.18
                beam=side*(.81 if pulse else .69)
                self.shell(reach,[(beam,step,.85,0.),(beam,0.,.85,0.),
                                  (beam,0.,.85,1.8),(beam,step,.85,1.8)],IRON,.93)
                self.shell(reach[1:-1],[(beam,step*.86,.85,-.03),(beam,step*.14,.85,-.03)],LAMP)
                cur=line.path(reach,side=cx[z],v=cy[z])
                for a,b in zip(cur,cur[1:]):mesh.bar(a,b,.83,.98,PLATE,detail=1)

    def temple(self):
        line,mesh=self.line,self.mesh
        jungle=self.kind in ('ruins','sanctuary')
        inlay=20 if jungle else CARVING
        temple=self.kind in ('tomb','sanctuary')
        x=line.grid(4.)
        rib=line.grid(17. if jungle else 15.8)
        # Recessed plinth with a slot under the road and stepped parapets.
        for side in (-1,1):
            profile=[(side,-side*3.,0.,-7.),(side,-side*3.,0.,1.3),
                     (side,side*3.,0.,1.3),(side,side*3.,0.,-10.),
                     (side,-side*2.,0.,-10.),(side,-side*3.,0.,-7.)]
            self.shell(x,profile,STONE2)
            self.rail(x,side,-3.04,.44,.53,0.,TRIM)
            self.rail(x,side,-3.11,.34,.12,0.,LAMP)
            if not self.exposed(side):
                self.shell(x,[(side,2.8*side,0.,-4.),(side,2.8*side,1.,1.),
                              (side,5.*side,1.,.45),(side,6.*side,0.,-8.)],WALL,.91)
                self.rail(x,side,2.74,2.15,5.48,0.,inlay)
                self.rail(x,side,2.52,7.71,.66,0.,TRIM)
            ledge=[(side,3.58*side,1.,1.79),(side,3.58*side,1.,-2.37),
                   (side,-2.62*side,1.,-2.37),(side,-2.62*side,1.,-.6),
                   (side,-4.*side,1.,.32),(side,-4.*side,1.,1.79)]
            self.shell(x,ledge,STONE2)
            self.rail(x,side,-2.69,-1.89,.65,1.,TRIM)
        for j,t in enumerate(rib):
            p,r,w,h=line.section(t)
            f=np.cross(UP,r)
            portal=j in (0,len(rib)-1)
            if j%2==1:self.light(p,h,1.05)
            if jungle:
                from arcade_roofs import stepped_lintel
                stepped_lintel(self,p,r,w,h,(-1. if j==0 else 1.)*f,portal,temple or j%3==0)
            else:
                # Deep lintel, individual stone courses and a gilded cornice.
                for height,span,girth,depth,coat in [(-.12,2.5,2.,4.7,STONE2),(1.19,3.1,.61,5.,TRIM),
                                                     (2.38,4.,1.77,5.26,WALL)]:
                    if not portal and height>0:continue
                    centre=p+UP*(h+height)
                    sidewall=r*(w+span)
                    mesh.bar(centre-sidewall,centre+sidewall,depth,girth,coat)
                if portal:
                    front=(-1 if j==0 else 1)*f
                    brow=p+UP*(h+.16)+front*2.52
                    mesh.bar(brow-r*(w+2.7),brow+r*(w+2.7),.67,1.16,inlay)
                    mesh.bar(brow-UP+r*(-w-3.),brow-UP+r*(w+3.),.75,.29,LAMP)
                    # A faceted sun disc and two swept, stacked wings.
                    medial=brow+UP*.88+front*.58
                    from arcade_details import sun
                    sun(mesh,medial,front,r)
            for side in (-1,1):
                col=p+side*r*(w-.24)
                block=4.4 if portal else 2.67
                for a,b,gain,coat in [(-8.,1.,1.66,STONE),(1.,2.,1.45,TRIM),(2.,h-6.,1.,WALL),
                                      (h-6.,h-5.3,1.18,PAINT),(h-5.3,h-4.9,1.17,LAMP),
                                      (h-4.9,h-3.,1.39,inlay),(h-3.,h-1.,1.66,TRIM)]:
                    mesh.bar(col+UP*a,col+UP*b,block*gain,block*gain,coat,r)
                face=col-side*r*(block*.5+.07)
                mesh.bar(face+UP*2.32,face+UP*(h-6.24),block*.72,.21,inlay,r)
                if portal:
                    front=(-1 if j==0 else 1)*f
                    outer=col+side*r*4.86+front*.83
                    for a,b,gain,coat in [(-10.,2.,1.33,STONE),(2.,h-.8,1.16,STONE2),
                                          (h-.8,h,.98,TRIM),(h,h+3.45,1.43,WALL),(h+3.45,h+3.93,1.5,TRIM)]:
                        mesh.bar(outer+UP*a,outer+UP*b,6.2*gain,6.9*gain,coat,f)
                    skin=outer+front*4.04
                    mesh.bar(skin+UP*2.1,skin+UP*(h-1.11),3.12,.24,inlay,f)
                    for sub in (-1,1):
                        edge=skin+sub*r*1.71
                        mesh.bar(edge+UP*2.,edge+UP*(h-1.2),.23,.29,TRIM,f)
            if j==len(rib)-1:continue
            if jungle:
                from arcade_roofs import court
                court(self,t,rib[j+1],temple and self.mode!='sky' and j%4!=2)
                continue
            zone=np.linspace(t,rib[j+1],6)
            # Individual roof slabs. Shafts of sun at changing intervals.
            keep=temple and self.mode!='sky' and j%4!=2
            for side in (-1,1):
                radius=0. if keep else .38
                self.shell(zone,[(side*radius,0.,1.,2.55),(side*radius,0.,1.,.92),
                                 (side,side*2.8,1.,.92),(side,side*2.8,1.,2.55),
                                 (side*radius,0.,1.,2.55)],STONE2)
