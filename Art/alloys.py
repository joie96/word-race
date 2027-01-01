"""Light alloy wheel castings, turned barrels and ventilated steel rotors.
Wheel centre at (0,0,0), right axle +X. The tyre is supplied by the car.
"""
from math import sin, cos, tau
import bpy
from mathutils import Vector
from circuits import Kit, X, Y, Z, material

# Material slots shared with cars.palette. UV.x selects a surface in the
# combined wheel shader. Keep the shading data constant across each triangle.
STEEL, BLACK, COLOUR, TYRE, GREY, BRASS = 2, 3, 5, 8, 9, 10
FINISH = {STEEL:.10, GREY:.30, BLACK:.50, COLOUR:.70, BRASS:.90}
O=Vector()

def wheel(g, mats, name, number, n, radius, edge, side):
    r, a = radius, X*side
    def point(depth): return a*(edge+depth*r)
    def turn(profile, slot, cap=False, count=48):
        g.spin(a*edge,Y*side,Z,[(z*r,d*r) for z,d in profile],slot,count,cap)
    # Concave barrel. Leave its opening clear on both sides, as on the
    # rubber. The recessed rotor sits well inside the plane of the spokes.
    turn([(-.38,.713),(-.035,.752),(.008,.769),(.051,.748),(.051,.704),
          (.011,.674),(-.042,.668),(-.12,.644),(-.35,.644),(-.38,.697)],STEEL)
    turn([(-.36,.652),(-.356,.636),(-.133,.634),(-.127,.65)],BLACK,True)
    turn([(-.139,.548),(-.11,.548),(-.099,.528),(-.099,.279),(-.084,.247)],GREY,True)
    turn([(-.098,.524),(-.098,.503)],STEEL)
    turn([(-.09,.31),(-.086,.295),(-.085,.242)],BLACK)
    turn([(-.194,.266),(-.071,.258),(.033,.232),(.056,.196),(.056,.137)],GREY,True)
    turn([(.044,.144),(.073,.135),(.079,.111)],STEEL,True,32)
    turn([(.076,.112),(.083,.098),(.084,.083)],BLACK,True,24)
    turn([(.083,.074),(.091,.059)],COLOUR,True,12)
    # Stagger the vents. Flush dark perforations rather than a second
    # coplanar surface, with a steel witness mark at the outside edge.
    for j in range(24):
        t=tau*j/24
        ray=Y*cos(t)+Z*sin(t)
        g.disc(point(-.098)+ray*r*(.469 if j%2 else .404),a,r*.021,r*.012,BLACK,6)
    for j in range(5):
        t=tau*j/5
        ray=Y*cos(t)+Z*sin(t)
        p=point(.057)+ray*r*.178
        g.disc(p,a,.034*r,.012*r,BLACK,10)
        g.disc(p+a*.011*r,a,.023*r,.029*r,STEEL,6)

    # Every spoke has a forged back, a chamfered lip and a machined face.
    # (radius, offset along the tangent, intrusion, half width, depth)
    def arm(ray,tangent,profile,metal,face=None):
        rows=[]
        for d,t,h,w,b in profile:
            p=point(h)+ray*r*d+tangent*r*t
            rows.append([p+r*(tangent*w*k+a*b*l) for k,l in
                     ((-.78,-1.),(.78,-1.),(1.,-.51),(1.,.52),(.75,1.),(-.75,1.),(-1.,.52),(-1.,-.51))])
        start=len(g.slots)
        g.rings(rows,metal)
        if face is not None:
            for j in range(len(rows)-1):
                g.slots[start+8*j+4]=face
    # The heavy trucks use deep dishes and a ring of simulated bead locks.
    # Open wheel racers have narrow slotted centres. The grand tourers have
    # split spokes, and the more futuristic cars use a directional turbine.
    truck=number in (0,2,22,25,27,28)
    fan=number in (5,8,12,15,19,20,23,26,32,34)
    fork=number in (1,3,7,9,10,11,13,16,24)
    warm=number in (7,18,21,22,26,29,30,31,34)
    spoke=(BRASS if warm else GREY) if number in (7,12,16,18,19,20,23,24,25,26,28,30,32,34) else STEEL
    if truck:
        turn([(.045,.748),(.062,.741),(.066,.671),(.047,.666)],GREY)
        for j in range(2*n):
            ray=Y*cos(tau*j/(2*n))+Z*sin(tau*j/(2*n))
            g.disc(point(.068)+ray*(.71*r),a,r*.018,.026*r,STEEL,6)
    if fan or fork:
        turn([(.011,.683),(.045,.695),(.051,.678),(.034,.664)],COLOUR)
    for j in range(n):
        theta=tau*j/n
        ray=Y*cos(theta)+Z*sin(theta)
        tangent=a.cross(ray)
        if fork:
            arm(ray,tangent,[(.20,0,.005,.089,.041),(.282,-.016,.031,.081,.052),
                (.382,.002,.033,.075,.037)],spoke)
            for k in (-1,1):
                arm(ray,tangent,[(.339,.031*k,.033,.047,.039),
                    (.467,.081*k+.006,.032,.039,.037),
                    (.638,.136*k+.021,.009,.038,.033),
                    (.691,.15*k+.026,.001,.056,.028)],spoke,STEEL if k>0 else None)
        elif fan:
            arm(ray,tangent,[(.20,0.,.024,.071,.036),(.38,.021,.039,.086,.041),
                (.559,.098,.018,.062,.047),(.677,.18,.002,.072,.036)],spoke,STEEL)
            arm(ray,tangent,[(.342,-.059,.028,.021,.012),
                (.517,-.026,.018,.019,.016),(.686,.038,.0,.036,.014)],COLOUR if number in (12,15,19,23,32) else GREY)
        else:
            width=.139 if n<=5 else .113
            metal=BLACK if truck else (BRASS if warm else GREY)
            arm(ray,tangent,[(.194,0,.021,width*.66,.042),(.31,0,.027,width,.05),
                (.497,0,.018,width*.844,.041),(.673,0,-.013,width*1.17,.043)],
                metal,spoke)
            arm(ray,tangent,[(.31,0.,.078,.024,.004),(.485,0.,.061,.049,.008),
                (.616,0.,.044,.043,.005)],GREY if spoke==STEEL else BLACK)

    # Use one opaque metal surface for all the small parts, leaving just
    # two draw calls per wheel including the tyre. No image atlas required.
    alloy=bpy.data.materials.get('Wheel finish')
    if not alloy:
        alloy=material('Wheel finish',(.52,.56,.64),.8,.217)
        nodes=alloy.node_tree.nodes
        paint=nodes.new('ShaderNodeVertexColor')
        paint.layer_name='Swatch'
        alloy.node_tree.links.new(paint.outputs['Color'],nodes.get('Principled BSDF').inputs['Base Color'])
    slots=g.slots
    g.slots=[0 if s==TYRE else 1 for s in slots]
    obj=g.finish(name,[mats[TYRE],alloy])
    mesh=obj.data
    # Adding either layer can invalidate all RNA views of the loop data.
    # Access both layers only after Blender has finished reallocating them.
    mesh.uv_layers.new(name='Surface')
    mesh.color_attributes.new(name='Swatch',type='BYTE_COLOR',domain='CORNER')
    uvs=mesh.uv_layers['Surface']
    rgb=mesh.color_attributes['Swatch']
    for poly,slot in zip(mesh.polygons,slots):
        if slot==TYRE: continue
        colour=mats[slot].diffuse_color
        for loop in poly.loop_indices:
            uvs.data[loop].uv=(FINISH[slot],.5)
            rgb.data[loop].color=colour
    return obj


def brake(g,center,side,r,edge):
    # Fixed four-piston caliper. This is chassis geometry, so it remains
    # stationary while the rotor spins. Local Y points towards the nose.
    p=center+X*side*(edge-.088*r)-Y*.444*r+Z*.069*r
    g.box(p,X*.061*r,Y*.111*r,Z*.196*r,BLACK)
    g.box(p+X*side*.029*r,X*.024*r,Y*.099*r,Z*.161*r,COLOUR)
    for k in (-1,1):
        g.disc(p+X*side*.055*r+Z*r*k*.084,X,.062*r,.028*r,GREY,10)
        g.disc(p+X*side*.073*r+Z*r*k*.084,X,.037*r,.013*r,STEEL,8)
