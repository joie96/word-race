"""Orbital observation tower. Z up. All four decks share their landmarks
and strips in every LOD. Inset service panels follow the curved hull."""
from math import hypot
from worlds import (Model, Z, O, tau, az, rotate2, steel, silver, gold,
                    cyan, red, amber, window, pearl, carbon, teal)


class Observatory(Model):
    def __init__(self,lod):
        super().__init__()
        self.skin={}
        self.smooth=set()
        self.lod=lod

    def turn(self,center,sections,n):
        """One closed surface per stack. Share normals around the ring and
        separate them across the join between an inset and a rolled edge.
        An integer wrap count prevents texture seams at the back."""
        h,r=sections[0]
        for layer in sections[1:]:
            z,s,metal=layer[:3]
            wraps=layer[3] if len(layer)>3 else 1
            top=1. if metal==window else hypot(h-z,r-s)*.108
            base=len(self.vertices)
            for k,(y,rad) in enumerate(((h,r),(z,s))):
                for i in range(n):
                    t=i/n
                    self.skin[len(self.vertices)]=(t*wraps,k*top,wraps)
                    self.vertices.append(center+az(t*tau)*rad+Z*y)
            for i in range(n):
                u=base+i
                w=base+(i+1)%n
                self.smooth.add(len(self.faces))
                self.face([u,w,w+n,u+n],metal)
            h,r=z,s

    def deck(self,h,r):
        lod=self.lod
        center=Z*h
        n=(72,40,28,20)[lod]
        # Keep the window interspaces in the same position at distance.
        panes=24 if r>15. else 18
        skin=[(-6.48,2.4)]
        if lod==0:
            skin+=[(-6.48,r*.46,steel),(-6.29,r*.491,silver),
                   (-5.85,r*.512,steel),(-5.71,r*.58,carbon,8),
                   (-5.43,r*.622,silver),(-5.28,r*.653,steel)]
        elif lod==1:
            skin+=[(-6.32,r*.484,steel),(-5.71,r*.58,carbon,8),(-5.28,r*.653,steel)]
        else:
            skin+=[(-6.07,r*.56,steel)]
        if lod<3:
            skin+=[(-4.05,r*.778,pearl),(-2.51,r*.89,pearl)]
            if lod<2:
                skin+=[(-2.412,r*.887,steel),(-2.16,r*.906,steel)]
        skin+=[(-.613,r-.086,pearl)]
        if lod==0:
            skin+=[(-.436,r+.184,silver),(-.302,r+.209,steel)]
        skin+=[(-.203,r+.22,cyan),(.036,r+.22,cyan)]
        if lod==0:
            skin+=[(.13,r+.19,steel),(.222,r-.183,steel)]
        skin+=[(2.568,r-.461,window,panes)]
        if lod<3: skin+=[(2.636,r-.246,steel)]
        if lod==0:
            skin+=[(2.898,r-.308,silver),(3.16,r-.606,pearl),
                   (3.344,r-1.217,pearl),(3.408,r-1.663,teal)]
        skin+=[(4.427,r*.682,pearl)]
        if lod<3:
            skin+=[(4.541,r*.591,silver)]
            if lod<2:skin+=[(4.338,r*.574,steel)]
            skin+=[(4.39,r*.386,carbon,7),(4.607,r*.364,steel)]
        skin+=[(4.62,2.,steel)]
        self.turn(center,skin,n)
        if lod<3:
            for j in range(panes):
                a,b=rotate2(j*tau/panes)
                q=center+a*(r-.278)
                if lod==0 or j%3==0:
                    g=steel if j%3 else pearl
                    self.beam(q-Z*.057+a*.108,q+Z*2.761-a*.263,
                              .058 if j%3 else .166,g,b,.091 if j%3 else .234)
                if lod==0 and j%3==0:
                    t=center+a*(r-.218)+Z*1.79
                    self.box(t,a*.128,b*.192,Z*.246,steel)
                    self.box(t+a*.129,a*.059,b*.126,Z*.097,gold)
            # Struts taper into the plate and the spine, including on the
            # smallest observation deck. They stop short of the light band.
            for j in range(8):
                a,b=rotate2(j*tau/8)
                foot=center+a*3.1-Z*9.728
                end=center+a*(r*.901)-Z*1.664
                self.beam(foot,end,.36,steel,b,.326)
                if lod<2:
                    self.beam(foot-Z*.194,end-Z*.29,.282,silver,b,.11)
                    # Angular maintenance hatch in the underside of the deck.
                    p=center+a*(r*.851)-Z*3.169
                    u=(a*1.15+Z).normalized()
                    w=u.cross(b)
                    self.box(p,b*.806,u*.984,w*.251,steel)
                    self.box(p-w*.257,b*.664,u*.862,w*.058,carbon)
                    for side in (-1,1):
                        self.box(p-w*.291+u*.739+b*side*.666,b*.137,u*.124,w*.065,amber)
                if lod==0:
                    ring=center+a*(r*.68)+Z*4.44
                    self.box(ring,a*.31,b*.468,Z*.122,steel)
                    self.box(ring+Z*.126,a*.19,b*.327,Z*.038,cyan)

    def structure(self):
        lod=self.lod
        n=(56,28,20,12)[lod]
        self.turn(O,[(-120.,.078),(-118.67,1.04,silver),(-117.74,1.14,cyan),
                    (-111.51,2.38,steel),(-109.8,3.8,pearl),(-109.4,3.93,cyan),
                    (-105.3,4.,steel),(-67.,4.47,steel),(-54.,4.89,silver),
                    (-44.,5.46,silver),(-31.,5.91,steel),(-18.,5.27,steel),
                    (-7.,5.06,silver),(12.,4.15,steel),(22.,3.55,silver),
                    (26.1,3.11,steel),(27.35,4.21,silver),(28.06,4.226,carbon,3),
                    (31.7,4.107,window,12),(32.11,4.288,pearl),(32.52,3.827,pearl),
                    (33.43,1.14,steel),(33.53,.252,steel)],n)
        if lod==0:
            for j in range(8):
                a,b=rotate2(j*tau/8)
                for low,lo,high,hi in [(-105.3,4.,-67.,4.52),(-67.,4.52,-46.,5.79),
                            (-46.,5.79,-21.,5.743),(-21.,5.743,-4.,5.214),
                            (-4.,5.214,16.,4.11),(16.,4.11,26.8,3.13)]:
                    self.beam(a*lo+Z*low,a*hi+Z*high,.164,silver,b,.24)
                if j%2==0:
                    self.beam(a*4.32-Z*99.,a*4.95-Z*55.,.088,cyan,b,.117)
            for s,r in [(-86.,4.5),(-60.,4.91),(-32.,5.86),(-15.,5.33),(3.,4.98),(24.,3.65)]:
                self.ring(Z*s,r,.39,steel,.47,n)
                self.ring(Z*s,r+.4,.055,teal,.197,n)
        elif lod==1:
            for z,r in [(-60.,4.91),(-32.,5.86),(-15.,5.33),(3.,4.98),(24.,3.65)]:
                self.ring(Z*z,r,.39,steel,.47,24)
        for z,r in [(-42.,17.),(-25.,21.),(-3.,14.),(15.,18.)]:
            self.deck(z,r)
        self.disc(Z*45.,Z,.4,27.,silver,(16,12,8,6)[lod])
        self.disc(Z*58.,Z,.43,1.03,red,(16,12,8,6)[lod])
        if lod<3:
            self.disc(Z*35.,Z,.781,4.5,steel,12)
            self.disc(Z*36.46,Z,.79,.226,cyan,12)
        obj=self.obj('Terminal'+('_Form'+str(lod) if lod else ''))
        for i in self.smooth:obj.data.polygons[i].use_smooth=True
        return obj


def build():
    return [Observatory(k).structure() for k in range(4)]
