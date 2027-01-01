"""Blender print geometry for the 37 cars. Coordinates in a 1000 unit square.
The bonnet is at y=0, spine at x=0, and the sills lie near x=±470.
Outlines and inlays are closed faces, not a font or raster transfer.
"""
from math import cos, sin, pi, tau, hypot
from random import Random


def path(*knots):
    """Line segments and cubic handles, sampled densely enough for 2K enamel."""
    line = []
    for p in knots:
        if len(p) == 2:
            line.append(p)
        else:
            x, y = line[-1]
            a, b, c, d, e, f = p
            n = max(6, min(48, int((hypot(a-x, b-y)+hypot(c-a, d-b)+hypot(e-c, f-d))/7)))
            for i in range(1, n+1):
                t = i/n
                u = 1-t
                line.append((x*u**3+3*a*u*u*t+3*c*u*t*t+e*t**3,
                             y*u**3+3*b*u*u*t+3*d*u*t*t+f*t**3))
    return line


def clip(points):
    for axis, lim, sign in ((0,-500,-1),(0,500,1),(1,0,-1),(1,1000,1)):
        if len(points)<3:
            return []
        out = []
        last = points[-1]
        for p in points:
            e, b = (p[axis]-lim)*sign, (last[axis]-lim)*sign
            if (e>0) != (b>0):
                k = b/(b-e)
                out.append(tuple(x+(y-x)*k for x,y in zip(last,p)))
            if e<=0:
                out.append(p)
            last = p
        points = out
    cleaned = []
    for p in points:
        if not cleaned or hypot(p[0]-cleaned[-1][0],p[1]-cleaned[-1][1])>.015:
            cleaned.append(p)
    if len(cleaned)>1 and hypot(cleaned[0][0]-cleaned[-1][0],cleaned[0][1]-cleaned[-1][1])<.015:
        cleaned.pop()
    return cleaned if len(cleaned)>2 else []


# Door coordinates measured on the visible skins (permanent car number).
# The other castings have a physical plate, side pipes or a narrow rocker.
# Their motifs stay unbroken behind those components.
DOORS = {
    # fore/aft, shoulder, safety radius, horizontal correction
     0:(476,348,43,1.14), 2:(504,341,56,.98), 3:(490,333,45,.84),
     6:(471,356,52,.91), 7:(510,345,49,.92), 11:(508,345,58,.81),
    13:(501,332,47,.76),14:(513,354,49,.79),15:(515,353,44,.81),
    21:(514,353,46,.78),23:(499,339,65,.93),24:(487,338,53,1.),
    25:(476,348,43,1.14),27:(454,365,45,1.02),28:(450,354,54,1.04),
    29:(534,336,56,.83),33:(506,376,45,1.03),34:(532,350,55,.90),
    35:(510,341,55,.97),
}


class Drawing:
    def __init__(self, number, slot):
        self.number = number
        self.race_plate = False
        self.rand = Random(1079*number+31*slot)
        self.faces = []
        self.mirror = False
        self.flip = -1 if (number+slot)%2 else 1
        self.size = self.rand.uniform(.88,1.14)
        self.shift = self.rand.uniform(-52,52)
        self.cx = self.rand.uniform(32,114)*self.flip
        self.rect(0,-500,0,500,1000)

    def poly(self, ink, *nodes):
        pts = path(*nodes)
        for side in (1,-1) if self.mirror else (1,):
            face = clip([(x*side,y) for x,y in pts])
            if face:
                self.faces.append((ink,face))

    def rect(self, k, x, y, x1, y1):
        self.poly(k,(x,y),(x1,y),(x1,y1),(x,y1))

    def dot(self, k, x, y, r, h=None):
        h = h if h is not None else r
        count = max(12,min(96,int(6*max(r,h)**.5)))
        self.poly(k,*[(x+r*cos(tau*i/count),y+h*sin(tau*i/count)) for i in range(count)])

    def burst(self, k, x, y, r, n=4, angle=0, core=.27):
        self.poly(k,*[(x+(r if i%2==0 else r*core)*cos(angle+pi*i/n),
                       y+(r if i%2==0 else r*core)*sin(angle+pi*i/n)) for i in range(n*2)])

    def line(self, k, width, *nodes, end=None):
        stroke = path(*nodes)
        left, right = [], []
        for i,(x,y) in enumerate(stroke):
            a,b = stroke[max(0,i-1)],stroke[min(len(stroke)-1,i+1)]
            dx,dy = b[0]-a[0],b[1]-a[1]
            scale = (width+(end-width)*i/(len(stroke)-1) if end is not None else width)/max(.001,2*hypot(dx,dy))
            left.append((x-dy*scale,y+dx*scale))
            right.append((x+dy*scale,y-dx*scale))
        self.poly(k,*left,*reversed(right))

    def strip(self, k, x, w):
        self.rect(k,x-w/2,-1,x+w/2,1001)

    def badge(self, y=476, radius=65, x=336):
        """Stencilled racing number, upright and readable on both doors."""
        if self.number not in DOORS or not self.race_plate:
            return
        distance,x,limit,aspect = DOORS[self.number]
        radius=min(radius,limit)
        y=distance+max(-8,min(8,(y-510)*.11))
        self.mirror = True
        for color,r in [(3,1.09),(2,1.03),(3,.942),(4,.86)]:
            self.dot(color,x,y,r*radius,r*radius*aspect)
        self.mirror = False
        segments = [
            [(3,0),(23,0),(19,5),(5,5)],
            [(23,1),(23,18),(20,21),(17,18),(17,7)],
            [(20,22),(23,25),(23,42),(17,37),(17,25)],
            [(3,43),(8,38),(17,38),(22,43)],
            [(1,25),(4,22),(7,25),(7,37),(1,42)],
            [(1,1),(7,7),(7,18),(4,21),(1,18)],
            [(2,21.5),(6,18.75),(18,18.75),(22,21.5),(18,24.25),(6,24.25)]]
        for sign in (-1,1):
            for d,letter in enumerate(f'{self.number:02d}'):
                bits = (63,6,91,79,102,109,125,7,127,111)[int(letter)]
                for i,seg in enumerate(segments):
                    if bits & 1<<i:
                        self.poly(3,*[(sign*(x+(b-21.5)*radius*.022),y-sign*(a+26*d-25-(b-21)*.115)*radius*.022*aspect) for a,b in seg])

    def surf(self):
        # Long breaking crests with a light lip, dark undertow and spray.
        s = self.shift
        self.strip(3,0,78)
        self.strip(2,0,65)
        self.strip(0,0,46)
        self.mirror = True
        self.line(4,11,(200,-12),(50,210,310,560,135,1020))
        for d in (0,492):
            y = d+312+s*.74
            self.poly(1,(525,y-454),(525,y+400),(352,y+408),
                      (496,y+43,80,y+134,114,y-72),(127,y-172,248,y-209,299,y-105),
                      (116,y-165,217,y+85,367,y-111),(427,y-183,399,y-342,525,y-454))
            self.line(3,52,(473,y+342),(367,y+190,110,y+82,113,y-50),
                      (118,y-165,241,y-196,280,y-122),end=18)
            self.line(4,24,(465,y+338),(311,y+132,80,y+110,101,y-52),
                      (118,y-204,280,y-175,293,y-86),end=12)
            self.line(2,30,(477,y+231),(407,y+75,204,y+114,159,y-38),end=2)
            self.line(4,36,(299,y-46),(419,y-112,407,y-326,451,y-323),end=1)
            for x1,t,r in [(116,-118,23),(145,-147,18),(163,-165,13),(206,-162,12),(252,-148,22),(281,-123,15),(87,-83,9)]:
                self.dot(4,x1,y+t,r)
            for _ in range(14):
                self.dot(4,self.rand.uniform(40,306),y-self.rand.uniform(162,248),self.rand.uniform(2,8))
        self.mirror = False
        self.burst(4,0,824,54,4)
        self.dot(3,0,824,14)
        self.badge(460+s,53)

    def sun(self):
        # Sunset reflected in a lacquer horizon. A bank of palm fronds
        # frames both sides of the nose, trailing bands lead into the tail.
        self.rect(1,-510,400,510,1010)
        x,y = self.cx,217+self.shift*.74
        for i in range(19):
            a = i*tau/19
            self.poly(1,(x,y),(x+870*cos(a),y+870*sin(a)),(x+870*cos(a+.074),y+870*sin(a+.074)))
        r=154*self.size
        self.dot(2,x,y,r+17)
        self.dot(4,x,y,r)
        for i in range(6):
            w = (r*r-(i*18)**2)**.5
            self.rect(2,x-w,y+i*18,x+w,y+i*18+3+i*1.25)
        self.poly(3,(-550,254),(-287,220),(-201,332),(-45,344),(225,282),(429,176),(540,368),(550,1050),(-550,1050))
        self.mirror = True
        for k,w,dx in [(2,142,0),(1,83,4),(0,31,14),(4,7,39)]:
            self.line(k,w,(535+dx,242),(260+dx,478,46+dx,526,66+dx,1040))
        self.mirror = False
        for i in range(7):
            self.line(4 if i<2 else 2,10-i,(-196+i*18,369+i*27),(201-i*21,369+i*27))
        for side in [-1,1]:
            x = side*(213+side*self.shift)
            y = 116+self.rand.uniform(-9,57)
            self.line(3,28,(side*300,372),(side*260,300,x-10,y+28,x,y),end=8)
            for j in range(9):
                a = j*.6-.09
                ux,uy=cos(a),sin(a)
                l = self.rand.uniform(80,147)
                self.poly(3,(x,y),(x+l*.42*ux-uy*36,y+l*.42*uy+ux*36-28,x+l*ux,y+l*uy-40,x+l*ux,y+l*uy+40),
                          (x+l*.48*ux+uy*17,y+l*.5*uy-ux*17-26,x+l*.17*ux,y+l*.2*uy,x,y))
        self.burst(2,0,834,50)
        self.badge(511,60)

    def fin(self):
        # A continuous angular shark snout, gills and two rows of teeth.
        self.strip(1,0,95)
        self.strip(2,0,19)
        self.mirror=True
        s=self.shift*.64
        self.poly(4,(36,0),(530,0),(527,682),(364,400+s),(169,116))
        self.poly(3,(137,2),(532,12),(507,558+s),(314,251+s))
        for i in range(9):
            y=26+i*48
            x=161+i*35
            self.poly(4,(x,y),(x+32,y+40),(x+99-i*4,y+1))
            self.poly(2,(512,y-34),(505,y+2),(413+i*5,y+61))
        self.poly(3,(76,104),(271,371+s),(143,248))
        self.poly(2,(102,154),(212,304+s*.62),(155,245))
        self.dot(3,156,232+s*.26,12,22)
        self.dot(4,160,222+s*.26,4)
        for j in range(3):
            y=418+j*79+s
            self.line(3,37,(86,y-64),(151,y+28,220,y+43,410,y+161),end=1)
            self.line(2,9,(87,y-91),(132,y+7,251,y+59,386,y+127),end=1)
        self.poly(1,(490,635),(498,1050),(39,1044),(66,905),(212,963))
        self.line(4,22,(35,1068),(255,725,362,858,460,472),end=3)
        self.badge(633+s,49,332)

    def peak(self):
        self.mirror=True
        for k,x,w in [(3,280,212),(1,285,152),(2,176,12)]:
            self.strip(k,x,w)
        self.mirror=False
        for offset in (0,585):
            for _ in range(65):
                self.dot(4,self.rand.uniform(-500,500),offset+self.rand.uniform(-12,229),self.rand.uniform(1,6))
            y=offset+169
            self.dot(2,self.cx,y,116*self.size)
            for x in (-415,-229,324,122,471,self.shift*.9):
                py=y+self.rand.uniform(-60,130) if x!=self.shift*.9 else y-34
                w=self.rand.uniform(114,228)
                self.poly(3,(x-w,py+202),(x-25,py+51),(x,py),(x+w,py+188),(x+w,py+270),(x-w,py+270))
                self.poly(1,(x,py),(x+w,py+188),(x+59,py+143),(x+71,py+173),(x+4,py+115))
                self.poly(4,(x-w*.72,py+160),(x-25,py+51),(x,py),(x+w*.56,py+108),
                          (x+32,py+58),(x+42,py+101),(x-6,py+50),(x-37,py+103),(x-35,py+80))
            for j in range(3):
                self.line(2 if j==0 else 0,22 if j==1 else 6,(-526,offset+466+j*24),(515,offset+283+j*24))
        self.badge(549,74,332)

    def wing(self):
        self.strip(3,0,83)
        self.strip(2,0,20)
        self.mirror=True
        for i in range(9):
            a=13+19*i
            b=58+i*61+self.shift
            t=411+60*cos(i*.75)
            self.poly(3,(a,b-27),(a+156,b-46,t,b+31,t,b+331-i*14),
                      (t-86,b+132,a+75,b+108,a,b+62))
            self.poly(2 if i%3==0 else 4,(a,b-18),(a+127,b-17,t-10,b+10,t-10,b+287-i*15),
                      (t-93,b+93,a+74,b+75,a,b+44))
            self.line(1,14,(a+19,b-4),(t-119,b+50,t-43,b+68,t-9,b+302-i*14),end=2)
        for k,w in [(3,112),(2,76),(0,55),(4,11)]:
            self.line(k,w,(23,48),(60,395,124,633,344,1060),end=w*.49)
        self.mirror=False
        self.burst(3,0,192,103,4)
        self.burst(2,0,192,82,4)
        self.burst(4,0,192,47,4)
        self.badge(535+self.shift,55)

    def deco(self):
        self.strip(3,0,160)
        self.strip(2,0,8)
        self.mirror=True
        self.strip(4,67,6)
        for i in range(6):
            y=i*81+41+self.shift
            x=490-i*57
            self.poly(3,(39,y-16),(x,y+185),(x,1034),(x-59,1034),(x-59,y+193),(39,y+44))
            self.line(2,12,(39,y),(x-8,y+197),(x-8,1034))
            self.line(4,3,(39,y+19),(x-25,y+210),(x-25,1034))
        for i in range(4):
            self.line(2,5,(26,1008-i*45),(470,758-i*45))
        self.mirror=False
        for y in (178+self.shift*.5,824):
            for k,r in [(2,111),(3,101),(4,88),(3,85),(2,55),(1,31)]:
                self.poly(k,(0,y-r*1.45),(r*.72,y),(0,y+r*1.45),(-r*.72,y))
        self.badge(520,67,342)

    def grid(self):
        # Offset club stripe with a chequered diagonal sash and racing discs.
        s = self.cx
        for color,w in ((3,185),(4,160),(1,132),(2,84)):
            self.strip(color,s,w)
        self.strip(0,s,8)
        self.mirror=True
        self.strip(3,354,201)
        self.strip(2,240,14)
        self.strip(4,404,17)
        self.mirror=False
        for base in (216,786):
            slope = self.flip*.27
            def tile(x,y): return x,y+base+self.shift+slope*x
            step=40*self.size
            for k,reach in [(3,step*2.35),(2,step*2.16),(4,step*2)]:
                self.poly(k,tile(-510,-reach),tile(510,-reach),tile(510,reach),tile(-510,reach))
            for i in range(-16,16):
                for j in range(-2,2):
                    if (i+j)%2==0:
                        self.poly(3,tile(i*step,j*step),tile((i+1)*step,j*step),
                                  tile((i+1)*step,(j+1)*step),tile(i*step,(j+1)*step))
        self.badge(493+self.shift,82,343)

    def arrow(self):
        s = self.shift
        self.mirror=True
        self.strip(3,373,170)
        for y in (61+s,297,585,797+s*.7):
            self.poly(3,(-1,y-62),(505,y+295),(505,y+428),(-1,y+138))
            self.poly(2,(-1,y-30),(505,y+310),(505,y+376),(-1,y+102))
            self.line(4,9,(-1,y+45),(510,y+354))
            self.line(1,20,(-1,y+146),(510,y+428))
        self.mirror=False
        self.poly(3,(0,0),(41,168),(0,438),(-41,168))
        self.poly(4,(0,67),(28,173),(0,352),(-28,173))
        self.badge(555+s,57,351)

    def rally(self):
        # A sloping beltline with separate sill work. Two lengths of stripes
        # are deliberately staggered across the bonnet.
        self.mirror=True
        for k,r,w in [(3,461,190),(2,375,12),(1,337,42),(3,308,8)]:
            self.strip(k,r,w)
        self.mirror=False
        for k,dx,w in [(3,-130,256),(1,-197,88),(4,-137,14),(2,-66,104)]:
            self.strip(k,self.flip*dx,w)
        for sweep in (0,563):
            for i,(k,w) in enumerate([(3,114),(4,23),(2,71),(1,40)]):
                y=sweep+204+i*75+self.shift
                self.line(k,w,(-540*self.flip,y+204),(512*self.flip,y-194),end=w*.85)
            for i in range(5):
                x=(178+i*46)*self.flip
                y=sweep+370+i*-18+self.shift
                self.poly(3,(x-18,y),(x+34,y-91),(x+60,y-101),(x+6,y-9))
        self.badge(498,78,341)

    def bolt(self):
        self.mirror=True
        self.strip(1,404,131)
        for i in range(18):
            y=i*81-124
            self.line(3,26,(528,y-159),(177,y+146),end=1)
        s=self.shift
        for i in range(2):
            x=32+i*212
            y=i*-165+s
            for k,g in [(3,51),(4,36),(2,26)]:
                self.poly(k,(x+100-g,y-202),(x+162+g,y-202),(x+11+g,y+244-g),
                          (x+201+g,y+140-g),(x+11+g,y+552-g),(x+159+g,y+484-g),
                          (x-75,y+1244),(x+72-g,y+598+g),(x-34-g,y+671+g),
                          (x+95-g,y+277+g),(x-13-g,y+374+g))
            self.line(4,14,(x-18,y+964),(x+111,y+556),end=5)
        self.mirror=False
        for _ in range(23):
            self.burst(4,self.rand.uniform(-410,410),self.rand.uniform(43,947),self.rand.uniform(4,21))
        self.badge(504+s,54)

    def fang(self):
        # Scaled flanks, snake eyes with vertical pupils on the hood.
        self.mirror = True
        self.strip(3,363,286)
        for i in range(10):
            for j in range(5):
                x=264+j*57
                y=1034-i*107+(j%2)*41
                self.poly(1,(x-30,y-148),(x+29,y-148),(x+25,y-48),(x,y-8),(x-25,y-48))
                self.line(2,7,(x-22,y-45),(x,y-14),(x+19,y-46))
        self.line(4,7,(235,-3),(73,376,126,590,216,1036))
        self.poly(1,(-1,-6),(501,-6),(501,27),(227,418),(113,486),(-1,339))
        y=189+self.shift*.6
        self.poly(3,(21,y),(67,y-70,224,y-107,351,y-53),(235,y+24,78,y+152,21,y))
        self.poly(2,(49,y),(93,y-43,196,y-55,288,y-51),(201,y+2,91,y+111,49,y))
        self.poly(3,(150,y-41),(180,y-12),(117,y+51),(126,y+7))
        self.dot(4,176,y-21,13)
        self.line(4,16,(22,y-28),(75,y-107,312,y-104,349,y-73),end=2)
        self.poly(3,(-1,283),(74,326),(164,427),(149,481),(80,347),(-1,308))
        self.poly(4,(78,344),(138,415),(119,553))
        self.poly(2,(16,601),(66,678),(31,1068))
        self.badge(541,60,345)

    def tiger(self):
        self.mirror=True
        self.line(1,231,(481,-130),(198,190,360,764,246,1160))
        for i in range(10):
            x=self.rand.uniform(-38,172)
            y=129*i+self.rand.uniform(-64,23)
            self.poly(3,(549,y-124),(341,y-200,331,y+137,x,y),
                      (298,y+183,324,y-29,543,y+4))
            self.line(2,23,(528,y+9),(300,y-64,308,y+175,x+65,y+57),end=1)
        s=self.shift
        self.poly(3,(26,271+s),(126,106+s,181,64+s,339,42+s),(238,121+s),(181,258+s),(116,217+s))
        self.poly(4,(37,231+s),(121,179+s),(233,112+s),(185,201+s),(120,193+s))
        self.dot(2,144,167+s,32,23)
        self.dot(3,144,167+s,11,26)
        self.dot(4,130,164+s,6)
        for j in range(3):
            y=675+j*95
            self.poly(4,(-1,y),(106,y+89,82,y+9,194-j*23,y+39),(-1,y+53))
        self.badge(535+s,66,325)

    def thorn(self):
        # Branching burrs sweep away from a narrow lacquer spear.
        self.mirror=True
        for x,y,s in [(35,-40,1.05),(265,78,.83),(125,508,.75)]:
            y+=self.shift
            for k,dx in [(2,9),(3,0)]:
                a=x+dx
                self.poly(k,(a,y),(a+140*s,y+241,a-106*s,y+283,a+128*s,y+701),
                           (a-7*s,y+198,a+215*s,y+262,a,y))
                for i in range(3):
                    b=y+150*i+84
                    w=s*(203-i*21)
                    self.poly(k,(a+57*s,b+20),(a+w,b-75,a+w,b+32,a+w+98*s,b-20),
                              (a+w-12*s,b+94,a+161*s,b+18,a+77*s,b+164))
                    self.poly(k,(a+65*s,b+164),(a-22*s,b+104),(a+23*s,b+110),(a-17*s,b+31),(a+71*s,b+69))
            self.line(4,15,(a+21,y+81),(a+81,y+185,a+4,y+265,a+87*s,y+556),end=1)
        for i in range(3):
            y = 110+328*i
            self.poly(3,(-2,y-58),(53,y+8),(-2,y+169))
            self.line(2,11,(0,y-48),(38,y+12),(0,y+127))
        self.badge(492,62)

    def petal(self):
        def flower(x,y,r):
            for i in range(5):
                a=tau*i/5+x*.025
                def pt(t,h):
                    return x+(cos(a)*t-sin(a)*h)*r,y+(sin(a)*t+cos(a)*h)*r
                self.poly(4,pt(0,0),pt(.48,-.41),pt(.81,-.32),pt(1,-.12),pt(.83,0),
                          pt(1,.12),pt(.86,.30),pt(.46,.415))
                self.poly(2,pt(.085,0),pt(.46,-.27),pt(.87,-.08),pt(.72,0),pt(.87,.08),pt(.46,.27))
                self.line(1,r*.057,pt(.08,0),pt(.64,0),end=1)
            self.dot(1,x,y,.245*r)
            for i in range(9):
                self.dot(4,x+.19*r*sin(tau*i/9),y+.19*r*cos(tau*i/9),r*.038)
        self.mirror=True
        for i in range(6):
            self.line(1 if i%2 else 3,12,(330+22*i,-80),(57+38*i,274,450+39*i,518,152+44*i,1074))
        self.mirror=False
        for sign in (-1,1):
            t=self.shift*sign
            self.line(3,78,(556*sign,912),(147*sign,464,533*sign,232,22*sign,87+t),end=1)
            for i in range(6):
                x=(355-i*46)*sign
                y=700-i*86+t
                self.line(3,19,(378*sign,y+110),(x,y+32,x+11,y-42,x*1.12,y-147),end=2)
                flower(x,y-64,self.rand.uniform(43,82))
            flower(285*sign,845+t,127)
            flower(383*sign,286+t,83)
        for i in range(28):
            x=self.rand.uniform(-426,426)
            y=self.rand.uniform(10,994)
            self.poly(2,(x,y),(x+18,y+28,x+5,y+29,x-14,y+32),(x-22,y+13,x-8,y+7,x,y))
        flower(self.cx*.5,151,108)
        self.badge(496,52)

    def tech(self):
        self.mirror=True
        self.strip(1,386,195)
        self.strip(2,444,8)
        self.strip(3,456,11)
        for i in range(12):
            x=22+38*i
            y=self.rand.uniform(96,456)
            for n in range(2):
                k=2 if (i+n)%3 else 4
                a=y-140+n*511
                b=x-self.rand.uniform(54,118)
                line=((x,-33+542*n),(x,a),(b,a+x-b),(b,a+x-b+106))
                self.line(3,20,*line)
                self.line(k,6,*line)
                self.dot(3,b,a+x-b+106,23)
                self.dot(k,b,a+x-b+106,14)
                self.dot(3,b,a+x-b+106,8)
        self.mirror=False
        for y in (193+self.shift,817):
            for k,r in [(3,128),(2,120),(3,108),(1,82),(3,61),(4,36)]:
                self.poly(k,*[(r*sin(tau*i/6),y+r*cos(tau*i/6)) for i in range(6)])
        self.badge(512+self.shift,64,344)

    def orbit(self):
        self.mirror=True
        for j in range(7):
            x=j*70+12
            y=self.rand.uniform(-50,151)
            self.line(1 if j%2==0 else 2,7+j*3,(x+322,y-136),(x-360,1100),end=1)
        self.mirror=False
        for _ in range(180):
            x=self.rand.uniform(-500,500)
            y=self.rand.uniform(0,1000)
            if self.rand.random()<.19:
                self.burst(2 if x<0 else 4,x,y,self.rand.uniform(10,29))
            else:
                self.dot(4,x,y,self.rand.uniform(1,5))
        for x,y,r in [(self.cx*.63,189,129*self.size),(-356,429,95),(333,527,74),(-self.cx,812,116)]:
            s=-.316*self.flip
            self.dot(3,x,y,r+14)
            self.dot(4,x,y,r+8)
            self.dot(2,x,y,r)
            self.dot(1,x+r*.16,y+r*.11,r*.79)
            self.line(4,11,(x-r*2,y-r*s*2),(x+r*2,y+r*s*2))
            self.line(2,6,(x-r*2,y-r*s*2+16),(x+r*2,y+r*s*2+16))
            self.line(3,15,(x-r*1.67,y-r*s*1.67+29),(x+r*1.83,y+r*s*1.83+29))
            self.dot(4,x+r*.79,y-r*.87,r*.128)
        self.badge(506,43,342)

    def retro(self):
        x,y=self.cx*.5,174+self.shift*.57
        self.rect(1,-500,0,500,396)
        for i in range(10):
            self.rect(0,-500,20+i*41,500,24+i*42)
        self.dot(2,x,y,156)
        for i in range(7):
            self.rect(1,x-170,y-19+i*25,x+170,y-17+i*26.45)
        self.poly(3,(-501,362),(-501,91),(-180,214),(-72,264),(128,258),(368,127),(504,67),(506,1002),(-501,1002))
        for i in range(9):
            y1=y+141+8*i*i
            self.line(1,4+i*.5,(-500,y1),(501,y1))
        for i in range(-9,10):
            self.line(1,2,(i*45,y+143),(i*198,1054),end=11)
        self.mirror=True
        for k,r,o in [(4,14,0),(2,27,42),(1,19,71)]:
            self.line(k,r,(522,79+o),(110,259+o),(396,497+o),(85,846+o),(252,1056+o))
        self.mirror=False
        self.burst(4,x+96,y-110,47)
        self.badge(479+self.shift,57,351)

    def wave(self):
        for i in range(15):
            x=60*(i-7)
            a=120*self.size
            self.line(1,24,(x,-120),(x-a,240,x+a,510,x,1072))
        self.mirror=True
        for j in range(4):
            x=50+j*74
            y=92+self.shift+j*19
            for k,w in [(3,32),(2 if j%2==0 else 4,13)]:
                self.line(k,w,(x,-30),(x,y),(x+63,y+47),(x-48,y+191),(x,y+154),(x,y+469),
                          (x+67,y+518),(x-56,y+664),(x,y+603),(x,1044))
        self.mirror=False
        for y in [194,782]:
            for k,r in [(3,96),(1,79),(4,58),(2,51),(3,43),(4,15)]:
                self.dot(k,0,y,r)
        self.badge(522,68,337)

    def blaze(self):
        self.rect(1,-501,-1,501,86)
        self.mirror=True
        # Each flame has a flared root, shadow keyline, amber core and
        # a separate filament. Tongues vary in length between castings.
        for start in [-50,598]:
            for j in range(4):
                x=j*121+57
                y=start+self.shift*.52
                h=self.rand.uniform(.64,1.25)
                for k,r in [(3,1.07),(2,.97),(1,.78),(4,.55)]:
                    a=r*72
                    b=r*h
                    self.poly(k,(x-a,y),
                              (x-a*.13,y+83*b,x-1.6*a,y+201*b,x-a*.48,y+320*b),
                              (x-1.19*a,y+172*b,x+1.35*a,y+302*b,x+a*.23,y+613*b),
                              (x+a*1.81,y+429*b,x+a*.13,y+172*b,x+a*1.36,y+101*b),
                              (x+a*.35,y+143*b,x+.7*a,y+47*b,x+a,y))
                self.line(4,11,(x+52,y+227*h),(x+142,y+452*h,x+22,y+511*h,x+6,y+698*h),end=.7)
        self.badge(500+self.shift,56,334)

    def crown(self):
        self.strip(3,0,239)
        self.mirror=True
        self.strip(2,111,12)
        self.strip(1,164,50)
        self.strip(3,205,10)
        for j in range(8):
            x=347+self.shift*.75
            y=143*j-58
            for k,r in [(3,146),(2,119),(1,96),(3,68),(4,37)]:
                self.poly(k,(x,y-r),(x+r*.83,y),(x,y+r),(x-r*.83,y))
        self.mirror=False
        for y in (189+self.shift*.73,823):
            self.dot(3,0,y,166)
            self.dot(2,0,y,154)
            self.dot(3,0,y,146)
            for j in range(15):
                a=pi+pi*j/14
                self.burst(4,128*cos(a),y+128*sin(a),9,5,a,.5)
            self.poly(2,(-116,y-56),(-59,y-10),(0,y-93),(59,y-10),(116,y-56),(82,y+55),(-82,y+55))
            self.rect(2,-79,y+67,79,y+85)
            self.poly(1,(0,y-47),(34,y+10),(0,y+44),(-34,y+10))
            self.burst(4,0,y+5,28)
        self.badge(519,76,342)
