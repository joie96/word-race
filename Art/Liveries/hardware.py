"""Mounting and wheel choices by permanent door number, independent of garage order.

The tuples pair a wheel casting with a list of parts and their fabrication
dimensions in metres. Slots 2–4 change the silhouette. No physics data.
"""
# Wheels: 0 rally mesh, 1 turbofan, 2 forged five, 3 spun disc,
# 4 hollow Y, 5 off-road beadlock, 6 centre lock, 7 art deco sunburst.
# wing foot width/2, depth fraction, span/2, rise, style (0 GT, 1 double, 2 swept)
# fins spacing/2, depth fraction, rise, chord
# lights longitudinal position, half track, number (0 for light bar)
# dam chord half-span, elevation, style (0 street, 1 GT, 2 open wheel)
# sill bottom, depth; pipes elevation, count; scoop longitudinal position, width/2
# guard headlamp centre height, count; ducktail spacing, depth fraction, rise
# diffuser back sill height, width/2, number of fences
# gills: intake y, centre z, chord, height, blade count
# sliders: step z, depth; rollbar: front y, foot x, back y, rise
# louvers: centre y, bank x, half span, pitch, blade count
# endplates: wing y, edge x, z, drop. airbox: block x, y, z, drawing scale.
# One row per build: subtle, sport and complete. All three are independent.
PARTS = {
     1: (  # Reefline GT – keep the surfboards free.
        (4, ('pipes',.629,2)),
        (1, ('sill',.415,.14), ('dam',.87,.392,0)),
        (7, ('lights',.60,.53,4), ('guard',.79,2), ('sliders',.481,.167))),
     2: (  # Cutback
        (6, ('sliders',.265,.164)),
        (4, ('dam',.82,.198,1)),
        (5, ('lights',.19,.43,0), ('guard',.55,2), ('rollbar',-1.397,.815,-2.324,.747))),
     3: (  # Undertow
        (2, ('louvers',1.79,.396,.141,.118,4)),
        (0, ('scoop',.04,.255), ('sill',.178,.10)),
        (1, ('diffuser',.304,.79,6), ('dam',.884,.176,1), ('gills',-.093,.545,.754,.358,3))),
     4: (  # Far Strider
        (0, ('dam',1.049,.135,1)),
        (5, ('lights',-.47,.53,0), ('guard',.615,2)),
        (4, ('wing',.57,.79,.99,.31,2), ('sliders',.275,.141), ('louvers',1.66,.431,.175,.119,4))),
     5: (  # Pipe Dream
        (2, ('dam',.867,.165,0)),
        (1, ('sill',.169,.126)),
        (6, ('fins',.66,.768,.382,.58), ('dam',.91,.193,1), ('gills',-.197,.53,.748,.392,2))),
     6: (  # Forty Below
        (0, ('duck',.871,.812,.14)),
        (7, ('guard',.52,4)),
        (2, ('wing',.57,.794,.97,.285,2), ('louvers',1.485,.384,.132,.105,4), ('dam',.937,.171,1))),
     7: (  # Sunlance
        (0, ('gills',-.26,.524,.546,.309,2)),
        (3, ('fins',.683,.79,.279,.58)),
        (6, ('wing',.5,.80,.99,.378,1), ('dam',.935,.166,1), ('sill',.162,.114))),
     8: (  # Snapfire
        (6, ('fins',.625,.763,.234,.438)),
        (0, ('dam',.82,.242,1), ('sill',.201,.13)),
        (4, ('wing',.54,.824,.943,.322,0), ('gills',-.133,.537,.667,.297,3),
            ('louvers',1.461,.433,.148,.113,4), ('dam',.872,.224,0))),
     9: (  # Crossdraft
        (1, ('pipes',.338,2)),
        (6, ('sill',.165,.125), ('dam',.79,.16,0)),
        (3, ('diffuser',.271,.735,5), ('fins',.685,.781,.312,.533), ('gills',-.025,.529,.676,.394,2))),
    10: (  # Vector X12
        (7, ('gills',-.15,.535,.667,.291,2)),
        (1, ('scoop',-.058,.207), ('dam',.82,.178,0)),
        (4, ('sill',.153,.11), ('diffuser',.267,.86,6), ('endplates',-2.229,1.065,1.302,.184), ('dam',.935,.166,1))),
    11: (  # Afterhours
        (2, ('pipes',.346,2)),
        (0, ('sill',.142,.11), ('dam',.85,.158,1)),
        (6, ('scoop',-.238,.276), ('diffuser',.308,.79,5),
            ('louvers',1.445,.383,.146,.119,4), ('gills',-.015,.475,.716,.357,3))),
    12: (  # Street Comet
        (4, ('gills',-.118,.472,.643,.347,3)),
        (3, ('dam',.83,.167,1)),
        (0, ('wing',.548,.818,.976,.39,1), ('pipes',.31,2), ('sill',.16,.112))),
    13: (  # Airstrike
        (6, ('dam',.918,.179,0)),
        (1, ('fins',.68,.78,.39,.61)),
        (7, ('wing',.51,.797,.987,.394,2), ('dam',.937,.19,1), ('gills',-.162,.492,.667,.325,2))),
    14: (  # Wild Colt
        (7, ('louvers',1.446,.431,.149,.124,4)),
        (2, ('sill',.183,.13), ('pipes',.28,2)),
        (6, ('duck',.846,.819,.178), ('dam',.929,.2,1), ('gills',-.045,.505,.696,.358,3))),
    15: (  # Boltfang
        (3, ('pipes',.319,3)),
        (6, ('dam',.825,.164,1)),
        (1, ('wing',.591,.802,.98,.408,1), ('sill',.142,.111), ('gills',-.329,.588,.561,.311,2))),
    16: (  # Xyron
        (1, ('sill',.159,.107)),
        (4, ('fins',.646,.773,.29,.538)),
        (7, ('wing',.47,.819,1.05,.339,0), ('dam',.959,.156,1), ('gills',-.128,.463,.696,.369,2))),
    17: (  # Double Barrel
        (7, ('duck',.734,.807,.145)),
        (2, ('wing',.576,.799,.91,.257,2)),
        (1, ('fins',.64,.77,.24,.431), ('dam',.74,.417,2), ('pipes',.423,3))),
    18: (  # Flashpoint
        (7, ('pipes',.461,2)),
        (3, ('dam',.872,.23,2)),
        (2, ('wing',.225,.693,.945,.412,1), ('gills',-.672,.549,.768,.311,3), ('dam',.992,.298,2))),
    19: (  # Kitehawk
        (1, ('pipes',.303,2)),
        (4, ('sill',.167,.106)),
        (3, ('wing',.66,.799,.928,.255,2), ('gills',-.12,.534,.859,.378,3), ('dam',.872,.168,1))),
    20: (  # Starburn
        (3, ('gills',-.201,.498,.847,.371,2)),
        (6, ('dam',.813,.223,1)),
        (1, ('sill',.19,.127), ('diffuser',.419,.745,6), ('pipes',.392,3))),
    21: (  # Piston Riot
        (6, ('sill',.155,.109)),
        (2, ('dam',.824,.16,1)),
        (4, ('fins',.712,.796,.325,.59), ('gills',-.046,.555,.739,.367,3), ('dam',.908,.177,0))),
    22: (  # Octane Eight
        (0, ('endplates',-2.28,1.217,1.413,.158)),
        (5, ('dam',.969,.259,2)),
        (3, ('diffuser',.327,.804,5), ('sill',.217,.14), ('airbox',.669,-.232,.979,.766))),
    23: (  # Kaze RS
        (1, ('louvers',1.623,.427,.158,.119,5)),
        (0, ('sill',.15,.122), ('dam',.872,.171,1)),
        (4, ('scoop',-.093,.246), ('diffuser',.294,.814,6), ('gills',-.082,.541,.819,.428,3))),
    24: (  # Torchline
        (2, ('pipes',.298,3)),
        (1, ('scoop',-.234,.228), ('sill',.15,.105)),
        (7, ('dam',.818,.153,0), ('diffuser',.291,.78,5),
            ('louvers',1.48,.402,.156,.118,4), ('gills',-.062,.519,.713,.321,3))),
    25: (  # Overcrank
        (6, ('pipes',.354,2)),
        (5, ('lights',.476,.5,4)),
        (0, ('sill',.175,.12), ('guard',.57,2), ('rollbar',-1.451,.859,-2.194,.719))),
    26: (  # Sixteen Red
        (2, ('gills',-.433,.561,.635,.248,3)),
        (7, ('dam',.605,.243,0)),
        (3, ('fins',.367,.679,.325,.438), ('pipes',.423,3), ('airbox',0.,1.063,1.041,.899))),
    27: (  # Trickster
        (6, ('dam',.907,.213,1)),
        (2, ('pipes',.302,3)),
        (4, ('wing',.699,.793,1.014,.378,0), ('sill',.174,.118), ('gills',-.103,.656,.736,.409,3))),
    28: (  # Ton Breaker
        (0, ('scoop',1.33,.291)),
        (5, ('guard',1.,4)),
        (1, ('lights',-.36,.573,5), ('pipes',.444,2), ('rollbar',-1.182,.853,-2.058,.699))),
    29: (  # Big Bore 460
        (6, ('gills',-.336,.515,.414,.295,2)),
        (0, ('pipes',.274,2), ('dam',.79,.176,0)),
        (2, ('duck',.827,.816,.224), ('sill',.151,.116), ('dam',.88,.184,1))),
    30: (  # Dragstrip GT
        (7, ('gills',-.179,.54,.697,.342,2)),
        (3, ('dam',.64,.292,2)),
        (6, ('wing',.227,.745,.906,.328,0), ('pipes',.375,3), ('dam',.828,.252,2))),
    31: (  # Mach Rush
        (3, ('pipes',.389,3)),
        (2, ('guard',.547,2)),
        (7, ('scoop',.84,.223), ('fins',.472,.727,.255,.417), ('dam',.645,.243,2))),
    32: (  # Vortex V8
        (6, ('gills',-.131,.59,.647,.353,3)),
        (1, ('dam',.865,.154,1)),
        (4, ('sill',.154,.121), ('diffuser',.257,.768,6), ('pipes',.389,2))),
    33: (  # Daredevil
        (0, ('gills',-.382,.587,.428,.289,2)),
        (2, ('pipes',.461,3)),
        (7, ('duck',.823,.817,.178), ('sill',.223,.126), ('dam',.928,.236,1))),
    34: (  # Nightform
        (7, ('sill',.199,.121)),
        (6, ('dam',.875,.233,1)),
        (3, ('fins',.609,.805,.263,.485), ('gills',-.135,.532,.675,.342,2), ('dam',.911,.209,0))),
    35: (  # Torque Beat
        (0, ('duck',.826,.864,.152)),
        (7, ('pipes',.281,2)),
        (6, ('wing',.546,.803,.969,.359,0), ('dam',.926,.182,1), ('louvers',1.529,.443,.169,.13,4))),
    36: (  # Ghost 36
        (3, ('gills',-.043,.503,.779,.363,2)),
        (4, ('fins',.656,.778,.322,.432)),
        (1, ('wing',.604,.821,1.,.352,1), ('dam',.93,.246,1), ('pipes',.336,3))),
     0: (  # Jawbreaker
        (5, ('sliders',.268,.163)),
        (6, ('guard',.679,4)),
        (7, ('lights',.435,.48,0), ('sill',.16,.124), ('rollbar',-1.443,.809,-2.146,.819))),
}
