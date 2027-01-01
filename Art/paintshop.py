"""Purpose-drawn top transfers (one vector wrap per die-cast body).
100 drawing units = 1 m. Origin on the centreline. The nose points up the
page. Do not pack the prints for different cars into a sampled atlas.
"""
from pathlib import Path
from math import sin,cos,pi
from fleet import ASSETS,CARS,TEAMS
from tampos import DIGITS
from displays import line

FOLDER=ASSETS/'data'/'paint'
INK='#090d19'
PAPER='#fff9de'
FROST='#ecfbff'
SUN='#ffc214'
GOLD='#ec9d13'
RED='#db1c07'
ICE='#38d5f4'
COBALT='#084bb6'
VIOLET='#311467'

def path(d,c,edge='',w=.85):
    rim=f' stroke="{edge}" stroke-width="{w}" stroke-linejoin="round"' if edge else ''
    return f'<path fill="{c}" d="{d}"{rim}/>'

def move(x,y,art,s=1,t=None,angle=0):
    return f'<g transform="translate({x} {y}) rotate({angle}) scale({s} {s if t is None else t})">{art}</g>'

def pair(art):return art+move(0,0,art,-1,1)

def text(word,width,height,c,skew=0):
    w,a=line(word)
    return f'<g transform="skewX({skew}) translate({-width/2} {-height/2}) scale({width/w} {height/61})" fill="{c}" fill-rule="evenodd">{a}</g>'

def circle(r,c,stroke='none',w=1):
    return f'<circle cx="0" cy="0" r="{r}" fill="{c}" stroke="{stroke}" stroke-width="{w}"/>'

def number(n,x,z,h,color=PAPER,outline=INK,skew=-8):
    size=h/60
    total=48*len(str(n))-6
    inner=''.join(move(i*48,0,path(DIGITS[int(t)],color,outline,2.7)) for i,t in enumerate(str(n)))
    return move(x,z,f'<g transform="skewX({skew}) translate({-total/2} -30)" fill-rule="evenodd">{inner}</g>',size)

def gradient(label,colors,horiz=False):
    a,b=('100%','0%') if horiz else ('0%','100%')
    stops=''.join(f'<stop offset="{j/(len(colors)-1):.3f}" stop-color="{color}"/>' for j,color in enumerate(colors))
    return f'<linearGradient id="{label}" x1="0%" y1="0%" x2="{a}" y2="{b}">{stops}</linearGradient>'

DEFS='<defs>'+gradient('g',[PAPER,SUN,GOLD,'#fff6a2','#f7980c'])+gradient('o',[RED,'#fc5800',SUN,PAPER])+gradient('h',[FROST,'#a9c5d2',FROST,'#6579a1','#c8fcff'])+gradient('wave',[COBALT,'#17bbed',ICE,FROST])+gradient('heat',[SUN,'#f34c0d','#a60f04',INK,INK])+gradient('verdant',[INK,'#023819','#28bd46','#bcfb20'])+gradient('purple',[INK,'#142655','#4747eb','#16c4fa',FROST])+'</defs>'
SHIELD=(ASSETS/'data'/'highway.svg').read_text(encoding='utf8').split('>',1)[1].split('</svg>')[0]

def shield(z,diam=55,angle=0):
    return move(0,z,move(-64,-64,SHIELD),diam/128,angle=angle)

def flames():
    # Three nested ribbons, a long hooked tip and a small returning flame.
    return (path('M2 -78C43 -50 24 -34 57 -13Q49 -31 53 -49Q79 -36 84 1T111 52Q86 53 81 39Q79 55 95 78C63 71 52 49 47 20Q44 -4 23 -6Q49 22 38 43Q30 25 16 24Q4 19 2 -12Z',INK,GOLD,1.3)+
        path('M7 -63Q32 -49 35 -28Q42 -8 63 -6Q53 -28 56 -39Q70 -26 76 -3Q79 27 97 43Q81 37 76 25Q71 46 85 67Q59 52 57 26C55 4 41 -15 13 -14Q32 5 35 24Q23 15 8 19Z','url(#heat)')+
        path('M17 -46Q36 -18 36 -21C41 -9 63 13 68 3L61 -23C82 -2 65 21 84 33Q66 30 67 15Q57 28 76 51Q65 44 61 24Q57 -6 15 -22Z','url(#o)')+
        path('M11 1Q20 -1 28 14L19 9L18 18L11 12Z',SUN)+
        path('M84 -15Q98 -10 102 23Q87 13 84 -15Z',RED,INK,1)+
        path('M92 -1L100 17L93 12Z',SUN))

def bones():
    a=path('M-3 -38C32 -47 51 -24 42 1L29 14L30 26L16 32L12 41H-13L-16 32L-30 26L-29 14L-42 1Q-52 -31 -3 -38Z','url(#h)',INK,3)
    a+=pair(path('M6 -8L32 -21Q38 3 19 9L9 5Z',INK)+path('M13 -6L31 -15L21 -4Z',RED)+
            path('M26 13L33 6L23 22L17 23ZM6 40H10V26H6Z',INK))
    return a+path('M0 5L8 21L0 17L-8 21ZM0 25V41','none',INK,2)

def radiation():
    petal=path('M-11 -7C-33 -36 -1 -48 14 -33Q0 -38 -3 -23Q-6 -15 5 -11C11 -26 16 -31 29 -31Q7 -15 9 -3L3 3Z',INK,GOLD,1.5)
    return circle(39,INK,FROST,2)+circle(27,'none',GOLD,6)+''.join(move(0,0,petal,angle=i*120) for i in range(3))+circle(7,GOLD,INK,2)

def breaker():
    return (path('M3 42Q21 -2 62 -8Q103 -10 104 -67Q129 6 80 38Q104 28 106 18Q101 54 62 56Q34 51 3 42Z','#043988',FROST,2)+
        path('M13 40Q26 8 64 -3Q99 -10 106 -36Q107 -11 85 7Q94 4 96 1Q70 43 40 36Q59 44 77 41Q51 56 13 40Z','url(#wave)')+
        path('M7 26Q25 -4 34 -5Q15 16 37 7L22 19Q28 19 29 18Q17 33 7 26ZM42 0Q49 -19 78 -21L66 -13Q92 -29 92 -52Q103 -27 71 -16Z',FROST)+
        path('M27 29Q44 19 42 13Q72 14 84 5Q63 30 27 29Z','#d4f7ff')+
        path('M12 51Q74 71 96 43Q88 72 41 63Z',SUN,INK,.9))

def spike():
    return (path('M4 45L53 -65L56 -46L88 -87L74 -35L105 -50L86 -20L113 -16L86 -3L100 3L79 32L83 11L57 23L61 10Z',INK,FROST,2)+
        path('M17 29L46 -22L38 -18L50 -47L52 -20L80 -70L67 -23L86 -31L74 -12L97 -15L69 1L70 -2Z','url(#purple)')+
        path('M61 15L88 2L83 10L63 21ZM71 20L78 15L74 28Z',ICE)+
        path('M74 -40L86 -70L86 -59ZM86 -24L98 -42L92 -38L81 -18ZM90 30L101 12L96 14Z',FROST))

def teeth():
    return (path('M2 -37L38 -11L31 -45L55 -20Q64 -9 83 -52L80 -29L95 -45L91 -7L108 -21Q108 14 84 23L91 3L49 28L53 5L31 21L26 -4L13 7Z',INK,PAPER,1.3)+
        path('M14 -19L47 -3L37 -31L52 -14L62 -5L76 -33L71 -7L89 -30L84 -3L101 -11L88 7L89 -6L58 17L61 0L39 15L32 -9L29 0L19 -3Z','url(#g)')+
        path('M38 5L54 -6L51 7ZM70 -3L73 2L65 8Z',PAPER)+
        path('M15 20L34 31L31 14L43 25L40 16L61 25L48 31L39 28L46 37Z','#fc6a03'))

def dune():
    return (path('M-54 18L-21 -12L-14 -7L1 -28L19 -4L24 -10L47 18Z',INK,'#ffe9bd',1.8)+
            path('M-49 16L-21 -9L-4 16ZM-21 15L2 -24L30 15ZM14 13L24 -7L42 15Z','url(#h)')+
            path('M-20 -5V15H-8ZM0 -20V15H26ZM25 -2V13H38Z','#b96b20')+
            path('M-12 9L2 -22L7 -9L1 -14L-2 -9L-2 -13Z',PAPER))

def whirlwind(c):
    n=c.number
    if n==1:
        return (pair(move(22,201,breaker(),.366,.461))+
                move(0,198,circle(26,COBALT,SUN,1.3)+circle(23,'none',FROST,.84))+
                number(1,0,198,34,PAPER,INK)+shield(68,16))
    if n==6:
        return (pair(move(0,98,breaker(),.852))+shield(100,67)+
                number(6,0,466,74,'url(#g)',FROST,-9))
    if n==7:
        return (pair(move(0,76,breaker(),.752))+
            path('M-54 258Q0 232 54 258L67 417H-67Z','url(#wave)')+
            move(0,345,circle(42,'url(#h)',GOLD,3)+circle(36,'none',COBALT,1.25))+
            number(7,0,345,54,COBALT,FROST)+
            pair(move(0,465,breaker(),.649,.538))+shield(474,56))
    if n==5:
        return (pair(move(0,116,breaker(),.845,-.796))+
            pair(path('M29 240Q57 422 73 546L88 539Q67 510 34 251Z',ICE,FROST,1.9))+
            shield(76,45)+number(n,0,212,36,ICE))
    a=pair(move(0,107+4*n,breaker(),.87+.02*n))
    b=pair(move(0,430,breaker(),.93,-.951))
    if n in (1,2):b=''
    return a+b+shield(81,55)+number(n,0,280-c.roof*100,49 if n!=3 else 37,PAPER,COBALT)

def racers(c):
    n=c.number
    if n==36:
        return pair(path('M86 46Q71 215 96 453L98 457Q74 207 89 47Z','#810719')+
                path('M92 344L94 405L99 417L94 359Z','#ea2217'))
    if n==8:
        return (shield(79,57)+pair(move(0,383,spike(),.884,1.344))+
            pair(path('M26 34Q22 61 49 115T79 227Q85 129 64 101Q28 85 34 29Z','#72e118',FROST,1.6)))
    if n==10:
        return (pair(move(0,307,spike(),.858,1.22))+
            path('M-61 121Q0 81 61 121L45 279L58 405L27 381L0 294L-27 381L-58 405L-45 279Z','url(#verdant)',INK,2)+
            '<defs>'+gradient('indigo',['#142fa4','#4899fe','#5e91fd','#263492','#0c1132'])+'</defs>'+
            pair(path('M0 254Q13 241 27 250C40 262 45 318 48 371Q45 382 21 382Q12 377 12 353L0 290Z','url(#indigo)',INK,2.1)+
                 path('M7 263L24 252L34 265L31 283L17 280ZM18 290L34 299L39 318L25 309ZM24 328L35 335L39 345L28 348L19 342Z','#2462cf','#5598ff',1.8)+
                 path('M8 288L28 278L38 306L12 301Z M14 291L30 299L27 286Z M36 306L44 321L33 316L23 325L14 316L23 316L26 310Z','#101e53')+
                 path('M12 265L29 261L24 270L14 272ZM21 300L26 288L32 302Z M29 322L40 327L35 331Z','#87c9fe'))+
            number(n,0,229,32,FROST,VIOLET)+shield(71,45))
    if n==11:
        return (pair(path('M0 294L44 187Q61 287 82 361L56 322L49 377L28 312L22 345Z','#470542','#d11864',2)+
               path('M1 281L37 238L30 271L54 289L66 338L32 303L31 324Z','#84134b')+
               path('M99 48Q94 98 77 165L48 151L53 77L70 93Z','#3edf23','#500542',2)+
               path('M88 45Q79 67 71 158L53 199L56 171L32 139L41 58Z','#750755'))+
               move(0,303,bones(),.562)+number(11,0,290,33,SUN,INK)+shield(79,57))
    if n==14:
        return (pair(move(0,398,spike(),.82,1.26))+
            pair(path('M14 109L52 48L103 26L84 161L61 78L23 171L33 126Z','#36ad29',FROST,2))+
            move(0,483,radiation(),1.15,.739)+shield(411,67)+number(14,0,312,35,'#caff41',INK))
    return (pair(move(0,439-n*3,spike(),1.02,1.7))+pair(move(0,95,spike(),.84,-.93))+
         shield(87,53)+move(0,280-100*c.roof,bones(),.783)+number(n,0,280-100*c.roof,31,c.stripe and '#'+c.stripe))

def beasts(c):
    n=c.number
    if n==17:
        return (pair(path('M0 4Q51 56 65 134C57 211 36 198 30 242L0 287Z',INK,GOLD,2))+
            pair(move(0,158,flames(),.826,1.51))+
            pair(move(0,163,teeth(),.82,.726))+
            shield(90,65,180)+
            pair(move(0,395,flames(),.604,1.08))+
            shield(452,43)+number(17,0,374,34,PAPER,INK))
    if n==16:
        return (pair(move(0,461,flames(),.72,-.636))+
            pair(move(0,103,flames(),.898,1.02))+
            pair(move(0,277,flames(),.728,-.824))+
            shield(474,55)+shield(83,49,180)+shield(265,57))
    if n==19:
        return (pair(move(0,466,flames(),.715,.676))+
            pair(move(0,98,teeth(),.877,-1))+shield(465,57)+shield(121,49))
    if n==20:
        return (pair(path('M55 15Q52 143 84 193L59 162L62 213Q42 164 55 15Z',SUN,INK,2))+
            pair(path('M5 31L37 74 9 61 24 83 9 79 4 96Z',SUN,INK,1))+
            number(20,0,84,34,SUN,INK))
    if n==21:
        h=''.join(move(0,k,path('M63 0L78 11L74 -1L91 17L95 20L92 46L77 29L83 52L68 38Z','url(#g)',INK,1)) for k in range(132,483,37))
        return pair(h)+shield(63,38)+pair(move(0,493,teeth(),.802,.391))
    return (pair(move(0,105,teeth(),.984,-1.272))+
        pair(move(0,443,teeth(),.994,1.526))+shield(447,56)+number(n,0,280-100*c.roof,32,SUN))

def expedition(c):
    if c.number==0:
        return (path('M-113 76L36 22L103 122L126 278L-8 104L-83 179Z','#bbfc32',INK,2)+
            pair(path('M121 205L38 533L62 445L66 499L103 339Z','#361e72',FROST,1.2))+
            number(0,0,241,51,'#abfc24')+text('JAWBREAKER',74,12,FROST,-8))
    n=c.number
    if n==28:
        return (path('M-80 39H80L74 184L45 219H-45L-74 184Z','#eda91c')+
            path('M-71 41H71L60 98H-60Z','#ffd553')+
            path('M-19 31H19L21 123H-21Z','#fbec91')+
            pair(path('M29 56L67 41L45 79L71 96L66 149L43 101L62 119Z','#f1eaac','#88431d',1.8))+
            pair(path('M74 37L97 149L89 232L69 170Z','#3e3639','#f7a30c',2.4))+
            pair(path('M17 231L77 208L63 351L38 311L16 330Z','#efab24','#f8c036',3))+
            pair(path('M52 211L71 225L57 315L38 271Z','#e7dfb0'))+
            shield(76,45)+move(0,309,dune(),1.234)+number(28,0,256,43,PAPER,INK))
    if n==23:
        return (pair(path('M45 219Q58 159 76 101L73 271L52 337L57 285L41 311Z','#2b2621','#bac4a6',1))+
            path('M-54 15H54L63 142 47 173H-47L-63 142Z','#282421','#fac778',2)+
            pair(path('M32 14L47 77 41 126 36 72 29 42 31 76 25 62Z','#f2bf46'))+
            shield(78,55,180)+move(0,117,text('SAND REAPERS',93,11,PAPER,-8),angle=180)+
            path('M-67 227H67L74 298 55 317H-55L-74 298Z',INK)+
            move(0,275,dune(),.931)+move(0,304,text('SAND REAPERS',88,10,PAPER,-8)))
    if n==24:
        return (path('M-74 0H74V321L44 379H-43L-74 326Z',INK)+
            pair(path('M43 32L72 170L66 272L58 228L34 34Z',SUN,PAPER,1))+
            shield(81,49,180)+move(0,122,text('SAND REAPERS',81,10,PAPER,-8),angle=180)+
            move(0,288,dune(),1.064)+move(0,323,text('SAND REAPERS',93,11,PAPER,-8)))
    return (pair(path('M22 18L83 66L61 457L99 513L57 481L42 413L57 221Z','#2d2521','#ffbc28',2))+
            move(0,290-100*c.roof,dune(),.761)+number(c.number,0,245-100*c.roof,27)+shield(95,49))

def foundry(c):
    n=c.number
    if n==35:
        return (pair(move(0,464,flames(),.625,.627))+
            pair(path('M79 28Q78 251 85 521L98 522L104 277L91 151L102 41Z','url(#o)',INK,1.9))+
            shield(462,68)+pair(move(0,99,flames(),.826,-1.053))+
            move(0,111,bones(),.916,1.0,180)+
            path('M-65 80L0 65L65 80L54 58L0 48L-54 58Z',INK,GOLD,2)+
            move(0,65,text("CINDER CREW",92,10,PAPER,-8),1,1,180)+
            number(35,-32,335,28,'#9b1210','#ffd505'))
    if n==33:
        return (pair(move(0,303,flames(),.741,1.238))+
            move(0,324,bones(),.684)+shield(475,71)+
            pair(path('M86 14L66 104L79 214L84 133L98 214Z','url(#o)',INK,1.2)))
    return (pair(move(0,100,flames(),.91,1.2))+
            pair(move(0,440,flames(),.804,-.89))+number(n,0,280-c.roof*100,35,PAPER,INK)+
            shield(438,59) if n!=30 else pair(move(0,93,flames(),.533,1.1))+move(0,362,bones(),.93))

def wrap(c):
    a=[whirlwind,racers,beasts,expedition,foundry][c.team](c)
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="896" height="1960" viewBox="0 0 256 560">{DEFS}\n{move(128,0,a)}\n</svg>'

def lettering(team):
    ink=(FROST,'#f1f0fb',PAPER,'#f3d9ac',PAPER)[team]
    accent=(ICE,'#6adb23','#62ee79','#eaad26',RED)[team]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="800" height="160" viewBox="0 0 500 100">{DEFS}'+
        move(250,40,text(TEAMS[team].upper(),442,53,INK,-10))+
        move(246,36,text(TEAMS[team].upper(),442,53,ink,-10))+
        move(250,84,pair(path('M15 5L36 -9L234 -9L151 -3L178 0Z',accent))+
            path('M-16 5L-10 -9H15L9 5Z',PAPER))+'</svg>')

def main():
    FOLDER.mkdir(exist_ok=True,parents=True)
    for c in CARS:
        (FOLDER/('deck%02d.svg'%c.number)).write_text(wrap(c),encoding='utf8')
    for team in range(5):
        (FOLDER/('club%d.svg'%team)).write_text(lettering(team),encoding='utf8')
    (FOLDER/'dune.svg').write_text('<svg xmlns="http://www.w3.org/2000/svg" width="560" height="260" viewBox="0 0 112 52">'+DEFS+move(56,30,dune())+'</svg>',encoding='utf8')

if __name__=='__main__':main()
