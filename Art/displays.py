"""Purpose-drawn extended capitals, generated as vector outlines.
Draw station signs via Python, call boards() from the Blender scenery kit.
"""
from pathlib import Path
BASE=Path(__file__).resolve().parent
DEST=BASE.parent/'Game/assets/data'
LETTERS={
 'J':(55,'M0 33H17V42L20 45H34L37 42V0H55V50L44 61H11L0 50Z'),
 'W':(84,'M0 0H19L21 43H31L34 11H50L53 43H63L65 0H84L78 61H46L42 34L38 61H6Z'),
 'O':(59,'M12 0H47L59 12V49L47 61H12L0 49V12ZM20 16L17 19V42L20 45H39L42 42V19L39 16Z'),
 'R':(61,'M0 0H46L57 11V31L46 42H44L61 61H38L22 42H18V61H0ZM18 15V28H37L40 25V18L37 15Z'),
 'L':(50,'M0 0H18V45H50V61H0Z'),
 'D':(60,'M0 0H45L60 15V46L45 61H0ZM18 16V45H36L42 39V22L36 16Z'),
 'A':(70,'M0 61L20 0H50L70 61H51L48 51H22L19 61ZM27 36H43L37 15H33Z'),
 'C':(58,'M12 0H58V16H22L18 20V41L22 45H58V61H12L0 49V12Z'),
 'E':(55,'M0 0H54V15H18V23H49V37H18V46H55V61H0Z'),
 'N':(61,'M0 0H20L44 34V0H61V61H41L17 27V61H0Z'),
 'I':(18,'M0 0H18V61H0Z'),
 'T':(60,'M0 0H60V16H39V61H21V16H0Z'),
 'X':(69,'M0 0H23L35 17L46 0H69L47 30L69 61H46L34 44L23 61H0L22 30Z'),
 'B':(59,'M0 0H44L56 10V25L50 30L59 37V51L48 61H0ZM18 14V24H39V14ZM18 36V47H41V36Z'),
 'F':(52,'M0 0H52V15H18V25H47V40H18V61H0Z'),
 'G':(62,'M12 0H58V15H23L18 20V42L22 46H44V38H32V25H61V61H12L0 49V12Z'),
 'H':(62,'M0 0H19V23H43V0H62V61H43V38H19V61H0Z'),
 'K':(66,'M0 0H18V23H23L42 0H65L41 28L66 61H43L24 37H18V61H0Z'),
 'M':(76,'M0 61V0H22L38 32L54 0H76V61H58V28L44 55H32L18 28V61Z'),
 'P':(57,'M0 0H46L57 11V33L47 43H18V61H0ZM18 15V28H36L40 25V18L37 15Z'),
 'S':(57,'M11 0H56V15H19V23H46L57 34V51L47 61H1V46H39V37H12L0 27V11Z'),
 'U':(62,'M0 0H18V42L22 46H40L44 42V0H62V50L51 61H11L0 50Z'),
 'V':(68,'M0 0H20L34 44L48 0H68L47 61H21Z'),
 'Z':(60,'M0 0H60V15L27 46H60V61H0V46L33 15H0Z'),
 ' ':(12,'')}
def line(word):
    x=0
    paths=[]
    for character in word:
        width,outline=LETTERS[character]
        if outline:
            paths.append(f'<path transform="translate({x} 0)" d="{outline}"/>')
        x+=4+width
    return x-4,''.join(paths)

def panel(name):
    w,text=line(name)
    wide=name=='WORLD RACE'
    filename='tour' if wide else 'nitro'
    hot,cold,lit=('ff220c','bd0516','ff9559') if wide else ('00c9ff','1850ef','97faff')
    speed=1. if wide else 1.16
    out=f'''<svg xmlns="http://www.w3.org/2000/svg" width="2048" height="416" viewBox="0 0 640 130">
<defs>
 <linearGradient id="t" x1="0%" y1="0%" x2="0%" y2="100%"><stop stop-color="#{lit}"/><stop offset="0.5" stop-color="#{hot}"/><stop offset=".52" stop-color="#{cold}"/><stop offset="1" stop-color="#{hot}"/></linearGradient>
</defs>
<path fill="#061122" d="M0 0H640V130H0Z"/>'''
    for n in range(-1,34):
        out+=f'<path fill="#0c1a32" d="M{20*n} 0h8l-50 130h-8Z"/>'
    for k in (0,1):
        out+=f'<g transform="translate({640*k} {130*k}) rotate({180*k})"><path fill="#{hot}" d="M0 7H448L426 13H0ZM451 13L461 7H604L545 10Z"/><path fill="#b9ddff" d="M0 100L11 66H20L9 100Z"/></g>'
    out+=f'<g transform="matrix({speed} 0 -.22 1.185 {328-w*speed*.5} 28)" fill="url(#t)" stroke="#{hot}" stroke-width="1" fill-rule="evenodd">{text}</g>'
    if not wide:
        for i in range(3):
            a=29+i*24
            out+=f'<path d="M{a} 36h16l14 29-25 29h-16l25-29ZM{a+484} 36h16l14 29-25 29h-16l25-29Z" fill="#9afffc"/>'
    out+='</svg>'
    (DEST/(filename+'.svg')).write_text(out,encoding='utf-8')

def boards():
    from worlds import Model,v,X,Y,Z,steel,black,orange,cyan,silver,holo,amber,led,carbon
    for side in (-1,1):
        g=Model()
        for s in (-1,1):
            g.block((side*.21,s*.67,.02),(1.24,1.18,1.23),steel)
            g.block((side*.21,s*.67,.45),(1.27,1.19,.21),orange)
            g.beam(v(side*.15,s*.68,.48),v(side*3.1,s*.31,2.4),.15,silver,Y,.22)
        p=X*(side*7.61)+Z*6.86
        g.beam(v(side*.61,.41,.42),v(side*7.62,.31,4.92),.27,steel,Y,.41)
        g.beam(v(side*.61,-.01,.42),v(side*6.8,-.01,4.43),.084,orange)
        g.beam(v(.28*side,.19,.4),v(.65*side,.27,4.18),.18,steel)
        g.beam(v(.52*side,.27,4.18),v(6.11*side,.18,4.18),.19,silver)
        g.beam(v(2.46*side,.21,1.47),v(4.01*side,.31,4.18),.12,steel)
        g.rounded(p,7.36,.34,1.86,.24,steel)
        g.rounded(p-Y*.29,7.22,.13,1.65,.06,carbon)
        g.block(p-Y*.426,(14.14,.033,2.91),holo)
        for k in (-1,1):
            g.block(p+Z*(1.68*k)-Y*.33,(11.17,.23,.053),cyan)
            g.block(p+X*(7.21*k),( .21,.91,2.97),silver)
            g.block(p+X*(7.21*k)-Y*.465,(.146,.035,1.96),amber)
            g.block(p+X*(5.2*k)+Y*.42-Z*.52,(.24,.39,3.8),steel)
            for i in range(3):
                g.disc(p+X*(7.22*k)-Y*.46+Z*(1.13+.14*i),Y,.046,.069,led,8)
        for j in range(14):
            g.block(p+X*(j-6.5)+Y*.39,(.081,.11,3.26),black)
        g.obj('BillLeft' if side<0 else 'BillRight')
if __name__=='__main__':
    panel('WORLD RACE')
    panel('NITROX')
