"""Elevated airport and cloud gardens. Air traffic has its own altitude
bands and clearance around the towers. The flying ferries, weather vanes
and parasols use the blue and primrose colours of the original glass road.
"""
from atelier import *
import bulkheads
from setting import heading, unit, angle, UP


def ferry():
    g=Cast()
    # Double-ended passenger craft. Each side window follows the curved
    # shoulder. A long, transparent-looking deck hangs below the gas cell.
    loft=[(-34.,.21),(-33.1,3.8),(-31.,6.57),(-27.,9.26),(-20.,11.14),
          (-11.,11.97),(2.,12.32),(14.,11.25),(22.,9.54),(29.,6.34),(35.,3.1),(38.,.69)]
    rows=[]
    for y,r in loft:
        row=[]
        for j in range(49):
            t=tau*j/48
            row.append(v(r*cos(t),y,-r*.849*sin(t)+1.11))
        rows.append(row)
    def finish(i,j):
        if i in (0,10):return blue
        if i==1:return cyan_lamp if j%4 else gold
        if j in (0,23,24,47):return amber if i!=9 else gold
        if j in (2,21,26,45):return teal
        if j in (1,22,25,46):return blue
        if j in (3,20,27,44):return ivory
        if j>=6 and j<=19:return silver
        return porcelain
    g.sheet(rows,finish)
    for k in (3,7,9):
        g.cable(rows[k],.17,gunmetal,6)
    for k in (3,20,28,44):
        g.cable([row[k] for row in rows],.157,brass,6)
    g.ellipsoid(-Z*9.39-Y*3.,(5.47,20.2,3.37),silver,24,9)
    g.rounded(v(0,-2.,-10.14),4.97,16.3,1.51,2.1,glass)
    g.rounded(v(0,-2.,-11.71),5.18,16.53,.174,2.1,amber)
    for k in (-1,1):
        a=k*X
        for j in range(12):
            p=a*5.02+Y*(-15.39+j*2.39)-Z*10.26
            g.box(p,a*.071,Y*.86,Z*.51,white_lamp if j%5==1 else teal)
        p=a*9.81
        g.plaque(p,Y,a,[(7.,-4.),(12.,2.),(25.,14.),(36.,16.),(22.,7.),
                        (21.,-4.)],1.66,blue)
        g.plaque(p+Z*.91,Y,a,[(10.,-3.),(14.,2.),(25.71,13.71),(31.,14.47),
                 (22.,8.77),(15.,-3.)],.21,amber)
        g.plaque(O,Y,Z,[(22.,3.*k),(27.,11.*k),(38.,16.*k),(35.,3.*k)],1.26,teal)
        p=a*16.36+Y*18.
        g.spin(p,X,Z,[(-5.,2.61),(-4.2,2.93),(0.,3.02),(3.,2.87),(5.,2.13)],ivory,16)
        g.button(p-Y*5.,X,Z,2.,.76,ink,16)
        g.hoop(p-Y*5.31,X,Z,1.49,.33,.31,cyan_lamp,16)
        g.hoop(p+Y*4.99,X,Z,2.17,.23,.29,amber_lamp,16)
        g.flame(a*12.23-Z*1.22,Y*k,Z,9.25,indigo)
    g.button(Y*37.97+Z*1.11,X,Z,.78,.88,red_lamp,12)
    g.finish("WindFerry",2,mode=2)


def flyers():
    # A two-bay hover van and an open-wing sports glider.
    for taxi in (False,True):
        g=Cast()
        length=6.9 if taxi else 4.31
        color=amber if taxi else scarlet
        g.rounded(O,2.58,length,1.02,1.37,ivory)
        g.rounded(-Z*.291,2.65,length+.066,.38,1.441,color)
        g.rounded(-Z*.936,2.16,length-.41,.39,1.217,gunmetal)
        g.ellipsoid(Y*.384+Z*1.04,(2.21,length*.871,1.72),glass,16,8)
        g.rounded(Y*1.57+Z*2.34,1.96,length*.487,.31,.932,color)
        if taxi:
            for j in (-1,1):g.rounded(v(0,j*1.94,1.33),2.29,.17,1.21,.11,silver)
            g.rounded(v(0.,-.73,2.931),1.04,.45,.344,.22,white_lamp)
        for k in (-1,1):
            a=X*k
            r=3.63 if taxi else 6.44
            p=a*r+Y*1.33
            g.plaque(O,Y,a,[(-1.23,1.93),(.8,r+.23),(3.97,r+.41),(4.1,2.1)],.612,blue)
            g.button(p,X,Y,1.58,.81,ink,16)
            g.hoop(p,X,Y,1.49,.23,.53,ivory if taxi else color,16)
            g.hoop(p-Z*.49,X,Y,1.09,.154,.117,cyan_lamp,16)
            g.hoop(p+Z*.49,X,Y,1.19,.079,.064,teal,16)
            g.button(p+Z*.43,X,Y,.461,.21,silver,10)
            g.plaque(a*1.91,Y,Z,[(.24*length,.37),(.98*length,.56),(1.2*length,3.23),
                     (.96*length,3.1)],.34,color)
            g.rounded(a*1.11-Y*length+Z*.31,.58,.25,.128,.09,white_lamp)
            g.rounded(a*1.11+Y*length,.63,.24,.241,.15,red_lamp)
        g.finish("YellowCab" if taxi else "FireKite",1,mode=2,shadow=False)

    # A bank of small survey craft silhouetted against the high cloud.
    g=Cast()
    for dx,dy,dz in [(-8.,3.,1.),(0.,-5.,0.),(7.,4.,.25),(14.,12.,-1.)]:
        q=v(dx,dy,dz)
        g.ellipsoid(q,(.81,3.66,.59),silver,8,4)
        g.ellipsoid(q-Y*1.12+Z*.51,(.57,1.21,.49),glass,8,4)
        for k in (-1,1):
            g.plaque(q,X*k,Y,[(.41,-2.),(4.41,2.36),(4.41,3.31),(.26,2.)],.29,porcelain)
            g.plaque(q+X*k*.36,Y,Z,[(.49,.2),(2.44,1.56),(3.52,1.35),(2.77,.16)],.217,blue)
            g.button(q+Z*.13+X*3.93*k+Y*2.31,X,Y,.244,.268,red_lamp,6)
    g.finish("SkySurvey",2,mode=2,shadow=False)


def gantries():
    g=Cast()
    # Observatory with raised conduit housings, louvers and a large white 9.
    # Facade overlaps the old flat slash plates, not the lower cyan direction strip.
    for k in (-1,1):
        a=k*X
        p=a*20.01-Y*11.41+Z*15.
        g.plaque(p,a,Z,[(-4.74,4.87),(4.591,4.87),(5.27,3.72),(5.27,-4.32),
                   (3.98,-5.27),(-4.67,-5.27)],1.77,gunmetal)
        g.button(p-Y*1.17,X,Z,4.91,.944,silver,32)
        g.button(p-Y*1.76,X,Z,4.41,.84,indigo,32)
        g.hoop(p-Y*2.21,X,Z,4.44,.184,.131,amber,32)
        g.hoop(p-Y*2.21,X,Z,3.89,.058,.074,cyan_lamp,32)
        p=p-Y*2.27
        g.hoop(p+Z*1.019,X,Z,1.612,.427,.25,white_lamp,22)
        g.plaque(p,X,Z,[(1.07,1.31),(1.97,1.49),(1.89,-.21),(.28,-2.962),(-.86,-2.962),(.96,.16)],.49,white_lamp)
        for j in range(4):
            q=a*(25.52+1.543*j)+Z*(10.3+2.6*j)-Y*8.46
            g.box(q,v(.703*k,0,1.19),v(-1.48*k,0,.864),Y*(1.31+.087*j),blue if j%2 else amber)
        for j in (-1,1):
            q=a*(20.+j*3.74)-Y*11.05
            g.cable([q-Z*2.,q-Y*1.41+Z*.33,q-Y*1.41+Z*6.37,q-Y*.74+Z*8.93],.38,blue if j==1 else amber,10)
            g.button(q-Y*1.36+Z*4.51,X,Z,.693,.82,ink,10)
            g.button(q-Y*1.85+Z*4.51,X,Z,.424,.33,cyan_lamp,10)
        g.plaque(v(0.,-10.2,0.),a,Z,[(.23,29.66),(15.26,28.79),(23.16,25.24),
                  (11.59,25.8),(.23,27.34)],.87,blue)
        g.beam(v(0.,-10.816,29.73),v(16.2*k,-10.51,28.72),.16,white_lamp)
        for j in range(6):
            q=a*12.71+Y*(-9.14+3.69*j)+Z*11.14
            g.box(q,a*1.71,Y*.21,Z*1.16,gunmetal)
            g.box(q-a*.8-Z*1.198,a*1.,Y*.193,Z*.113,cyan_lamp)
    g.finish("Stormwatch",2)

    for level in range(4):portal_intake(level)

    g=Cast()
    # Twist a crown around the spindle of the old saucer, with radial
    # outriggers at the same rhythm as the original downward lights.
    for j in range(6):
        a,b=rotate2(tau*j/6.)
        q=a*16.84
        g.plaque(q,a,Z,[(-7.,12.84),(-1.6,15.74),(3.,14.13),(9.,8.26),
                 (7.14,3.76),(2.03,4.63),(1.2,9.374)],1.643,blue if j%2 else amber)
        g.box(q+a*6.37+Z*8.61,b*3.39,a*3.11,Z*1.15,gunmetal)
        g.box(q+a*6.51+Z*9.78,b*3.21,a*3.09,Z*.11,silver)
        g.box(q+a*9.52+Z*8.51,b*2.69,a*.181,Z*.48,white_lamp if j%2 else cyan_lamp)
        g.arc(Z*11.83,X,Y,15.19,16.91,j*tau/6.,(j+1)*tau/6.-.011,.841,silver,7)
        g.arc(Z*12.38,X,Y,16.24,16.93,j*tau/6.,(j+1)*tau/6.-.011,.218,cyan_lamp,7)
        for k in (-1,1):
            g.beam(q+b*k*2.+Z*11.61,a*8.79+b*k*2.+Z*14.1,.29,porcelain)
    for z,r,h,m in [(14.26,9.1,1.34,teal),(16.,8.4,2.14,glass),(17.36,9.01,.68,ivory),
                    (18.,6.51,.71,amber),(18.71,3.63,.93,gunmetal)]:
        g.button(Z*z,X,Y,r,h,m,24)
    g.finish("RingHotel",2)


def dock():
    g=Cast()
    # A cantilevered platform for the ferries under the staggered tower.
    g.plaque(O,X,Y,[(-14.,3.41),(-17.7,-8.),(-13.,-24.41),(-6.,-30.91),
              (6.,-30.91),(13.,-24.41),(17.7,-8.),(14.,3.41)],2.14,ivory)
    g.plaque(Z*1.06,X,Y,[(-13.,2.),(-16.1,-8.),(-11.82,-23.51),(-5.32,-29.47),
              (5.32,-29.47),(11.82,-23.51),(16.1,-8.),(13.,2.)],.21,blue)
    g.ring(v(0,-15.88,1.2),10.18,.53,white_lamp,.121,36)
    g.ring(v(0,-15.88,1.2),9.16,.19,amber,.121,36)
    g.star(v(0,-15.76,1.43),Z,Y,5,7.63,3.24,ivory)
    for k in (-1,1):
        a=X*k
        g.plaque(a*6.41,Y,Z,[(-26.,-.69),(-1.,-11.),(8.,-13.),(5.,.04)],1.34,gunmetal)
        g.plaque(a*7.19,Y,Z,[(-23.,-.81),(-1.,-9.),(5.,-11.),(-.28,-7.11)],.297,teal)
        g.box(v(k*14.1,-8.92,-.94),X*1.79,Y*6.74,Z*.76,amber)
        for j in range(6):
            p=a*(16.99-1.11*j)-Y*(8.23+3.782*j)
            g.button(p+Z*1.18,X,Y,.42,.811,ink,8)
            g.button(p+Z*1.68,X,Y,.36,.33,amber_lamp,8)
    g.finish("ArrivalDeck",2)

    g=Cast()
    # Slender, recessed balcony with striped shades and banks of light.
    for j in (-1,1):
        a=X*j
        p=a*16.39
        g.plaque(p,a,Z,[(-.29,-4.73),(5.37,.32),(3.68,1.14),(-2.,1.142)],23.8,silver)
        g.box(p+a*2.6+Z*1.16,a*3.03,Y*12.43,Z*.29,blue)
        g.box(p+a*5.41+Z*1.29,a*.43,Y*12.18,Z*.129,amber_lamp)
        for i in range(-4,5):
            q=p+Y*2.77*i
            g.box(q+a*4.93+Z*2.54,a*.088,Y*1.31,Z*1.1,glass)
            g.beam(q+a*5.08+Z*1.7,q+a*5.08+Z*3.84,.086,silver)
            g.box(q+a*4.99+Z*3.62,a*.139,Y*1.38,Z*.097,silver)
        for i in (-1,1):
            q=a*18.31+Y*10.78*i
            g.tube(q-Z*1.11,q+Z*10.56,.36,brass)
            g.button(q+Z*10.71,X,Y,.381,.96,amber_lamp,10)
            g.cable([q+Z*4.06+a*2.11,q+Z*6.09+a*2.13,q+Z*7.51,q+Z*9.19-a*4.],
                    .323,ivory)
        for k in range(9):
            y=(k-4)*2.76
            g.box(a*17.67+Y*y+Z*7.93,Y*1.314,a*3.93-Z*1.48,a*.09+Z*.22,ivory if k%2 else teal)
    g.finish("SunTerrace",1)

def gardens():
    g=Cast()
    # Hanging gardens stop short of the exit of the landing tube. The bright
    # edge, broad green mass and short colour notes should read in that order.
    g.lathe(O,[(-11.1,1.77),(-8.1,5.83),(-6.31,8.05),(-3.16,12.),(-2.87,14.61),
               (-.29,14.91),(.27,12.58)],porcelain,28)
    for z,r,w,h,m in [(-9.,4.89,.38,.19,cyan_lamp),(-6.,8.77,.541,.27,gunmetal),
                      (-5.1,9.82,.38,.33,amber),(-1.6,14.91,.56,.67,teal),
                      (-.62,14.8,.31,.16,amber_lamp)]:
        g.ring(Z*z,r,w,m,h,32)
    g.disc(Z*.33,Z,12.26,.7,grass,30)
    for j in range(10):
        a,b=rotate2(tau*j/10.)
        q=a*12.01+Z*.82
        g.box(q-Z*4.,a*1.41,b*.861,Z*1.08,silver)
        g.button(q-Z*5.15,X,Y,.92,.16,cyan_lamp,10)
    # The green maples and border share this planter's transforms and
    # bobbing motion. The existing sockets are defined in specimens.gd.
    g.finish("GardenIsland",2,mode=2)

    g=Cast()
    # Striped sail roofs. A short thick centre mast, rim stays, stitched seams.
    g.button(-Z*.24,X,Y,1.36,1.16,gunmetal,12)
    g.tube(O,Z*9.41,.22,gold,9)
    for i in range(12):
        rows=[]
        for j in range(6):
            t=j/5
            z=9.23-2.83*t**.61
            row=[]
            for k in range(5):
                a=az((i+k*.25)*tau/12.)
                row.append(a*(.12+t*7.42)+Z*(z+t*.49*sin(pi*k/4)))
            rows.append(row)
        g.sheet(rows,orange if i%2 else linen)
        g.beam(Z*5.01,rows[-1][0],.089,silver)
    g.button(Z*9.44,X,Y,.63,.46,amber,12)
    g.finish("Sunshade",1)


def nacelle():
    """Both faces are visible on the inversion. Keep the annular duct clear of
    the existing moving rotor, which extends from 1.9 to 11.6 in radius."""
    g=Cast()
    for side in (-1,1):
        a,b=X,Z*side
        shaft=a.cross(b)
        # Rolled metal intake. Cool light sits behind a raised lip. Separate
        # dark channels interrupt the reflection between enamel segments.
        ring=[(1.71,14.61),(2.14,14.877),(3.42,14.877),(4.03,14.736),
              (4.39,14.389),(4.49,14.057),(4.49,13.661),(4.29,13.435),
              (4.28,12.784),(4.127,12.375),(3.91,12.166),(3.54,11.967),
              (3.09,11.917),(1.2,11.917)]
        rows=[[shaft*y+(a*cos(j*tau/97)+b*sin(j*tau/97))*r for j in range(98)]
              for y,r in ring]
        finish=[gunmetal,blue,blue,silver,porcelain,porcelain,cobalt,gunmetal,
                silver,silver,gunmetal,brass,ink]
        g.sheet(rows,lambda i,j:finish[i])
        g.hoop(shaft*4.29,a,b,13.163,.169,.034,cyan_lamp,96)
        for i in range(24):
            t=i*tau/24
            p=a*cos(t)+b*sin(t)
            q=shaft.cross(p)
            base=shaft*4.457+p*14.097
            if i%6==0:
                g.plaque(base,p,q,[(-.63,-1.03),(.22,-1.46),(.61,-1.18),(.61,1.18),(.22,1.46),(-.63,1.03)],.278,blue)
                for k in (-1,0,1):
                    g.box(base+shaft*.176+q*.674*k,p*.271,q*.153+p*.079,shaft*.062,amber_lamp if k==0 else amber)
            else:
                g.arc(shaft*4.49,a,b,13.757,14.258,t-.123,t+.123,.081,ivory if i%3 else amber,5)
                for k in (-1,1):
                    seat=base+q*1.21*k+shaft*.077
                    g.disc(seat,shaft,.151,.093,gunmetal,12)
                    g.disc(seat+shaft*.056,shaft,.101,.063,silver,6)
            # Inspection slots are set back in the inner acoustic liner.
            g.arc(shaft*2.7,a,b,11.81,11.97,t-.046,t+.046,.72,gunmetal,3)
            g.arc(shaft*2.71,a,b,11.796,11.821,t-.021,t+.021,.473,cyan_lamp if i%3==0 else silver,2)
        cone=[(2.62,2.13),(2.916,2.276),(3.166,2.228),(3.397,1.838),
              (3.57,1.437),(3.89,.925),(4.033,.471),(4.052,.216)]
        g.spin(O,a,b,cone,cobalt,48)
        g.hoop(shaft*3.13,a,b,2.236,.051,.056,ivory,48)
        g.hoop(shaft*3.602,a,b,1.406,.083,.061,cyan_lamp,48)
        g.button(shaft*4.044,a,b,.377,.163,amber_lamp)
        for k in range(8):
            t=k*tau/8
            g.arc(shaft*3.44,a,b,1.576,1.841,t-.224,t+.224,.125,silver,5)
    for i in range(12):
        t=i*tau/12
        p=X*cos(t)+Z*sin(t)
        q=Y.cross(p)
        base=p*14.728
        g.box(base,p*.156,Y*2.254,q*.812,gunmetal)
        g.box(base+p*.114,p*.126,Y*1.976,q*.571,amber if i%3==0 else silver)
        g.box(base+p*.269,p*.051,Y*1.331,q*.284,cobalt)
    # Stationary counter-vanes between the propeller and the rear bearing.
    for i in range(13):
        rows=[]
        for j in range(9):
            u=j/8
            t=tau*i/13-.19*u*u
            p=X*cos(t)+Z*sin(t)
            q=Y.cross(p)
            centre=p*(2.+u*9.967)+Y*1.102
            w=.21+.63*u
            rows.append([centre-w*q+Y*.24,centre+w*q-Y*.49,
                         centre+w*q-Y*.37,centre-w*q+Y*.36])
        g.rings(rows,gunmetal)
    g.finish("Nacelle",1,shadow=False,angle=.61)


def portal_intake(level):
    g=Cast()
    for k in (-1,1):
        a=k*X
        q=a*20.17-Y*16.1
        g.plaque(q,a,Z,[(-5.17,5.63),(-3.19,-1.69),(.31,-3.69),(4.13,-1.49),
                    (5.36,9.42),(3.86,15.58),(-3.78,15.51)],1.18,gunmetal)
        g.plaque(q-Y*.714,a,Z,[(-4.66,6.),(-3.14,-1.04),(.19,-2.62),(3.89,-.81),
                    (4.72,8.98),(3.72,14.911),(-3.57,14.91)],.497,blue)
        g.impeller(q-Y*1.03+Z*8.81,X,Z,3.98,1.08,silver,amber,11,level)
        for j in range(4):
            p=q+Z*(.62+1.01*j)
            g.box(p-Y*1.161,a*(2.56+.147*j),v(0.,-.277,.19),v(0.,.179,.168),ink)
            g.box(p-Y*1.14+Z*.38,a*(1.71+.21*j),Y*.112,Z*.1,white_lamp if j==3 else amber)
        for j in (-1,1):
            p=q+a*j*4.51-Y*.23
            g.cable([p+Y*2.7+Z*5.31,p+Z*5.31,p-Y*.8+Z*7.42,p-Y*.76+Z*10.31,
                     p-a*j*.16+Z*12.69,p+Y*2.76+Z*14.64],.271,amber,(16,10,7,5)[level])
        g.plaque(q+Y*1.64,a,Z,[(.0,23.41),(4.,18.64),(12.48,24.14),
                 (16.21,29.88),(10.46,27.56)],1.436,blue)
        g.plaque(q+Y*.88,a,Z,[(.0,22.94),(4.,19.36),(11.87,24.42),
                 (15.74,29.39),(12.71,26.61)],.41,amber)
    g.finish("PortalIntake"+("_Form"+str(level) if level else ""),1)


def model():
    bulkheads.make(0)
    nacelle()
    ferry()
    flyers()
    gantries()
    dock()
    gardens()


def place(s):
    bulkheads.install(s,0)
    terminal=s.key=="vc2"
    for m in s.anchors("Control"):s.attach("Stormwatch",m)
    for m in s.anchors("Vent"):s.attach("Nacelle",m)
    for m in s.anchors("Portico"):s.attach("PortalIntake",m)
    for i,m in enumerate(s.anchors("Skimmer")):
        if i%3==1 or (i%2 and terminal):s.attach("RingHotel",m)
    for i,m in enumerate(s.anchors("Harbour")):
        if i%4!=3:
            s.attach("ArrivalDeck",m,(0.,-13.,3.84))
            if i%2:s.attach("YellowCab",m,(0.,-29.,8.62),1.11,pi*.22)
    for i,m in enumerate(s.anchors("Needle")):
        if i%4!=2:s.attach("SunTerrace",m,(0.,0.,4.73))
    for m in s.anchors("Marina"):
        for j in (-1,1):
            s.attach("Sunshade",m,(j*19.42,-7.,16.22))
            s.attach("Sunshade",m,(j*21.37,7.33,16.22),.71)
    # Clear the sky around the launch cones. Conservatively bound each
    # structure in plan, including projecting decks and the rotating blades.
    occupied=[]
    for group,r in (("Control",44.),("Portico",40.),("Needle",29.),("Terminal",24.),
                    ("Citadel",22.),("Harbour",48.),("Skimmer",30.),("StartArch",27.),
                    ("Arcology",75.),("Astrodome",67.),("Concourse",58.),
                    ("Aerostat",24.),("Dockside",33.),("Heliport",23.),("Marina",37.),
                    ("Vent",16.),("Shuttle",19.)):
        for m in s.anchors(group):
            occupied.append((m[3][[0,2]],r*max(np.linalg.norm(m[0]),np.linalg.norm(m[2]))))
    def open_air(q,radius):
        pos=q[[0,2]]
        return not any(np.dot(c-pos,c-pos)<(r+radius)**2 for c,r in occupied)
    def drift(kind,d,side,r0,r1,h0,h1,spacing,size,lead):
        p,a,w=s.at(d)
        front=unit(np.cross(UP,a[0]))
        if abs(a[0,1])>.86:front=unit(a[2]*np.array([-1.,0.,-1.]))
        right=unit(np.cross(front,UP))
        for _ in range(8):
            q=p+side*right*s.rng.uniform(r0,r1)+UP*s.rng.uniform(h0,h1)
            if s.distance(q)<spacing*size+28. or not open_air(q,spacing*size):continue
            if s.put(kind,q,angle(lead)@heading(front),size,spacing*size):
                occupied.append((q[[0,2]],spacing*size))
                return
    if terminal:
        for i in range(5):
            drift("WindFerry",120.+i*436.,(-1)**i,107.,211.,9.,73.,42.,s.rng.uniform(.87,1.28),1.87-.71*(i%2))
    else:
        for i in range(24):
            drift("GardenIsland",90.+i*112.,(-1)**i,52.,129.,-32.,27.,18.,s.rng.uniform(.74,1.47),float(i))
    for i,d in enumerate(range(32,int(s.length),76)):
        side=1 if (i%4 in (0,1)) else -1
        drift("YellowCab" if i%3==1 else "FireKite",d,side,37.,114.,-17.,24.,10.,
              s.rng.uniform(.83,1.41),s.rng.uniform(-.91,.54)+(pi if side<0 else 0.))
        if i%3:
            drift("SkySurvey",d,-side,123.,294.,-37.,123.,22.,s.rng.uniform(.53,1.51),s.rng.random()*tau)
