"""Snapfire / Ghost 36. Open driven axle, swept tail and exposed transaxle.
Sculpted in the local wheel contact frame. The brightwork is consolidated
with the remaining hardware before export.
"""
from math import sin, cos, pi, tau
from mathutils import Vector
from circuits import Kit, X, Y, Z

def sling(trim,mats,solid,badge,interior,shell):
    def v(x,y,z): return Vector((x,y,z))
    def box(x,y,z,w,l,h,k=2,angle=0):
        solid(trim,(x,y,z),(w,l,h),k,angle)
    def rod(a,b,r,k,n=10):
        a,b=Vector(a),Vector(b)
        trim.disc((a+b)*.5,(b-a).normalized(),r,(b-a).length,k,n)
    def pipe(path,r,k,n=10):
        from coachwork import pipe as cable
        cable(rounds,[Vector(p) for p in path],r,k,n)
    rounds=Kit()
    # Broad front monocoque, narrowing to the crankcase behind the cockpit.
    shell('Sill',[
        (-1.47,.05,.365,.218),(-1.08,-.003,.442,.25),(-.83,-.008,.845,.273),
        (-.65,-.01,.966,.304),(.72,.006,.985,.311),(1.11,.037,.826,.271),
        (1.701,.092,.843,.241),(2.246,-.016,.87,.217),(2.36,-.082,.515,.119)],3,.372)
    shell('Upper cowl',[
        (-1.628,.699,.461,.062),(-1.407,.661,.556,.142),(-1.16,.532,.652,.263),
        (-.825,.341,.911,.364),(-.285,.341,1.001,.357),(.731,.35,1.012,.308),
        (1.46,.354,1.016,.267),(2.021,.239,.935,.233),(2.334,.134,.793,.172),
        (2.372,.11,.592,.121)],0,.42)
    shell('Glass',[
        (-1.562,.676,.264,.063),(-1.348,.717,.412,.17),(-.995,.731,.54,.249),
        (-.336,.718,.699,.345),(.325,.648,.731,.363),(1.03,.521,.69,.299),
        (1.44,.453,.578,.202),(1.733,.394,.337,.065)],1,.748)
    # A polished dorsal air inlet interrupts the two organically curved panes.
    shell('Intake',[
        (-1.543,.765,.029,.028),(-1.416,.848,.071,.066),(-1.133,.962,.103,.08),
        (-.84,1.025,.113,.095),(-.678,1.038,.108,.096),(-.672,1.033,.089,.073)],2,.58)
    box(0,-.669,1.042,.16,.017,.106,3)
    for i in (-1,0,1):
        box(i*.043,-.66,1.041,.008,.019,.084,9)
    # The roof is a slender arch framing the glass, flush from the rear.
    shell('Brow',[
        (-.799,.985,.022,.021),(-.529,1.034,.193,.022),(-.381,1.044,.342,.021),
        (-.208,1.036,.327,.023),(-.126,1.027,.073,.017)],0,.456)
    for s in (-1,1):
        # The leading edge falls towards the nose. Each wing overhangs its
        # own wheel and closes with three round sockets. There is no spoiler.
        wing=Kit()
        section=[(-1.983,.394,1.02,.675,.525),(-1.951,.39,1.029,.715,.504),
            (-1.863,.352,1.018,.734,.503),(-1.542,.258,.945,.76,.521),
            (-.985,.241,.888,.753,.507),(-.641,.302,.923,.742,.439),
            (.181,.412,1.024,.681,.342),(.874,.51,1.047,.653,.306),
            (1.429,.543,1.012,.61,.298),(1.887,.52,.946,.494,.272),
            (2.267,.524,.787,.29,.149)]
        rows=[]
        for y,inner,outer,top,low in section:
            coords=[(0,.71),(.045,1),(.29,.978),(.63,.77),(.919,.5),(1,.26),
                    (1,.08),(.926,.012),(.38,.083),(.021,.119)]
            row=[v((inner+t*(outer-inner))*s,y,low+h*(top-low)) for t,h in coords]
            rows.append(row if s>0 else row[::-1])
        wing.rings(rows,0)
        o=wing.finish('Swept fairing',mats,True)
        mod=o.modifiers.new('Shoulder roll','SUBSURF')
        mod.levels=mod.render_levels=2
        # Subtle chrome gasket around the canopy and the door.
        pipe([(s*x,y,z) for x,y,z in [(.263,-1.47,.802),(.491,-1.129,.804),
            (.636,-.635,.791),(.722,-.109,.749),(.744,.304,.667),
            (.728,.605,.621),(.666,.979,.593),(.517,1.382,.587),(.36,1.614,.498)]],.017,0)
        pipe([(s*x,y,z) for x,y,z in [(.117,-.562,1.039),(.378,-.444,1.007),
            (.539,-.27,.946),(.648,-.059,.883),(.703,.326,.774),(.678,.826,.663),
            (.554,1.283,.604),(.307,1.598,.538)]],.025,0,10)
        # Recessed lamp sleeves taper with the shell.
        for j,(x,z,r) in enumerate(((.486,.61,.067),(.653,.586,.057),(.786,.566,.038))):
            a=v(s*x,-1.966,z)
            trim.disc(a,Y,r+.021,.135,3,28)
            trim.hoop(a-Y*.061,X,Z,r+.009,.009,.012,9,28)
            trim.disc(a-Y*.074,Y,r,.019,6 if j!=2 else 11,32)
            trim.hoop(a-Y*.086,X,Z,r*.72,.008,.009,2 if j==0 else 6,32)
            trim.disc(a-Y*.087,Y,r*.443,.021,6 if j!=2 else 11,24)
        # Carbon floor and a tapered sill with five milled cooling ports.
        shell('Side blade',[(-1.17,.094,.026,.072),(-.971,.115,.096,.156),
            (-.737,.113,.129,.259),(.685,.092,.147,.239),(1.108,.136,.065,.123)],
              3,.39,s*.913,1)
        for i in range(5):
            y=-.648+i*.113
            q=v(s*1.042,y,.093)
            trim.box(q,X*.016,Y*.033+Z*.013,Z*.088+Y*.046,9)
            trim.box(q+s*X*.01,X*.011,Y*.029,Z*.068+Y*.039,3)
        pipe([(s*x,y,z) for x,y,z in [(.667,-.984,-.194),(.914,-.747,-.165),
            (1.046,-.447,-.144),(1.044,.63,-.129),(.875,1.07,-.126)]],.032,2)
        # A scalloped titanium band frames all three graduated projectors.
        from projectors import jewel
        for j in range(3):
            p=v(s*(.591+.118*j),2.315-j*.048,.143+.041*j)
            r=.055-j*.004
            trim.disc(p-Y*.031,Y,r+.009,.205,3,24)
            jewel(trim,p+Y*.081,r)
        for k in (-1,1):
            pipe([(s*(.519+.093*j),2.418-j*.034,.126+.03*j+k*(.08-.004*j)) for j in range(5)],.012,9)
        pipe([(s*.689,2.351,.121),(s*.781,2.306,.169),(s*.872,2.225,.195)],.009,11)
        for j in range(3):
            x=s*(.216+.083*j)
            pipe([(x,2.387,.016),(x+.031*s,2.401,.062),(x+.071*s,2.364,.118)],.018,9)
        pipe([(s*.021,2.379,-.014),(s*.342,2.38,-.019),(s*.527,2.353,-.007),
              (s*.751,2.264,.038),(s*.87,2.132,.131)],.018,2)
    # Exposed, longitudinal V10. The central intake and cooling rails are
    # lower than the cowl, so the complete assembly can be seen in chase cam.
    shell('Transaxle',[
        (-2.138,.061,.344,.154),(-2.127,.074,.416,.207),(-2.062,.085,.448,.219),
        (-1.637,.117,.448,.24),(-1.239,.184,.441,.294),(-.77,.16,.322,.281)],2,.266)
    shell('Crankcase',[
        (-2.049,.251,.285,.059),(-1.94,.331,.372,.111),(-1.43,.433,.351,.122),
        (-1.107,.344,.321,.208)],9,.415,0,1)
    box(0,-1.69,.506,.248,.592,.113,2)
    for j in range(8):
        box(0,-1.922+.065*j,.573,.203,.037,.024,9)
    for s in (-1,1):
        x=s*.31
        box(x,-1.635,.359,.176,.796,.123,2)
        for j in range(5):
            y=-1.944+j*.142
            p=v(x,y,.435)
            trim.disc(p,Z,.073,.162,2,24)
            trim.disc(p+Z*.083,Z,.06,.021,9,24)
            trim.disc(p+Z*.099,Z,.034,.017,2,8)
            pipe([(x,y,.411),(s*.412,y,.394),(s*.428,y-.038,.326),
                (s*.438,y-.086,.232),(s*.404,y-.116,.177)],.033,2)
            pipe([(s*.081,y+.021,.512),(s*.12,y,.533),(s*.22,y-.011,.476),
                (s*.259,y-.053,.429)],.021,10)
        pipe([(s*.12,-1.244,.61),(s*.298,-1.348,.56),
            (s*.204,-1.769,.462),(s*.179,-1.897,.376),(s*.05,-2.019,.31)],.037,2)
        # Embedded round outlets flank the number plate.
        p=v(s*.331,-2.091,.055)
        trim.disc(p,Y,.094,.124,9,24)
        trim.disc(p-Y*.069,Y,.074,.039,3,24)
        trim.hoop(p-Y*.087,X,Z,.081,.009,.017,2,32)
        trim.hoop(p-Y*.092,X,Z,.053,.005,.009,12,32)
        for j in (-1,1):
            box(.271*s,-2.118,.06+j*.126,.193,.021,.027,9)
        rod((s*.139,-1.513,.193),(s*.542,-1.433,.047),.038,10)
        rod((s*.116,-1.951,-.107),(s*.561,-1.722,-.049),.028,9)
    badge(trim,-2.139,.043)
    interior(.134,1.045)
    rounds.finish('Hydraulics',mats,True)
