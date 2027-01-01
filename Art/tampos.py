"""Fresh, independent vector prints for enamel and polished aluminium parts."""
from fleet import ASSETS,CARS

DIGITS=[
'M8 0H35L42 7V53L35 60H7L0 53V7ZM14 13V47H28V13Z',
'M2 14L18 0H31V48H39V60H0V48H14V19L2 25Z',
'M0 19V7L7 0H35L42 7V28L14 44V48H42V60H0V37L28 21V13H14V19Z',
'M0 0H34L42 8V23L35 29L42 36V53L35 60H0V47H28V36H11V23H28V13H0Z',
'M21 0H36V32H42V44H36V60H22V44H0V31ZM22 17L13 32H22Z',
'M2 0H42V13H15V23H35L42 30V53L35 60H0V47H28V36H0Z',
'M8 0H42V13H14V23H35L42 30V53L35 60H7L0 53V8ZM14 36V47H28V36Z',
'M0 0H42V14L19 60H3L27 13H0Z',
'M7 0H35L42 7V22L35 29L42 36V53L35 60H7L0 53V36L7 29L0 22V7ZM14 12V23H28V12ZM14 36V48H28V36Z',
'M8 0H35L42 7V53L35 60H0V47H28V36H7L0 29V7ZM14 12V23H28V12Z'
]
def club(c,x,y,width,h,color):
    from displays import line
    from fleet import TEAMS
    w,letters=line(TEAMS[c.team].upper())
    return f'<g transform="translate({x} {y}) skewX(-11) scale({width/w} {h/61})" fill="{color}" fill-rule="evenodd">{letters}</g>'

def motif(c):
    # Masks follow the crease in the door. The high-contrast inscription
    # remains distinct from the fixed number printed at x=173.
    if c.number==35:
        return ('''<path fill="#372f31" d="M7 39L323 14L505 4L467 99L32 121Z"/>
<path fill="#030610" d="M17 51L144 24L506 10L456 93L52 114Z"/>
<path fill="#e21a07" d="M22 71L292 22L346 28L322 37L504 6L469 34L481 29L399 47L120 77Z"/>
<path fill="#ffd423" d="M40 72L237 31L232 47L340 28L306 41L428 28L362 44L169 67Z"/>
<path fill="#9d482e" d="M270 89L483 56L459 83L378 93L244 100Z"/>'''+club(c,247,56,216,25,'#fce5b5'))
    if c.number in (10,11,14):
        border={10:'#4beaba',11:'#ec4868',14:'#aefc63'}[c.number]
        return (f'''<path fill="#0c0b27" stroke="{border}" stroke-width="3" d="M13 44L26 27Q275 47 506 3L442 76L146 115L22 96Z"/>
<path fill="{border}" d="M8 16L218 45L422 14L281 49L468 39L406 60L422 45L306 59L218 56L205 75Z"/>
<path fill="#dad6ff" d="M19 56L186 97L492 26L345 86L191 109Z"/>
<path fill="#0c0b1c" d="M207 60L449 48L413 89L205 104Z"/>'''+club(c,250,59,161,22,border))
    if c.number in (23,24,28):
        color=['#c89732','#fdcf41','#ffc751'][(23,24,28).index(c.number)]
        return (f'''<path fill="#191b21" d="M11 18L496 43L487 104L24 118Z"/>
<path stroke="{color}" stroke-width="2.5" fill="#313137" d="M13 24L233 86L381 9L463 111L7 115L20 58Z"/>
<path fill="#b5ac8d" d="M374 21L289 88L374 64L422 85Z"/>
<path fill="#523b2b" d="M380 18L381 61L417 78Z"/>
<path fill="{color}" d="M430 48L456 4H506L503 22ZM11 26L82 39L41 58Z"/>
<path stroke="#b09b79" stroke-width="2.5" fill="#211e27" d="M295 76Q380 38 462 48L402 90L431 84L408 116L349 93L376 88L353 77L295 88Z"/>'''+
            club(c,268,67,180,22,'#fff0c1'))
    if c.number==16:
        return '''<path fill="#15151c" d="M4 13L359 25L490 15L486 85L19 121Z"/>
<path fill="#b5760d" d="M3 42L306 65L510 11L421 76L175 101L10 112Z"/>
<path fill="#ffa31a" d="M4 67L225 89L462 44L332 93L11 115Z"/>
<path fill="#ffe18b" d="M12 61L118 73L329 65L42 86Z"/>'''
    if c.number==20:
        return ('''<path fill="#171312" d="M10 28L146 43L489 9L475 96L11 116Z"/>
<path fill="#fcde4d" d="M0 64L163 16L443 51L491 17L472 60L487 66L430 104L449 76L418 70L465 63L330 61L112 47L40 80Z"/>
<path fill="#fadb07" d="M3 104L287 67L221 90L424 62L352 95L227 108L260 89L7 117Z"/>'''+club(c,247,31,208,27,'#fff57c'))
    if c.number==6:
        return ('''<path fill="#042672" d="M12 39Q226 88 488 17L487 96L68 122Z"/>
<path fill="#9bd1ff" d="M31 27L260 39Q459 13 490 40Q407 27 322 51L462 44L240 76Z"/>
<path fill="#141b7c" d="M23 51L384 33L499 61L327 87Z"/>
<path fill="#f9b914" d="M10 36Q166 116 509 66Q395 94 234 88Q161 112 131 115L173 81Z"/>'''+club(c,258,41,194,27,'#c7e4ff'))
    if c.number==36:
        return '<path fill="#d9150a" d="M16 87L267 26L406 38L506 22 271 64Z"/><path fill="#dfebe8" d="M33 112L432 41L288 79Z"/>'
    if c.number==0:
        return '<path fill="#a2c864" d="M8 116L8 9Q201 121 505 27V97Z"/><path fill="#ecfc30" d="M144 92L223 80L478 36L315 92ZM59 7H83L92 49L84 59L91 86H69Z"/><path fill="#392880" d="M268 14L289 32L349 67Q387 54 409 79C427 112 377 119 366 97Q336 112 322 88L333 75L277 43Z"/>'
    if c.team==0:
        return '''<path fill="#073273" d="M3 9Q56 90 155 43Q280 -3 359 38T509 57Q467 99 393 81T223 96Q64 149 3 9Z"/>
<path fill="white" d="M13 21Q73 72 160 45Q291 2 378 45Q329 37 310 72Q305 91 352 72Q340 100 284 94Q197 69 151 92Q77 121 13 21Z"/>
<path fill="#00d9f7" d="M23 53Q77 117 163 75T301 41Q266 49 258 72Q170 130 72 100Z"/>
<path fill="#ffc92d" d="M172 116Q263 94 310 104T492 73Q414 126 316 115T172 116ZM297 47Q328 10 415 38T501 26Q472 61 406 49T355 72Q332 29 297 47Z"/>'''
    if c.team==1:
        return f'''<path fill="#151535" stroke="#{c.stripe}" stroke-width="5" d="M6 97L101 26L231 12L198 52L438 8L372 46L506 22L362 111L99 115Z"/>
<path fill="#edf6fe" d="M10 80L55 7H118L70 68L208 41L307 51L273 86L457 34L352 92L166 96Z"/>
<path fill="#{c.stripe}" d="M16 111L68 38L59 70L278 26L236 72L366 15L313 65L443 49L331 100L274 94L287 81Z"/>
<path fill="white" d="M387 114L405 78H424L406 114ZM414 114L432 78H451L433 114ZM441 114L459 78H478L460 114Z"/>'''
    if c.team==2:
        return '''<path fill="#191418" d="M9 10L192 51L475 13 405 39L498 52L431 111L287 99L7 115L70 73Z"/>
<path fill="#f46204" d="M2 32L114 13L235 64Q408 82 474 23Q435 84 346 93L376 105L181 82L78 113L98 72Z"/>
<path fill="#ffda38" d="M17 25L103 62L71 18L144 57L131 21L181 64L46 78L68 54ZM252 81L334 36L301 70L382 21L356 64L418 33L402 69L334 79Z"/>
<path fill="#fffdf3" d="M359 87L378 109L399 81ZM393 84L408 105L425 73Z"/>'''
    if c.team==3:
        return '''<path fill="#28190f" d="M4 13L235 38L506 10L449 97L89 117L4 100Z"/>
<path fill="#f4d791" d="M22 30L172 54L249 59L465 28L381 70L281 87L109 86L41 97Z"/>
<path fill="#fff1d2" d="M223 83L299 19L317 64L333 47L419 84L271 92Z"/>
<path fill="#70462c" d="M297 27L292 64L268 80L310 69L337 78L332 52L378 84L246 86Z"/>
<path fill="#f7ad09" d="M333 15L424 15L403 28L353 28ZM428 18H445L420 52H405ZM454 18H471L446 52H431Z"/>'''
    return '''<path fill="#19171d" d="M3 9Q119 37 226 27L511 4L468 39L507 81L382 78L411 113L229 101L73 119L4 97Z"/>
<path fill="#f0390b" d="M12 41Q69 90 147 36T312 39Q391 66 499 13Q471 49 414 57Q352 65 437 92Q327 108 262 72Q236 75 293 119Q158 77 103 103L28 94Q91 76 12 41Z"/>
<path fill="#ff9604" d="M6 72Q71 77 86 55Q209 22 257 51T392 52Q348 69 357 76L440 98Q402 98 344 84T277 81L297 100Q201 74 119 82L52 104Z"/>
<path fill="#ffdb33" d="M31 77Q94 45 169 53T305 56Q279 63 391 93L235 72L242 86Q117 66 31 77Z"/>'''

def decal(c):
    a,b=divmod(c.number,10)
    ink=['#ffffff','#aff815','#ffdb23','#ffbe3d','#fff1b1'][c.team]
    if c.number==36:ink='#ff371c'
    if not c.number:ink='#e2f725'
    if c.number==23:
        disks=''
        for x,y in [(217,84),(369,51)]:
            pattern=''.join(f'<path transform="rotate({i*30})" d="M-1 -24L-4 -29 2 -33 5 -28Z" fill="#6d4927"/>' for i in range(12))
            disks+=f'<g transform="translate({x} {y})">{pattern}<circle r="26" fill="#705029" stroke="#26211d"/><circle r="20" fill="#271c1a" stroke="#eba447" stroke-width="2"/><path d="M-16 7L-12 0 -7 4 0 -13 7 0 11 -3 16 7Z" fill="#f3be6e"/></g>'
        return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="384" viewBox="0 0 512 128">
<defs><linearGradient id="sand"><stop stop-color="#b79872"/><stop offset=".34" stop-color="#f9edca"/><stop offset=".85" stop-color="#bc9662"/><stop offset="1" stop-color="#5a412b"/></linearGradient></defs>
<path d="M7 1H509L491 61Q414 54 335 101L152 124 31 109Z" fill="url(#sand)" stroke="#341f13" stroke-width="3"/>
<path fill="none" stroke="#7b562b" stroke-width="2.7" d="M20 92Q124 24 198 65T369 51Q417 3 494 21 M8 66Q166 137 312 77T481 47 M263 5L284 29 257 48 294 83 263 102 M138 13L168 94 297 46 334 84 411 13"/>
<path fill="#f7e9c2" d="M23 77L73 46 164 93 237 47 227 91 286 89 317 43 314 74 357 25 391 23 394 36 454 10 496 14 443 42 451 32 404 43 383 38 322 98 220 86 136 101Z"/>
{disks}{club(c,126,17,156,15,'#312522')}
<g transform="translate(40 14) skewX(-11) scale(.748)" fill="#201e23" fill-rule="evenodd">
<path d="{DIGITS[a]}"/><path transform="translate(48)" d="{DIGITS[b]}"/></g></svg>'''
    if c.number==21:
        # A long, uninterrupted transfer between the two wheel arches.
        teeth=''.join(f'<path d="M{x} {y}l14 -4 -9 24Z" fill="#fff1bc"/>' for x,y in [(96,55),(112,51),(128,47),(144,44),(160,44),(176,47),(192,50)])
        return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1536" height="384" viewBox="0 0 512 128">
<defs><linearGradient id="fire"><stop stop-color="#f51a0b"/><stop offset=".48" stop-color="#ffa80a"/><stop offset="1" stop-color="#ffd446"/></linearGradient></defs>
<path fill="url(#fire)" d="M9 34L75 41 33 17 197 43 114 14 219 30 287 17 241 44 396 4 369 24 505 11 459 58 489 57 410 98 509 114 354 111 345 88 191 113 210 88 92 111 123 82 8 89Z"/>
<path fill="#1e130a" d="M78 42L257 49 243 25 297 43 346 28 290 62 280 51 203 89 224 66 137 80ZM211 109L318 53 302 76 471 29 437 51 488 36 403 84 462 97 388 99 330 77 259 97 281 77Z"/>
<path d="M55 89L96 44 102 26 131 35 147 16 153 38 181 27 180 43 225 54 220 86 136 101Z" stroke="#fce194" stroke-width="3" fill="#18171c"/>
{teeth}{club(c,64,76,151,16,'#ffe9b6')}
<g transform="translate(343 23) skewX(-12) scale(1.38)" stroke="#ffdc68" stroke-linejoin="round" stroke-width="3.2" fill="#100c0c" fill-rule="evenodd">
<path d="{DIGITS[a]}"/><path transform="translate(48)" d="{DIGITS[b]}"/></g></svg>'''
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="256" viewBox="0 0 512 128">
{motif(c)}
<path d="M116 15H252L230 113H94Z" fill="#060d1d" stroke="#f8fdff" stroke-width="4"/>
<g transform="translate(134 34) skewX(-12)" fill="{ink}" fill-rule="evenodd">
<path d="{DIGITS[a]}"/><path transform="translate(48)" d="{DIGITS[b]}"/></g>
</svg>'''

def inscriptions():
    from displays import line
    w,letters=line('WORLD RACE')
    a,wr=line('WR')
    # Separate masks for die-cut racing tabs and the raised sidewall branding.
    (ASSETS/'data'/'tire.svg').write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" width="1152" height="128" viewBox="0 0 720 80">
<g transform="translate({365-w/2} 10) skewX(-10)" fill="white" fill-rule="evenodd">{letters}</g>
<path fill="white" d="M56 14h10L48 66H38ZM41 14h10L33 66H23ZM26 14H36L18 66H8ZM707 14h10L699 66h-10ZM692 14h10L684 66h-10ZM677 14h10L669 66h-10Z"/></svg>''',encoding='utf8')
    (ASSETS/'data'/'wr.svg').write_text(f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="256" viewBox="0 0 192 96">
<path fill="#dc2010" d="M0 67V10H45L54 0H190L174 96H4L52 76H125L29 69Z"/>
<g transform="translate({104-a/2} 17) skewX(-11)" fill="white" fill-rule="evenodd">{wr}</g></svg>''',encoding='utf8')

if __name__=='__main__':
    inscriptions()
    dest=ASSETS/'data/paint'
    dest.mkdir(exist_ok=True)
    for c in CARS:
        (dest/('stripe%02d.svg'%c.number)).write_text(decal(c),encoding='utf8')
