"""Hand built dual-engine speedster.

The two low induction stacks flank a pointed, painted spine. The side
exits run through the sill ahead of the doors, leaving the number visible.
Drawing space uses the same axle datum as cars.py.
"""
from math import sin,cos,pi,tau,sqrt
from mathutils import Vector
from circuits import Kit,X,Y,Z
from coachwork import pipe,pod

def v(x,y,z):
    return Vector((x,y,z))


def fairing(mats):
    # Station, half beam, centre crown, shoulder, lower fold, peak of
    # front arch. The outer wing rolls right into the engine side panel.
    stations=[
        (-2.03,.473,.489,.401,.192,.0),
        (-1.985,.617,.536,.462,.171,.0),
        (-1.902,1.008,.604,.533,.142,.0),
        (-1.834,1.089,.662,.596,.116,.0),
        (-1.661,1.118,.743,.686,.091,.0),
        (-1.49,1.114,.757,.701,.068,.0),
        (-1.265,1.083,.752,.655,.049,.0),
        (-1.082,1.017,.736,.589,.044,.0),
        (-.966,.971,.693,.554,.044,.0),
        (-.789,.959,.594,.533,.049,.0),
        (-.593,.956,.548,.526,.049,.0),
        (-.349,.959,.558,.517,.049,.0),
        (-.119,.956,.598,.503,.048,.0),
        (.22,.953,.648,.49,.036,.0),
        (.54,.953,.671,.473,.031,.003),
        (.806,.966,.676,.469,.027,.059),
        (.985,.986,.671,.493,.027,.119),
        (1.13,1.002,.654,.561,.023,.174),
        (1.32,.995,.636,.636,.019,.174),
        (1.54,.976,.617,.636,.018,.162),
        (1.788,.931,.561,.559,.034,.149),
        (1.975,.872,.529,.479,.054,.107),
        (2.183,.792,.476,.383,.078,.073),
        (2.345,.703,.422,.314,.11,.053),
        (2.507,.562,.376,.277,.133,.031),
        (2.653,.355,.335,.245,.152,.014),
        (2.751,.161,.307,.223,.181,.009),
        (2.792,.053,.271,.221,.191,.003),
        (2.799,.019,.248,.221,.198,.001)]
    rows=[]
    for y,width,crown,wing,sill,lift in stations:
        # Keep the circular aperture while the nose tapers beyond the tyres.
        d=abs(y-1.55)
        b=abs(y+1.564)
        bottom=sill
        if d<.492:bottom=max(bottom,-.064+sqrt(.492**2-d*d))
        if b<.556:bottom=max(bottom,sqrt(.556**2-b*b))
        body_top=max(wing-.086,bottom+.046)
        row=[(0,crown),(.162*width,crown-.003),
            (.42*width,crown*.79+.21*wing-.012),(.551*width,.529*crown+.471*wing),
            (.682*width,wing*.67+crown*.33+.24*lift),
            (.785*width,wing+.438*lift),(.873*width,wing+.365*lift),
            (.934*width,wing+.207*lift-.016),(.98*width,(wing+body_top)*.5),
            (width,body_top),(width,.66*body_top+.34*bottom),
            (width*.993,.137*body_top+.863*bottom),(.986*width,bottom),
            (.94*width,bottom-.013),(.63*width,bottom-.031),
            (.588*width,bottom-.044),(.579*width,sill-.022),
            (.571*width,sill-.042),(.505*width,sill-.071),(0,sill-.073)]
        rows.append([v(x,y,z) for x,z in row]+[v(-x,y,z) for x,z in row[-2:0:-1]])
    g=Kit()
    g.rings(rows,0)
    body=g.finish('One piece wings',mats,True)
    level=body.modifiers.new('Rolled shoulder','SUBSURF')
    level.levels=level.render_levels=2


def build(trim,mats,shell,solid,badge,interior):
    fairing(mats)
    # Continuous belly pan ending before the axle apertures.
    shell('Undertray',[(-1.875,.107,.562,.068),(-1.718,.096,.583,.119),
          (-.981,.044,.594,.125),(-.873,.01,.889,.104),
          (-.585,.005,.945,.094),(.32,.008,.913,.092),(.986,.012,.929,.077),
          (1.085,.024,.52,.064),(1.975,.072,.414,.082),
          (2.363,.144,.51,.077),(2.623,.171,.281,.048),(2.798,.206,.03,.021)],3,.32)
    shell('Chin spoiler',[(1.882,.134,.488,.041),(2.023,.098,.782,.068),
          (2.068,.086,.847,.073),(2.221,.105,.776,.072),
          (2.413,.134,.644,.058),(2.574,.154,.475,.049),
          (2.695,.185,.284,.037),(2.787,.209,.081,.017)],3,.31)
    shell('Windshield seal',[(-1.686,.622,.439,.018),(-1.357,.68,.635,.066),
          (-1.128,.655,.691,.095),(-.703,.627,.737,.078),
          (-.414,.603,.716,.058),(-.232,.605,.621,.071),
          (-.073,.602,.512,.069),(.113,.621,.364,.044)],3,.54)
    shell('Amber greenhouse',[(-1.734,.649,.447,.014),(-1.429,.68,.59,.109),
          (-1.118,.681,.666,.161),(-.757,.662,.719,.201),
          (-.489,.654,.69,.189),(-.257,.628,.609,.147),(.091,.621,.296,.037)],1,.678)
    shell('Flying roof',[(-1.755,.624,.369,.013),(-1.602,.704,.49,.073),
          (-1.253,.805,.584,.049),(-.953,.837,.572,.044),
          (-.754,.84,.529,.041),(-.588,.838,.475,.038),(-.479,.834,.377,.02),
          (-.41,.822,.222,.006)],5,.56)
    interior(-.71,.867)
    polished=Kit()
    for s in (-1,1):
        pipe(polished,[v(s*x,y,z) for x,y,z in
             ((.701,-.836,.631),(.679,-.717,.698),(.611,-.632,.789),
              (.507,-.598,.824),(.356,-.513,.848),(.061,-.447,.849))],.018,3,14)
        pipe(polished,[v(s*x,y,z) for x,y,z in
             ((.942,1.942,.291),(.878,2.1,.207),(.77,2.248,.153),(.621,2.43,.178),
              (.437,2.6,.184),(.22,2.728,.2),(.01,2.79,.215))],.014,9,12)
        # The cyclone intake is tucked between the central spine and wheel.
        cx=s*.642
        shell('Recess',[(.225,.57,.047,.01),(.294,.569,.159,.059),
              (.515,.576,.187,.094),(.996,.61,.173,.086),(1.158,.659,.119,.018)],3,.43,cx)
        shell('Plenum',[(.313,.568,.069,.021),(.434,.617,.131,.091),
              (.622,.676,.141,.096),(.951,.715,.134,.072),
              (1.037,.719,.134,.07),(1.052,.719,.132,.068)],2,.447,cx)
        solid(trim,(cx,1.053,.718),(.218,.017,.089),3)
        for t in range(3):
            p=v(cx+(t-1)*.067,1.066,.716)
            trim.disc(p,Y,.032,.016,9,18)
            trim.hoop(p+Y*.011,X,Z,.032,.003,.006,2,20)
            trim.disc(p+Y*.012,Y,.021,.007,3,18)
        for j in range(6):
            y=.594+.058*j
            z=.766+.009*j-.001*j*j
            trim.box(v(cx,y,z),X*.107,Y*.009,Z*.006,9)
            trim.box(v(cx,y-.009,z),X*.108,Y*.003,Z*.007,2)
        # Recessed red sill and chrome trim with a black inset just ahead
        # of the cockpit, supported by two short cast outriggers.
        pod(polished,[(-.969,.891*s,.041,.013,.022),(-.863,.922*s,.009,.045,.045),
            (-.496,.928*s,.01,.063,.056),(.682,.92*s,.011,.069,.058),
            (.968,.902*s,.049,.065,.044),(1.114,.793*s,.079,.011,.021)],3,.4,20)
        pipe(polished,[(s*.962,-.945,.042),(s*.986,-.672,.027),(s*.992,.752,.028),
                       (s*.936,1.121,.099)],.023,2,14)
        # Four bright header tubes per side feeding a recessed collector.
        # Screws, shims and the blueing of the necks catch raking light.
        p=v(s*1.011,.653,.313)
        trim.box(p,X*.039,Y*.361,Z*.215,9)
        trim.box(p+X*s*.038,X*.014,Y*.32,Z*.181,3)
        for j in (-1,1):
            trim.box(p+Z*j*.201,X*.046,Y*.367,Z*.018,2)
            trim.box(p+Y*j*.347,X*.044,Y*.018,Z*.213,2)
        for j in range(4):
            y=.416+j*.153
            start=v(s*.697,y,.633)
            path=[start+v(s*dx,dy,dz) for dx,dy,dz in [
              (.0,.0,-.076),(.079,.0,-.041),(.142,.0,-.027),(.201,.0,-.028),
              (.266,.0,-.067),(.307,.0,-.102),(.345,-.006,-.168),
              (.364,-.012,-.259),(.369,-.017,-.281)]]
            pipe(polished,path,.056,2,20)
            trim.disc(start+X*.165*s-Z*.027,X,.07,.031,9,24)
            trim.disc(start+X*.184*s-Z*.027,X,.068,.009,2,24)
            q=p+Y*(y-.669)-Z*.045
            trim.disc(q+X*s*.044,X,.076,.044,9,24)
            trim.disc(q+X*s*.071,X,.057,.029,3,24)
            trim.hoop(q+X*s*.074,Y,Z,.06,.008,.009,2,24)
            trim.disc(q+X*s*.084,X,.038,.007,9,24)
            trim.disc(q+X*s*.09,X,.026,.008,3,24)
            for k in (-1,1):
                q=p+Y*(y-.654)+Z*(k*.188)+X*s*.046
                trim.disc(q,X,.014,.013,10,6)
        for j in range(3):
            y=-.82+j*.049
            trim.beam(v(s*.958,y,.329),v(s*.956,y-.029,.432),.011,9,X,.013)
        # The number is printed on the door behind the headers.
        a=s*.953
        pipe(polished,[(a,.137,.063),(a,.085,.348),(s*.925,.037,.496)],.005,3,10)
        # Rear stabiliser air exits above the tread, shaped in the same film.
        pod(polished,[(-1.996,.581*s,.424,.023,.034),(-1.881,.787*s,.554,.135,.077),
               (-1.622,.808*s,.651,.151,.093),(-1.312,.794*s,.634,.112,.053),
               (-1.162,.778*s,.611,.036,.018)],0,.59,22)
    polished.finish('Mirror polished headers',mats,True)
    # Black tail with a horizontal team badge and inset four-lens towers.
    shell('Tail tank',[(-2.047,.286,.477,.183),(-2.036,.319,.526,.239),
          (-1.961,.342,.571,.257),(-1.823,.41,.623,.273),
          (-1.525,.46,.649,.278)],3,.38)
    shell('Tail deck',[(-2.023,.545,.412,.023),(-1.939,.569,.515,.054),
          (-1.766,.628,.604,.085),(-1.474,.705,.626,.079),
          (-1.232,.721,.569,.043)],0,.46)
    for s in (-1,1):
        p=v(s*.529,-2.015,.423)
        trim.box(p,X*.063,Y*.052,Z*.242,9)
        trim.box(p-Y*.045,X*.056,Y*.015,Z*.211,2)
        trim.box(p-Y*.063,X*.05,Y*.014,Z*.207,3)
        for i in range(4):
            q=p+Z*(.162-.105*i)-Y*.081
            trim.disc(q,Y,.039,.018,6 if i!=2 else 11,24)
            trim.hoop(q-Y*.006,X,Z,.044,.004,.012,9,20)
        # Continuous inner diffuser, individual bores and rolled flanges.
        q=v(s*.364,-1.922,.054)
        trim.disc(q,Y,.081,.271,9,26)
        trim.disc(q-Y*.141,Y,.066,.024,3,26)
        trim.hoop(q-Y*.159,X,Z,.072,.008,.009,2,28)
        trim.hoop(q-Y*.154,X,Z,.049,.004,.009,12,24)
        trim.box(v(s*.412,-1.837,.137),X*.093,Y*.124,Z*.078,3)
        for i in range(2):
            x=s*(.172+i*.076)
            trim.box(v(x,-1.872,.017),X*.011,Y*.194,Z*.062,9)
    badge(trim,-2.061,.124)
