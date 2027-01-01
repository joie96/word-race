"""Trackside service lamp. Share the profile and light positions at all LODs."""
from worlds import *


def lamps():
    for form in range(4):
        g=Model()
        close=form==0
        mid=form<=1
        edge=form<=2
        n=(20,12,8,6)[form]
        def panel(p,a,b,h,cut,paint,rounded=1):
            if form<=rounded:
                g.rounded(p,a,b,h,cut,paint)
            else:
                g.block(p,(a*2,b*2,h*2),paint)

        # Service pedestal, rubber shoe and a lipped orange crash band.
        panel(v(0,0,1.377),.27,.425,1.627,.155,steel,2)
        panel(v(0,0,1.534),.348,.475,.143,.151,orange,1)
        panel(v(0,0,2.411),.291,.461,.097,.171,led,1)
        if edge:
            panel(v(0,0,.072),.331,.469,.246,.115,black)
            panel(v(0,0,2.836),.308,.452,.139,.111,carbon)
            g.lathe(O,[(2.91,.222),(3.074,.211),(3.21,.11)],silver,n)
        if mid:
            for z in (.206,1.36,1.701,2.252,2.568):
                panel(v(0,0,z),.294,.456,.034,.127,black)
            for s in (-1,1):
                p=Y*(.423*s)+Z*.771
                g.box(p,X*.12,Y*.024,Z*.403,carbon)
                g.box(p+Y*(.028*s),X*.037,Y*.016,Z*.292,amber)
                g.disc(v(0,.438*s,1.979),Y,.109,.04,black,n)
                g.disc(v(0,.461*s,1.979),Y,.071,.02,amber,n)
                for z in (1.423,1.921,2.843):
                    g.disc(v(-.28,s*.243,z),X,.039,.043,silver,8)
            # Latch and parallel ventilation slits facing the car.
            g.box(v(-.268,0,.805),X*.023,Y*.233,Z*.449,carbon)
            g.box(v(-.293,0,.805),X*.014,Y*.202,Z*.392,steel)
            for j in range(5):
                g.beam(v(-.306,-.166,.651+j*.085),v(-.311,.166,.72+j*.085),.02,black)
            g.block(v(-.299,0,.571),(.047,.214,.049),silver)

        pivot=v(.209,0,7.805)
        seat=v(-1.658,0,8.448)
        if edge:
            g.tube(Z*2.983,pivot,.102,steel,n)
            g.beam(pivot,seat,.093,silver,Y,.117)
            g.disc(pivot,Y,.19,.312,carbon,n)
            for s in (-1,1):
                g.disc(pivot+Y*s*.167,Y,.142,.058,orange,n)
                if mid:
                    g.disc(pivot+Y*s*.206,Y,.071,.044,silver,8)
                    g.disc(pivot+Y*s*.229,Y,.037,.021,black,6)
            g.beam(pivot-Z*.728-X*.034,seat+X*.901-Z*.321,.054,steel)
            if mid:
                # A continuous lead tucked underneath the cantilever.
                curve=[v(.17,.088,6.732),v(.034,.151,7.197),v(-.409,.141,7.499),
                       v(-1.168,.07,7.863),v(-1.413,.054,8.114),v(-1.701,.0,8.357)]
                g.cable(curve,.026,black,8)
                for j in (3.19,3.376,6.742,7.126):
                    p=Z*j+X*((j-2.983)*.043)
                    g.disc(p,Z,.144,.082,black if j<7 else silver,n)
        else:
            g.beam(Z*2.986,pivot,.102,steel)
            g.beam(pivot,seat,.108,silver,Y,.121)

        # Dark rolled bezel and three dust-tight glass lenses, with the
        # same lit area on the underside of the distant representation.
        head=v(-2.574,0,8.486)
        panel(head,.946,.436,.132,.194,black,2)
        if edge:
            panel(head-Z*.087,.926,.411,.051,.157,silver)
            panel(head+Z*.107,.833,.376,.052,.164,steel)
            panel(head+X*.876,.126,.193,.133,.066,orange)
        if mid:
            panel(head-Z*.143,.86,.368,.033,.146,carbon)
            for i in (-1,0,1):
                p=head+X*(.537*i)-Z*.164
                panel(p,.254,.306,.032,.098,led,0)
                if close:
                    for side in (-1,1):
                        o=p+Y*side*.155-Z*.036
                        g.ellipsoid(o,(.153,.125,.024),led,12,4)
                        g.disc(p+Y*side*.347,Z,.031,.053,steel,8)
            for i in range(7):
                x=.15*(i-3)
                # Fins project from the back of the stamped aluminium shell.
                g.block(head+v(x,0,.179),(.069,.594,.074),silver)
            panel(head-X*.761+Z*.053,.114,.312,.114,.082,orange)
            for s in (-1,1):
                g.block(head+v(-.614,s*.433,.01),(.27,.036,.057),amber)
        else:
            panel(head-Z*.157,.793,.312,.036,.093,led)
        g.obj("LightMast"+("_Form"+str(form) if form else ""),{led,silver})
