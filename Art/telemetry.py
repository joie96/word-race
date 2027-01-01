"""Independent vector race-team panels for space and cloud courses."""
from displays import DEST, line


def typeset(s,x,y,width,hue,height):
    w,text=line(s)
    return (f'<g fill="{hue}" fill-rule="evenodd" transform="translate({x} {y}) '
            f'matrix({width/w:.5f} 0 -.164 {height/61.:.5f} 0 0)">{text}</g>')


def signal(team):
    desert=team=='sand_reapers'
    name=('SAND','REAPERS') if desert else ('NEON','CIRCUIT')
    bright,mid,base,shade=('#ffe49e','#ff881d','#892618','#36162b') if desert else ('#89fffb','#1abaf5','#1648b5','#161c47')
    out=f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="768" viewBox="0 0 512 384">
<defs>
 <linearGradient id="sky" x1="0" x2="0" y1="0" y2="1">
 <stop stop-color="{shade}"/><stop offset=".29" stop-color="{base}"/>
 <stop offset=".76" stop-color="{mid}"/><stop offset="1" stop-color="{bright}"/></linearGradient>
 <linearGradient id="metal" x1="0" x2=".8" y1="0" y2="1">
 <stop stop-color="#fcfffc"/><stop offset=".52" stop-color="{bright}"/>
 <stop offset=".53" stop-color="{mid}"/><stop offset="1" stop-color="{base}"/></linearGradient>
</defs>
<path fill="url(#sky)" d="M0 0H512V384H0Z"/>
<circle cx="356" cy="158" r="189" fill="{bright}"/>
<circle cx="356" cy="158" r="173" fill="none" stroke="{mid}" stroke-width="2"/>'''
    if desert:
        for i,col in enumerate((base,mid,shade)):
            out+=f'<path fill="{col}" transform="translate({13*i} {32*i})" d="M-50 274Q155 98 296 209L395 158 443 155 478 158 492 215 525 203V399H-50Z"/>'
    else:
        for i,h in enumerate((130,173,244,197,271,242,138,169,219,192,226,164,203,251,174,197)):
            x=34*i-9
            y=h-30
            out+=f'<path d="M{x} {y}h29v201H{x}Z" fill="{shade if i%2 else base}"/>'
            if i%3==1:
                out+=f'<path d="M{x+14} {y-34}v57" stroke="{mid}" stroke-width="2"/>'
            for j in range(3+i%5):
                out+=f'<path d="M{x+1} {y+5+j*7}h21" stroke="{bright}" stroke-width="3"/>'
    # Low-profile race helmet with a curved mirrored visor.
    out+=f'''<g transform="translate(239 8) skewX(-5)">
<path d="M8 321L7 230Q-10 48 110 33Q218 12 253 109L252 139L230 142L214 172L257 219L258 263L124 306L79 289Z" stroke="{shade}" stroke-width="13" fill="url(#metal)"/>
<path d="M22 121Q86 3 214 66L196 83Q117 48 22 121Z" fill="#ffffff"/>
<path d="M121 133L253 116L234 151L229 182L149 209L107 181Z" stroke="{shade}" stroke-width="14" fill="{base}"/>
<path d="M114 140L244 122L149 153L132 169Z" fill="#ecffff"/>
<path d="M194 150L228 139L217 179L163 194Z" fill="{shade}"/>
<path d="M160 139L176 137L139 192L125 183Z" fill="{bright}"/>
<path d="M117 195L140 221L234 187L253 210L167 248L150 277L82 289L65 233Z" fill="{shade}"/>
<path d="M8 168L62 135L111 147L113 203L52 241L11 213Z" fill="{base}" stroke="{shade}" stroke-width="7"/>
<circle cx="75" cy="179" r="28" fill="{shade}" stroke="{bright}" stroke-width="5"/>
<path d="M55 171H95L82 180H54ZM55 184H84L70 191H55Z" fill="{mid}"/>
<path d="M217 233L255 218V243L221 251ZM155 75L193 86L188 104H147Z" fill="{shade}"/>
</g>
<path fill="{shade}" d="M0 0H320L230 277L0 337ZM0 311L512 240V384H0Z"/>
<path fill="{mid}" d="M0 299L491 237L255 293L0 325ZM0 16H240L235 24H0Z"/>
<path fill="{bright}" d="M0 307L496 236L256 279L0 312ZM369 354L383 335H496V354Z"/>'''
    out+=typeset(name[0],26,89,247,bright,62)
    out+=typeset(name[1],19,162,225,'#fffdf9',77)
    out+=typeset('WORLD RACE',22,335,174,bright,21)
    out+=typeset('WR',414,303,76,mid,23)
    out+='</svg>'
    (DEST/('radio_'+team+'.svg')).write_text(out,encoding='utf-8')


def aerial_team(team):
    wave=team=='tidebreak'
    text1,text2=('TIDE','BREAK') if wave else ('IRON','FANGS')
    dark,hue,bright=('#091459','#057cdf','#5cfbff') if wave else ('#102238','#079273','#c9fe41')
    out=f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="768" viewBox="0 0 512 384">
<defs>
<linearGradient id="glass" x1="0" x2="0.88" y1="0" y2="0.66">
<stop stop-color="{hue}"/><stop offset=".72" stop-color="{dark}"/><stop offset="1" stop-color="{hue}"/></linearGradient>
<linearGradient id="fin" x1="0" x2=".37" y1="0" y2="1">
<stop stop-color="#fcfffa"/><stop offset=".63" stop-color="{bright}"/><stop offset="1" stop-color="{hue}"/></linearGradient>
</defs>
<rect width="512" height="384" fill="url(#glass)"/>
<path fill="{dark}" d="M512 0H192L0 305V368H512Z"/>
<circle cx="363" cy="170" r="152" fill="{hue}"/>
<circle cx="363" cy="170" r="140" fill="none" stroke="{bright}" stroke-width="1.85"/>'''
    if wave:
        out+=f'''<path fill="url(#fin)" d="M0 302Q99 320 198 174Q241 92 320 70L316 46 336 61 378 34 373 58 424 52 406 69 463 80 436 89 473 111 447 115Q492 145 484 188Q465 161 449 160L447 178Q420 141 398 163L404 179Q371 163 348 197L364 198Q310 267 416 269L342 304 369 301 227 332H0Z"/>
<path fill="{hue}" d="M246 211Q329 107 411 133Q296 140 320 236L279 242 249 301 207 287Z"/>
<path fill="{dark}" d="M0 295L273 218 250 242 334 173Q312 223 373 264L322 288 340 297 0 338Z"/>
<path fill="{bright}" d="M0 331L217 296 353 209Q429 168 493 214Q412 193 390 216L403 224 365 227Q334 259 277 287L466 242 399 287 296 314 0 347Z"/>'''
        for x,y,r in [(286,47,5),(320,12,8),(476,59,9),(462,35,3.8),(446,166,3.6),(413,189,7),(278,64,3),(358,98,6)]:
            out+=f'<circle cx="{x}" cy="{y}" r="{r}" fill="white"/>'
    else:
        out+=f'''<path fill="url(#fin)" d="M76 319L256 209 235 198 307 145 284 127 353 97 338 53 395 74 420 39 427 82 474 95 450 103 494 142 462 160 456 183 410 167 370 207 408 208 426 180 480 201 467 224 449 217 439 249 388 255 361 242 207 362Z"/>
<path fill="{dark}" d="M247 324L343 216 389 240 430 226 384 226 354 205 402 152 465 157 441 136 374 151 341 172 352 139 269 196 310 190 265 228 194 316Z"/>
<path fill="white" d="M337 105L403 114 391 126 367 124ZM389 183L408 162 421 199 407 188 399 201ZM438 165L456 173 435 191Z"/>
<path fill="#fa4f25" d="M369 113H395L387 122H376Z"/>
<path fill="{dark}" d="M437 121L458 115 466 125 452 125Z"/>
<path fill="{bright}" d="M206 287L309 216 252 278 326 236 300 267 348 250 287 319 187 334Z"/>'''
    out+=f'''<path fill="{dark}" d="M0 80L187 62 291 110 301 214 191 282H0Z"/>
<path fill="{bright}" d="M10 26H251L234 38H10ZM0 307L302 252 248 275 0 319ZM328 312L512 249V319Z"/>
<path fill="white" d="M334 313L512 279 449 313ZM0 294L265 254 143 282 0 302Z"/>'''
    out+=typeset(text1,30,93,210,bright,64)
    out+=typeset(text2,23,168,250,'#ffffff',72)
    out+=typeset('WORLD RACE',26,331,225,bright,26)
    out+='</svg>'
    (DEST/('radio_'+team+'.svg')).write_text(out,encoding='utf-8')


def repeaters():
    from worlds import Model, X, Y, Z, steel, carbon, black, silver, amber, cyan, led, gold, red
    g=Model()
    # Autonomous screens mounted on two sockets and a slotted heat sink.
    g.rounded(Y*.39,7.37,.67,5.63,.32,carbon)
    for k in (-1,1):
        g.box(Z*k*5.45,X*7.33,Y*.37,Z*.26,steel)
        g.box(Z*k*5.19,X*6.92,Y*.23,Z*.11,cyan)
        g.box(X*k*7.13,X*.29,Y*.39,Z*5.39,silver)
        g.box(X*k*7.35,X*.116,Y*.41,Z*4.68,black)
        g.box(X*k*6.97-Y*.36,X*.073,Y*.11,Z*5.34,steel)
        g.disc(X*k*7.14-Y*.44+Z*5.38,Y,.154,.26,amber,10)
        g.disc(X*k*7.14-Y*.44-Z*5.38,Y,.154,.26,red,10)
        g.rounded(X*k*5.42+Y*.23-Z*5.97,1.14,.91,.427,.43,steel)
        g.disc(X*k*5.42+Y*.23-Z*6.46,Z,.77,.31,carbon,16)
        g.disc(X*k*5.42+Y*.23-Z*6.69,Z,.53,.26,led,16)
        for j in range(7):
            p=X*k*(.76+j*.866)+Y*1.35
            g.box(p,X*.193,Y*.49,Z*4.48,steel)
            g.box(p+Z*3.93+Y*.52,X*.122,Y*.114,Z*.296,gold)
    g.ground_offsets=[(.0,.0)]*len(g.vertices)
    g.plate([X*x*6.912+Z*z*5.182-Y*.35 for x,z in [(-1,-1),(1,-1),(1,1),(-1,1)]],35)
    g.ground_offsets.extend([(.0,1.),(1.,1.),(1.,.0),(.0,.0)])
    g.obj("Repeater")


if __name__=="__main__":
    for team in ('neon_circuit','sand_reapers'):signal(team)
    for team in ('tidebreak','iron_fangs'):aerial_team(team)
