"""Turbo strips for the World Tour's steering hairpins, in local road metres."""
import math
import numpy as np


# Extra lines through the near-level hairpins with no field in the
# bend or at its exit. Hand-place these clear of bollards, ring strings,
# gates and upcoming forks. Keep both exits reachable at speed.
# Row = road, station, lateral distance from the centre of the deck.
EXITS = {
    'w08': [(6, 215., 1.10)],
    'w09': [(6, 611., -1.15), (6, 1065.619, -2.), (19, 415., -1.25)],
    'u05': [(12, 1418., .45)],
    'u10': [(29, 401., -.90)],
    's04': [(18, 553., 1.35)],
    's07': [(15, 151., 1.20)],
    'j04': [(5, 331., .65)],
    'j08': [(3, 145., .95), (9, 1015., .75)],
    'j09': [(12, 506., -1.60)],
    'j10': [(4, 996., 1.35), (23, 340., 0.)],
    'o06': [(0, 1262., -.4), (6, 560., 1.55)],
    'o07': [(19, 885., 1.35)],   # Outer Ring, inside exit opposite the outside cone
    'o08': [(23, 297., 1.20)],
    'o10': [(6, 334., 0.), (16, 844.014, 0.)],
    'v03': [(9, 276., 0.)],
    'v04': [(2, 332., 0.)],
    'v10': [(7, 212., 0.), (7, 1934., -1.)],
    'c02': [(0, 537., 1.25)],
    'c06': [(23, 218., 1.)],
    'c09': [(6, 194., 1.45)],
    'c10': [(30, 139., -1.20), (30, 330., 1.20)],
}


def crown(edge, start, end, sense):
    """Find the reversal on the final road, after shortening and resampling.

    The two feet can be at different altitudes. Interpolating the change of
    grade gives the real apex even if one of the vertical legs is longer.
    """
    m = edge.metric
    a, b = [int(abs(m-s).argmin()) for s in (start, end)]
    radius = .5 * np.linalg.norm((edge.xyz[b]-edge.xyz[a])[[0, 2]])
    grade = sense * edge.forward[:, 1]
    top = a + int(np.argmax(sense * edge.xyz[a:b, 1]))
    i = top if grade[top] > 0 else top-1
    assert grade[i] > 0 >= grade[i+1], (edge.id, start, end)
    apex = m[i] + (m[i+1]-m[i]) * grade[i]/(grade[i]-grade[i+1])
    hand = -sense * np.sign(edge.right[top, 1])
    return apex, radius, hand


def space(target, low, high, rings):
    """Keep the arrow clear of a ring. In a dense string, centre it in a gap."""
    assert low <= high, (target, low, high)
    candidates = [min(high, max(low, target))]
    for s in rings:
        candidates.extend([s-15., s+15.])
    candidates.extend((a+b)*.5 for a, b in zip(rings, rings[1:]))

    def cost(s):
        gap = min((abs(s-v) for v in rings), default=100.)
        return abs(s-target) + 3.8*max(0., 15.-gap) if gap >= 6.7 else math.inf

    best = min((s for s in candidates if low <= s <= high), key=cost)
    assert math.isfinite(cost(best)), (target, low, high)
    return best


def approach(entry, foot, previous, rings, tight):
    # Choose the two stations together. A long string can make one
    # position look clear but put the second directly under a ring.
    first = entry - np.arange(124., 210.)
    # A ring string can run over the foot. A whole-metre grid would
    # sometimes land a few centimetres outside its only usable gap.
    mids = [(a+b)*.5 for a, b in zip(rings, rings[1:]) if 124 <= entry-(a+b)*.5 < 210]
    first = np.append(first, mids)
    gap = np.arange(63., 95.)
    last = first[:, None] + gap
    valid = (first[:, None] >= max(foot-10., previous+64.)) & (last <= entry-(77. if tight else 48.))

    def penalty(group):
        if not rings:
            return 0.
        clearance = np.abs(group[..., None]-rings).min(axis=-1)
        return np.where(clearance >= 6.7, 12.*np.maximum(0., 15.-clearance), np.inf)

    cost = (abs(first[:, None]-(entry-176.)) + 1.5*abs(gap-74.)
            + penalty(first[:, None]) + penalty(last))
    assert np.any(valid & np.isfinite(cost)), (entry, foot)
    i, j = np.unravel_index(np.argmin(np.where(valid, cost, np.inf)), cost.shape)
    return first[i], last[i, j]


def place(rb, graph, pads):
    # Run after the ordinary distribution. Do not feed any new random
    # choices back into rings, obstacles, relay timers or alternate routes.
    for i, s, x in EXITS.get(rb.route.key, ()):
        pads.append([s, x, i])
    for i, (kind, a, b) in rb.tricks.items():
        if kind not in ('cliff', 'well'):
            continue
        edge = graph.links[i]
        apex, radius, hand = crown(edge, a, b, 1 if kind == 'cliff' else -1)
        arc = math.pi*.5*radius
        rings = sorted(s for s, x, j in graph.rings if i == j and abs(x) < 4.5)
        # Six classic turns: two centre strips about 74 m apart. Measure
        # from turn-in, so a larger arc never consumes the braking zone.
        if kind == 'cliff':
            previous = max((s for s, _, j in pads if i == j and s < a), default=0.)
            first, second = approach(apex-arc, a, previous, rings, radius < 30.)
        else:
            # In a dip, help the car climb out instead of accelerating
            # downhill straight into the braking zone.
            # Leave 53 m before the top transition: cars already lift
            # off the surface there at full speed on Hurricane Alley.
            exit_s = apex+arc
            limit = b-53.
            first = space(exit_s+39., exit_s+36., min(exit_s+55., limit-63.), rings)
            second = space(first+74., first+63., min(limit, first+88.), rings)
        for s in (first, second):
            pads.append([round(float(s), 3), 0., i])
        if radius > 30.:
            # Feed power back in as steering unwinds, on the inside line.
            # Leave an unboosted lane on each side for a wider approach.
            s = space(apex+1.10*radius, apex+.82*radius, apex+1.43*radius, rings)
            pads.append([round(float(s), 3), 1.25*float(hand), i])
