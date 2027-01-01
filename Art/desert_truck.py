"""Dune pickup. +Y forward, sill and lamp dimensions relative to the axle.
Separate cab, inner load tub, wheelhouses and underframe. In chase view
the camera looks through the open bed to the sliding amber rear window.
"""
from coachwork import Kit,v,pipe,power,sin,cos,tau,pi,sqrt,X,Y,Z,P,G,A,B,W,S,T,L,R,D,H,M,E,SIDES


def body(c):
    points=set(-2.01+j*.073 for j in range(58))
    points.update([-2.078,-2.059,-2.041,2.166,2.173,2.18])
    for y in (-1.47,1.47):
        for j in range(45):points.add(y+.601*cos(j*pi/44))
    g=Kit()
    rows=[]
    for y in sorted(points):
        off=abs(abs(y)-1.47)
        crown=.865+.044*max(0.,1.-off/.665)**2-.091*max(0.,y-1.518)
        lip=-.064+.134*max(0.,abs(y)-1.67)
        if off<.601:lip=max(lip,sqrt(.601**2-off**2))
        w=.974+.037*max(.0,1.-(off/.661)**2)-.078*min(1.,max(.0,(abs(y)-2.)/.22))**2
        # The bed has an inset floor, with narrower returns over both rear wheels.
        inside=max(0.,min(1.,(-.577-y)*29.))*max(0.,min(1.,(y+2.057)*25.))
        bed=crown-.032-.469*inside
        return_z=max(lip+.047,bed)
        bottom=min(lip-.003,.0)
        half=[(.0,bed),(.477,bed),(.563,bed),(.58,bed+.023),
              (.622,return_z),(.768,return_z+.022),(.792,crown-.042),(.813,crown-.018),
              (.866,crown+.015),(w-.056,crown+.013),(w-.008,crown-.032),
              (w,crown-.063),(.994*w,lip+(crown-lip)*.44),(.977*w,lip+.022),
              (.949*w,lip),(.88*w,lip-.012),(.558,lip-.008),(.503,bottom)]
        rows.append([v(x,y,z) for x,z in half]+[v(-x,y,z) for x,z in half[:0:-1]])
    g.rings(rows,P)
    o=g.finish('Pressed pickup body',c.mats,True)
    mod=o.modifiers.new('Stamped returns','SUBSURF')
    mod.levels=mod.render_levels=1
    # Open load floor. Rubber rails, four lashing loops, ribbed side boxes
    # and a dark scuff guard on the back of the cab.
    g=c.trim
    c.solid(g,(0,-1.318,.452),(1.262,1.489,.076),B)
    for k in range(-6,7):
        x=.089*k
        c.solid(g,(x,-1.312,.498),(.069,1.428,.029),D)
        c.solid(g,(x,-1.312,.514),(.039,1.421,.009),B)
    c.solid(g,(0,-.624,.68),(1.645,.061,.46),S)
    c.solid(g,(0,-.67,.696),(1.471,.059,.37),B)
    for k in range(-8,9):
        x=.071*k
        c.solid(g,(x,-.708,.687),(.029,.045,.346),D)
    rails=Kit()
    for i in SIDES:
        c.shell('Wheelhouse', [(-2.069,.562,.094,.069),(-1.83,.588,.123,.082),
            (-1.525,.58,.135,.117),(-1.124,.546,.116,.107),(-.723,.531,.088,.054)],B,.39,.699*i,1)
        c.solid(g,(.793*i,-1.339,.708),(.061,1.433,.401),B)
        for k in range(5):c.solid(g,(.756*i,-1.351,.687+.041*k),(.022,1.224,.013),D)
        pipe(rails,[(i*.844,-2.08,.896),(i*.86,-1.86,.909),(i*.874,-1.502,.932),
            (i*.884,-1.11,.904),(i*.871,-.604,.887)],.026,A,10)
        for y in (-1.783,-.867):
            pipe(rails,[(i*.767,y-.044,.828),(i*.718,y-.035,.811),
                (i*.718,y+.035,.811),(i*.767,y+.044,.828)],.011,A,8)
        # Tubular step and the narrow black pinch weld beneath the door.
        c.solid(g,(i*.926,.0,-.052),(.118,1.741,.092),B)
        pipe(rails,[(i*.744,-.819,.007),(i*1.013,-.798,-.072),
            (i*1.047,-.734,-.105),(i*1.048,.686,-.105),
            (i*1.013,.766,-.094),(i*.746,.814,.006)],.062,A,20)
        c.solid(g,(i*1.046,.044,-.061),(.12,1.196,.049),B)
        for k in range(12):c.solid(g,(i*1.048,.519-.087*k,-.033),(.111,.032,.011),D)
        # Bright character line, lock and handle.
        pipe(rails,[(i*.902,-2.051,.755),(i*.988,-1.871,.769),
            (i*1.009,-1.451,.786),(i*.974,-.768,.746),(i*.973,.775,.743),
            (i*1.012,1.46,.763),(i*.992,1.929,.733),(i*.886,2.173,.682)],.013,A,8)
        for y in (-.622,.769):
            pipe(rails,[(i*.963,y,.116),(i*.974,y,.611),(i*.962,y,.832)],.007,B,8)
        c.solid(g,(i*.979,-.414,.654),(.042,.213,.072),S)
        c.solid(g,(i*1.003,-.414,.661),(.026,.181,.036),A)
        g.disc(v(i*.987,-.552,.659),X,.022,.021,D,12)
    rails.finish('Bed rail and tubular steps',c.mats,True)


def cabin(c):
    # Sloped one-piece windscreen. The top curves inwards towards a separate
    # roof tool. Vertical edges only at the two rear corner posts.
    def ring(w,front,back,z):
        pts=[(0,front),(.44*w,front-.009),(.857*w,front-.028),
             (.96*w,front-.061),(.993*w,front-.097),(w,front-.197),
             (w,back+.151),(.991*w,back+.057),(.934*w,back+.011),(.883*w,back)]
        return [v(x,y,z) for x,y in pts[::-1]]+[v(-x,y,z) for x,y in pts[1:]]
    k=Kit()
    k.rings([ring(*a) for a in ((.905,1.078,-.617,.817),(.906,1.052,-.611,.888),
        (.862,.909,-.594,1.051),(.822,.719,-.566,1.226),(.796,.528,-.539,1.391),
        (.785,.457,-.519,1.425))],G,False)
    k.finish('Amber glass',c.mats,True)
    c.shell('Roof',[(-.607,1.398,.727,.03),(-.539,1.431,.797,.066),
        (-.281,1.461,.839,.047),(.338,1.452,.854,.062),
        (.502,1.413,.822,.05),(.58,1.381,.741,.033)],P,.34,smooth=1)
    g=c.trim
    for i in SIDES:
        pipe(g,[(.873*i,-.573,.78),(.858*i,-.551,1.097),(.814*i,-.497,1.394),
            (.785*i,-.461,1.455)],.065,P,16)
        pipe(g,[(.864*i,.976,.834),(.829*i,.801,1.066),(.795*i,.614,1.232),
            (.763*i,.411,1.432)],.043,S,16)
        pipe(g,[(.78*i,.415,1.431),(.786*i,.035,1.45),(.784*i,-.399,1.437),
            (.74*i,-.541,1.394),(.0,-.533,1.395)],.032,A,12)
        pipe(g,[(.913*i,-.153,.793),(.879*i,-.128,1.047),
            (.822*i,-.089,1.417)],.031,B,8)
        pipe(g,[(.762*i,-.612,.914),(.858*i,-.551,.898),
            (.911*i,-.372,.88),(.906*i,.794,.872),
            (.865*i,.983,.873),(.69*i,1.018,.881),(0,1.071,.887)],.024,B,10)
        pipe(g,[(.283*i,-.629,.854),(.283*i,-.539,1.397)],.014,D,10)
    c.interior(.143,1.43)
    c.solid(g,(0,.734,.795),(1.462,.375,.182),B)
    for i in SIDES:
        c.solid(g,(.369*i,-.326,.882),(.382,.099,.302),B)
        c.solid(g,(.369*i,-.406,1.038),(.245,.161,.192),B)
        c.solid(g,(.369*i,-.413,1.038),(.232,.167,.063),D)


def trim(c):
    g=c.trim
    c.shell('Tailgate',[(-2.128,.655,.816,.192),(-2.111,.651,.944,.244),
        (-2.06,.65,.959,.264),(-1.988,.668,.851,.21)],P,.267,smooth=1)
    c.solid(g,(0,-2.135,.872),(1.741,.047,.045),D)
    c.solid(g,(0,-2.139,.774),(.592,.032,.091),B)
    c.solid(g,(0,-2.159,.771),(.544,.024,.048),A)
    for s in SIDES:
        c.solid(g,(s*.814,-2.103,.641),(.19,.109,.469),B)
        for j in range(4):
            q=v(s*.818,-2.164,.486+j*.097)
            c.solid(g,q,(.156,.027,.077),T if j in (0,3) else M)
            c.solid(g,q-Y*.014,(.122,.013,.043),T if j==3 else M)
            if j==3:
                g.disc(q-Y*.022,Y,.021,.009,T,16)
                g.hoop(q-Y*.022,X,Z,.024,.002,.004,A,16)
        c.solid(g,(s*.913,-2.008,.785),(.091,.161,.129),D)
        c.solid(g,(s*.959,-2.012,.806),(.041,.114,.052),M)
        c.solid(g,(s*.966,2.03,.674),(.032,.119,.052),M)
    c.shell('Rear bumper',[(-2.224,.203,.773,.049),(-2.195,.221,.983,.119),
        (-2.129,.242,1.008,.142),(-1.966,.242,.978,.117)],S,.28,smooth=1)
    c.shell('Front bumper',[(1.997,.113,.919,.104),(2.106,.102,1.014,.141),
        (2.202,.122,1.022,.123),(2.283,.126,.902,.114),
        (2.309,.145,.673,.081)],S,.305,smooth=1)
    c.shell('Undertray',[(-1.971,.042,.426,.198),(-1.554,.027,.541,.204),
        (-.907,-.111,.798,.082),(1.456,-.09,.55,.124),(2.166,.021,.713,.061)],B,.29,smooth=1)
    c.shell('Fascia',[(2.044,.43,.876,.341),(2.117,.431,.944,.348),
        (2.19,.416,.946,.337),(2.22,.428,.895,.298),
        (2.23,.433,.817,.266)],S,.29,smooth=1)
    c.shell('Powerbulge',[(1.026,.851,.411,.013),(1.199,.862,.486,.048),
        (1.576,.925,.439,.061),(1.739,.909,.398,.093),(1.87,.872,.344,.046)],P,.357,smooth=1)
    c.solid(g,(0,1.848,.923),(.627,.046,.078),B)
    for j in (-1,1):c.solid(g,(0,1.874,.916+.019*j),(.581,.012,.008),A)
    c.solid(g,(0,2.309,.14),(.872,.038,.127),B)
    for s in SIDES:
        pipe(g,[(s*.189,2.309,.226),(s*.672,2.3,.229),
            (s*.912,2.214,.239),(s*.995,2.139,.248)],.016,A,10)
        for j in range(5):c.solid(g,(s*(.084+.071*j),2.332,.138),(.021,.017,.089),D)
        g.disc(v(s*.711,2.274,.137),Y,.073,.047,B,24)
        g.disc(v(s*.711,2.301,.137),Y,.046,.019,M,24)
        g.hoop(v(s*.711,2.31,.137),X,Z,.058,.01,.017,A,24)
        g.disc(v(s*.558,-2.151,.056),Y,.097,.213,D,28)
        g.disc(v(s*.558,-2.254,.056),Y,.081,.017,B,28)
        g.hoop(v(s*.558,-2.269,.056),X,Z,.089,.009,.018,A,32)
        g.hoop(v(s*.558,-2.272,.056),X,Z,.068,.008,.009,E,28)
        for j in range(4):
            c.solid(g,(s*(.326+.076*j),-2.214,.251),(.043,.047,.049),D)
    c.badge(g,-2.227,.202)


def build(c):
    body(c)
    cabin(c)
    trim(c)
