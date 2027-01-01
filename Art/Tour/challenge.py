"""Course challenge from the shipped racing surface, independent of AI, player
results and calendar order. This is a relative design scale for this game.
The driving line supplies steering and endurance. Optional routes contribute
decisions and precision, not extra lap distance.
"""
from bisect import bisect_right
from plan import ROOT, STYLES, CLASSIC_ORDER, calendar, load
from race_lines import survey_all
from steering_study import survey
from track_study import collect

BANDS = (35., 46., 52., 59.)


def unit(value, low, high):
    return min(1., max(0., (value - low) / (high - low)))


def score(steer, bends, network, *, endurance=True):
    km = steer["lap"] / 1000
    # 45 points for steering. Changes of pitch in a loop are not steering.
    steering = (15 * unit(steer["mean"], 290, 480)
                + 12 * unit(steer["firm"], 21, 41)
                + 9 * unit(steer["pairs"] / km, 1, 4.4)
                + 9 * unit((bends["pins"] + .55 * bends["tight"]) / km, .24, 1.58))
    # 30 points for precision and manoeuvres. Use all ground links on both
    # sides of a fork in numerator and denominator for width and orientation.
    solid = network["solid"]
    precision = (7 * unit(network["narrow"] / solid, .015, .145)
                 + 4 * unit((network["upsidedown"] + network["upright"]) / solid, 0, .157))
    tasks = (1.1 * network["jumps"] + 1.6 * network["walls"]
             + .84 * network["forks"] + .4 * network["locked"])
    action = 8 * unit(tasks / km, .6, 3.8) + 11 * unit(tasks, 1, 16)
    # 25 points for the sustained attention required over one lap.
    workload = 15 * unit(km, 2.4, 10) + 10 * unit(km * steer["mean"], 600, 4000)
    return round(float(steering + precision + action + (workload if endurance else 0)), 1)


def grade(value):
    return 1 + bisect_right(BANDS, value)


def ratings(folder=ROOT/'Game/assets/roads', *, endurance=True):
    steering = survey(folder)
    bends = {row['track']: row for row in survey_all(folder)}
    network = {row['key']: row for row in collect(folder)}
    assert steering.keys() == bends.keys() == network.keys()
    return {k: score(steering[k], bends[k], network[k], endurance=endurance) for k in steering}


def stages(values=None):
    if values is None:
        values = ratings()
    library = STYLES + [c.key for c in load()]
    return [[grade(values[library[i]]) for i in group]
            for group in [CLASSIC_ORDER, *calendar()]]
