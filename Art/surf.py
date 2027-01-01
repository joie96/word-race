"""Cab-forward two-seater. Wheel and glass profiles share a single datum.
Coordinates relative to the body pivot 0.69 m above the road, +Y forward.
"""
from coachwork import Kit,v,pipe,power,sin,cos,tau,pi,sqrt,X,Y,Z,P,G,A,B,W,S,T,L,R,D,H,M,E

def cabin(c):
    # The compound windscreen terminates on the waist seal. No overlapping
    # undersurface catches the studio lights through the transparent pane.
    def edge(y,z,w,r,f,rx=0.,h=0.):
        ring=[]
        for j in range(64):
            angle=tau*j/64
            d=power(sin(angle),f)
            x=(w+rx*d)*power(cos(angle),f)
            ring.append(v(x,y+d*r,z+h*d))
        return ring
    opening=[
        (1.052,.302,.859,.999,.59,.009,-.007),
        (1.045,.336,.856,.988,.596,.008,-.008),
        (1.022,.411,.842,.933,.62,.012,-.01),
        (.99,.517,.818,.849,.628,.016,-.016),
        (.941,.636,.785,.75,.66,.019,-.021),
        (.898,.726,.749,.651,.68,.019,-.024),
        (.859,.789,.707,.578,.71,.011,-.028),
        (.838,.815,.687,.539,.73,.011,-.025),
        (.827,.833,.664,.503,.73,.01,-.023)]
    glass=Kit()
    glass.rings([edge(*a) for a in opening],G,False)
    obj=glass.finish("One piece screen",c.mats,True)
    mod=obj.modifiers.new('Continuous glazing','SUBSURF')
    mod.levels=mod.render_levels=2
    roof=Kit()
    roof.rings([edge(*a) for a in [(.851,.787,.685,.511,.75,.015,-.029),
        (.842,.798,.716,.545,.712,.014,-.029),(.83,.836,.69,.531,.721,.013,-.024),
        (.826,.876,.611,.472,.72,.01,-.018),(.812,.892,.469,.403,.74,.01,-.01),
        (.8,.904,.246,.216,.79,.002,0),(.8,.906,.094,.084,.81)]],P)
    obj=roof.finish("Cab roof",c.mats,True)
    mod=obj.modifiers.new('Rounded roof edge','SUBSURF')
    mod.levels=mod.render_levels=2
    seal=Kit()
    for vals,r,mat in [(opening[0],.024,B),(opening[1],.012,A),(opening[-2],.013,B)]:
        path=edge(*vals)
        pipe(seal,path+path[:2],r,mat,8)
    # A solid wraparound hoop at the back, two slender reveal mouldings,
    # recessed handles and a vertical break at the forward door corner.
    for sign in (-1,1):
        for j,mat,radius in [(37,P,.062),(36,B,.021),(38,B,.023),(27,D,.024)]:
            path=[edge(*q)[j] for q in opening]
            path=[v(sign*abs(a.x),a.y,a.z) for a in path]
            pipe(seal,path,radius,mat,10)
        pipe(seal,[v(.847*sign,.211,.23),v(.838*sign,.217,.364),
                   v(.801*sign,.283,.517),v(.681*sign,.336,.731),
                   v(.565*sign,.368,.812),v(.411*sign,.371,.833)],.033,P,10)
    seal.finish("Screen frame",c.mats,True)
    # Fitted instrument binnacle, two led dials, thin wheel and console.
    c.interior(.865,.94)
    g=c.trim
    q=v(-.32,1.259,.5)
    for k in (-1,1):
        center=q+X*k*.077
        g.disc(center,Y,.067,.041,B,16)
        g.hoop(center-Y*.024,X,Z,.064,.006,.007,A,20)
        g.hoop(center-Y*.03,X,Z,.048,.004,.005,E,20)
        g.beam(center-Y*.039,center-Y*.039+v(k*.026,0,.043),.004,S)
        for j in range(6):
            a=pi*(j-1)/5.
            g.disc(center-Y*.045+(X*cos(a)+Z*sin(a))*.057,Y,.004,.006,W,6)
    for k in (-1,1):
        for i in range(3):
            c.solid(g,(k*(.301+i*.024),.737,.621),(.015,.006,.149),B)
        for j in range(5):c.solid(g,(.32*k+.038*(j-2),.689,.696),(.018,.012,.014),D)
        c.solid(g,(k*.206,.795,.376),(.019,.011,.036),M)
    c.solid(g,(.0,1.182,.436),(.34,.056,.158),B)
    c.solid(g,(.0,1.151,.438),(.285,.011,.107),D)
    for j in (-1,0,1):g.disc(v(j*.09,1.146,.454),Y,.031,.034,A,10)
    g.disc(v(.023,.893,.38),Z,.021,.146,D,10)
    g.disc(v(.023,.893,.456),Z,.041,.046,B,12)

def hull(c):
    # X/Z cross sections. On the wheels the sill folds up to an actual
    # opening. This keeps the tyres visible with the narrower wheel track.
    def axis(y):
        return min(abs(y-1.36),abs(y+1.36))
    def dims(y):
        d=axis(y)
        w=.927-.027*min(1.,(d/.95)**2)-.102*min(1.,max(0.,(y-2.)/.251)**2)
        w-=.089*min(1.,max(0.,(-y-1.93)/.244)**2)
        top=.318+.04*max(0.,1.-d/.61)**2-.074*max(0.,y-1.917)
        bottom=-.263+.05*min(1.,max(0.,abs(y)-1.61))
        if d<.457:bottom=max(bottom,-.27+sqrt(max(0.,.457*.457-d*d)))
        return w,top,bottom
    g=Kit()
    points={-2.196,-2.163,-2.132,2.081,2.107,2.174,2.21,2.246}
    for center in (-1.36,1.36):
        for j in range(37):points.add(center+.457*cos(j*pi/36.))
    for j in range(44):points.add((j-21)*.094)
    rows=[]
    for y in sorted(points):
        w,h,l=dims(y)
        wall=h-l
        half=[(.0,h),(.471*w,h-.005),(.786*w,h-.013),(.933*w,h-.022),
              (.986*w,h-.031),(.999*w,h-.059),(w,l+wall*.391),(.993*w,l+.024),
              (.976*w,l+.006),(.91*w,l),(.51*w,l-.004)]
        rows.append([v(x,y,z) for x,z in half]+[v(-x,y,z) for x,z in half[:0:-1]])
    g.rings(rows,P)
    obj=g.finish('Sculpted body',c.mats,True)
    mod=obj.modifiers.new('Continuous flanks','SUBSURF')
    mod.levels=mod.render_levels=1
    # A black composite valance reaches under the headlamp buckets.
    c.shell("Chin spoiler",[(1.836,-.211,.842,.044),(1.99,-.226,.934,.047),
                              (2.189,-.209,.93,.051),(2.293,-.191,.871,.035),
                              (2.324,-.167,.597,.028)],B,.39,smooth=1)
    g=c.trim
    c.solid(g,(0.,0.,-.269),(1.29,3.911,.091),B)
    c.shell("Nose bridge",[(2.145,.019,.886,.205),(2.182,.035,.869,.207),
                            (2.248,.021,.807,.179),(2.269,.014,.713,.15),
                            (2.293,.016,.539,.121)],P,.36,smooth=1)
    c.shell("Front plenum",[(2.095,-.103,.899,.058),(2.24,-.084,.881,.065),
                             (2.274,-.081,.781,.069),(2.298,-.086,.576,.043)],B,.31,smooth=1)
    for s in (-1,1):
        c.solid(g,(s*.891,-.003,-.204),(.133,1.68,.112),B)
        c.solid(g,(s*.935,-.004,-.178),(.059,1.67,.032),A)
        c.solid(g,(s*.944,-.014,-.143),(.036,1.636,.017),S)
        for j in range(4):c.solid(g,(s*.929,-.74+.054*j,.147),(.037,.013,.105),D)
        c.solid(g,(s*.886,2.061,.001),(.037,.198,.056),B)
        c.solid(g,(s*.909,2.052,.007),(.014,.121,.023),M)
        c.solid(g,(s*.417,2.274,-.078),(.189,.06,.076),B)
        for j in range(4):
            c.solid(g,(s*(.366+.037*j),2.307,-.075),(.009,.016,.067),A)
        c.solid(g,(s*.318,2.267,.046),(.029,.069,.112),D)
        c.solid(g,(s*.615,2.279,-.137),(.361,.041,.018),A)

def rack(c):
    # A ribbed tonneau insert has two tied-down longboards, each with a
    # pair of canted fins and a larger centre skeg.
    g=c.trim
    deck=Kit()
    c.solid(g,(0.,-1.071,.348),(1.552,2.028,.051),B)
    for i in range(-9,10):
        c.solid(g,(.08*i,-1.082,.378),(.051,1.94,.014),D)
    for y in (-1.554,-.503):
        c.solid(g,(0.,y,.406),(1.793,.113,.054),A)
        c.solid(g,(0.,y,.439),(1.462,.134,.017),B)
        for k in (-1,1):
            c.solid(g,(.832*k,y,.451),(.112,.127,.122),D)
            g.disc(v(.833*k,y,.516),Z,.025,.013,A,8)
    for s in (-1,1):
        x=s*.406
        rows=[(-2.127,x,.52,.039,.013),(-2.104,x,.513,.124,.021),(-2.058,x,.502,.207,.031),
              (-1.86,x,.486,.274,.037),(-1.57,x,.482,.321,.042),(-.74,x,.485,.327,.042),
              (-.44,x,.512,.289,.039),(-.217,x,.537,.231,.031),(-.08,x,.569,.137,.023),
              (-.036,x,.589,.053,.014),(-.013,x,.591,.015,.006)]
        deck.rings([[v(cx+w*power(cos(i*pi/16),.81),y,z-h*power(sin(i*pi/16),.778))
                     for i in range(32)] for y,cx,z,w,h in rows],W)
        for u in (-1,0,1):
            height=.118 if u else .18
            fin_x=x+u*.161
            y0=-1.87 if u else -2.046
            profile=[]
            for h,width,dy in [(0.,.111,.0),(.2,.099,-.027),(.6,.063,-.063),(.92,.032,-.122),(1.,.003,-.152)]:
                q=v(fin_x+h*u*.041,y0+dy,.5+h*height)
                profile.append([q+X*.016*cos(t*tau/10)+Y*width*sin(t*tau/10) for t in range(10)])
            deck.rings(profile,S if u else P)
        for y in (-1.53,-.497):
            z=.489 if y< -1. else .517
            pts=[v(x+u,y,z+h) for u,h in [(-.347,-.083),(-.333,.023),(-.211,.048),
                                           (0.,.052),(.21,.048),(.329,.016),(.354,-.084)]]
            for a,b in zip(pts,pts[1:]):g.beam(a,b,.006,D,Y,.021)
            c.solid(g,(x+.125*s,y,z+.055),(.048,.067,.017),A)
        pipe(g,[v(.84*s,.127,.32),v(.835*s,-.132,.486),v(.833*s,-.384,.507),
                v(.833*s,-1.813,.508),v(.834*s,-1.927,.474),v(.849*s,-2.047,.31)],.031,A,10)
    obj=deck.finish("Twin longboards",c.mats,True)
    mod=obj.modifiers.new('Curved rails','SUBSURF')
    mod.levels=mod.render_levels=1

def transom(c):
    g=c.trim
    c.badge(g,-2.272,-.016)
    c.shell("Ducktail",[(-2.237,.307,.47,.051),(-2.222,.309,.776,.079),
                          (-2.202,.312,.843,.089),(-2.144,.311,.86,.084),
                          (-2.071,.271,.842,.07)],P,.36,smooth=1)
    c.shell("Rear splitter",[(-2.287,-.165,.696,.036),(-2.263,-.17,.838,.059),
                               (-2.151,-.189,.904,.098),(-2.003,-.198,.892,.088),
                               (-1.911,-.191,.872,.064)],B,.41,smooth=1)
    c.solid(g,(0.,-2.215,.201),(1.696,.117,.161),B)
    c.solid(g,(0.,-2.281,.245),(.762,.046,.017),T)
    c.solid(g,(0.,-2.276,.116),(1.517,.028,.021),A)
    for x in range(-5,6):
        c.solid(g,(x*.08,-2.205,-.206),(.017,.302,.117),D)
    for s in (-1,1):
        q=v(s*.654,-2.242,.234)
        c.solid(g,q,(.437,.072,.156),D)
        c.solid(g,q-Y*.038,(.393,.027,.121),B)
        for j in range(5):
            c.solid(g,q+X*(.071*(j-2))-Y*.059,(.056,.032,.083),T)
        c.solid(g,q-Y*.061+Z*.057,(.347,.022,.009),S)
        c.shell("Exhaust shield",[(-2.242,-.145,.138,.119),(-2.218,-.148,.216,.124),
                (-2.104,-.158,.236,.138)],B,.49,s*.622,smooth=1)
        g.hoop(v(.619*s,-2.246,-.178),X,Z,.116,.016,.019,D,36)
        c.solid(g,(s*.633,-2.214,-.031),(.45,.042,.029),A)
        g.disc(v(.619*s,-2.18,-.178),Y,.106,.213,D,32)
        g.disc(v(.619*s,-2.281,-.178),Y,.085,.037,B,32)
        g.hoop(v(.619*s,-2.304,-.178),X,Z,.084,.013,.017,A,32)
        g.hoop(v(.619*s,-2.307,-.178),X,Z,.066,.005,.009,E,28)

def build(c):
    c.mats[W].name="Surf white"
    hull(c)
    cabin(c)
    rack(c)
    transom(c)
