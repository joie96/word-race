"""Rear fascias, optical units and working tail pipes. All positions are in
metres. A lamp core in this file and the glow in the game refer to one and
the same physical socket (fleet.LENS). Distances increase towards the rear.
"""
from coachwork import *
from fleet import LENS

# Lens layout, extent of the cluster, height. Left/right asymmetric cars
# still use a common pair of pilot lamps on the moulding.
UNITS={
    2:('letter',.304,.113),3:('sweep',.409,.093),4:('orb',.208,.208),
    5:('fork',.21,.082),6:('orb',.244,.244),7:('bar',.44,.116),
    9:('letter',.189,.068),10:('sweep',.518,.088),11:('column',.164,.214),
    12:('fin',.128,.222),13:('letter',.211,.084),14:('claw',.236,.195),
    15:('sweep',.496,.111),16:('split',.29,.155),18:('fork',.163,.09),
    19:('orb',.194,.194),20:('fin',.131,.203),21:('bar',.257,.082),
    22:('letter',.199,.091),23:('bar',.465,.114),24:('corner',.288,.265),
    25:('column',.137,.22),26:('orb',.197,.197),27:('double',.33,.16),
    29:('fork',.276,.116),30:('column',.113,.168),31:('letter',.194,.069),
    32:('sweep',.362,.093),33:('corner',.245,.114),34:('fin',.139,.171),
    35:('letter',.139,.148)
}

def optical(c):
    x,z,d=LENS[c.no]
    k,w,h=UNITS[c.no]
    y=-c.r
    for s in SIDES:
        a=s*x
        def slot(q,height,width,depth,thick,paint,l=.018):
            c.box(a+s*q,y-depth,height,width,l,thick,paint)
        def panel(q,hei,w,h,bg=B,rim=D,edge=.017):
            slot(q,hei,w+2*edge,.011,h+2*edge,rim,.136)
            slot(q,hei,w+edge, .057,h+edge,bg,.067)
        def gem(dx,z,r):
            p=v(a+dx*s,y,z)
            c.disk(p+Y*.026,Y,r+.023,.171,B,36)
            c.ring(p-Y*.057,Y,r+.016,.011,A,40)
            c.disk(p-Y*.066,Y,r+.003,.029,D,40)
            c.disk(p-Y*.083,Y,r,.014,T,36)
            c.ring(p-Y*.088,Y,r*.803,.008,T,36)
            c.ring(p-Y*.091,Y,r*.527,.006,B,36)
            c.disk(p-Y*.093,Y,r*.34,.009,T,28)
            for j in range(10):
                th=tau*(j+.5)/10
                c.disk(p-Y*.089+(X*cos(th)+Z*sin(th))*(r+.015),Y,.004,.004,D,6)
        if k=='split':
            gem(.159,z-.049,.069)
            slot(0,z,.092,.03,.164,B,.106)
            slot(0,z-.061,.08,.096,.018,A)
        elif k=='orb':
            gem(0,z,w*.5)
            if c.no==6:
                gem(-.195,z-.047,.031)
                slot(-.156,z-.097,.097,.063,.016,A)
        elif k=='double':
            gem(.031,z,h*.447)
            gem(.031-h*1.25,z,h*.427)
        elif k=='corner' and c.no==24:
            # Wraparound trapezoidal lights under the carbon lip.
            p=v(s*x,y,z-.013)
            slope=Z-X*s*.417
            c.trim.box(p-Y*.027,X*.151,Y*.058,slope*.148,B)
            c.trim.box(p-Y*.086,X*.137,Y*.014,slope*.136,D)
            for j in range(5):
                c.trim.box(p-Y*.102+slope*(.096-.048*j),X*.121,Y*.009,slope*.018,T if j!=4 else M)
        elif k=='corner':
            dx=.013 if c.no==33 else -.019
            # A chromed frame turns down into the bumper.
            panel(dx,z,w+.023,h+.022,B,A,.022)
            for j in range(3):
                slot(dx-.014*j,z+h*(.33-.325*j),w-.026*j,.091,h*.264,T)
            slot(-.511*w,z-h*.22,.016,.099,h*.47,A,.008)
        elif k=='sweep':
            for j in range(2):
                start=v(s*(x-w*.49),y-.046,z+.031*j-.045)
                end=v(s*(x+w*.49),y-.046,z+.031*j+.017)
                c.beam(start+Y*.059,end+Y*.059,B,.078,.050)
                c.beam(start-Y*.018,end-Y*.018,D,.024,.021)
                c.beam(start-Y*.046,end-Y*.046,T,.004,.012)
                if j==0:
                    c.beam(start-Z*.043,end-Z*.043,A,.018,.006)
        elif k=='fin':
            panel(0,z,w,h,B,A)
            slot(0,z,w*.84,.093,h*.89,T)
            for j in (-1,0,1):
                slot(.286*w*j,z,w*.034,.103,h*.891,B,.006)
        elif k=='claw':
            panel(.051,z,w+.044,h+.027,B,P)
            for j in range(3):
                slot(.069*j-.011,z,.046,.09,h-.021*j,T)
        elif k=='fork':
            panel(0,z,w,h)
            slot(0,z,w,.09,h,T)
            for j in (-1,1):
                slot(.18*w*j,z,.021,.104,h*.96,B,.008)
        elif k=='column':
            panel(0,z,w,h,B,9,.036)
            for j in range(3):
                slot(0,z+h*.314*(j-1),w*.82,.09,h*.235,T if j!=2 else M)
        elif k=='bar':
            q=.087 if c.no==7 else .034
            panel(q,z,w,h)
            slot(q,z,w,.09,h*.765,T)
            slot(q,z+.001,w,.101,.01,D,.007)
            if c.no==23:
                slot(q,z+.141,w-.043,.039,.127,D,.071)
                slot(q,z+.105,w-.067,.084,.038,A)
                slot(q,z+.155,w-.114,.082,.041,M)
        else:
            panel(0,z,w,h)
            slot(0,z,w,.09,h,T)
            for j in (0,1):
                slot(0,z+h*(j-.5)*.352,w,.102,.008,B,.007)
        # The small clear, convex pilot sits in front of the brake circuit.
        p=v(a,y-.094,z)
        c.disk(p,Y,.032,.016,T,16)
        c.ring(p-Y*.008,Y,.034,.004,9,24)
    if c.no==4:
        c.box(0,y-.014,z+.038,.663,.053,.141,A)
        for t in range(4):c.box(0,y-.041,z+.08-t*.031,.531,.017,.016,B)

def exhaust(c):
    x,h=c.spec.jets
    r=c.spec.throat
    if c.no==20: return # twin shrouded turbines have their own throats
    for s in SIDES:
        def circle(dx,r):
            q=v(s*(x+dx),-c.r+.008,h)
            c.disk(q+Y*.089,Y,r+.025,.348,D,24)
            c.disk(q-Y*.068,Y,r+.019,.047,A,32)
            c.disk(q-Y*.095,Y,r,.018,B,32)
            c.ring(q-Y*.075,Y,r+.021,.009,D,32)
            c.ring(q-Y*.109,Y,r*.79,.004,E,36)
            c.ring(q-Y*.105,Y,r+.008,.009,A,36)
            for j in range(6):
                t=j*tau/6
                c.disk(q-Y*.116+(X*cos(t)+Z*sin(t))*(r+.01),Y,.0036,.008,D,6)
        if c.no==6:
            circle(-.0715,r)
            circle(.0715,r)
        elif c.no in (7,10,15,23,35):
            # Two rectangular cells inside a forged magnesium mouth.
            w=min(x-.003,r*1.394)
            c.oval([(-c.r-.11,s*x,h,w,r),(-c.r-.093,s*x,h,w+.006,r+.009),
                (-c.r+.019,s*x,h,w+.014,r+.008),(-c.r+.164,s*x,h,w*.85,r)],A,.335)
            c.oval([(-c.r-.113,s*x,h,w-.018,r-.012),(-c.r-.091,s*x,h,w-.013,r-.008)],B,.34)
            c.ring(v(s*x,-c.r-.115,h),Y,r*.608,.0037,E,36)
            for j in (-1,1):
                c.box(s*x,-c.r-.115,h+r*.95*j,w*1.75,.014,.013,D)
        else:circle(0,r)

def fastback(c,n,h):
    """Two competing Sand Reapers hatchbacks. Separate pressings, inserts and
    heat shields; only the mounting point on the moulding is shared."""
    y=-c.r
    tuner=n==24
    top=1.508 if tuner else 1.367
    # The tailgate is an inset sloping panel; the opening tapers towards
    # the number tab. A strip of rubber is visible along both side seams.
    shelf=.978 if tuner else .938
    c.oval([(y-.056,0,top-.084,.738,.098),(y-.018,0,top-.125,.839,.162),
            (y+.317,0,top-.11,.819,.142),(y+.551,0,top-.074,.714,.088)],B,.28)
    c.box(0,y+.004,h,1.861,.143,.307,B)
    for i in SIDES:
        c.beam((.547*i,y-.088,shelf),(.724*i,y-.087,top-.026),D,.016,.009,Y)
        c.beam((.579*i,y-.082,shelf),(.736*i,y-.076,top-.026),B,.016,.009,Y)
    c.oval([(y-.086,0,.722,.921,.217),(y-.033,0,.736,1.01,.238),
            (y+.181,0,.754,1.042,.238),(y+.493,0,.691,1.067,.252)],P,.384)
    if tuner:
        c.box(0,y-.061,h-.024,1.109,.054,.204,D)
        c.box(0,y-.097,h-.038,.895,.029,.141,B)
        c.box(0,y-.107,h-.038,.524,.014,.046,T)
        c.box(0,y-.108,h-.091,.875,.016,.015,S)
        for i in SIDES:
            c.beam((.437*i,y-.098,h-.084),(.508*i,y-.093,h+.073),S,.012,.014,Y)
            c.oval([(y-.107,.621*i,.481,.331,.074),(y-.061,.631*i,.478,.373,.122),
                    (y+.276,.666*i,.452,.384,.162),(y+.655,.739*i,.42,.316,.125)],P,.349)
            c.box(.557*i,y-.086,.547,.486,.032,.069,B)
            c.box(.318*i,y-.037,.438,.019,.213,.174,D)
        c.oval([(y-.071,0,.482,.301,.097),(y+.018,0,.447,.331,.136),
                (y+.223,0,.421,.372,.121)],B,.38)
        c.box(0,y-.064,.689,.582,.063,.193,D)
        plate_y=.687
    else:
        for i in SIDES:
            c.box(i*.349,y-.064,h+.131,.332,.041,.105,D)
            c.box(i*.344,y-.091,h+.133,.271,.022,.042,B)
            c.oval([(y-.079,.771*i,.561,.198,.176),(y-.013,.789*i,.571,.214,.219),
                    (y+.315,.81*i,.522,.222,.223),(y+.533,.849*i,.492,.184,.198)],P,.299)
            c.box(.569*i,y-.086,.623,.037,.039,.311,D)
        c.box(0,y-.069,1.177,.421,.049,.045,T)
        c.box(0,y-.065,1.047,.639,.044,.219,D)
        for i in (-2,-1,0,1,2):
            c.box(.229*i,y-.051,.545,.021,.154,.271,B)
        plate_y=1.047
    for i in SIDES:
        c.tube([(i*a,y+d,z) for a,d,z in [(.991,.141,.628),(.966,-.036,.619),
            (.91,-.085,.609),(.826,-.094,.603),(.453,-.097,.595)]],.009,D,8)
    return plate_y


def bumper(c,z,w,slot):
    """Tailored upper insert, energy absorber and lower valance."""
    n=c.no
    y=-c.r
    # Strakes stay under the lowest opening. The shaded deck between them
    # follows the width of the body and is rolled up at the outboard corners.
    top=max(.331,z+.05)
    if n in [14,21,24,35]: top=.323
    span=w
    if n==20: top=.418
    if n in (23,24):top=.473
    c.oval([(y-.052,0,top-.026,span*.935,.047),
            (y+.009,0,top-.05,span,.071),(y+.292,0,top-.072,span*.975,.042)],B,.27)
    for i in range(-4,5):
        a=i*span/5
        if n==20 or (abs(abs(a)-c.spec.jets[0])<c.spec.throat+.044 and abs(z-c.spec.jets[1])<.151):continue
        if n in (33,35,6,2,25,26,4,30,23,24):continue
        h=.036+(.022 if abs(i)<3 else .004)
        q=v(a,y+.154,top-.129)
        c.trim.box(q,X*.007,Y*.216-Z*.026,Z*h+X*a*.028+Y*.015,slot)
        c.trim.box(q-Z*h-X*a*.028-Y*.015,X*.011,Y*.209-Z*.026,Z*.006,D)
    plate_y=.507 if span>.63 else .451
    x,h,_=LENS[n]
    if n==6:
        # Four central pipes, rolled trunk lip and a recessed lower crossmember.
        c.box(0,y+.016,.767,1.323,.144,.223,B)
        for i in SIDES:
            c.box(i*.474,y-.059,.748,.336,.026,.047,D)
            c.box(i*.637,y-.033,.459,.386,.088,.128,B)
            c.box(i*.637,y-.079,.427,.291,.019,.016,A)
        c.box(0,y-.032,.608,1.791,.077,.093,P)
        c.box(0,y-.042,.453,.859,.067,.196,D)
        c.box(0,y-.039,.384,1.15,.048,.077,A)
        plate_y=.456
    elif n==35:
        c.box(0,y+.015,.829,1.868,.153,.226,B)
        c.box(0,y-.055,.824,.837,.042,.117,D)
        for j in range(4):
            c.box(0,y-.08,.793+.023*j,.733,.016,.012,B)
        c.oval([(y-.064,0,.543,.919,.15),(y-.022,0,.541,.993,.172),
                (y+.146,0,.523,1.036,.181),(y+.301,0,.514,1.048,.178)],P,.359)
        c.box(0,y-.038,.288,.449,.122,.184,D)
        c.box(0,y-.076,.673,1.823,.016,.019,A)
        plate_y=.51
    elif n==33:
        # Wide recessed rear panel, double chrome brow, bolt-on overriders
        # and a folded aluminium valance. The tyre remains visible below.
        c.oval([(y-.069,0,1.203,.863,.182),(y-.022,0,1.219,.944,.206),
                (y+.149,0,1.131,.979,.256)],B,.331)
        c.oval([(y-.079,0,1.411,.867,.033),(y+.047,0,1.409,.983,.055),
                (y+.222,0,1.398,.983,.042)],P,.364)
        c.box(0,y-.071,1.345,1.375,.016,.026,D)
        c.box(0,y-.069,1.151,1.277,.038,.018,A)
        c.oval([(y-.086,0,1.001,.949,.049),(y-.064,0,.998,1.02,.087),
                (y+.127,0,.978,1.051,.083),(y+.341,0,.944,1.019,.044)],A,.247)
        c.box(0,y-.081,.978,1.861,.021,.027,B)
        for i in SIDES:
            c.box(.862*i,y-.073,.968,.066,.081,.167,D)
            c.box(.86*i,y-.116,.973,.024,.021,.141,A)
            c.disk((.499*i,y-.068,1.033),Y,.018,.052,A,12)
        plate_y=1.253
    elif n in (23,24):
        plate_y=fastback(c,n,h)
    elif n in (11,14):
        bar=1.782 if n!=14 else 1.722
        c.box(0,y+.051,h,bar,.193,.302,B if n!=14 else P)
        if n==14:
            c.oval([(y-.066,0,h,.284,.11),(y-.03,0,h,.352,.139),(y+.046,0,h,.378,.156)],B,.361)
        else:
            c.box(0,y-.044,h,bar*.57,.031,.18,D)
        c.oval([(y-.05,0,.51,bar*.541,.141),(y+.011,0,.514,bar*.56,.154),
                (y+.236,0,.501,bar*.564,.165)],P,.351)
        plate_y=.719 if n==14 else .652
    elif n==16:
        c.oval([(y-.039,0,.544,.887,.247),(y+.025,0,.551,.964,.282),
            (y+.246,0,.537,1.083,.315),(y+.38,0,.498,1.048,.258)],S,.356)
        c.box(0,y-.043,.437,1.231,.086,.222,B)
        for j in range(4):
            c.oval([(y-.113,0,.357+j*.052,.53,.012),(y-.097,0,.365+j*.052,.572,.018),
                    (y-.077,0,.375+j*.052,.584,.01)],A,.38,16)
        c.box(0,y-.047,.694,1.317,.076,.226,B)
        for i in SIDES:
            for j in range(3):
                c.box(.415*i,y-.088,.641+j*.049,.271,.012,.016,D)
        plate_y=.696
    elif n==19:
        c.oval([(y-.045,0,.634,.85,.39),(y+.154,0,.671,.941,.434),
                (y+.416,0,.712,1.004,.429)],P,.389)
        c.box(0,y-.043,.465,1.267,.093,.198,B)
        for j in range(4):c.box(0,y-.097,.396+.043*j,1.146,.024,.023,A)
        c.box(0,y-.063,.792,1.016,.043,.249,B)
        plate_y=.786
    elif n==7:
        c.oval([(y-.071,0,.683,.065,.222),(y-.048,0,.701,.347,.239),
                (y+.11,0,.759,.612,.244),(y+.24,0,.771,.652,.264)],D,.267)
        for i in SIDES:
            c.box(.302*i,y-.037,.653,.274,.087,.185,B)
            c.beam((.058*i,y-.094,.57),(.446*i,y-.076,.677),A,.019)
        plate_y=.436
    elif n==10:
        c.box(0,y-.028,.673,1.857,.101,.316,B)
        c.box(0,y-.045,.339,.656,.077,.234,D)
        for i in SIDES:
            c.beam((.333*i,y-.081,.184),(.383*i,y-.008,1.268),S,.025,.057,Y)
            c.beam((.42*i,y-.065,.342),(.868*i,y-.036,.428),S,.02)
        plate_y=.558
    elif n==20:
        c.box(0,y-.024,.392,1.921,.144,.087,P)
        plate_y=.476
    elif n==21:
        c.box(0,y-.006,.57,1.623,.118,.292,B)
        c.box(0,y-.036,.434,1.469,.092,.057,A)
        plate_y=.566
    elif n==18:
        plate_y=.512
    elif n in (25,2,4,26,30):
        c.box(0,y-.011,z+.069,w*1.968,.127,.106,A)
        c.box(0,y-.058,z+.062,w*1.85,.052,.045,D)
        plate_y=z+.162
    else:
        c.box(0,y-.012,plate_y, min(w*1.56,1.461),.082,.141,B)
        for i in SIDES:
            c.box(w*.877*i,y-.013,z+.052,.139,.11,.082,D)
            c.box(w*.877*i,y-.073,z+.077,.091,.01,.017,M)
    cars.badge(c.trim,y-.093,plate_y)

def turbines(c):
    # Packed rings with open centres rather than solid, painted cylinders.
    # A recessed flow straightener with a titanium tail cone. Both centres
    # are also used as the anchors for the live combustion core.
    for i in SIDES:
        x,h=c.spec.jets
        p=v(x*i,-c.r,h)
        def annulus(rows,k):
            c.shaped.spin(p,X,Z,rows,k,48,False)
        annulus([(-1.455,.203),(-1.321,.288),(-1.013,.317),(-.858,.326),
                 (-.416,.341),(-.366,.327),(-.31,.332),(-.116,.318),
                 (.115,.311),(.144,.316),(.161,.308),(.161,.289),(.151,.282)],D)
        annulus([(.153,.282),(.118,.274),(.043,.252),(-.067,.242)],D)
        annulus([(-.066,.242),(-.189,.23),(-.253,.213)],B)
        for t,r in ((-.933,.326),(-.372,.337),(-.227,.331),(.128,.314)):
            c.ring(p-Y*t,Y,r,.009,A if t<-.3 else D,48)
        c.disk(p+Y*.247,Y,.225,.024,B,48)
        for k in range(20):
            ang=k*tau/20
            a=X*cos(ang)+Z*sin(ang)
            b=X*-sin(ang)+Z*cos(ang)
            c.hard.box(p+Y*.182+a*.162,b*.021+Y*.023,a*.069+b*.034,Y*.011,B)
            if k%2==0:
                c.hard.box(p+Y*.226+a*.326,b*.019,Y*.207,a*.016,D)
                c.hard.box(p+Y*.649+a*.333,b*.034,Y*.18,a*.017,D)
        c.ring(p-Y*.132,Y,.275,.004,E,56)
        annulus([(-.233,.112),(-.175,.107),(-.101,.088),(-.018,.048),(.058,.016),(.081,.001)],D)
        c.ring(p+Y*.152,Y,.104,.007,B)
        # Shoulder and cradle supporting each raised nozzle.
        c.oval([(-2.828,x*i,.626,.241,.077),(-2.702,x*i,.614,.349,.141),
                (-2.514,x*i,.602,.413,.18),(-2.237,x*i,.674,.412,.267),(-1.661,x*i,.708,.394,.337),
                (-1.327,x*i,.731,.326,.298)],P,.432)
        c.box(.862*i,-2.712,.756,.257,.244,.315,P)
        # Rolled cowling with an open centre. The overhanging lip, intake
        # channel and scroll use the same arch on both sides of the nacelle.
        c.oval([(-2.844,.878*i,.711,.086,.211),(-2.618,.906*i,.959,.131,.413),
            (-2.228,.894*i,1.152,.152,.467),(-1.817,.892*i,1.104,.157,.431),
            (-1.324,.863*i,1.056,.139,.29),(-.683,.79*i,.981,.157,.189),
            (.331,.728*i,.869,.131,.086),(.646,.811*i,.807,.099,.039)],P,.478,32)
        c.oval([(-2.67,.915*i,1.045,.032,.124),(-2.393,.728*i,1.43,.178,.222),
            (-2.174,.534*i,1.661,.312,.192),(-1.969,.524*i,1.641,.293,.229),
            (-1.683,.65*i,1.456,.227,.157),(-1.249,.688*i,1.254,.203,.115),
            (-.91,.652*i,1.164,.174,.057),(-.28,.701*i,1.019,.051,.041)],P,.693,32)
        c.oval([(-2.236,.432*i,1.581,.176,.061),(-2.027,.399*i,1.571,.171,.143),
                (-1.734,.502*i,1.441,.183,.134),(-1.521,.614*i,1.349,.101,.081),
                (-1.222,.641*i,1.23,.071,.061)],B,.62)
        c.tube([(i*a,b,z) for a,b,z in [(.961,-2.62,1.091),(1.021,-2.28,1.324),
                (1.031,-1.917,1.337),(.986,-1.355,1.167),(.93,-.643,.961),(.852,.347,.909)]],.017,S,10)
        c.oval([(-2.887,.862*i,.588,.11,.162),(-2.844,.851*i,.624,.134,.218),
                (-2.67,.837*i,.649,.142,.239),(-2.353,.829*i,.697,.19,.32)],P,.481)
        for j in range(3):
            c.box(.866*i,-2.89,.519+.063*j,.167,.019,.027,D)
    optical(c)
