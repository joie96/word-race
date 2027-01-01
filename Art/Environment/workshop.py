"""Wall housings, sockets and cradles matching the in-house race fittings."""
from atelier import Cast,O,X,Y,Z,v,ink,gunmetal,brass,silver,blue,amber,white_lamp,cyan_lamp,porcelain,scarlet


def make():
    # The rail, frame, bolts, indicators and fan use the stage palette.
    # BentFeed, Feeder, Header and the valve are separate atlas parts.
    g=Cast()
    g.plaque(Y*.32,X,Z,[(-2.87,-3.),(-2.2,-3.69),(2.42,-3.69),(2.92,-3.19),
        (2.92,2.77),(2.08,3.69),(-1.96,3.69),(-2.87,2.87)],1.26,gunmetal)
    g.plaque(-Y*.34,X,Z,[(-2.52,-2.87),(-2.17,-3.31),(2.13,-3.31),(2.6,-2.81),
        (2.6,2.7),(1.83,3.26),(-2.11,3.26),(-2.52,2.92)],.19,ink)
    for side in (-1,1):
        p=X*2.7*side
        g.box(p-Y*.36,X*.24,Z*2.76,Y*.31,silver)
        g.box(p-Y*.68,X*.072,Z*1.14,Y*.04,cyan_lamp)
        for z in (-2.32,2.32):
            g.button(p+Z*z-Y*.71,X,Z,.13,.1,brass,6)
        g.box(Z*3.25*side-Y*.63,X*2.24,Z*.34,Y*.35,blue)
        g.box(Z*3.25*side-Y*.98,X*1.51,Z*.082,Y*.024,amber)
    g.fan(v(1.43,-.65,1.97),X,Z,.884,.38,silver,blue,9)
    for x in (-1.84,-.63):
        for z in (-2.69,2.69):
            g.disc(v(x,-.84,z),Z,.422,.53,gunmetal,12)
            g.disc(v(x,-.84,z-.19),Z,.444,.087,amber,12)
    for z in (-2.36,-1.,.58,2.07):
        g.box(v(-.998,-.51,z),X*1.34,Z*.086,Y*.181,silver)
    g.box(v(1.77,-.68,-1.62),X*.51,Z*1.18,Y*.254,porcelain)
    for j in range(5):
        g.box(v(1.77,-.976,-2.41+j*.336),X*.285,Z*.076,Y*.067,scarlet if j==0 else white_lamp if j==4 else ink)
    g.finish("BypassFrame",0)

    # Roll-over lip and restraint bar around three small coolant barrels.
    g=Cast()
    g.box(-Y*1.03-Z*.25,X*2.76,Y*1.66,Z*.25,gunmetal)
    g.box(-Y*2.62-Z*.28,X*2.76,Y*.12,Z*.24,amber)
    for i in (-1,1):
        g.box(X*i*2.58+Z*.38,X*.17,Y*.49,Z*1.97,silver)
        g.beam(v(i*2.58,0,-1.52),v(i*2.58,-2.42,-.33),.17,blue)
        g.box(X*i*2.58-Y*2.44+Z*.61,X*.16,Y*.16,Z*.98,gunmetal)
    g.beam(v(-2.58,-2.43,.97),v(2.58,-2.43,.97),.099,amber)
    for j in range(7):
        g.plaque(v(-2.21+j*.7,-2.77,-.28),X,Z,[(-.22,-.19),(.03,-.19),(.23,.18),(-.02,.18)],.052,ink)
    g.finish("CoolingRack",0)
