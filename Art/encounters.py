"""Rare marine encounters and flight clearances. Engine coordinates in metres (X right, Y up).

The centres are in open water, off all branches of the course. The swimmer
tracks loop in world time and can be seen by every split-screen camera.
Keep schools together and only in the open water between stretches of glass.
"""
from math import cos, sin

# Each line is a single encounter, not a population density. Transform keys
# are consumed by Game/world/specimens.gd, not by a generic object scatterer.
DIVES = {
    # Abyss Run. First city bend, exit from the trench and the later dive.
    "sc2": (
        ("NightBells", (570.2, -217.8, -133.6), 3.06, .16),
        ("BannerFish", (551.9, -73.7, -283.7), .92, 1.77),
        ("MoonRay", (-356.8, -105.9, -502.), 1.37, 0.),
    ),
    # Sunken Grid. The diver can see the patterned back through the spiral.
    "sc1": (
        ("GreenTurtle", (191.4, -94.8, 235.5), 1.26, 0.),
    ),
}


# Cylinder (radius, bottom, top), including local drift, wingspan,
# return arc and roll. Bounds in the same model frame as dive_sites.
ENVELOPES = {
    "NightBells": (7.8, -9.1, 4.5),
    "MoonRay": (34.7, -13.1, 13.1),
    "GreenTurtle": (31.7, -10.2, 10.2),
    "BannerFish": (24.5, -8., 9.6),
}


def dive_sites(key):
    for name,p,r,heading in DIVES[key]:
        c,s = r*cos(heading),r*sin(heading)
        # The two large swimmers ride a rising current. Tilt the plane
        # of travel, so their dorsal pattern is visible from the bend.
        tilt = {"GreenTurtle": .41, "MoonRay": -.44}.get(name, 0.)
        u,v = cos(tilt),sin(tilt)
        yield name, (c*u,c*v,-s, -r*v,r*u,0., s*u,s*v,c, *p)


# A few fixed survey sites in open water. Each retains its original
# centre, scale and orientation, independently of the scatter seed.
# Columns are x, y, z, scaled cosine, scaled sine and scale.
SURVEY = {
    "sc1": (
        (258.778, -54.018887, 44.60805, -0.47254798, -0.87278116, 0.99249613),
        (726.33984, -47.0, 66.15082, -0.03043333, 0.79780054, 0.7983808),
        (1027.1302, -47.0, -140.04984, 0.24568056, -0.84217113, 0.8772749),
        (743.2636, -47.0, -533.9579, 0.6704083, 0.33166388, 0.7479627),
        (250.91783, -47.0, -526.6159, -0.20915985, -0.7274951, 0.75696564),
        (-212.10945, -47.0, -363.01083, -0.05104019, 1.183042, 1.1841425),
        (-202.28268, -47.0, -181.02895, 0.22052191, 0.5991067, 0.6384033),
    ),
    "sc2": (
        (-90.720535, -30.0, -309.74002, 0.71234965, 0.66381115, 0.9736977),
        (-161.09013, -60.854355, -481.8754, -0.77385336, -0.7250465, 1.060444),
        (-524.3117, -30.0, -370.0819, -0.70326316, 0.18315029, 0.72672075),
        (-545.8147, -30.0, -25.3357, 0.4597638, 0.90421844, 1.0143933),
        (-760.9238, -30.0, 21.570036, -0.9036406, -0.4714611, 1.019236),
        (-476.34015, -30.0, 165.27017, -1.0203898, 0.43765846, 1.1102884),
        (-187.57971, -30.0, 133.696, -0.61459696, 1.1001897, 1.260217),
    ),
}


def survey_sites(key):
    for x,y,z,c,s,scale in SURVEY[key]:
        yield (c,0.,-s, 0.,scale,0., s,0.,c, x,y,z)


# Clearances for the swept hulls. Select by centre so a future change in
# scatter order cannot move an unrelated aircraft. Each offset is in metres.
FLIGHT_PATHS = {
    "vc1": {
        "Shuttle": (
            ((-145.63,-41.35,417.12), (0.,18.,0.)),   # intake portal
            ((-173.17,-44.44,643.83), (11.,0.,0.)),   # upper terrace
        ),
    },
    "sp1": {
        "Shuttle": (
            ((306.35,56.04,233.83), (24.75,-24.75,0.)),
            ((-394.07,38.10,76.24), (0.,3.54,-3.54)),
            ((-463.73,16.42,-425.29), (58.69,58.69,0.)),  # above the lock
        ),
        "Orbiter": (
            ((71.77,15.26,-108.59), (-5.66,0.,-5.66)),
            ((603.28,-116.23,-393.18), (0.,22.,0.)),
        ),
    },
    "sp2": {
        "Orbiter": (((-476.65,-29.28,-430.97), (0.,8.,0.)),),
    },
}


def clear_flights(key,groups):
    for name,pairs in FLIGHT_PATHS.get(key,{}).items():
        for start,offset in pairs:
            matching=[row for row in groups[name]
                      if sum((a-b)**2 for a,b in zip(row[-3:],start)) < .01]
            if len(matching)!=1:raise ValueError(f"{key} {name} lost the flight at {start}")
            matching[0][-3:]+=offset
