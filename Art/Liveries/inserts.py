"""Light alloy inserts in units of one rolling radius. Origin at the tyre lip.
The original tread, sidewall, bearing, axle and brake do not change.
"""
from math import cos,sin,tau
from mathutils import Vector
from circuits import X,Y,Z
from fabrication import Tool, INK, CARBON, PAINT, GUN, SILVER, COPPER, VENT, SIDES


class Casting(Tool):
    def lathe(self, profile, finish, cap=True, count=48):
        self.spin(Vector(),Y,Z,profile,finish,count,cap)

    def spoke(self, ray, points, slot, facing):
        # Flat-cut central web with two bevels. A thin bright cut along
        # the ridge keeps the machined edge visible when the wheel turns.
        t = X.cross(ray)
        rows = []
        for r,skew,half,d in points:
            a = ray*r+t*skew+X*d
            rows.append([a+t*half*u+X*.041*v for u,v in
                         ((-.72,-1),(.72,-1),(1,-.38),(1,.49),(.75,1.),(-.75,1.),(-1,.49),(-1,-.38))])
        start = len(self.slots)
        self.rings(rows,slot)
        for i in range(len(rows)-1):
            self.slots[start+i*8+4]=facing
            self.slots[start+i*8+3]=SILVER

    def __init__(self,id):
        super().__init__()
        bright = COPPER if id in (4,7) else SILVER
        # Deep barrel, inner return, ventilated rotor and hub.
        self.lathe([(-.38,.713),(-.035,.752),(.008,.769),(.051,.748),(.051,.704),
                    (.011,.674),(-.042,.668),(-.12,.644),(-.35,.644),(-.38,.697)],bright,False)
        self.lathe([(-.35,.652),(-.339,.637),(-.142,.635),(-.134,.65)],VENT)
        self.lathe([(-.14,.543),(-.112,.543),(-.098,.524),(-.098,.261),(-.072,.232)],GUN)
        self.lathe([(-.203,.239),(-.071,.243),(.034,.221),(.053,.184)],CARBON)
        self.lathe([(.044,.144),(.07,.135),(.079,.111)],bright,True,28)
        self.lathe([(.076,.112),(.083,.098),(.084,.083)],VENT,True,28)
        self.lathe([(.083,.074),(.094,.059)],INK,True,12)
        self.lathe([(.047,.734),(.056,.728),(.058,.695),(.051,.683)],
                   INK if id in (0,1,5,6) else SILVER,False)
        for j in range(24):
            t=tau*j/24
            ray=Y*cos(t)+Z*sin(t)
            self.disc(-X*.098+ray*(.469 if j%2 else .424),X,.025,.014,VENT,6)
        for j in range(5):
            t=tau*j/5
            v=Y*cos(t)+Z*sin(t)
            self.disc(X*.062+v*.176,X,.027,.025,bright,6)
        n = (12,10,5,8,6,6,3,15)[id]
        if id==3:
            # Convex spun metal cap. Radial accent sectors sit outside
            # the turned dome, using the same profile at both ends.
            self.lathe([(-.038,.169),(.063,.229),(.064,.31),(.039,.541),
                        (.008,.616),(-.041,.682)][::-1],SILVER,False)
            self.lathe([(.038,.537),(.045,.532),(.049,.503)],INK,False)
        elif id==5:
            self.lathe([(.016,.747),(.064,.754),(.082,.637),(.016,.602)],CARBON,False)
        for j in range(n):
            t=tau*j/n
            ray=Y*cos(t)+Z*sin(t)
            side=X.cross(ray)
            if id==0:
                self.spoke(ray,[(.19,0,.048,-.006),(.32,.021,.051,.017),
                                (.57,.096,.033,.016),(.683,.137,.064,-.01)],GUN,SILVER)
                self.spoke(ray,[(.37,.054,.021,-.012),(.682,-.093,.032,-.018)],GUN,INK)
            elif id==1:
                self.spoke(ray,[(.191,.0,.063,-.004),(.302,.034,.099,.009),
                                (.469,.134,.133,.036),(.649,.219,.164,-.006)],CARBON,PAINT)
                self.spoke(ray,[(.297,-.04,.018,.021),(.488,.037,.026,.057),
                                (.679,.11,.031,.009)],GUN,INK)
            elif id==2:
                self.spoke(ray,[(.182,0,.101,-.024),(.314,0,.113,.021),
                                (.536,0,.092,.03),(.678,0,.145,-.009)],CARBON,SILVER)
                self.spoke(ray,[(.313,0,.048,.024),(.474,0,.034,.034),(.617,0,.019,.009)],GUN,INK)
            elif id==3:
                self.prism([ray*.559-side*.057+X*.044,ray*.559+side*.057+X*.044,
                            ray*.653+side*.039+X*.019,ray*.653-side*.039+X*.019],X*.008,CARBON)
                self.disc(ray*.349+X*.066,X,.025,.01,GUN,10)
            elif id==4:
                self.spoke(ray,[(.193,0,.086,.005),(.341,.0,.054,.022)],GUN,bright)
                for k in SIDES:
                    self.spoke(ray,[(.309,.014*k,.041,.016),(.467,.096*k,.044,.034),
                                    (.62,.217*k,.047,.016),(.661,.224*k,.034,-.012)],GUN,bright)
            elif id==5:
                self.spoke(ray,[(.192,0,.079,.014),(.325,.0,.137,.028),
                                (.421,.014,.132,.029),(.645,.007,.16,-.02)],GUN,CARBON)
                self.disc(ray*.369+X*.075,X,.054,.022,INK,6)
                for q in range(3):
                    a=t+tau*q/(3*n)
                    self.disc((Y*cos(a)+Z*sin(a))*.702+X*.079,X,.03,.021,SILVER,6)
            elif id==6:
                self.spoke(ray,[(.124,.0,.085,-.002),(.301,.052,.169,.034),
                                (.473,.032,.141,.032),(.664,-.049,.211,-.019)],GUN,INK)
                self.spoke(ray,[(.271,.093,.042,.034),(.467,.036,.068,.036),
                                (.664,-.011,.116,-.014)],GUN,CARBON)
            else:
                self.spoke(ray,[(.19,.0,.042,-.018),(.382,.0,.067,.041),
                                (.583,.0,.04,.021),(.683,.0,.064,-.028)],CARBON,COPPER if j%3 else SILVER)
