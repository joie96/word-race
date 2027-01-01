"""Baked lamp bowls, reflectors and radiator inserts. Y points forward.

All mouldings use the same local datum as the body. Projectors sit below
the chrome lip, with a bright convex cover proud of the black backing.
"""
from coachwork import A,B,D,H,L,M,P,S,T,W,X,Y,Z,SIDES,v,power,sin,cos,tau


def jewel(g,p,r,spokes=False):
    """Two staggered lathed reflectors around a small hot focal spot."""
    # Lift the curved part clear of the planar cutout by only a few mm.
    def lathe(rows,mat,cap=False,n=24):
        g.spin(p,X,-Z,[(r*z,r*k) for z,k in rows],mat,n,cap)
    lathe([(-.64,1.08),(-.12,1.14),(.115,1.09),(.143,.97),(.067,.93)],B,True)
    lathe([(-.07,1.12),(.157,1.08),(.191,1.01),(.17,.921),(.083,.872)],A)
    lathe([(.114,.913),(.182,.84),(.112,.714),(.095,.569)],D)
    lathe([(.14,.881),(.18,.84),(.181,.752),(.11,.745)],L)
    lathe([(.101,.724),(.176,.71),(.187,.62),(.147,.56)],B)
    lathe([(.125,.582),(.176,.583),(.197,.502),(.259,.39),(.298,.181)],L,True)
    if spokes:
        for i in range(10):
            a=tau*(i+.5)/10
            g.disc(p+r*((.664*cos(a))*X+(.664*sin(a))*Z+.185*Y),Y,.042*r,.037*r,A,6)


def headlights(c,style,x,z,y):
    # Half-span, half-height, tip rise and sweep angle are chosen to follow
    # each wing. A continuous one-piece surround prevents floating LEDs.
    w,h,tilt,sweep,k={
        'round':(.129,.129,.0,.0,1.),
        'twin':(.211,.111,.007,.015,.71),
        'upright':(.108,.177,.0,.007,.51),
        'blade':(.222,.087,.019,.016,.49),
        'slit':(.225,.102,.008,.013,.412),
        'hook':(.231,.094,.038,.033,.522),
    }[style]
    if c.no==1:w,h,tilt,sweep=.304,.078,.013,.056
    if c.no==17:w,h,tilt,sweep=.166,.069,.026,.172
    if c.no==28:w,h,tilt,sweep=.195,.117,.012,.014
    if c.no in (13,16,19,21):h-=.011
    if c.no in (5,12,18,22,34):w=h=.103
    if c.no in (4,33):w,h=.20,.108
    if c.no==35:w,h,tilt,sweep=.222,.105,0,.005
    if c.no in (11,29):tilt=-.018
    if c.no==6:h=.187
    if c.no==20:tilt=.027
    if c.no==9:w,tilt=.198,.026
    if c.no in (7,10,16):tilt=.053
    for side in SIDES:
        def pos(u=0,t=0,d=.0):
            return v(side*(x+w*u),y+d-sweep*u,z+h*t+tilt*u)
        def band(shape,mat,cap=False):
            rings=[]
            for depth,m,n in shape:
                ring=[]
                for j in range(32):
                    a=tau*j/32
                    u,t=side*power(cos(a),k)*m,-power(sin(a),k)*n
                    if style=='hook':
                        u+=.122*t-.034*abs(t)
                        t*=1.-.19*u
                    ring.append(pos(u,t,depth))
                rings.append(ring)
            c.shaped.rings(rings,mat,cap)
        # Recessed cup, visible reveal, rounded gasket and bezel. Only the
        # edge of the housing outside of the bonnet is painted.
        if c.no!=35:
            band([(-.31,.86,.74),(-.164,1.055,1.132),(-.032,1.12,1.135),(.011,1.038,1.041)],P,True)
        band([(-.12,1.,1.),(.016,1.019,1.04),(.036,.993,.976),(.03,.925,.856)],B,True)
        band([(.027,1.004,.995),(.043,.972,.978),(.047,.941,.906),(.035,.905,.817)],A if c.no in (1,2,4,26,27,28,30,31,33,35) else D)
        def bar(rows,r=.01,slot=L):
            c.tube([pos(i,j,.052) for i,j in rows],r,slot,8)
        def lens(u,t,r):
            jewel(c.hard,pos(u,t,.039),r,r>.071)
        if style=='round':
            lens(.0,.0,h*.805)
            bar([(-.35,-.796),(-.189,-.852),(0,-.87),(.21,-.844),(.35,-.796)],.009,M)
        elif style=='upright':
            lens(-.034,.389,.059)
            lens(-.034,-.324,.051)
            bar([(-.716,.48),(-.765,.243),(-.765,-.34),(-.683,-.593),(-.48,-.733),(.508,-.733)],.011)
            bar([(.72,-.34),(.72,.021),(.73,.38)],.009,M)
        elif style=='twin':
            for j in SIDES:lens(.413*j,.031,.072 if c.no!=21 else .059)
            bar([(-.523,-.713),(-.254,-.784),(.295,-.784),(.576,-.7)],.0075)
            bar([(.805,.118),(.779,-.144),(.725,-.38)],.011,M)
        elif style=='hook':
            lens(-.375,.0,.047)
            lens(.106,.02,.036)
            bar([(-.74,-.155),(-.626,-.44),(-.383,-.67),(-.115,-.675),(.417,-.513),
                 (.612,-.318),(.774,.127),(.801,.343),(.689,.406),(.432,.416)],.0116)
            for i in range(4):
                t=.366+.071*i
                bar([(t,-.211),(t+.075,.143)],.0067,A if i==0 else M)
        elif style=='slit':
            for j in (-1,1):
                lens(-.151+.311*j,-.039,h*.534)
            bar([(-.81,.255),(-.716,.535),(-.617,.637),(.606,.661),(.758,.49),(.812,.242)],.011)
            bar([(-.648,-.635),(.496,-.635),(.684,-.481)],.0075,D if c.no==35 else L)
            for i in range(3):
                u=.493+i*.094
                bar([(u,-.303),(u+.06,.243)],.008,M)
        elif style=='blade':
            lens(.386,.0,min(h*.55,.0481))
            for j in range(4):
                u=-.646+.162*j
                lens(u,.013,.0225)
            bar([(-.803,.228),(-.672,.479),(-.372,.662),(.567,.642),(.729,.497)],.01)
            bar([(-.736,-.312),(-.425,-.553),(.141,-.575)],.0086,M)


def radiator(c,z,w,h,slot,chrome):
    """Radiused intake, dark inner step, louvres and inset fasteners."""
    n=c.n
    a=h*.5
    def rim(y,u,t,r):
        return [v(w*power(cos(i*tau/32),r)*u,n+y,z-a*power(sin(i*tau/32),r)*t) for i in range(32)]
    def edge(y,m,d):
        return rim(y,1.+m/w,1.+d/a,.391)
    if c.no==35:
        # The dark grille reaches out to the lamp units on a Torque Beat.
        z=.57
        a=.103
        w=.521
        c.oval([(n-.046,0,z,.938,.14),(n+.023,0,z,.964,.128),(n+.028,0,z,.94,.12)],B,.214,32)
        for t in SIDES:
            c.tube([(s,n+.048-.023*abs(s),z+t*(.111-.01*abs(s))) for s in (-.938,-.461,0,.461,.938)],.012,A,10)
    y=.028 if c.no!=35 else .036
    c.shaped.rings([edge(-.091,.02,.022),edge(y-.019,.02,.018),edge(y,.014,.014),edge(y,0,0)],B)
    c.shaped.rings([edge(y,.014,.012),edge(y+.017,.013,.01),edge(y+.02,.003,0),edge(y+.014,-.002,-.004)],A if chrome or c.no==35 else D,False)
    count=max(3,round(w/.074))
    for j in range(-count,count+1):
        u=j/count
        height=(1.-.27*abs(u)**8)
        c.box(.929*w*u,n+y+.006,z,.009,.014,2*a*height,slot if chrome else D)
    num=max(1,int(a/.041))
    for j in range(-num,num+1):
        t=j/(num+.52)
        width=w*(.97-.04*abs(t)**3)
        if chrome:
            c.tube([(i*width,n+y+.019-.013*i*i,z+t*a) for i in (-1,-.82,-.3,0,.3,.82,1)],.0075,A,8)
        else:
            c.box(0,n+y+.013,z+t*a,width*2,.011,.0085,A if j==0 and c.no==35 else D)
    for s in SIDES:
        for t in SIDES:
            c.disk((w*.868*s,n+y+.02,z+t*.722*a),Y,.009,.013,A,8)
    if not chrome:
        c.disk((0,n+y+.016,z),Y,min(a*.58,.049),.023,D,6)
        c.disk((0,n+y+.03,z),Y,min(a*.48,.041),.011,B,6)
        c.disk((0,n+y+.037,z),Y,min(a*.246,.021),.009,S,6)
