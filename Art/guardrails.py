"""Fit visible guards to exposed road edges and map open pavement in both directions.

A .road still contains all original centre, width, bank and jump samples.
This pass needs only those samples. It can run at export or update just the
junction data of an existing WRG2 file with --write. Distances are in metres.
"""
import argparse
from pathlib import Path
import json
import struct
import numpy as np


DEST = Path(__file__).resolve().parents[1] / "Game/assets/roads"


def runs(mask):
    selected, = np.nonzero(mask)
    if not len(selected):
        return
    for part in np.split(selected, np.nonzero(np.diff(selected) > 1)[0]+1):
        yield int(part[0]), int(part[-1])


def dot(a, b):
    return np.einsum("ij,ij->i", a, b)


class Deck:
    def __init__(self, link, data, index):
        self.index = index
        self.link = link
        self.n = int(link["count"])
        self.length = float(link["length"])
        self.step = self.length / (self.n-1)
        self.pos = data[:, :3]
        self.forward = data[:, 3:6]
        self.up = data[:, 6:9]
        self.right = np.cross(self.forward, self.up)
        self.width = np.repeat(data[:, 9:10], 2, axis=1)
        for i, left, right in link.get("trim", []):
            self.width[i] -= [left, right]
        self.base_width = self.width.copy()
        self.rise = np.zeros((self.n, 11))
        for row, *heights in link.get("apron", []):
            self.rise[row] = heights
        self.bank = np.abs(data[:, 10])
        self.bias = data[:,13]
        self.old = data[:, 11:13]
        self.visible = np.ones_like(self.old)
        self.active = not link["air"] and not link["wall"]
        self.overlaps = []
        self.edges = []
        self.box = self.pos.min(0), self.pos.max(0)

    def project(self, points):
        # First use the nearest station as a hint. Intersect the actual
        # cross section next. A sharp turn deforms longitudinal distances.
        rows = [np.argmin(((group[:, None, :]-self.pos)**2).sum(2), axis=1)
                for group in np.array_split(points, 1+len(points)//64)]
        t = np.concatenate(rows).astype(float)
        for _ in range(7):
            i = np.minimum(t.astype(int), self.n-2)
            weight = (t-i)[:, None]

            def lerp(values):
                return values[i]+(values[i+1]-values[i])*weight

            diff = points-lerp(self.pos)
            along = dot(diff, lerp(self.forward))
            t = np.clip(t+along/self.step, 0., self.n-1)
        x = dot(diff, lerp(self.right))
        left, right = lerp(self.width).T
        u = np.clip(10.*(x+left)/(left+right), 0., 10.)
        j = np.minimum(u.astype(int), 9)
        profile = lerp(self.rise)
        h = profile[np.arange(len(t)), j]*(1.-u+j)+profile[np.arange(len(t)), j+1]*(u-j)
        return t*self.step, left+x, right-x, dot(diff, lerp(self.up))-h, along

    def edge(self, side):
        w = (side*2.-1.)*self.width[:, side]
        return self.pos+self.right*w[:, None]+self.up*self.rise[:, side*10, None]

    def infill(self, decks):
        # The guide of a lower road was inset as much as five metres
        # to clear the upper ramp. Cover hairline gaps between the two
        # flat decks using just that inset. Never move a centre, shoulder
        # on the outside of a fork, ramp, bank or either jump endpoint.
        self.link.pop("infill", None)
        if not self.link.get("trim"):
            return
        for source in self.link["before"][:1]:
            branches = decks[source].link["after"]
            i = branches.index(self.index)
            for neighbour in (i-1, i+1):
                if not 0<=neighbour<len(branches):
                    continue
                other = decks[branches[neighbour]]
                if other.link["action"]!="ramp":
                    continue
                side = int(neighbour>i)
                row = np.arange(self.n)
                clip = np.zeros(self.n)
                for j, left, right in self.link["trim"]:
                    clip[j] = right if side else left
                row = row[(clip>.08) & (row*self.step<170.) & (self.old[:, side]<.999)]
                if not len(row):
                    continue
                s, left, right, height, ahead = other.project(self.edge(side)[row])
                gap = -left if side else -right
                possible = (gap>-.12) & (gap<.86) & (np.abs(height)<.135) & (np.abs(ahead)<.09)
                extension = np.zeros(self.n)
                extension[row[possible]]=np.maximum(.0, gap[possible]+.11)
                # Retain gentle shoulders at the end of the expansion.
                for j in np.nonzero(extension)[0]:
                    extension = np.maximum(extension, extension[j]-np.abs(np.arange(self.n)-j)*self.step*.115)
                for j in np.nonzero(extension)[0]:
                    value = round(min(max(0.,clip[j]-.01),extension[j]),4)
                    if value<=.0:
                        continue
                    self.width[j,side]+=value

    def flare(self, peers, root, merge, side):
        # The survey narrows some tight bends independently. At a shared
        # node the outside rail must continue at the incoming width, and
        # must follow the union of the two decks all the way to the split.
        # Only the outside shoulder moves. Do not straighten the guides.
        j = -1 if merge else 0
        if np.linalg.norm(root.pos[-1-j]-self.pos[j])>.05:
            return
        rows = np.arange(min(self.n//2, 1+int(48./self.step)))
        distance = rows*self.step
        if merge:
            rows = self.n-1-rows
        # Respect the bend-radius limit used by roads.py. Widening a
        # tight inside turn to the trunk width would fold it back over
        # itself. Blend the common section to the narrower throat instead.
        throat = min(root.width[-1-j,side], self.width[j,side])
        for deck in [root]+peers:
            at_end = merge != (deck is root)
            order = np.arange(deck.n)
            if at_end:
                order = order[::-1]
            difference = deck.width[order[0],side]-throat
            if difference<=.0001:
                continue
            t = np.clip(np.arange(deck.n)*deck.step/min(31., deck.length*.44), 0., 1.)
            deck.width[order,side] -= difference*(1.-t*t*(3.-2.*t))
        delta = np.zeros(len(rows))
        rim = self.edge(side)[rows]
        for other in peers:
            if other is self:
                continue
            s, left, right, height, ahead = other.project(rim)
            axes = other.right[np.rint(s/other.step).astype(int)]
            cosine = dot(axes, self.right[rows])
            margin = right if side else left
            hit = ((np.abs(height)<.20) & (np.abs(ahead)<.16) &
                   (cosine>.72) & (margin>.01) & (margin<3.))
            delta[hit] = np.maximum(delta[hit], margin[hit]/cosine[hit]+.03)
        if not delta.any():
            return
        # Approach the required envelope gradually, including a bend
        # whose furthest point is between the two nodes.
        for k in np.nonzero(delta)[0]:
            delta[k:] = np.maximum(delta[k:], delta[k]-.175*(distance[k:]-distance[k]))
        delta[0] = 0.
        rounded = np.convolve(np.pad(delta, 2, mode="edge"), [1,4,6,4,1], "valid")/16.
        delta[1:-1] = np.maximum(delta[1:-1], rounded[1:-1])
        curve = np.abs(dot(np.gradient(self.forward, axis=0),self.right))/self.step
        capacity = .86/np.maximum(curve[rows],.001)-self.width[rows,side]
        self.width[rows,side] += np.minimum(delta,np.maximum(0.,capacity))

    def clear_ramp(self, ramp, side):
        # Where two parallel edges remain superposed as one road rises,
        # recess only the lower edge. Keep the ramp and landing intact.
        rows = np.flatnonzero((np.arange(self.n)*self.step < 170.) & (self.old[:,side]<1.))
        if not len(rows):
            return
        s, left, right, height, ahead = ramp.project(self.edge(side)[rows])
        margin = left if side else right
        crossing = ((margin>.24) & (margin<1.2) & (height<-.18) &
                    (height>-1.) & (np.abs(ahead)<.16) & (s>ramp.length-37.))
        if not crossing.any():
            return
        start = rows[crossing][0]*self.step
        x = np.arange(self.n)*self.step-start
        t = np.clip(np.minimum((x+16.)/16., (38.-x)/21.), 0., 1.)
        self.width[:,side] -= (margin[crossing].max()+.065)*t*t*(3.-2.*t)

    def match(self, decks, side):
        # Inspect the inside face of the guard, including the cutbacks at
        # ramp feet. The old masks provide conservative search intervals.
        sign = side*2-1
        rim = self.edge(side)
        candidates = np.nonzero(self.old[:, side] < 1.)[0]
        if not len(candidates):
            return
        open_edge = np.zeros(self.n, dtype=bool)
        maps = []
        siblings = set()
        for source in self.link["before"]:
            siblings.update(decks[source].link["after"])
        merging = set()
        for target in self.link["after"]:
            merging.update(decks[target].link["before"])
        for other in decks:
            if other is self or not other.active:
                continue
            if other.index in self.link["after"] or other.index in self.link["before"]:
                continue
            lo, hi = other.box
            row = candidates[np.all((rim[candidates] > lo-15.) & (rim[candidates] < hi+15.), axis=1)]
            if not len(row):
                continue
            s, from_left, from_right, height, ahead = other.project(rim[row])
            margin = np.minimum(from_left, from_right)
            across = from_left if side else from_right
            # A road above the bonnet or underneath a ramp is not a
            # connection. A gap to a turnout is a real lip, even on a flat.
            permitted = (margin > .015) & (np.abs(height) < .20) & (np.abs(ahead) < .16)
            if other.index in siblings or other.index in merging:
                # The outer faces of nearly coincident ribbons coincide
                # at the common node. Keep just the outermost profile.
                if other.index in siblings:
                    order = decks[self.link["before"][0]].link["after"]
                    inward = sign*(order.index(other.index)-order.index(self.index)) > 0
                    near = row*self.step < min(42., self.length*.48)
                    permitted[near] = inward & (across[near] >= -.08) & (np.abs(height[near])<.20)
                if other.index in merging:
                    order = decks[self.link["after"][0]].link["before"]
                    inward = sign*(order.index(other.index)-order.index(self.index)) > 0
                    near = self.length-row*self.step < min(42., self.length*.48)
                    permitted[near] = inward & (across[near] >= -.08) & (np.abs(height[near])<.20)
            mask = np.zeros(self.n, dtype=bool)
            mask[row[permitted]] = True
            for lo, hi in runs(mask):
                if lo == hi:
                    mask[lo] = False
                    continue
                # Project a short segment at a time for a reliable hint,
                # including roads that intersect twice on a single link.
                indices = list(range(lo, hi, 8)) + [hi]
                values = np.interp(indices, row, s)
                maps.append([side, other.index, lo, hi, [round(float(x), 3) for x in values]])
            open_edge |= mask
        # A merge may feed a second paired split without a full row
        # between them. The apron then runs uninterrupted through the
        # node, and a one-row island would form a spike across its exit.
        if self.n>3 and open_edge[-2] and not open_edge[-1]:
            if len(self.link["after"])==1:
                out = decks[self.link["after"][0]]
                incoming = out.link["before"]
                if self.index == incoming[-1 if side else 0] and out.old[0, side] < .01:
                    open_edge[-1] = True
        self.overlaps.extend(maps)
        for a,b in runs(open_edge):
            self.visible[a:b+1, side] = 0.
            for k, direction in [(a,-1), (b,1)]:
                if 0 <= k+direction < self.n:
                    self.bevel(decks, side, k, direction, rim, maps)

    def bevel(self, decks, side, a, direction, rim, maps):
        # A fixed fade on the final open row can leave over a metre of
        # rail on the other road. Fit the emergence point *between* rows.
        b = a+direction
        fraction = .0
        for edge, i, start, end, hints in maps:
            if edge!=side or not start<=a<=end:
                continue
            _, left, right, y, _ = decks[i].project(rim[[a,b]])
            d0,d1 = np.minimum(left,right)
            # Crossing another deck in height is not a flat fork.
            f = np.clip(d0/(d0-d1),0.,1.) if d0>d1 else 1.
            if abs(y[1])>.20 and abs(y[1])>abs(y[0]):
                f = min(f, np.clip((.20-abs(y[0]))/(abs(y[1])-abs(y[0])),0.,1.))
            fraction = max(fraction,f)
        # Match the actual top of the mesh to the road at that fraction.
        # The tyre contact threshold is just above it. Keep a short taper
        # even if a divider starts almost exactly on a vertex.
        for j, dist in ((a,-fraction),(b,1.-fraction)):
            level = 1.-(.757-self.bias[j])/1.49
            value = round(float(np.clip(level+.48*dist,0.,1.)),5)
            self.visible[j,side] = min(self.visible[j,side],value) if j==b else value

    def annotate(self):
        delta = np.round(self.width-self.base_width, 4)
        rows = [[int(j), int(side), float(delta[j,side])] for j,side in zip(*np.nonzero(delta))]
        if rows:
            self.link["infill"] = rows
        for side in range(2):
            for a,b in runs(self.old[:, side]!=self.visible[:, side]):
                self.edges.append([side, a, self.visible[a:b+1, side].tolist()])
        for name, rows in (("lips", self.edges), ("overlaps", self.overlaps)):
            self.link.pop(name, None)
            if rows:
                self.link[name] = rows


def fit(head, packed):
    decks = []
    data = np.frombuffer(packed, dtype="<f4").reshape(-1,15).astype(float)
    start = 0
    for index, link in enumerate(head["links"]):
        end = start+int(link["count"])
        decks.append(Deck(link, data[start:end], index))
        start = end
    assert start == len(data)
    for deck in decks:
        deck.infill(decks)
    for root in decks:
        if not root.active:
            continue
        for merge, key in [(False, "after"), (True, "before")]:
            peers = [decks[k] for k in root.link[key]]
            if len(peers)<2 or not all(p.active for p in peers):
                continue
            for side in range(2):
                peers[-side].flare(peers, root, merge, side)
            if not merge:
                for a,b in zip(peers, peers[1:]):
                    if a.link["action"]=="ramp" and b.link["action"]!="ramp":
                        b.clear_ramp(a,0)
                    if b.link["action"]=="ramp" and a.link["action"]!="ramp":
                        a.clear_ramp(b,1)
    for deck in decks:
        if deck.active:
            for side in range(2):
                deck.match(decks, side)
            deck.annotate()
    return decks


def validate(decks, wall_profile):
    """Fail on broken outer rails, folded shoulders or rails over another lane."""
    base = wall_profile[2]
    for road in decks:
        if not road.active:
            continue
        tangent = .5*(road.forward[1:]+road.forward[:-1])
        for side in range(2):
            rim = road.edge(side)
            label = f"road {road.index} {'LR'[side]}"
            # Use the same exposed height as the guard mesh, allowing the
            # first few centimetres of the tapered nose at the contact seam.
            top = .757-1.49*(1.-road.visible[:, side])-road.bias
            exposed = top > .074
            step = dot(np.diff(rim, axis=0), tangent)
            if np.any((step < road.step*.1) & (exposed[:-1] | exposed[1:])):
                raise ValueError(f"{label} doubles back")
            if exposed[-1] and road.link["after"]:
                other = decks[road.link["after"][-side]]
                if (other.active and other.visible[0, side] > .53 and
                        np.linalg.norm(road.pos[-1]-other.pos[0]) < 1.):
                    gap = np.linalg.norm(rim[-1]-other.edge(side)[0])
                    if gap > .05:
                        raise ValueError(f"{label} to {other.index} leaves a {gap:.3f} m gap")
            # An eight can cross an unrelated section far from its graph
            # neighbours. Use the complete 3D bounding boxes on this track.
            for other in decks:
                if other is road or other.link["air"]:
                    continue
                lo, hi = other.box
                mask = exposed & np.all((rim >= lo-14.) & (rim <= hi+14.), axis=1)
                if not mask.any():
                    continue
                station, left, right, y, along = other.project(rim[mask])
                if other.link["wall"]:
                    # Only the flat part is a second horizontal driving lane.
                    lift = np.interp(station/other.step, np.arange(other.n), other.bank)
                    if other.link["wall"] < 0:
                        left -= base*lift
                    else:
                        right -= base*lift
                depth = np.minimum(left, right)
                inside = ((depth > .13) & (y > -.71) & (y < .97) & (np.abs(along) < .16)
                          & (station > .1) & (station < other.length-.1))
                if inside.any():
                    raise ValueError(f"{label} protrudes {depth[inside].max():.3f} m into road {other.index}")


def load(file):
    raw = file.read_bytes()
    assert raw[:4]==b"WRG2"
    n = 8+struct.unpack_from("<I",raw,4)[0]
    return json.loads(raw[8:n]), raw[n:]


def update(file, write=False, strict=False):
    head, packed = load(file)
    decks = fit(head, packed)
    if strict:
        validate(decks, head["wall_profile"])
    meta = json.dumps(head, separators=(",",":")).encode()
    contents = b"WRG2"+struct.pack("<I",len(meta))+meta+packed
    if write:
        file.write_bytes(contents)
    if strict and file.read_bytes()!=contents:
        raise ValueError(f"{file.name}: junction data is stale")
    return decks


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--write",action="store_true")
    cli.add_argument("--strict",action="store_true")
    args=cli.parse_args()
    for path in sorted(DEST.glob("*.road")):
        roads=update(path,args.write,args.strict)
        changes=sum(int(np.sum(r.old!=r.visible)) for r in roads if r.active)
        print(path.stem, len(roads), "roads,", sum(len(r.overlaps) for r in roads), "crossings,", changes, "guard samples adjusted")
