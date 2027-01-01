"""The Wildwood mill, four artist-controlled mesh levels for each assembly.

Coordinates are local to the original supports and conveyor stations. One
chart follows the boards and their actual bevels, one wraps bark around a
log, and each cut carries a circular atlas for the end grain.
"""
import numpy as np
from roads import Graph
from mill_sites import racks
from worlds import (Model,X,Y,Z,O,v,steel,white,black,silver,bronze,gold,amber,
                    led,bark,window,orange,teal,timber,random,cos,sin,tau)


class Yard(Model):
    def __init__(self,lod):
        super().__init__()
        self.skin={}
        self.level=lod

    def choose(self,a,b,c,d):
        return (a,b,c,d)[self.level]

    def publish(self,key,smooth=False):
        self.obj(key+("_Form"+str(self.level) if self.level else ""),smooth)

    def wall(self,left,right,sill,index,low=-5.7):
        # The 4K Hinoki strip contains thirteen vertical courses once the
        # chart is turned through 90 degrees. Both sides of the mill show
        # the same board. Seams stay put when the distant mesh is selected.
        along=right-left
        e=along.normalized()
        d=Z.cross(e)
        count=max(5,round(along.length/1.125))
        span=along.length/count
        start=(index*7)%13
        ox=.064*((index*41)%15)
        centre=(left+right)*.5
        detail=self.level
        if detail<2:
            # Backing behind the joints, kept inside the existing walls.
            self.box(centre+Z*((low+sill)*.5),along*.501,d*.315,Z*((sill-low)*.499),black)
        whole=detail>=2
        for i in range(1 if whole else count):
            x0=0. if whole else float(i)
            x1=float(count) if whole else float(i+1)
            gap=0. if whole else .012
            lo,hi=x0*span+gap,x1*span-gap
            t=.429 if whole else .424+.008*sin(3.61*i+2.7*index)
            b=min(.052,span*.182)
            if detail==0:
                profile=[(lo+b,-t),(hi-b,-t),(hi,-t+b),(hi,t-b),
                         (hi-b,t),(lo+b,t),(lo,t-b),(lo,-t+b)]
            else:profile=[(lo,-t),(hi,-t),(hi,t),(lo,t)]
            levels=[]
            for h in (low,sill):
                row=[]
                for x,y in profile:
                    self.skin[len(self.vertices)+len(levels)*len(profile)+len(row)]=(
                        ox+(h+5.7)/(span*13.),(start+x/span)/13.)
                    row.append(left+e*x+d*y+Z*h)
                levels.append(row)
            self.rings(levels,timber)

    def rail(self,p,a,b,z,slot):
        if self.level<3 or b.length>.68:
            self.box(p,a,b,z,slot)
            return
        # The rail ends live inside posts. At long range retain both faces.
        for hand in (-1,1):
            q=p+b*hand
            self.plate([q-a-z,q+a-z,q+a+z,q-a+z],slot)

    def tie(self,a,b,lo,hi,width,j):
        # A horizontal tie has its own single grain running along the beam.
        # It reaches behind the vertical posts at both ends.
        e=b-a
        d=Z.cross(e).normalized()
        mid=(a+b)*.5+Z*((lo+hi)*.5)
        height=hi-lo
        first=len(self.vertices)
        self.rail(mid,e*.502,d*width,Z*height*.5,bark)
        along=e.normalized()
        strip=(j*5+int(lo))%13
        for k in range(first,len(self.vertices)):
            q=self.vertices[k]-mid
            self.skin[k]=(.079*(j%11)+q.dot(along)/(13.*height),
                          (strip+.5+.917*q.z/height)/13.)

    def pier(self,p,sill,axis,broken):
        # Folded metal shoes, two flanges and a pair of rows of fixings.
        for lo,hi in ([(-5.5,14.8),(21.27,sill+1.5)] if broken else [(-5.5,sill+1.5)]):
            q=p+Z*((hi+lo)*.5)
            if self.level<=1:self.rounded(q,.695,.715,(hi-lo)*.5,.082,steel)
            else:self.block(q,(1.39,1.43,hi-lo),steel)
        if self.level<=1:self.rounded(p+Z*5.86,.905,.895,2.38,.116,bronze)
        else:self.block(p+Z*5.86,(1.81,1.79,4.76),bronze)
        for z in [4.07,7.5]:
            self.block(p+Z*z,(1.85,1.83,.27),orange)
        if self.level<2:
            for z in [3.51,8.2]:
                self.block(p+Z*z,(1.91,1.92,.166),black)
        if self.level==0:
            # Use the dominant axis of each square steel shoe, so the nuts
            # never float on curves. Each one passes into the bronze.
            e=X if abs(axis.x)>abs(axis.y) else Y
            side=Z.cross(e)
            mount=e*(.902 if e==X else .893)*(1 if e.dot(axis)>0 else -1)
            for x in (-.58,.58):
                for h in (4.72,6.82):
                    q=p+side*x+Z*h+mount
                    self.disc(q,e,.138,.074,black,8)
                    self.disc(q+mount*.051,e,.094,.1,silver,6)


def local(v3):
    return v(v3[0],-v3[2],v3[1])


CENTER=np.array([-622.,58.,-600.])


def portal(p,q,stations):
    # Test the whole plank interval in the coordinate system of each
    # crossing. Leave room for the bark, raised lip and posts on the bend.
    for centre,_,_,f in stations[:6]:
        d=local(f)
        side=d.cross(Z)
        o=local(centre-CENTER)
        u=p-o
        v=q-o
        if min(u.dot(d),v.dot(d))>28.8 or max(u.dot(d),v.dot(d))<-28.8:continue
        if min(u.dot(side),v.dot(side))>13.62 or max(u.dot(side),v.dot(side))<-13.62:continue
        return True
    return False


def trestles(g,stations):
    # The conveyor at the wall crossing is carried across the road,
    # leaving room up to the top of the bank. The outer two are on legs.
    for j,(_,pivot,factor,f) in enumerate(stations[6:]):
        p=local(pivot-CENTER)
        a=local(np.cross(f,[0.,1.,0.]))
        b=-local(f)
        def fix(u,w,h=-1.03 if j==2 else -1.38):return p+factor*(a*u+b*w+Z*h)
        def foot(q):
            g.block(q-Z*96.,(2.17,2.25,192.46),steel)
            g.block(q-Z*1.14,(2.57,2.58,2.49),bronze)
            g.block(q-Z*2.08,(2.61,2.62,.26),orange)
        def flange(l,r):
            e=r-l
            perp=Z.cross(e).normalized()
            mid=(r+l)*.5
            g.box(mid,e*.508,perp*.461,Z*.779,steel)
            for k in (-1,1):
                g.box(mid+Z*(.669*k),e*.507,perp*.818,Z*.137,bronze)
        flange(fix(-14.,0.),fix(14.,0.))
        if j==2:
            for x in (-14.,14.):
                flange(fix(x,-17.),fix(x,21.))
                for z in (-17.,21.):
                    foot(fix(x,z))
                    g.beam(fix(x,z)-Z*6.,fix(x,z*.728),.52,steel)
        else:
            for x in ((0.,14.) if j==0 else (-14.,14.)):
                foot(fix(x,0.))
                to=x-(4.8 if x>=0. else -4.8)
                g.beam(fix(x,0.)-Z*4.4,fix(to,0.),.47,steel)


def hall(turn,wall,level,stations):
    g=Yard(level)
    cage=Model()
    def point(e,s,x=0.,h=0.):
        i=int(np.clip(np.searchsorted(e.metric,s),1,e.count-1))
        t=np.clip((s-e.metric[i-1])/(e.metric[i]-e.metric[i-1]),0.,1.)
        p=e.xyz[i-1]*(1.-t)+e.xyz[i]*t
        d=e.right[i-1]*(1.-t)+e.right[i]*t
        a=v(d[0],-d[2],0).normalized()
        return v(p[0]+622.,-p[2]-600.,p[1]-58.)+a*x+Z*h
    def board(a,b,lo,hi,width,mat,shift=0.):
        x=(b-a);x.z=0
        y=x.normalized().cross(Z)
        g.rail((a+b)*.5+y*shift+Z*((lo+hi)*.5),x*.502,y*width,Z*((hi-lo)*.5),mat)
    for e,side,a,b,dist in [(turn,-1,88,643,17.1),(turn,1,71,576,16.9),(wall,-1,0,226,24.3)]:
        n=int((b-a)/9.6)
        for j,s in enumerate(np.linspace(a,b,n+1)):
            p=point(e,s,dist*side);p.z=0.
            sill=23. if e==turn else 33.
            if j:
                if portal(old,p,stations):
                    g.wall(old,p,14.82,j)
                    g.wall(old,p,sill,j,21.27)
                    board(old,p,14.28,14.94,.701,steel)
                    board(old,p,21.14,21.62,.641,steel)
                else:g.wall(old,p,sill,j)
                board(old,p,-6.,-1.,.51,black)
                board(old,p,-1.13,.53,.52,steel)
                for z in [3.7,11.8,sill-.87]:
                    g.tie(old,p,z,z+1.09,.522,j)
                board(old,p,sill-.46,sill,.73,teal)
                if j%4==0:
                    board(old,p,4.2,4.32,.56,amber)
                if j%6==1:
                    board(old,p,6.2,7.52,.47,window)
                if j%6==2:board(old,p,6.2,7.52,.47,window)
            inward=(point(e,s)-p)
            g.pier(p,sill,inward,portal(p,p,stations))
            if j%3==0:
                g.block(p-Z*78.,(2.07,2.38,148.),steel)
                g.block(p-Z*6.45,(3.81,4.36,2.07),bronze)
                g.block(p-Z*7.37,(4.,4.47,.24),orange)
            old=p
    # Grouped openings in the overhead decking let shafts of sunlight in.
    for j,s in enumerate(np.linspace(97.,561.,20)):
        l,r=[point(turn,s,x) for x in (-17.1,16.9)]
        l.z=r.z=0.
        for p in (l,r):
            g.block(p-Z*74.,(2.4,2.4,171.),steel)
            g.block(p+Z*12.69,(2.21,2.34,2.74),teal)
            if j%4!=0:
                if portal(p,p,stations):g.block(p+Z*21.62,(1.18,1.18,.88),steel)
                else:g.block(p+Z*17.82,(1.18,1.18,8.35),steel)
            g.block(p+Z*14.1,(2.4,2.6,.33),orange)
            g.block(p+Z*12.5,(2.52,2.48,.67),amber)
        for z,sz,mat in [(12.97,.46,steel),(13.84,.22,bronze),(16.14,.36,steel),(21.64,.43,steel)]:
            if j%4==0 and z>14.:continue
            if z==16.14 and portal(l,r,stations):continue
            g.beam(l+Z*z,r+Z*z,sz,mat,Z,sz*.69)
        for t in (.23,.77):
            p=l.lerp(r,t)+Z*12.5
            g.box(p,(r-l)*.049,Z*.214,(r-l).cross(Z)*.023,black)
            g.box(p-Z*.234,(r-l)*.042,Z*.089,(r-l).cross(Z)*.019,led)
        # A lower maintenance platform joins the abutments under the track.
        if j>0:
            g.plate([ol-Z*5.,orr-Z*5.,r-Z*5.,l-Z*5.],black)
            g.beam(ol-Z*6.,r-Z*6.,1.16,steel)
            g.beam(orr-Z*6.,l-Z*6.,1.16,steel)
            g.beam(l-Z*6.,r-Z*6.,.84,bronze)
        if level==0 and j>0 and j not in (2,7,9,13,16):
            cage.plate([ol+Z*13.4,orr+Z*13.4,r+Z*13.4,l+Z*13.4],black)
        ol,orr=l,r
    # Load-bearing girder follows the long run below the outer wall.
    for j,s in enumerate(np.linspace(581.,turn.length,13)):
        l,r=[point(turn,s,x) for x in (-17.1,36.)]
        l.z=r.z=-3.52
        if j:
            g.beam(ol,l,1.83,steel)
            g.beam(orr,r,1.83,steel)
            g.beam(ol,r,.89,silver)
        g.beam(l,r,1.2,steel)
        ol,orr=l,r
    trestles(g,stations)
    g.publish("Sawmill")
    cage.obj("MeshCeiling")

def lumber(level):
    g=Yard(level)
    rr=random.Random(277534)
    # Use the same length, radius, stagger and envelope as the original stack.
    # All four undersides bear on the upper edge of the conveyor rolls.
    n=g.choose(72,48,24,12)
    for j in range(4):
        offset=rr.uniform(-1.7,1.7)
        h=rr.uniform(23.,26.)
        radius=rr.uniform(2.49,2.88)
        p=v(j*5.76-8.64,offset,radius-2.578)
        contour=[rr.uniform(.94,1.02) for _ in range(24)]
        original=[]
        for i in range(n):
            pos=i*24./n
            a=int(pos)
            r=contour[a]+(contour[(a+1)%24]-contour[a])*(pos-a)
            angle=tau*i/n
            support=max(0.,sin(angle))**8
            original.append((X*cos(angle)-Z*sin(angle))*(r*(1.-support)+support))
        cuts=g.choose(17,10,6,3)
        profile=[(-h,.963),(-h+.126,.994)]
        for k in range(cuts+1):
            d=(2.*k/cuts-1.)*(h-.43)
            scale=1.-.037*(max(.0,d)/h)**1.68+.021*(max(.0,-d)/h)**2
            profile.append((d,scale))
        profile.extend([(h-.173,.958),(h,.923)])
        rows=[]
        for d,r in profile:
            row=[]
            for i,u in enumerate(original):
                angle=tau*i/n
                growth=.011*cos(13.*angle+.17*d+.317*j)+.006*sin(21.*angle-.11*d)
                growth*=1.-max(0.,sin(angle))**6
                row.append(p+u*(radius*(r+growth))+Y*d)
                g.skin[len(g.vertices)+len(rows)*n+i]=(3.*i/n,d*.151+.31*j,3.)
            rows.append(row)
        g.rings(rows,bark,caps=False)
        # One continuous bevel into a shallow inset cut. Sharing positions
        # but not normals here keeps the rim sharp and the trunk smooth.
        for side in (-1,1):
            ring=rows[0 if side==-1 else -1]
            middle=p+Y*(side*h)
            if side<0:ring=ring[::-1]
            first=len(g.vertices)
            g.rings([ring,[middle+(q-middle)*.943+Y*(.061*side) for q in ring],
                     [middle+(q-middle)*.902+Y*(.043*side) for q in ring]],timber,caps=False)
            g.face(list(range(first+2*n,first+3*n)),timber)
            phase=1.84*j+.47+side*2.39
            a=X*cos(phase)+Z*sin(phase)
            b=Y.cross(a)
            for k in range(first,len(g.vertices)):
                d=(g.vertices[k]-middle)/radius
                g.skin[k]=(.481+.377*d.dot(a),.512+.376*d.dot(b)*side)
    g.publish("Lumber",[bark])


def rollers(level):
    g=Yard(level)
    teeth=g.choose(32,18,12,8)
    spindle=g.choose(20,14,9,6)
    for hand in (-1.,1.):
        p=X*(hand*14.)
        g.block(p-Z*.89,(1.9,8.,1.88),black)
        g.block(p+Z*.38,(2.2,7.,.69),orange)
        g.block(p+Z*1.72,(1.49,6.2,2.14),steel)
        for y in range(-2,3):
            c=p+Y*y*1.19+Z*1.5
            g.disc(c,X,.559,2.14,silver,teeth)
            if level<3:
                g.disc(c,X,.39,2.24,black,spindle)
                if level==0:g.disc(c,X,.237,2.42,bronze,6)
    # Five transverse rolls on the same axis as the side bearings.
    for y in range(-2,3):
        q=Y*y*1.19+Z*1.5
        g.disc(q,X,.481,27.28,silver,teeth)
        for hand in (-1.,1.):
            g.disc(q+X*(12.42*hand),X,.581,.536,black,teeth)
            if level<2:g.disc(q+X*(12.17*hand),X,.603,.119,orange,spindle)
    # Join the shoes to the conveyor's underside.
    for d in (-2.72,2.72):
        g.block(v(0.,d,-.792),(28.,.48,1.03),steel)
        if level<2:
            g.block(v(0.,d,-1.288),(27.97,.70,.16),bronze)
            g.block(v(0.,d,-.32),(27.97,.70,.16),bronze)
    g.publish("LogRollers",[silver])


def cutter(level):
    g=Yard(level)
    rim=g.choose(156,96,64,44)
    cast=g.choose(92,56,36,22)
    lugs=g.choose(36,18,12,8)
    g.spin(O,X,Z,[(-.255,11.67),(-.193,11.86),(.193,11.86),(.255,11.67)],silver,rim)
    for k in (-1.,1.):
        g.hoop(O+Y*k*.26,X,Z,10.36,.129,.056,steel,rim)
        g.hoop(O+Y*k*.26,X,Z,7.37,.17,.061,bronze,cast)
        g.hoop(O+Y*k*.26,X,Z,6.69,.105,.054,orange,cast)
        if level<=1:
            g.hoop(O+Y*k*.27,X,Z,4.92,.109,.037,black,cast)
            g.hoop(O+Y*k*.264,X,Z,11.02,.04,.027,white,rim)
            g.hoop(O+Y*k*.583,X,Z,3.83,.069,.077,bronze,cast)
        if level==0:
            g.hoop(O+Y*k*1.22,X,Z,2.52,.118,.089,white,cast)
    g.disc(O,Y,3.98,1.14,steel,cast)
    g.disc(O,Y,2.77,2.41,orange,cast)
    g.disc(O,Y,2.23,2.86,black,cast)
    g.disc(O,Y,1.56,3.23,silver,8)
    for i in range(32):
        a=i*tau/32
        u=X*cos(a)+Z*sin(a)
        b=Y.cross(u)
        # Keep the same swept radius and pitch on every moving blade.
        row=[u*11.3-b*1.1,u*11.3+b*.77,u*13.73+b*1.69]
        g.rings([[p+Y*h for p in row] for h in [-.19,.19]],white)
        if level<=1:
            g.rings([[p+Y*h for p in (row[0].lerp(row[2],.54),row[1].lerp(row[2],.52),row[2])]
                     for h in [-.202,.202]],gold)
        if i%2==0:
            g.box(u*8.83,b*.27,u*.91,Y*.31,steel)
            g.disc(u*5.61,Y,.48,.72,black,lugs)
            g.disc(u*5.61,Y,.21,.76,amber,lugs)
            if level<3:g.disc(u*3.47,Y,.229,1.46,white,6)
            if level==0:
                g.disc(u*3.47,Y,.111,1.49,black,6)
                g.disc(u*9.39,Y,.094,.678,bronze,8)
                g.disc(u*8.28,Y,.094,.678,bronze,8)
    g.publish("Ripsaw")
    g=Yard(level)
    g.disc(Y*7.4,Y,1.88,12.41,silver,cast)
    g.disc(Y*17.,Y,5.61,18.,steel,cast)
    for j in range(6):
        g.disc(Y*(j*2.+10.),Y,6.21,.32,bronze if j%2==1 else black,cast)
    g.disc(Y*24.1,Y,6.,1.13,orange,cast)
    g.disc(Y*25.,Y,5.93,.36,amber,cast)
    g.block(v(0,20.,-8.),(8.,11.1,10.1),steel)
    g.block(v(0,20.,-12.),(13.,13.,1.8),orange)
    g.block(v(0,20.,-74.),(10.,10.,124.),black)
    for hand in (-1,1):
        g.block(v(0,20.+hand*4.4,-26.),(12.,2.,25.),steel)
        g.block(v(0,20.+hand*5.47,-27.),(11.,.4,1.9),amber)
        g.disc(v(hand*5.36,20.,-26.),Z,1.13,24.,silver,lugs)
    if level<3:
        g.disc(Y*8.33,Y,4.91,1.39,black,cast)
        g.disc(Y*7.61,Y,4.15,.42,bronze,cast)
        g.disc(Y*7.42,Y,3.17,.73,orange,cast)
        for i in range(14):
            a=tau*i/14.
            u=X*cos(a)+Z*sin(a)
            g.disc(u*4.51+Y*7.63,Y,.25,.38,silver,lugs)
            if level<=1:g.disc(u*4.51+Y*7.46,Y,.139,.23,black,6)
    if level<=1:
        for i in range(24):
            a=tau*i/24.
            u=X*cos(a)+Z*sin(a)
            g.box(Y*22.+u*5.68,Y*1.49,u*.39,Y.cross(u)*.143,steel)
    g.publish("SawMotor")


def timber_yard():
    links=Graph('vj1').links
    turn,wall=links[15:17]
    stations=list(racks(links))
    for level in range(4):
        hall(turn,wall,level,stations)
        lumber(level)
        rollers(level)
        cutter(level)
