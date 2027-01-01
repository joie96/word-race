"""Use the existing collection's 4K and SVG import profiles. Keep per-file UIDs."""
from plan import load, ROOT
tracks=ROOT/'Game/assets/Tracks'

def align(name,example):
    path=tracks/(name+'.import')
    params=(tracks/(example+'.import')).read_text('utf-8').split('[params]')[1]
    if path.exists():
        original=path.read_text('utf-8')
        if original.split('[params]')[1]==params: return
        header=original.split('[params]')[0]
    else:
        assert (tracks/name).is_file()
        # Godot assigns its own UID, destinations and GPU format metadata.
        header='[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
    path.write_text(header+'[params]'+params,encoding='utf-8',newline='\n')

if __name__=='__main__':
    for r in load():
        align(f'preview{r.uid}.jpg','preview1.jpg')
        for d in ['guides','radar']:
            align(f'{d}/{r.key}.svg',f'{d}/vc2.svg')
