"""Running gear visible from below during aerial tricks.
The mesh variant is selected by chassis class and scaled to the two axles by
the game. Packed material indices keep even a four-player heat inexpensive.
"""
from pathlib import Path
import sys
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE))
from worlds import Model, X, Y, Z, v, bpy, tau, cos, sin, pi

shell,arm,steel,paint,ceramic,hose,shield,titanium,washer,copper,steel_blue,firewall=range(12)

def make(name,wide,drive):
    g=Model()
    def plate(x,y,z,w,d,h,k,b=.024):
        g.rounded(v(x,y,z),w,d,h,min(w*.48,d*.48,b),k)
    def bolt(x,y,z=.093):
        g.disc(v(x,y,z),Z,.027,.019,washer,6)
    def housing(p,r,l,axis=Y):
        g.disc(p,axis,r,l,titanium,24)
        g.disc(p,axis,r*.93,l+.032,arm,16)
        for t in (-1,1):
            q=p+axis*l*.48*t
            g.disc(q,axis,r*1.04,.046,steel_blue,24)
    def spring(a,b,r,n):
        tangent=(b-a).normalized()
        axis=tangent.cross(Y).normalized()
        up=tangent.cross(axis)
        g.tube(a,b,.021,washer,12)
        g.disc(.72*a+.28*b,tangent,.037,(a-b).length*.451,arm,12)
        for end in (a,b):g.disc(end,tangent,r+.01,.022,steel,12)
        parts=[]
        for i in range(10*n+1):
            angle=tau*i/10
            parts.append(a.lerp(b,i/(10*n))+(axis*cos(angle)+up*sin(angle))*r)
        g.cable(parts,.0087,paint,6)
    # Centre tunnel, skid plates and a transverse brace on each subframe.
    plate(0,0,.171,wide,1.67,.054,shell,.143)
    plate(0,0,.117,.146,1.44,.024,arm)
    plate(0,0,.085,.044,1.29,.013,steel)
    for axle in (-1,1):
        a=axle*1.50
        plate(0,a,.146,wide+.076,.127,.046,steel)
        plate(0,a,.123,.212,.313,.048,arm,.114)
        plate(0,a,.081,.157,.259,.021,titanium,.058)
        housing(v(0,a,.185),.126,.537,X)
        for t in range(-2,3):
            g.block(v(t*.061,a,.059),(.021,.312,.014),steel)
        for side in (-1,1):
            d=side*wide
            # Half shaft and double wishbones. Keep the wheel wells clear.
            g.tube(v(side*.16,a,.184),v(side*.87,a,.339),.036,titanium,12)
            for k in (-1,1):
                g.beam(v(d*.72,a+.24*k,.145),v(.797*side,a+.045*k,.22),.051,arm,Z,.024)
                g.tube(v(.11*side,a+.3*k,.134),v(d,a+.18*k,.164),.021,paint)
            spring(v(side*.228,a+.084*axle,.179),v(side*.716,a+.114*axle,.284),.062,9)
            # Flexible gaiters, brake lines and outer ball joints.
            for j in range(5):
                m=.211+j*.033
                g.disc(v(side*m,a,.199+(m-.2)*.21),X,.064-j*.003,.019,hose,12)
            g.disc(v(side*.686,a,.24),X,.066,.094,steel_blue,12)
            g.disc(v(side*.638,a,.24),X,.064,.013,washer,12)
            g.cable([v(side*q,a+f*axle,h) for q,f,h in
                [(.273,-.282,.12),(.45,-.164,.092),(.57,-.143,.144),(.63,-.122,.19),(.73,-.081,.29)]],.009,copper,6)
            bolt(d*.83,a)
            bolt(.114*side,a-.208,.055)
            bolt(.114*side,a+.208,.055)
    # Heat shields, exhaust headers, catalytic housings, louvers.
    for sign in (-1,1):
        q=wide*sign
        plate(.65*q,0,.118,wide*.31,1.121,.017,shield,.051)
        plate(q,.01,.131,.046,1.038,.029,titanium)
        for y in (-.87,-.47,.47,.87):bolt(q,y,.098)
        for j in range(10):
            g.block(v(.62*q,-.92+j*.198,.091),(.57*wide,.026,.018),arm)
        if drive==2:
            plate(.58*q,0,.09,.21,.892,.028,ceramic)
            for t in range(-4,5):plate(.58*q,t*.187,.067,.196,.021,.014,titanium)
        elif drive!=3:
            g.cable([v(q*mul,y,.092 if abs(y)<1.17 else .148) for mul,y in
                   [(.96,1.82),(.93,1.29),(.56,.81),(.46,.22),(.47,-.33),(.71,-.86),(.82,-1.21),(.68,-1.54),(.84,-1.93)]],
                   .042,steel,12)
            p=v(.47*q,-.02,.089)
            g.disc(p,Y,.065,.531,titanium,14)
            for h in (-.261,-.191,.191,.261):
                g.disc(p+Y*h,Y,.067,.037,washer,12)
            g.cable([v(q*.85,y,z) for y,z in [(-1.16,.126),(-.83,.086),(.78,.086),(1.15,.126)]],.016,paint)
        if drive==1:
            for a in (-1,1):
                g.beam(v(0,.27*a,.058),v(q,.91*a,.086),.038,paint,Z,.02)
                bolt(q,.91*a,.084)
        # Rear venturi and vertical diffuser vanes.
        for j in range(3):
            x=sign*(.19+j*.119)
            g.beam(v(x,-1.6,.128),v(x,-1.99,.179),.013,arm,X,.075)
        # A triangular suspension truss frames the exposed rear assembly.
        if drive in (0,3):
            g.tube(v(.84*q,-1.136,.18),v(.32*sign,-1.854,.079),.031,titanium,12)
            g.tube(v(.26*sign,-1.254,.127),v(.78*sign,-1.7,.247),.021,arm)
        if drive==3:
            # Pipes run forwards into two compact resonators. The sill
            # carries a separate bundle of coolant and battery leads.
            g.cable([v(q*k,y,z) for k,y,z in [
                (1.01,1.193,.192),(.96,.877,.122),(.604,.65,.089),
                (.561,.221,.069),(.68,-.294,.096),(.87,-.576,.085),
                (.744,-1.137,.103),(.552,-1.386,.146),(.743,-1.793,.168)]],.04,copper,14)
            housing(v(q*.562,.34,.084),.066,.389)
            plate(.676*q,-.676,.094,.118,.251,.041,steel_blue,.032)
            for k in range(4):plate(.68*q,-.832+.103*k,.048,.095,.019,.016,arm)
            for j in range(3):
                g.cable([v(q*f+j*.023*sign,t,h) for f,t,h in [
                    (1.22,-1.246,.221),(1.2,-.829,.115),(1.16,.727,.099),(.93,1.267,.154)]],.011,
                    [hose,steel_blue,paint][j],8)
            for t in range(6):
                g.box(v(sign*.18,-1.72+t*.093,.099),X*.021,Y*.022,Z*.052,steel)
    for y in (-.91,-.44,.44,.91):
        plate(0,y,.077,.146,.039,.017,washer)
        bolt(-.111,y,.056)
        bolt(.111,y,.056)
    # Billet centre bearing and two-piece torque tube, low enough to
    # read over the tunnel as the car rolls through ninety degrees.
    if drive!=2:
        for i in (-1,1):
            g.tube(v(0,i*.16,.061),v(0,i*1.291,.078),.039,steel_blue,14)
            for off in (.181,.891,1.217):
                g.disc(v(0,off*i,.069),Y,.051,.041,washer,18)
        housing(v(0,0,.073),.062,.224)
        plate(0,-1.069,.074,.124,.14,.037,arm,.046)
        for j in range(-3,4):
            g.block(v(j*.031,-1.074,.039),(.015,.199,.012),titanium)
    else:
        for i in (-1,1):
            g.tube(v(.067*i,-1.39,.074),v(.067*i,1.39,.074),.027,copper,10)
            for j in range(9):g.block(v(.067*i,-1.081+.27*j,.072),(.073,.029,.069),hose)
    plate(0,1.816,.138,wide*.774,.176,.034,firewall,.069)
    for j in range(-4,5):g.block(v(j*wide*.135,1.827,.094),(.024,.218,.019),arm)
    g.obj(name)

make('Sport',.505,0)
make('Trophy',.564,1)
make('Electric',.475,2)
make('Transaxle',.481,3)
make('Rod',.365,0)
bpy.context.scene.unit_settings.system='METRIC'
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'Vehicles'/'Underframe.blend'),compress=True)
dst=BASE.parent/'Game'/'assets'/'Vehicles'/'Underframe.glb'
result=bpy.ops.export_scene.gltf(filepath=str(dst),export_format='GLB',export_apply=True,export_yup=True,use_visible=True,export_cameras=False,export_lights=False)
assert 'FINISHED' in result
