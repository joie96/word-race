"""Nightform, pigment and midrib artwork for fern, palm, bough and spruce."""
import math,random
from pathlib import Path
OUT=Path(__file__).resolve().parents[1]/'Game/assets/data'
rng=random.Random(33)
r=rng.uniform
def xy(v):return f'{v.real:.2f} {v.imag:.2f}'
def trace(path,colour,stroke=.0):
    style=f'fill="none" stroke="{colour}" stroke-linecap="round" stroke-width="{stroke:.2f}"' if stroke else f'fill="{colour}"'
    ink.append(f'<path d="{path}" {style}/>')
def stem(p,q,b,size,base='#543920'):
    d=f'M{xy(p)} Q{xy(b)} {xy(q)}'
    trace(d,base,size)
    trace(d,'#93702a',size*.37)
def leaf(p,dir,width,colors,kink=.0,detail=True):
    end=p+dir
    mid=p+dir*.53
    u=dir/abs(dir)*1j*width
    col,shade,center=colors
    vein=mid+u*kink
    trace(f'M{xy(p)} Q{xy(vein+u)} {xy(end)} Q{xy(vein-u)} {xy(p)} Z',col)
    trace(f'M{xy(p)} Q{xy(vein)} {xy(end)} Q{xy(vein-u)} {xy(p)} Z',shade)
    if detail:
        # Both pigments follow the same quadratic contour. A narrow
        # highlight turns along the midrib and branches inside that edge,
        # so the veins do not add floating pixels around the silhouette.
        def rib(t,k=0.):
            return p+dir*(t+.06*t*(1-t))+u*(2*t*(1-t))*(kink+k)
        trace(f'M{xy(p)} Q{xy(vein)} {xy(end)}',center,max(.55,width*.035))
        if width>14.:
            count=min(11,int(abs(dir)/26)+2)
            for j in range(count):
                t=.098+.635*j/(count-1)
                for side in (-1,1):
                    a=t+side*.014
                    b=a+.166-.067*t
                    point=rib(a)
                    bow=rib(a+.017,side*.44)
                    tip=rib(b,side*(.78+.115*math.sin(13.*a+side)))
                    trace(f'M{xy(point)} Q{xy(bow)} {xy(tip)}',center if side==1 else col,
                          min(.91,max(.32,width*.0102))*(1.16-.48*t))
            if width>28.:
                # A slim sunny lip on one side, tapering into the point.
                edge=[rib(i/11.,.948) for i in range(2,11)]
                trace('M'+' L'.join(xy(q) for q in edge),center,.72)
def canvas():
    global ink
    ink=['<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">']
def write(name):
    (OUT/(name+'.svg')).write_text(''.join(ink)+'</svg>',encoding='utf-8')
def rot(a):return complex(math.cos(a),math.sin(a))
hues=[('#84a542','#507d3e','#c6d272'),('#729539','#4b7335','#aebf70'),
      ('#5e8540','#265533','#9db65e'),('#538748','#326536','#c1cc6e'),
      ('#a1b74a','#638442','#e0da80'),('#6b9726','#48842a','#cdea64')]
canvas()
root=512+1030j
stem(root,517+94j,450+726j,13.)
for idx in range(13):
    side=(-1)**idx
    t=idx/13.
    start=complex(512-24*math.sin(math.pi*t),936-746*t)
    length=r(233,335)*(1.-.56*t*t)
    direction=rot(-.62-t*.22)*length
    if side<0:direction=-direction.conjugate()
    stem(start,start+direction,start+direction*.46+46j,7.3)
    for count in range(5):
        h=.21+count*.18
        p=start+direction*h+85j*h*(1-h)
        branch=direction/length*rot((.40 if count%2==0 else -.42)*side)*r(78,168)
        stem(p,p+branch,p+branch*.65+16j,2.9)
        for j in range(6):
            pos=p+branch*(.16+.14*j)
            axis=branch/abs(branch)*rot(((1.-.11*j)*(-1)**j+r(-.42,.37))*side)
            size=r(38.,79.)
            if abs((pos+axis*size).real-512.)>480. or (pos+axis*size).imag<36:continue
            leaf(pos,axis*size,size*r(.37,.68),rng.choice(hues),r(-.31,.31))
for j in range(23):
    pos=complex(r(470.,540.),r(109.,320.))
    leaf(pos,rot(r(-2.87,-.25))*r(51.,87.),r(26.,49.),rng.choice(hues))
write('canopy')
canvas()
stem(root,512+39j,491+376j,20.)
for side in (-1,1):
    for j in range(26):
        t=(j+r(0,.27))/26
        base=complex(507-9.*math.sin(math.pi*t),942.-789.*t)
        span=415.*(1-t*t)**.62*(.66+.36*math.sin(math.pi*t))*r(.91,1.10)
        blade=complex(span*side,-r(88.,217.)*(1-.5*t))
        leaf(base,blade,span*.116+3,rng.choice(hues[:4]),side*r(.49,1.12))
leaf(512+219j,-204j,49.,hues[2])
write('palm')
canvas()
# A spruce limb seen from above. Work in a restrained gamut for the
# needles and a second value range for the lumpy snow. The shader splits
# these pigments so the lower faces and the low boughs can stay in shade.
stem(root,512+60j,526+401j,16.,'#2b322e')
needles=[('#407452','#23433e','#568153'),('#356456','#203a37','#388351'),('#5c8b70','#336356','#719e79')]
spray=[]
for side in [-1,1]:
    for j in range(17):
        t=j/17
        p=complex(512,969.-812.*t)
        d=complex(side*r(291,435)*(1.-.61*t),-r(102.,222.)*(1-.59*t))
        stem(p,p+d,p+d*.52+31j,7.,'#1d3634')
        spray.append((p,d))
        for q in range(29):
            h=q/28
            point=p+d*h+46j*h*(1-h)
            for s in (-1,1):
                n=d/abs(d)*rot(s*r(.26,1.22))*r(35.,67.)*(1.-.25*t)
                leaf(point,n,r(6.,15.),rng.choice(needles),r(-.23,.23),False)
for j in range(22):leaf(512+(78.+j*8.)*1j,rot(r(-2.59,-.34))*r(42.,71.),r(8,19),rng.choice(needles))
snow=random.Random(63289)
def snowcap(a,b,radius):
    u=b/abs(b)*1j*radius
    path=f'M{xy(a)} Q{xy(a+u*1.28+b*.32)} {xy(a+b)} Q{xy(a-u*1.1+b*.72)} {xy(a)} Z'
    trace(path,'#8eafb9')
    trace(f'M{xy(a+b*.022)} Q{xy(a+u*1.19+b*.37)} {xy(a+b)} Q{xy(a-u*.44+b*.78)} {xy(a+b*.022)} Z','#cfdee6')
for p,d in spray:
    end=snow.uniform(.33,.90)
    for k in range(11):
        t=end*k/11
        if snow.random()<.14:continue
        point=p+d*t+46j*t*(1.-t)
        a=d/abs(d)
        snowcap(point-a*18.,a*72.,snow.uniform(22.,44.)*(1.-.28*t))
        if snow.random()<.56:
            snowcap(point-a*3.,a*rot(snow.uniform(-.76,.94))*snow.uniform(32.,81.),snow.uniform(13.,29.))
for j in range(61):
    snowcap(512+1j*(1009-j*14.8),rot(snow.uniform(-1.91,-1.23))*snow.uniform(38.,80.),snow.uniform(31.,89.))
write('needles')
canvas()
p=512+1021j
for side in (-1,1):
    for j in range(19):
        t=(j+.26)/19
        axis=rot(-math.pi*.5+side*(1.34-t*.61))
        length=(421.-267.*t**3)*(.72+.42*math.sin(t*math.pi))
        blade=axis*length
        leaf(p-834j*t,blade,53.+24.*math.sin(t*math.pi),rng.choice(hues[:5]),side*r(-.64,.35))
leaf(512+276j,-259j,97.,hues[2])
stem(p,512+36j,511+469j,11.,'#b5cb52')
write('fern')
