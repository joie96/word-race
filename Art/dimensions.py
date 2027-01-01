"""Rolling dimensions in metres. Only the numeric design references needed
to size the new models. The working drawings in garage and cars use their
own convenient scale. Set the overall ratio once, before exporting them.
"""
from typing import NamedTuple

class Wheels(NamedTuple):
    front_axle: float
    rear_axle: float
    front_half_track: float
    rear_half_track: float
    front_radius: float
    rear_radius: float
    front_width: float
    rear_width: float


# Index by competition number (independent of selection order).
DATA={
    1:(1.36,1.36,0.74,0.74,0.42,0.42,0.32,0.4),
    8:(1.44,1.44,0.71,0.62,0.365,0.45,0.36,0.46),
    17:(1.32,1.32,0.65,0.72,0.35,0.4,0.36,0.38),
    28:(1.47,1.47,0.82,0.82,0.54,0.54,0.44,0.44),
    2:(1.49,1.49,0.72,0.66,0.4,0.45,0.34,0.5),
    3:(1.52,1.52,0.76,0.76,0.38,0.46,0.34,0.45),
    4:(1.46,1.46,0.8,0.82,0.4,0.46,0.36,0.42),
    5:(1.54,1.54,0.78,0.78,0.4,0.44,0.4,0.44),
    6:(1.38,1.38,0.76,0.8,0.4,0.46,0.38,0.44),
    7:(1.468,1.48,0.76,0.76,0.41,0.48,0.34,0.4),
    9:(1.26,1.275,0.72,0.72,0.39,0.43,0.32,0.4),
    10:(1.42,1.42,0.75,0.75,0.39,0.44,0.32,0.42),
    11:(1.25,1.25,0.7,0.75,0.39,0.39,0.36,0.4),
    12:(1.38,1.38,0.64,0.72,0.4,0.46,0.38,0.42),
    13:(1.43,1.43,0.7,0.72,0.4,0.46,0.38,0.42),
    14:(1.32,1.32,0.76,0.76,0.42,0.46,0.42,0.44),
    15:(1.47,1.47,0.76,0.76,0.43,0.43,0.36,0.4),
    16:(1.43,1.43,0.8,0.78,0.4,0.46,0.38,0.44),
    18:(2.22,2.22,0.76,0.82,0.42,0.6,0.32,0.5),
    19:(1.62,1.62,0.726,0.7,0.42,0.5,0.34,0.5),
    20:(1.68,1.68,0.7,0.75,0.42,0.5,0.4,0.44),
    21:(1.4,1.4,0.76,0.76,0.42,0.46,0.42,0.44),
    22:(1.48,1.48,0.9,0.84,0.44,0.46,0.44,0.46),
    23:(1.46,1.46,0.72,0.72,0.44,0.46,0.36,0.44),
    24:(1.32,1.32,0.73,0.79,0.43,0.43,0.36,0.4),
    25:(1.5,1.5,0.76,0.76,0.44,0.48,0.42,0.48),
    26:(1.71,1.71,0.695,0.73,0.43,0.46,0.35,0.35),
    27:(1.5,1.5,0.72,0.72,0.42,0.48,0.32,0.48),
    29:(1.3,1.3,0.7,0.68,0.41,0.45,0.35,0.44),
    30:(1.56,1.56,0.726,0.74,0.42,0.5,0.34,0.6),
    31:(1.5,1.5,0.8,0.82,0.36,0.54,0.32,0.36),
    32:(1.44,1.44,0.82,0.8,0.46,0.5,0.4,0.44),
    33:(1.36,1.36,0.78,0.8,0.4,0.47,0.34,0.4),
    34:(1.4,1.4,0.72,0.77,0.42,0.46,0.38,0.42),
    35:(1.41,1.41,0.7,0.7,0.4,0.45,0.4,0.5),
}
ROLLING={i:Wheels(*v) for i,v in DATA.items()}
ROLLING[36]=ROLLING[8]
ROLLING[0]=ROLLING[25]

# Scale across the panels. The two open-wheel cars with narrow cowls use
# the outside of the wishbones as their reference instead of door width.
WIDTH={
    1:1.,2:.898,3:.896,4:1.,5:.892,6:.967,7:.89,
    8:.834,9:.842,10:.863,11:.869,12:.837,13:.827,14:.939,
    15:.856,16:.915,17:.797,18:.795,19:.865,20:.874,21:.923,
    22:1.,23:.872,24:.866,25:.948,26:.759,27:.923,28:1.,
    29:.849,30:.792,31:.861,32:.946,33:.909,34:.914,35:.902,
    0:.948,36:.834
}


def sizes(c):
    """Scale in game coordinates. Glazing and ink stay in drawing space."""
    spec=ROLLING[c.number]
    art_front,art_rear={8:(1.58,1.617),36:(1.58,1.617),17:(1.55,1.564)}.get(c.number,(c.axle,c.axle))
    y=(spec.rear_radius/c.rear+spec.front_radius/c.front)*.5
    z=(spec.front_axle+spec.rear_axle)/(art_front+art_rear)
    return WIDTH[c.number],y,z


def station(c,rear):
    """Wheel locations in the drawing, before the final reduction."""
    w=ROLLING[c.number]
    return (w[2+rear]/WIDTH[c.number],w[6+rear]/WIDTH[c.number])


def datum(c):
    return {1:.69,8:.516,36:.516,17:.468,28:.54}.get(c.number,0.)*sizes(c)[1]


def calibrate(c):
    # Keep the superellipse body sections, airfoils and glass in their local
    # coordinate systems for projected art. Apply scale directly to each rim
    # so it spins accurately, even for asymmetric slicks and a long chassis.
    import bpy
    from mathutils import Matrix, Vector
    sx,sy,sz=sizes(c)
    spec=ROLLING[c.number]
    for obj in bpy.context.scene.objects:
        if obj.type!='MESH': continue
        if obj.name in ('FrontLeft','FrontRight','RearLeft','RearRight'):
            rear=obj.name.startswith('Rear')
            radius=spec[4+rear]
            k=radius/(c.rear if rear else c.front)
            obj.data.transform(Matrix.Diagonal((sx,k,k,1.)))
            obj.data.update()
            obj.location=Vector(((-1 if obj.name.endswith('Left') else 1)*spec[2+rear],
                                 (-1 if rear else 1)*spec[rear],radius-datum(c)))
        else:
            obj.location*=Vector((sx,sz,sy))
            obj.scale*=Vector((sx,sz,sy))
