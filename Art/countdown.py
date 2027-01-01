"""Centred, italic two-colour start typography. No font dependencies."""
from pathlib import Path

OUT=Path(__file__).resolve().parents[1]/"Game/assets/data"
# Original vector outlines in a 100-unit em, drawn before the shear.
SHAPE={
    '3':(118,'M3 0H82C107 0 118 7.5 118 25Q118 40 103 48Q118 55 118 72C118 92 105 100 80 100H0V79H79C92 79 93 60 79 60H12V39H80C92 39 92 21 80 21H3Z'),
    '2':(118,'M3 0H82C106 0 118 12 118 32C118 50 105 62 81 62H43Q27 62 27 77V79H117V100H0V77C0 52 13 40 42 40H78C93 40 93 21 78 21H3Z'),
    '1':(32,'M0 0H32V100H0Z'),
    'go':(279,'M132 0V21H68C42 21 34 31 34 50S45 79 68 79H101V60H65V39H132V100H59C20 100 0 83 0 50S22 0 61 0Z M208 0C254 0 279 17 279 50S258 100 208 100S140 83 140 50S162 0 208 0Z M208 21C183 21 173 30 173 50S184 79 208 79S246 70 246 50S233 21 208 21Z')}
TINT={'3':('#d91503','#f94d0c','#fed530'),'2':('#ff9f00','#ffdc03','#edff49'),
    '1':('#04ab36','#81ff20','#f5ff22'),'go':('#00bb42','#49ff2e','#0cd963')}

def signal(name):
    w,d=SHAPE[name]
    top,mid,base=TINT[name]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{(w+51)*4}" height="488" viewBox="0 0 {w+51} 122">
<defs>
<linearGradient id="t" x1="0%" y1="0%" x2="0%" y2="100%">
<stop offset="0" stop-color="{top}"/><stop offset=".54" stop-color="{mid}"/><stop offset="1" stop-color="{base}"/>
</linearGradient>
<linearGradient id="rim" x1="0%" y1="0%" x2="0%" y2="100%">
<stop offset=".09" stop-color="#f8ffff"/><stop offset=".43" stop-color="#b1d5df"/><stop offset=".52" stop-color="#fff"/><stop offset="1" stop-color="#def6fe"/>
</linearGradient>
</defs>
<g transform="translate(40 9) skewX(-17)" stroke-linejoin="round" fill="none" fill-rule="evenodd">
<path transform="translate(3 3)" d="{d}" stroke="#031735" stroke-opacity=".64" stroke-width="11"/>
<path d="{d}" stroke="#071a33" stroke-opacity=".91" stroke-width="9"/>
<path d="{d}" stroke="url(#rim)" stroke-width="6.4"/>
<path d="{d}" stroke="#091738" stroke-opacity=".69" stroke-width="1.45" fill="url(#t)" fill-opacity=".92"/>
</g></svg>'''

if __name__=="__main__":
    for key in SHAPE:
        (OUT/f'signal_{key}.svg').write_text(signal(key),encoding="utf-8")
