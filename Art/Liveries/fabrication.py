"""Parametric add-ons for the World Race workshop, dimensions in metres.
Blender +Y is the nose, +Z is up. Build above a common contact plane and
convert to the original casting's local origin once, during export.
"""
from math import sin, cos, pi, tau
from mathutils import Vector
from circuits import Kit, X, Y, Z

CARBON, GUN, SILVER, PAINT, INK, COPPER, WHITE, RED, VENT, AMBER = range(10)
SIDES = (-1, 1)


def p(x,y,z):
    return Vector((x,y,z))


class Tool(Kit):
    def prism(self, polygon, axis, layer):
        # Loft a flat die cut to a thickness of 2*|axis|; preserve winding
        # on both halves. Useful for the small compound end plates.
        area = sum((a.cross(b).dot(axis) for a,b in zip(polygon,polygon[1:]+polygon[:1])))
        assert abs(area)>1e-10
        loop = polygon[::-1] if area<0 else polygon
        self.rings([[v+axis*s for v in loop] for s in SIDES],layer)

    def pipe(self, a, b, radius, layer, n=16):
        d = b-a
        self.disc((a+b)*.5,d.normalized(),radius,d.length,layer,n)


class Coach(Tool):
    def __init__(self, shell):
        super().__init__()
        self.car = shell
        self.seats = []
        self.s = shell.spec

    def anchor(self, x, y):
        h = self.car.z(x,y)
        assert h is not None, (self.s.name,x,y)
        self.seats.append(p(x,y,h))
        return h

    def spoiler(self, where, span, chord, sweep, tip):
        # Progressive pitch, turned nose, carbon pressure side. The two
        # pinstripes are actual faces so neither flickers in the distance.
        profile = [(0,.33),(.036,.16),(.11,.055),(.27,.025),(.52,.03),
                   (.83,.099),(1,.19),(1,.269),(.92,.258),(.86,.251),
                   (.31,.241),(.169,.268),(.125,.286),(.063,.336)]
        rows = []
        for t in (-1,-.971,-.905,-.749,-.46,-.26,0,.26,.46,.749,.905,.971,1):
            center = where+p(t*span,-t*t*sweep,t*t*tip)
            # The path goes in +X; the profile starts on the trailing edge.
            rows.append([center+Y*(y-.52)*chord*(1.-abs(t)*.18)+Z*(z-.15)*chord for y,z in profile])
        start = len(self.slots)
        self.rings(rows,PAINT)
        for i in range(len(rows)-1):
            for j in range(len(profile)):
                idx = start+i*len(profile)+j
                if j<=4:self.slots[idx]=CARBON
                if j in (7,11,13) or i in (0,11):self.slots[idx]=INK
                if j==6:self.slots[idx]=SILVER

    def wing(self, foot, at, span, height, style):
        y = -self.car.tail*at
        z = max(self.anchor(s*foot,y) for s in SIDES)
        over = max((self.car.z(x,y-.13) or z) for x in (0,.23,.365,.60))
        center = p(0,y-.139,max(z+height,over+.135))
        sweep = (.061,.008,.192)[style]
        tip = (.016,.012,.075)[style]
        chord = (.341,.298,.314)[style]
        self.spoiler(center,span,chord,sweep,tip)
        if style==1:
            self.spoiler(center+p(0,-.091,.108),span,.212,sweep,.02)
        for k in SIDES:
            base = p(k*foot,y,self.anchor(k*foot,y))
            end = center+p(k*foot,-sweep*(foot/span)**2,tip*(foot/span)**2)
            self.box(base,X*.063,Y*.113,Z*.04,GUN)
            self.box(base+Z*.04,X*.054,Y*.101,Z*.008,INK)
            self.prism([base-Y*.071,base+Y*.077,end+Y*.108,end-Y*.074,end-Y*.097-Z*.043,
                        base-Y*.112+Z*.102],X*.025,CARBON)
            self.prism([base+Y*.037+Z*.063,base-Y*.013+Z*.063,
                        end-Z*.041,end+Y*.06-Z*.041],X*.026,INK)
            for sign in SIDES:
                self.disc(base+Z*.059+Y*.072*sign,Z,.012,.022,SILVER,8)
            # End plates have a clipped corner and a face stripe.
            a = center+p(k*(span-.008),-sweep,tip)
            h = (.122,.185,.092)[style]
            outline = [(-.223,-.059),(-.203,-.091),(.091,-.068),(.162,-.009),
                       (.148,h*.42),(-.134,h),(-.213,h)]
            self.prism([a+p(0,l,m) for l,m in outline],X*.017,CARBON)
            self.prism([a+p(.018*k,l,m) for l,m in [(-.207,h-.009),(-.194,h-.039),
                        (.129,h*.42-.03),(.147,h*.42)]],X*.003,INK)
            for q in (-.086,.082):
                self.disc(a+X*k*.02+Y*q,X,.012,.012,SILVER,10)

    def fins(self, depth, at, height, chord):
        y = -self.car.tail*at
        for k in SIDES:
            root = p(k*depth,y,self.anchor(k*depth,y))
            self.box(root,Z*.038,Y*(chord*.31),X*.057,GUN)
            def v(a,b,offset=0):
                if b<0.:
                    # Follow the top of the wheel arch instead of sinking
                    # the forward corner through a thin rear quarter panel.
                    upper = self.car.z(k*depth,y+a*chord)
                    if upper is not None:b = min(.063,max(b,(upper-root.z-.032)/height))
                return root+p(k*(b*.074+offset),chord*a,b*height)
            self.prism([v(-.39,-.34),v(.56,-.30),v(.49,.11),v(.16,.405),v(-.555,.993),
                        v(-.692,1.02),v(-.77,.951),v(-.415,.19)],X*.028,PAINT)
            for side in SIDES:
                def sw(points,layer):
                    self.prism([v(y,z,side*.029) for y,z in points],X*.003,layer)
                sw([(.41,.084),(-.616,.943),(-.713,.934),(-.324,.074)],CARBON)
                sw([(-.635,.797),(-.288,.506),(-.253,.42),(-.547,.62)],INK)
                sw([(-.54,.56),(-.283,.365),(-.37,.253),(-.462,.37)],INK)
            self.pipe(v(-.745,.969),v(-.44,.264),.01,INK,8)
            for f in (-.21,.19):self.disc(v(f,.105),X,.015,.069,SILVER,10)

    def duck(self, width, at, height):
        y0 = -self.car.tail*at
        samples = []
        for t in [-1,-.965,-.876,-.712,-.36,0,.36,.712,.876,.965,1]:
            x = t*width
            y = y0+.129*t*t
            z = self.car.z(x,y)
            if z is None:z = self.anchor(x*.84,y)
            samples.append(p(x,y,z))
        # A continuous kick-up above the deck, fitted to the arch on either side.
        top = max(x.z for x in samples)+height
        rows=[]
        for a in samples:
            h = top-a.z-.028*(a.x/width)**2
            rows.append([a+p(0,dy,dz) for dy,dz in [
                (-.16,-.106),(.146,-.098),(.153,.022),(.117,.056),(.036,h*.54),
                (-.116,h*.949),(-.174,h),(-.208,h-.012),(-.213,h-.049),(-.158,.032)]])
        start=len(self.slots)
        self.rings(rows,PAINT)
        for i in range(len(rows)-1):
            for f in (2,6):self.slots[start+i*10+f]=INK
            self.slots[start+i*10+8]=CARBON
            self.slots[start+i*10+7]=RED if 3<=i<=6 else INK

    def dam(self, span, z, style):
        # Shape the splitter to the actual nose at bumper height. On an
        # open-wheeler the centre mount projects ahead of the front tyres.
        h = (.108,.165,.172)[style]
        face = max([self.car.length(.205,z+rise) or 0 for rise in (.041,.109,.173)])
        assert face>1.,self.s.name
        front = max(self.car.front+.093,face+.147)
        if style==2:front = max(front,self.car.axles.front_axle+self.car.axles.front_radius+.179)
        chord=(.283,.363,.223)[style]
        axle = self.car.axles
        clear = axle.front_axle+(axle.front_radius**2+(axle.front_width*.5)**2)**.5+.039
        rows = []
        for t in [-1,-.971,-.85,-.629,-.315,0,.315,.629,.85,.971,1]:
            back = .065 if style==2 else .241
            q = p(t*span,max(front-back*t*t,clear+.163),z+.027*t*t)
            cut = min(chord,(q.y-clear)/1.112)
            rows.append([q+p(0,a*cut,b) for a,b in [
                (-1,-.011),(-.113,-.035),(-.041,-.027),(0,-.013),(0,.009),
                (-.056,.022),(-.679,.041),(-1,.03)]])
        start = len(self.slots)
        self.rings(rows,CARBON)
        for i in range(len(rows)-1):
            self.slots[start+i*8+3]=INK
            self.slots[start+i*8+5]=PAINT if style==2 or i in (0,1,8,9) else GUN
        for sign in SIDES:
            # Drop links go inside the front bumper, with short tie rods above.
            x = sign*(.212 if style==2 else .297)
            top = max([(self.car.length(x,z+k) or 0,k) for k in (.089,.133,.178,.239)])
            end = p(x,top[0]-.083,z+top[1]+.027)
            foot = p(x,max(front-chord*.624,clear+.081),z+.009)
            self.beam(end,foot,.044 if style==2 else .026,GUN,X,.028)
            if style:
                pos = rows[-1 if sign>0 else 0][3]
                self.prism([pos+p(0,a*cut,b*h) for a,b in [
                    (-1.09,.037),(-1.06,.881),(-.849,1.),(-.263,.578),(-.096,.396),(-.033,.0)]],X*.015,PAINT)
                self.beam(pos+p(sign*.016,-cut*.97,h*.816),
                          pos+p(sign*.016,-cut*.257,h*.431),.011,INK,X,.004)
                for q in (-.773,-.567):
                    self.disc(pos+p(.018*sign,cut*q,.033),X,.009,.013,SILVER,8)
            if style==1:
                tie = p(span*sign*.623,front-.164,z+.021)
                bottom = p(.46*sign,self.car.length(.46,z+.178) or face-.188,z+.178)
                self.pipe(tie,bottom,.009,SILVER,12)
                self.disc(tie,Z,.024,.021,INK,12)

    def sill(self, z, depth):
        w = self.car.axles
        ends = (-w.rear_axle+w.rear_radius+.082,w.front_axle-w.front_radius-.096)
        for k in SIDES:
            rows = []
            for t in (0,.081,.186,.43,.70,.9,1):
                y = ends[0]*(1-t)+ends[1]*t
                # Ignore the inner floor pan visible behind an arch.
                width = max((self.car.side(y,z+h) or 0) for h in (.045,.111,.149,.209,.266))
                width = max(width,self.car.width*.765)
                edge = p((width+.047)*k,y,z)
                d = depth*(1.+.27*cos(t*tau))
                rows.append([edge+p(k*dx,0,d*dz) for dx,dz in [
                    (-.16,-.02),(-.18,1.261),(-.04,1.11),(-.005,1.06),
                    (.006,.914),(.021,.512),(.048,.421),(.054,.13),(.044,0)]])
            start = len(self.slots)
            self.rings(rows if k==1 else rows[::-1],CARBON)
            for i in range(len(rows)-1):
                for f in (2,3,4): self.slots[start+i*9+f]=PAINT
                self.slots[start+i*9+6]=INK
            a = rows[0][5]+p(-k*.012,.025,.003)
            self.prism([a+p(0,y,h) for y,h in [(-.022,-.032),(.379,-.015),(.065,.142),(.009,.15)]],
                       X*.026,GUN)
            self.pipe(a+p(.025*k,.008,.127),a+p(.025*k,.293,.003),.011,INK,10)

    def pipes(self, z, n):
        w = self.car.axles
        for k in SIDES:
            axis = p(k,-.5,.072).normalized()
            for j in range(n):
                y = -w.rear_axle+w.rear_radius+.253+.168*j
                x = max(self.car.side(y,z+q) or 0 for q in (.0,.093,.173))
                a = p(k*(max(x,.74)+.122),y,z)
                self.pipe(a-axis*.481,a-axis*.061,.064,GUN,16)
                self.pipe(a-axis*.24,a-axis*.076,.069,CARBON,16)
                self.disc(a-axis*.074,axis,.077,.037,INK,24)
                # Recessed mouth and rolled chrome lip.
                plane = axis.cross(Z).normalized()
                self.spin(a,plane,axis.cross(plane),[(-.074,.073),(-.011,.078),(.007,.071),
                    (.009,.06),(-.031,.057)],SILVER,24,False)
                self.disc(a-axis*.031,axis,.059,.009,VENT,24)

    def diffuser(self, z, span, n):
        # Split the rising rear tray around the two measured NitroX ports.
        # Leave space for the bell mouth as well as the expanding flame.
        from dimensions import sizes
        sx,sy,_ = sizes(self.s)
        nozzle = self.s.jets[0]*sx
        height = self.s.jets[1]*sy
        clearance = self.s.throat*(sx+sy)*.77+.023
        base = min(z-.045,.254)
        def station(t):
            x = t*span
            dist = abs(abs(x)-nozzle)
            gap = max(0.,1.-max(0.,dist-clearance)*5.8)
            # Tuck the outer ends forward into the existing bumper.
            reach = max(self.car.length(x,base+h,True) or 0 for h in (.06,.19,.28,.38))
            tail = min(self.car.tail+.03,max(reach+.026,self.car.tail-.046)-.119*t**4)
            lower = max(.141,min(base,height-clearance-.041))
            edge = lower*gap+base*(1.-gap)
            y = -tail
            if abs(x)>self.car.axles.rear_half_track-self.car.axles.rear_width*.55:
                y = min(y,-self.car.axles.rear_axle-self.car.axles.rear_radius-.13)
            return p(x,y,edge)
        tray = []
        for j in range(33):
            a = station(j/16.-1.)
            inside = max(a.y+.426,min(a.y+.75,-self.car.axles.rear_axle-.25))
            length = min(inside,-self.car.axles.rear_axle-self.car.axles.rear_radius-.025)-a.y
            length = max(length,.149)
            # Rounded, almost flush lip pinched into a central air channel.
            tray.append([a+p(0,b*length,h) for b,h in [
                (0,-.013),(.144,-.027),(.841,-.049),(1.,-.041),(1.,.017),
                (.54,.023),(.161,.027),(.006,.021),(-.019,.011)]])
        start = len(self.slots)
        self.rings(tray,CARBON)
        for j in range(32):
            self.slots[start+j*9+7] = INK if abs(j-15.5)>10 else GUN
            self.slots[start+j*9+8] = GUN
        # Carbon strakes angle forward under the chassis. They terminate
        # either side of the exhaust instead of continuing across its mouth.
        for j in range(n):
            t = (j/(n-1.)-.5)*1.96
            a = station(t)
            tall = .111 if abs(t)>.94 else .059
            if abs(abs(a.x)-nozzle)<clearance+.03:tall = .021
            d = min(max(.042,a.z-.096),.096)
            self.prism([a+p(0,b,h) for b,h in [
                (-.019,-.012),(.021,tall),(.172,tall+.015),(.197,-d),
                (.112,-d),(-.018,-d*.61)]],X*.017,GUN)
            self.pipe(a+p(0,-.017,-d*.58),a+p(0,.099,-d),.0075,INK,10)
        # Recessed red strip between the outlets.
        a = station(0.)
        width = min(.169,max(.049,nozzle-clearance-.02))
        self.box(a+p(0,.024,.004),X*width,Y*.041,Z*.025,VENT)
        for k in SIDES:
            self.box(a+p(.51*width*k,-.018,.005),X*(width*.426),Y*.005,Z*.011,RED)
        for k in SIDES:
            for dist in (.226,.57):
                x = k*dist
                if abs(nozzle-dist)<clearance+.037:continue
                a = station(x/span)
                back = self.car.length(x,.455,True)
                if back:
                    self.beam(p(x,-back+.077,.455),a+Y*.134,.041,CARBON)

    def lamp(self, a, r):
        self.spin(a,Z,X,[(-r*.64,r*.586),(-r*.48,r*.905),(-r*.21,r),(.14*r,r)],GUN,24)
        self.hoop(a+Y*r*.17,Z,X,.93*r,.079*r,.115*r,SILVER,24)
        self.disc(a+Y*r*.198,Y,r*.862,r*.074,VENT,24)
        self.hoop(a+Y*r*.26,Z,X,.708*r,.073*r,.041*r,AMBER,24)
        self.disc(a+Y*r*.247,Y,r*.573,r*.063,WHITE,20)
        for t in (-.34,0,.34):
            self.box(a+p(t*r,.281*r,0),X*.013*r,Y*.018*r,Z*.492*r,GUN)

    def lights(self, y, width, n):
        z = max(self.anchor(x,y) for x in (-width,width,0.))+.096
        for sign in SIDES:
            a = p(width*sign,y,self.anchor(width*sign,y))
            self.box(a,X*.078,Y*.109,Z*.031,CARBON)
            self.pipe(a,p(sign*width,y,z),.047,GUN,16)
            self.disc(a+Z*.038,Z,.058,.021,INK,16)
        self.disc(p(0,y,z),X,.041,width*2+.21,GUN,20)
        for k in SIDES:self.disc(p(k*(width+.081),y,z),X,.044,.036,INK,16)
        if n>0:
            radius = min(width/n,.131)
            for i in range(n):
                x = (2.*i/(n-1)-1.)*(width-radius*.62)
                self.lamp(p(x,y,z+radius+.018),radius)
        else:
            c = p(0,y,z+.064)
            self.box(c,X*(width+.06),Y*.062,Z*.058,CARBON)
            self.box(c+Z*.061,X*(width+.062),Y*.058,Z*.007,INK)
            for i in range(16):
                x = width*(i-7.5)/8
                self.box(c+p(x,.064,0),X*(width*.051),Y*.005,Z*.035,AMBER if i in (0,15) else WHITE)
                self.box(c+p(x,-.067,0),X*.012,Y*.011,Z*.044,GUN)

    def guard(self, z, n):
        span = min(self.car.width*.723,.835)
        if self.s.number==31:span=.467
        y = max(self.car.length(0,z+t) or 0. for t in (-.213,-.08,.087,.17))+.121
        y = max(y,self.car.front+.041)
        base = p(0,y,z-.171)
        self.disc(base,X,.052,span*2,GUN,20)
        self.disc(base-Z*.118-Y*.075,X,.037,span*1.52,SILVER,16)
        for sign in SIDES:
            x = sign*span
            end = self.car.length(x*.724,z-.125) or y-.369
            outer = base+X*x
            self.pipe(outer,p(x*.724,end-.069,z-.11),.049,GUN)
            self.pipe(outer,base+X*x*.756-p(0,.075,.118),.041,GUN)
            self.disc(outer-X*x*.111,X,.057,.055,INK,18)
            self.pipe(base+X*x*.54,p(x*.536,end-.079,z+.093),.048,CARBON)
        self.box(base-p(0,.067,.126),X*span*.44,Y*.061,Z*.068,GUN)
        for j in range(6):
            self.box(base+p(span*(j-2.5)*.117,.002,-.125),X*.017,Y*.01,Z*.041,VENT)
        for j in range(n):
            radius = min(.145,span/(n+.7))
            a = p(2.16*radius*(j-(n-1)*.5),y,z)
            self.lamp(a,radius)
            self.disc(a-Z*.143,Z,.033,.081,GUN,12)

    def scoop(self, y, span):
        rows = []
        z = max(self.anchor(x,y+.153) for x in (0,span,-span))
        # Tapered shell with a black inset, three vanes and a bright lip.
        for dy,w,h in [(-.441,.67,.011),(-.302,.78,.061),(-.132,.88,.113),
                       (.044,.963,.145),(.131,1.,.139),(.157,1.,.131)]:
            center = p(0,y+dy,z)
            rows.append([center+p(w*span*x,0,b+h*q) for x,b,q in [
                (-1,-.114,0),(-.926,.0,.62),(-.784,0,.95),(-.442,0,1.),
                (.442,0,1.),(.784,0,.95),(.926,0,.62),(1,-.114,0)]])
        self.rings(rows,PAINT)
        self.box(p(0,y+.162,z+.069),X*.77*span,Y*.006,Z*.041,VENT)
        self.box(p(0,y+.17,z+.116),X*.784*span,Y*.006,Z*.008,INK)
        for q in (-.43,0,.43):
            self.box(p(span*q,y+.171,z+.069),X*.008,Y*.006,Z*.04,GUN)

    def gills(self, mouth, z, chord, height, vanes):
        # Brake ducts with a rolled edge. Span the actual side panel between
        # the two wheel arches. The intake stays open towards the nose.
        for k in SIDES:
            def skin(y):
                return max(self.car.side(y,z+height*f) or 0 for f in (-.38,-.16,.0,.22,.38))
            x = max(skin(mouth-d) for d in (.0,.032,.091))
            assert x>.24,(self.s.name,x,mouth)
            depth = min(.172, .075 + .247*height)
            def station(t):
                return p(k*x,mouth+t*chord,z+t*height*.166)
            # Going back from the lip leaves room for a real dark recess.
            profile = [(-.077,-.44),(-.081,.415),(.018,.499),(.579,.46),
                       (.811,.401),(.97,.288),(1.,.139),(.944,-.148),
                       (.814,-.351),(.691,-.418),(.522,-.451),(.0,-.498)]
            def rim(t,r,h):
                a = station(t)
                reach = x + min(.114,max(-.158,skin(a.y)-x))*min(1.,-t*1.82)
                return [p(k*(reach+(u*depth*r if u>0 else -.119)),a.y,a.z+height*h*v)
                        for u,v in profile]
            rows = [rim(*point) for point in [
                (-1.,.066,.186),(-.84,.305,.424),(-.46,.717,.772),
                (-.143,.94,.96),(-.051,1.,1.),(-.005,1.,1.),
                (.006,.914,.92),(.0,.809,.786),(-.071,.737,.712)]]
            start = len(self.slots)
            self.rings(rows if k>0 else [row[::-1] for row in rows],PAINT)
            count = len(profile)
            for i in range(len(rows)-1):
                for f in range(count):
                    j = f if k>0 else (count-2-f)%count
                    if i==7 or i<4 and j in (5,6,7,8):mat=CARBON
                    elif i in (4,5) or j==5:mat=INK
                    elif i==6 or j==4:mat=SILVER
                    else:continue
                    self.slots[start+i*count+f]=mat
            self.slots[-1]=VENT
            for i in range(vanes):
                t = (i+.5)/vanes
                a = station(-.179-.468*t)
                y0 = a.y+.036
                y1 = a.y-.068
                width = .972-.509*t
                x0 = abs(a.x)+min(.114,max(-.158,skin(a.y)-x))*min(1.,(.179+.468*t)*1.82)
                self.beam(p(k*(x0+depth*width),y0,a.z-height*width*.315),
                          p(k*(x0+depth*width*.962),y1,a.z+height*width*.283),
                          .012,INK,X,.033)
            a = station(0.)
            for h in (-.14,.11):
                self.box(a+p(k*depth*.374,-.049,h*height),X*depth*.356,Y*.034,Z*.006,GUN)

    def sliders(self,z,w):
        # Two steps with swept tubular ends, corrugated top pads and a
        # recessed, body-colour skid. Kept inboard of the steered tyres.
        axles=self.car.axles
        rear=-axles.rear_axle+axles.rear_radius+.145
        front=axles.front_axle-axles.front_radius-.183
        side=max(self.car.side(y,z+h) or 0 for y in (rear,0.,front) for h in (0,.101,.21))
        for k in SIDES:
            outside=p(k*(side+w),0,z)
            def pt(x,y,h):return outside+p(k*x,y,h)
            path=[pt(-w-.139,rear+.136,.087),pt(-.102,rear+.009,.009),
                  pt(-.063,rear,0),pt(-.027,rear+.018,0),pt(-.006,rear+.044,0),
                  pt(0,rear+.12,0),pt(0,front-.12,0),pt(-.008,front-.054,.004),
                  pt(-.033,front-.021,.011),pt(-.087,front,.042),pt(-w-.159,front-.082,.133)]
            self.tube(path,.049,GUN)
            self.prism([pt(-.014,rear+.11,0),pt(-w-.086,rear+.038,0),
                        pt(-w-.086,front-.025,0),pt(-.014,front-.102,0)],Z*.031,PAINT)
            mid=(front+rear)*.5
            width=(front-rear)*.34
            self.box(pt(-w*.584,mid,.031),X*(w*.43),Y*width,Z*.007,CARBON)
            for i in range(14):
                self.box(pt(-w*.571,mid+width*(i-6.5)/7,.043),X*(w*.335),Y*.014,Z*.006,SILVER)
            for y in (rear+.218,front-.217):
                self.disc(pt(0,y,0),Y,.051,.081,INK,16)
                self.pipe(pt(-.031,y,0),pt(-w-.291,y,.129),.038,CARBON)
            self.box(pt(.046,mid,.006),X*.006,Y*(width-.059),Z*.011,INK)

    def tube(self,path,radius,layer):
        # Follow a round bend without introducing seams or hard end caps.
        rings=[]
        across=None
        for i,origin in enumerate(path):
            tangent=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized()
            if across is None:
                across=tangent.cross(Y if abs(tangent.y)<.9 else Z)
            across=(across-across.dot(tangent)*tangent).normalized()
            up=tangent.cross(across)
            rings.append([origin+radius*(across*cos(i*tau/16)+up*sin(i*tau/16)) for i in range(16)])
        self.rings(rings,layer)

    def rollbar(self,y,foot,back,rise):
        # Braced sports bar along the bed rails. Feet rest on measured
        # surfaces and leave any existing lip on the tailgate in place.
        z=max(self.anchor(k*foot,y) for k in SIDES)
        top=z+rise
        bend=[]
        for k in SIDES:
            a=p(foot*k,y,self.anchor(k*foot,y))
            b=p((foot+.022)*k,back,self.anchor((foot+.022)*k,back))
            c=p(foot*k,y-.159,top-.182)
            path=[a,c,p((foot-.016)*k,y-.178,top-.098),
                  p((foot-.049)*k,y-.19,top-.049), p((foot-.104)*k,y-.192,top-.012),
                  p((foot-.181)*k,y-.194,top)]
            bend.extend(path if k<0 else path[::-1])
            for mount in [a,b]:
                self.box(mount,X*.097,Y*.129,Z*.05,CARBON)
                self.box(mount+Z*.046,X*.087,Y*.113,Z*.012,INK)
                for side in SIDES:
                    self.disc(mount+p(.063*side,.092,.058),Z,.012,.014,SILVER,10)
            self.pipe(b,c,.049,GUN)
            self.pipe(b.lerp(c,.61),c,.054,PAINT)
            self.pipe(b.lerp(c,.52),b.lerp(c,.599),.054,INK)
            self.prism([a-Y*.026,a-Y*.288+Z*.073,c-Y*.118-Z*.146,c-Y*.019],X*.016,GUN)
        self.tube(bend,.071,GUN)
        self.disc(p(0,y-.194,top),X,.074,2*foot-.402,PAINT)
        self.box(p(0,y-.257,top),X*.309,Y*.021,Z*.043,CARBON)
        self.box(p(0,y-.281,top),X*.272,Y*.005,Z*.019,RED)
        for k in SIDES:
            self.disc(p((foot-.262)*k,y-.194,top),X,.076,.057,INK,16)

    def louvers(self,y,x,span,pitch,n):
        # Two banks of stamped cooling slots. Follow both the rake and
        # transverse crown of the bonnet at every blade.
        for k in SIDES:
            def edge(t,v):
                u=k*(x+t*span)
                at=y+v*pitch-.044*t
                return p(u,at,self.anchor(u,at))
            for j in range(n):
                base=j-(n-1)*.5
                row=[]
                for t in [-1.,-.9,-.75,-.4,0.,.4,.75,.9,1.]:
                    a,b=edge(t,base-.46),edge(t,base+.46)
                    h=(1.-.79*t**6)*.069
                    row.append([a-Z*.034,b-Z*.034,b+Z*.007,a.lerp(b,.81)+Z*(.01+.36*h),
                                a.lerp(b,.24)+Z*h,a+Z*h,a+Z*h*.836,a+Z*.005])
                start=len(self.slots)
                self.rings(row if k>0 else row[::-1],CARBON)
                for i in range(len(row)-1):
                    self.slots[start+i*8+3]=GUN
                    self.slots[start+i*8+4]=PAINT
                    self.slots[start+i*8+5]=INK
                    self.slots[start+i*8+6]=VENT

    def endplates(self,y,edge,height,drop):
        # Extend the original wing with matching carbon endplates and
        # swept accent blades. The factory uprights remain visible.
        for k in SIDES:
            pos=p(edge*k,y,height)
            def on(u,v,w=0.):
                return pos+p(w*k,u,v)
            outline=[(-.257,-drop*.54),(-.203,-drop),(.086,-drop*.745),
                     (.268,-.034),(.193,.067),(-.176,.199),(-.272,.178)]
            self.prism([on(u,v) for u,v in outline],X*.032,CARBON)
            for s in SIDES:
                self.prism([on(a,b,s*.032) for a,b in [(-.252,.162),(-.19,.176),
                           (.186,.05),(.229,-.017),(-.21,.06)]],X*.004,PAINT)
                self.prism([on(a,b,s*.034) for a,b in [(-.242,.119),(.17,.001),
                           (.187,-.016),(-.242,.075)]],X*.004,INK)
                for j in range(3):
                    a=-.203+.084*j
                    self.prism([on(a,-drop*.525,.033*s),on(a+.054,-drop*.52,.033*s),
                                on(a+.097,-drop*.153,.033*s),on(a+.043,-drop*.132,.033*s)],X*.004,INK)
            for a in (-.175,.113):
                self.disc(on(a,0),X,.014,.078,SILVER,10)

    def airbox(self,x,y,z,k):
        # One ram-air box per exposed block. These coordinates refer to
        # the cylinder heads in the drawing, before axle calibration.
        from dimensions import sizes
        sx,sh,sy=sizes(self.s)
        for bank in SIDES if x else (0,):
            def pos(u,v,h):
                return p((bank*x+k*u)*sx,(y+k*v)*sy,(z+k*h)*sh-self.car.ground)
            def station(v,width,height):
                return [pos(width*u,v,.274+height*h) for u,h in [
                    (-1,0),(-1,.625),(-.924,.863),(-.742,.981),(-.23,1.),
                    (.23,1.),(.742,.981),(.924,.863),(1,.625),(1,0)]]
            rows=[station(v,w,h) for v,w,h in [(-.896,.218,.108),(-.704,.249,.163),
                (-.23,.263,.236),(.46,.26,.285),(.849,.257,.311),(.901,.247,.302)]]
            start=len(self.slots)
            self.rings(rows,PAINT)
            for i in range(len(rows)-1):
                for f in (2,6):self.slots[start+i*10+f]=INK
                for f in (0,8):self.slots[start+i*10+f]=GUN
                self.slots[start+i*10+4]=CARBON
            self.box(pos(0,.902,.416),X*.197*sx*k,Y*.013*sy*k,Z*.094*sh*k,CARBON)
            self.box(pos(0,.919,.416),X*.176*sx*k,Y*.007*sy*k,Z*.075*sh*k,VENT)
            for u in (-.12,0,.12):
                self.box(pos(u,.92,.418),X*.01*sx*k,Y*.009*sy*k,Z*.088*sh*k,SILVER)
            for j in range(4):
                at=-.561+j*.187
                self.box(pos(0,at,.508+.121*at),X*.141*sx*k,Y*.021*sy*k,Z*.041*sh*k,GUN)
            # Riveted lower rail and intake ribs are on both outer faces,
            # even on cars with a separate box for the left and right bank.
            for side in SIDES:
                def flank(v,h):
                    return pos(.249*side,v,h)
                self.beam(flank(-.749,.309),flank(.812,.309),.015,GUN,X,.015)
                for at in (-.716,-.239,.271,.785):
                    self.disc(flank(at,.309),X,.011,.043,SILVER,10)
                for i in range(4):
                    v=.089+i*.139
                    self.beam(flank(v,.348),flank(v+.075,.43),.022,INK,X,.019)
