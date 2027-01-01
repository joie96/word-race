"""Foundations placed after the landscape has been graded.

A pass at elevation can have another road directly underneath it. All the
levels of a jump, a bank, and the bore of a glass tube must remain clear.
Test the full proposed column, not just its base on the height field.
"""
import json
import numpy as np
from plan import ROOT,UP,norm


class SiteGround:
    def __init__(self,key,g):
        self.sea=key.startswith('u')
        with (ROOT/'Game/assets/Scenery'/(key+'.scape')).open('rb') as f:
            assert f.read(4)==b'WRS2'
            head=json.loads(f.read(int.from_bytes(f.read(4),'little')))
            self.size=n=int(head['size'])
            if not n:return
            f.seek(-n*n*4,2)
            self.field=np.frombuffer(f.read(),'<f4').reshape(n,n)
        self.origin=np.array(head['origin'])
        self.step=float(head['step'])
        objects=[]
        for e in g.links:
            pad=4.8 if not e.air else 10.4
            radius=e.width+pad
            high=11. if not e.air else 19.
            if self.sea:
                radius=np.maximum(radius,24.)
                high=24.
            extent=np.column_stack([e.xyz,radius,np.full(len(e.xyz),high),np.full(len(e.xyz),high if self.sea or e.air else 3.78)])
            objects.append(extent)
            if e.wall:
                for fraction in (.5,1.):
                    p=extent.copy()
                    p[:,:3]+=fraction*(e.side(e.wall)-e.xyz)
                    objects.append(p)
        self.occupied=np.vstack(objects)

    def floor(self,q):
        i,j=np.clip((q[::2]-self.origin)/self.step,0,self.size-1.0001)
        x,z=int(i),int(j)
        u,v=i-x,j-z
        a,b=self.field[z,x:x+2]
        c,d=self.field[z+1,x:x+2]
        return a+(b-a)*u+(c-a)*v+(d+a-b-c)*max(0.,u+v-1.)

    def drop(self,q,radius):
        if not self.size:return 0.
        low=self.floor(q)-7.-radius*.56
        if low>=q[1]-3.:return 0.
        x,y,z,r,h,d=self.occupied.T
        close=((x-q[0])**2+(z-q[2])**2<(r+radius)**2)&(y+h>=low)&(y-d<=q[1])
        if close.any():return 0.
        return q[1]-low

    def natural(self,scene):
        # The feet flare only on the outside of each wall. Irregular pots
        # of different breadth break up long banks seen from the other deck.
        path=scene.line
        rnd=scene.rand
        for sign in (-1,1):
            spacing=13.8 if not scene.exposed(sign) else 39.
            for index,x in enumerate(path.grid(spacing)):
                p,right,w,h=path.section(x)
                # Reuse the actual buttress station on an open side.
                if scene.exposed(sign):
                    x=min(scene.buttresses[sign],key=lambda t:abs(t-x))
                    p,right,w,h=path.section(x)
                place=p+right*(w+5.25)*sign-UP*(4.5 if scene.sunk else 8.6)
                radius=rnd.uniform(5.8,9.3)
                for scale in (radius,4.7,2.4):
                    height=self.drop(place,scale*1.35)
                    if height>0:break
                else:continue
                foot=place-UP*height
                rim=np.arange(10)*np.pi*2./9.+rnd.uniform(-.88,.88)
                ring=np.outer(np.cos(rim),right)+np.outer(np.sin(rim),np.cross(right,UP))
                rock=scene.striped or scene.hot
                if rock:
                    y=np.array([0.,.26,.45,.47,.77,.94,1.])
                    weights=np.array([1.13,1.06,1.03,.86,.81,.94,.79])
                else:
                    y=np.array([0.,.25,.56,.82,1.])
                    weights=np.array([1.17,.98,.69,.66,.86])
                centre=foot+np.outer(y,UP*(height+3.7))
                radial=rnd.uniform(.88,1.09,(len(y),len(rim)))
                radial[:,-1]=radial[:,0]
                cloud=centre[:,None,:]+ring[None,:,:]*(scale*radial*weights[:,None])[:,:,None]
                # Fill the seam under small buttresses as well as cliff bases.
                cloud=np.concatenate([cloud,cloud[-1:]*.006+centre[-1]*.994])
                scene.mesh.strip(cloud,0,.79)

    def bridge(self,scene):
        from arcade_architecture import IRON,STONE2,TRIM,PLATE
        stone=scene.kind in ('sun','sanctuary','tomb','ruins')
        sea=scene.kind=='quay'
        path=scene.line
        for x in path.grid(27. if stone else 52.):
            p,r,w,h=path.section(x)
            for sign in (-1,1):
                start=p+r*sign*(w+(1.6 if stone else -.2))-UP*4.82
                depth=self.drop(start,6.1 if stone else 4.77)
                if depth<=0.:continue
                d=start-UP*depth
                # Pile cap, stanchion, splice collars, keyed footing.
                pier=STONE2 if stone else IRON
                scene.mesh.bar(d,start,7.4 if stone else 4.3,6.5 if stone else 4.,pier,r,.77)
                top=start-UP*(4.36 if stone else 2.4)
                scene.mesh.bar(top-UP,top+UP*.28,8.1 if stone else 5.9,7.3 if stone else 6.1,
                               TRIM if stone or sea else PLATE,r,.83)
                if depth>28. and not stone:
                    for m in np.arange(18.,depth-7.,22.):
                        pos=start-UP*m
                        scene.mesh.bar(pos,pos+UP*1.15,5.75,5.83,TRIM,r,.87,1)
