"""Two breakaway track markers, rendered with Retroreflector in Godot."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from worlds import *

# UV material ids local to these two meshes.
rubber,nylon,foil,white,reflector,bracket,racing,display,screw=range(9)

def channelizer():
    m=Model()
    m.rounded(v(0,0,.083),.576,.576,.083,.15,rubber)
    m.rounded(v(0,0,.205),.51,.51,.063,.12,bracket)
    m.lathe(O,[(.254,.41),(.31,.433),(.44,.399),(1.786,.205),(1.948,.165),(1.981,.148)],nylon,24)
    for z in (.90,1.35):
        r=.409-(z-.44)*.144
        m.lathe(O,[(z,r),(z+.182,r-.026)],white,24)
    m.lathe(O,[(.37,.432),(.469,.425),(.489,.403)],rubber,24)
    for j in range(10):
        a=tau*j/10
        m.block(az(a)*.394+Z*.56,(.051,.045,.155),racing,a)
    m.ring(Z*1.838,.192,.019,reflector,d=.036,n=24)
    m.lathe(O,[(1.963,.149),(1.998,.137),(2.03,.124),(2.03,.083)],rubber,24)
    m.obj("Pylon",{nylon,white})


def hazard():
    m=Model()
    m.rounded(v(0,0,.145),1.25,.78,.14,.088,rubber)
    m.rounded(v(0,0,.313),1.245,.77,.081,.11,foil)
    m.taper(O,[(.39,1.14,.718),(.56,1.02,.504),(.976,1.02,.446)],rubber)
    for x in (-.845,0,.845):
        m.rounded(v(x,0,.738),.118,.58,.283,.03,foil)
    m.rounded(v(0,0,1.3),1.324,.633,.455,.154,foil)
    for s in (-1,1):
        m.rounded(v(0,s*.619,1.3),1.089,.046,.33,.041,bracket)
        m.rounded(v(0,s*.676,1.3),1.01,.026,.284,.024,display)
        for i in range(-2,3):
            m.block(v(i*.381,s*.707,1.286),(.026,.026,.477),rubber)
        for z in (1.128,1.515):
            for x in (-1.145,1.145):
                m.disc(v(x,s*.64,z),Y,.045,.029,screw,8)
        m.rounded(v(0,s*.644,.91),1.,.026,.041,.016,reflector)
        for x in (-1,1):
            m.rounded(v(x*1.318,s*.306,1.273),.02,.12,.258,.01,white)
        for x in (-.79,.79):
            m.rounded(v(x,s*.771,.155),.188,.013,.046,.01,bracket)
        m.rounded(v(s*.872,0,1.763),.231,.142,.038,.047,rubber)
        m.rounded(v(s*.872,0,1.847),.198,.124,.06,.044,reflector)
    m.obj("Barrier")


if __name__=="__main__":
    channelizer()
    hazard()
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'Environment'/'Safety.blend'),compress=True)
    assert 'FINISHED' in bpy.ops.export_scene.gltf(filepath=str(directory/'Safety.glb'),export_format='GLB',export_apply=True,export_yup=True,use_visible=True,export_cameras=False,export_lights=False)
