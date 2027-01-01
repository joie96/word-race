"""Plant the desert pools on the actual two terrain meshes.

This pass reads the final .scape, including the island and palm shelves.
Stored coordinates are metres. The water material, sand material and the
grass placements share one continuous wetland field, with no projected ring.
Run python -B Art/Tour/wetland.py [--check] after the scenery export.
"""
import json
from pathlib import Path
import struct
import sys
import zlib

import numpy as np

from springs import PLAN, smooth
from test_springs import ASSETS, grid

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "Environment"))
from mesh_table import MeshTable

SOURCES = HERE.parent / "Environment/Watermeadow"
BANK = ASSETS / "Scenery/Shore"
LAKES = [k for k in PLAN if k.startswith("s")]
SIDE = 704
REED, CANE, PAD = 7, 8, 9
# Reserve some banks for sunlight, shells and bare silt.
COVES = {'s03': (121,36), 's04': (156,53), 's05': (75,13), 's07': (85,21)}
# Relative humidity, straw colour, number of breaks in the belt.
BIOME = {"s03": (.07, .19, 3), "s04": (.16, .08, 4),
         "s05": (-.055, .39, 3), "s07": (.00, .30, 5)}


def pieces(asset):
    """Individual unscaled plants. The glTF node offsets form a display row."""
    doc = json.loads((SOURCES / (asset + "_4k.gltf")).read_text("utf-8"))
    data = (SOURCES / (asset + ".bin")).read_bytes()

    def read(key):
        rec = doc["accessors"][key]
        view = doc["bufferViews"][rec["bufferView"]]
        types = {5126: "<f4", 5123: "<u2", 5125: "<u4"}
        count = rec["count"]
        width = {"SCALAR": 1, "VEC3": 3, "VEC2": 2}[rec["type"]]
        assert "byteStride" not in view
        start = view.get("byteOffset", 0) + rec.get("byteOffset", 0)
        return np.frombuffer(data, types[rec["componentType"]], count * width, start).reshape(count, width)

    for node in doc["nodes"]:
        assert not {"matrix", "scale", "rotation"}.intersection(node)
        p = doc["meshes"][node["mesh"]]["primitives"][0]
        attrs = p["attributes"]
        xyz, n, uv = (read(attrs[k]) for k in ["POSITION", "NORMAL", "TEXCOORD_0"])
        faces = read(p["indices"]).reshape(-1, 3)[:, [0, 2, 1]]
        yield xyz.astype(float), n.astype(float), uv, faces.astype(int)


def tuft(parts, ids, seed):
    """Combine the runners into a clump, retaining the complete leaf meshes."""
    rng = np.random.default_rng(seed)
    point, normals, textures, faces = [], [], [], []
    count = 0
    for j, k in enumerate(ids):
        a, b, uv, tri = parts[k]
        phase = j * 2.4 + rng.uniform(-.45, .45)
        u, v = np.cos(phase), np.sin(phase)
        pivot = np.array([u, 0., -v]) * (rng.uniform(.004, .031) if j else 0.)
        rot = np.array([[u, 0., -v], [0., 1., 0.], [v, 0., u]])
        point.append((a @ rot) * (rng.uniform(.74, 1.16) if j else 1.) + pivot)
        normals.append(b @ rot)
        textures.append(uv)
        faces.append(tri + count)
        count += len(a)
    xyz = np.vstack(point)
    xyz /= xyz[:, 1].max()
    # Sink every stem through the common ground contact.
    xyz[:, 1] -= .052
    return xyz, np.vstack(normals), np.vstack(textures), np.vstack(faces)


def shapes():
    runner = list(pieces("grass_bermuda_01"))
    fine = list(pieces("grass_medium_02"))
    assert len(runner) == 21 and len(fine) == 5
    brushes = [(8, 3, 5, 6, 8, 17, 7, 18), (6, 16, 8, 7, 4, 5, 2, 19, 6),
               (9, 4, 7, 5, 18, 8, 13, 16), (12, 8, 6, 14, 3, 7, 8, 17),
               (10, 11, 6, 8, 3, 14, 4)]
    for j, ids in enumerate(brushes):
        yield 0, tuft(runner, ids, 170 + j)
    for j in (0, 2):
        yield 1, tuft(fine, (j,), 83)


def pack_shapes():
    data = bytearray(struct.pack("<4sI", b"WRG1", REED))
    for kind, (v, n, tex, idx) in shapes():
        assert np.isfinite(v).all() and np.max(np.abs(v)) <= 1.1
        assert idx.min() >= 0 and idx.max() < len(v)
        data += struct.pack("<III", kind, len(v), idx.size)
        for a in (v, n, tex, idx):
            data += a.astype("<i4" if a is idx else "<f4").tobytes()
    return data


def noise(x, z, period, seed):
    """World-space seeded value noise, continuous across placement cells."""
    u, v = x / period + 512., z / period + 512.
    i, j = np.floor(u).astype(np.int32), np.floor(v).astype(np.int32)
    a, b = u - i, v - j
    a, b = a*a*(3.-2.*a), b*b*(3.-2.*b)
    rng = np.random.default_rng(seed)
    tile = rng.uniform(-1., 1., (257, 257))
    i, j = i % 256, j % 256
    return ((1.-b) * ((1.-a)*tile[j, i] + a*tile[j, i+1]) +
            b * ((1.-a)*tile[j+1, i] + a*tile[j+1, i+1]))


def stamp(layer, x, z, r, value):
    """A soft individual plant footprint. x and z are pixel-centre coordinates."""
    a, b = max(0, int(x-r)), min(SIDE, int(x+r)+2)
    c, d = max(0, int(z-r)), min(SIDE, int(z+r)+2)
    if a >= b or c >= d:
        return
    dz, dx = np.ogrid[c:d, a:b]
    rr = ((dx - x)**2 + (dz - z)**2) / (r*r)
    local = layer[c:d, a:b]
    np.maximum(local, value * np.clip(1.-rr, 0., 1.)**2, out=local)


def ledge_height(mesh, name, pose, x, z):
    v, f = mesh.geometry(name)
    a, b, c = ((v @ pose[:3] + pose[3])[f]).transpose(1, 0, 2)
    u, w = b-a, c-a
    dx, dz = x - a[:, 0], z - a[:, 2]
    det = u[:, 0]*w[:, 2] - w[:, 0]*u[:, 2]
    ok = np.abs(det) > 1.e-6
    det = np.where(ok, det, 1.)
    s = (dx * w[:, 2] - dz * w[:, 0]) / det
    t = (dz * u[:, 0] - dx * u[:, 2]) / det
    ok &= (s >= 0.) & (t >= 0.) & (s+t <= 1.)
    return (a[:, 1] + s*u[:, 1] + t*w[:, 1])[ok].max(initial=-1.e4)


def shelves(arches, palms, seed):
    """Vegetation below palms on the high ledges overlooking Nile Skyline."""
    if not palms:
        return []
    mesh = MeshTable()
    plants = []
    rng = np.random.default_rng(seed)
    for p in palms:
        dist, name, m = min(((np.linalg.norm((m[3]-p)[::2]), kind, m)
                             for kind, m in arches), key=lambda row: row[0])
        if dist > 3.:
            continue
        top = ledge_height(mesh, name, m, p[0], p[2])
        if abs(top-p[1]) > 2.:
            continue
        for i in range(34):
            a = i * 2.399963 + rng.uniform(-.17, .17)
            r = np.sqrt(.08 + i / 33.) * min(4.4, .49*np.linalg.norm(m[0]))
            x, z = p[::2] + r * np.array([np.sin(a), np.cos(a)])
            y = ledge_height(mesh, name, m, x, z)
            if abs(y-top) > 1.53:
                continue
            plants.append((rng.choice((0, 1, 2, 5)), x, y, z, rng.uniform(.86, 1.64), .55, .28))
    return plants


class Shore:
    def __init__(self, key):
        self.key = key
        meta, self.props, self.floor = grid(key)
        self.row = meta["spring"]
        self.seed = int(key[1:]) * 7549
        self.x, self.water, self.z, self.fx, self.fz, self.w, self.d, self.lip, _ = self.row
        self.quarter = int(max(self.w, self.d) * 1.48 + 28.)
        self.step = self.quarter * 2. / SIDE
        self.wet, self.straw, self.lobes = BIOME[key]
        self.bed_count, self.rafts = COVES[key]
        pts = (np.arange(SIDE) + .5 - SIDE*.5) * self.step
        x, z = np.meshgrid(pts+self.x, pts+self.z)
        self.palms, tops = [], []
        for p in self.props["Palm"][:, 3]:
            if self.chart(p[0], p[2])[0] > 1.52:
                continue
            if p[1] > self.floor(p[0], p[2], 1)+3.:
                tops.append(p)
            else:
                self.palms.append(p)
        rocks = [(kind, m) for kind in ("Stack", "Plateau", "Tor") for m in self.props.get(kind, ())]
        self.hanging = shelves(rocks, tops, self.seed + 11)
        # R = rooted meadow, G = fine patches of green vs straw, B = shade
        # and soil wetness by the palm trunks. A holds the local contact field.
        self.mask = np.zeros((SIDE, SIDE, 4), dtype="<f4")
        radius, theta = self.chart(x, z)
        grove = self.mask[:, :, 2]
        for p in self.palms:
            stamp(grove, *self.pixel(p[0], p[2]), 34./self.step, 1.)
        islands = noise(x,z,24.,self.seed+1)
        sward = noise(x,z,9.3,self.seed+2)
        roots = noise(x,z,3.8,self.seed+3)
        fingers = (.19 * np.sin(theta*self.lobes+self.seed) +
                   .13 * np.sin(theta*(self.lobes*2+1)-self.seed*.7) + .26*islands)
        pasture = .52 + self.wet + fingers*1.35 + .247*sward + .104*roots + .38*grove
        # Some accessible gaps, and a broad, lush downwind side.
        edge = 1.-smooth(1.108, 1.508, radius+.049*roots+.111*sward+.091*islands)
        self.mask[:, :, 0] = edge * smooth(.137, .851, pasture)
        self.mask[:, :, 1] = np.clip(.59 + .31*islands + .26*sward + .23*roots +
                                          .092*noise(x,z,1.4,self.seed+4) + .15*grove,0.,1.)
        self.mask[:, :, 2] *= edge
        # Broad bases, soft for the clustered palms, stony around the spires.
        for p in self.palms:
            stamp(self.mask[:, :, 3], *self.pixel(p[0],p[2]), 7.7/self.step, .87)
        self.rocks = []
        for tag, m in rocks:
            p = m[3]
            if self.chart(p[0],p[2])[0] > 1.52:
                continue
            r = min(np.linalg.norm(m[0]), np.linalg.norm(m[2]))
            if r < 2.:
                continue
            self.rocks.append((p[0],p[2],r))
            stamp(self.mask[:, :, 3], *self.pixel(p[0],p[2]), 1.52*r/self.step, .98)

    def chart(self, x, z):
        x, z = x-self.x, z-self.z
        u, v = (z*self.fx-x*self.fz)/self.w, (x*self.fx+z*self.fz)/self.d
        return np.hypot(u,v), np.arctan2(v,u)

    def pixel(self, x, z):
        return ((x-self.x)/self.step + (SIDE-1)*.5,
                (z-self.z)/self.step + (SIDE-1)*.5)

    def shallows(self, pitch):
        """Stands of Phragmites on shoals and small rafts in their lee.

        Score sites in physical metres on the submerged slopes. A coarse
        wind field picks the sheltered coves. Clumps touch one another
        within a stand but leave long stretches of open water in between.
        """
        rng = np.random.default_rng(self.seed + 153)
        probes = np.arange(-self.quarter*.91,self.quarter*.91,1.31)
        x, z = np.meshgrid(probes+self.x,probes+self.z)
        x += rng.uniform(-.57,.57,x.shape)
        z += rng.uniform(-.57,.57,z.shape)
        radius, theta = self.chart(x,z)
        keep = radius < self.lip
        x, z, theta = (a[keep] for a in (x,z,theta))
        y = self.floor(x,z,pitch)
        depth = self.water - y
        ok = (depth > -1.7) & (depth < 8.6)
        for rx,rz,width in self.rocks:
            ok &= (x-rx)**2+(z-rz)**2 > (width*1.11 + 2.7)**2
        for p in self.palms:
            ok &= (x-p[0])**2+(z-p[2])**2 > 2.4**2
        x, z, y, depth, theta = (a[ok] for a in (x,z,y,depth,theta))
        u, v = self.pixel(x,z)
        grove = self.mask[np.rint(v).astype(int),np.rint(u).astype(int),2]
        breeze = noise(x,z,24.,self.seed+76)
        fine = noise(x,z,8.,self.seed+77)
        lee = (.71*breeze+.23*fine+.21*np.sin(3.*theta+self.seed)
               + .35*grove + rng.uniform(-.06,.06,x.shape))
        slope = np.hypot(self.floor(x+.89,z,pitch)-self.floor(x-.89,z,pitch),
                         self.floor(x,z+.89,pitch)-self.floor(x,z-.89,pitch))/1.78
        plants = []
        occupied = np.zeros(len(x),dtype=bool)
        first = 0
        # Near the water reeds can stand several metres high, particularly
        # on Nile Skyline. A gap between stems leaves the lower fronds in view.
        for reed in (True,False):
            if reed:
                sizes = rng.uniform(3.35,5.25,x.shape) + np.clip(lee,-.7,.74)*1.21
                reach = sizes*.32
                valid = (depth > -1.42) & (depth < .41*sizes) & (slope < .93)
                score = lee - .17*abs(depth-.612) + rng.uniform(-.15,.15,x.shape)
                threshold = .142 - self.wet
            else:
                sizes = rng.uniform(2.23,4.35,x.shape)
                reach = sizes*.905
                valid = (depth > 1.45) & (depth < 7.55)
                # No pad can clip the edge, including the island at the
                # middle of the pond. Sample two concentric footprints.
                for j in range(24):
                    a = j * (np.pi/8.)
                    r = sizes * (1.29 if j<16 else .72)
                    valid &= self.floor(x+r*np.cos(a),z+r*np.sin(a),pitch) < self.water-.39
                score = lee-.077*abs(depth-3.5) + .32*noise(x,z,14.,self.seed+78)
                threshold = .298 - self.wet
            targets = np.flatnonzero(valid & (score>threshold))
            for i in targets[np.argsort(-score[targets],kind="stable")]:
                if occupied[i]:
                    continue
                green = np.clip(.46+.44*lee[i]+rng.uniform(-.19,.25),.11,.98)
                k, base = (CANE,y[i]) if reed else (PAD,self.water)
                plants.append((k,x[i],base,z[i],sizes[i],green,self.straw*.66))
                dist = (x-x[i])**2+(z-z[i])**2
                occupied |= dist < (reach[i]+reach)**2
                if len(plants) >= (self.bed_count if reed else first + self.rafts):
                    break
            if reed:
                first = len(plants)
        return plants

    def select(self, pitch):
        # The same seeds at both pitches, evaluated on the rendered land.
        # A steep edge is banked with damp soil rather than floating bushes.
        r = np.random.default_rng(self.seed + 41)
        cells = np.arange(-self.quarter*.94,self.quarter*.94,1.64)
        x,z = np.meshgrid(cells+self.x,cells+self.z)
        x += r.uniform(-.645,.645,x.shape)
        z += r.uniform(-.645,.645,z.shape)
        rad, _ = self.chart(x,z)
        x,z = x[rad<1.46],z[rad<1.46]
        u,v = self.pixel(x,z)
        u,v = np.rint(u).astype(int), np.rint(v).astype(int)
        m = self.mask[v,u]
        f = lambda i,j: self.floor(x+i,z+j,pitch)
        y = f(0,0)
        t = y - self.water
        slope = np.hypot(f(.75,0)-f(-.75,0), f(0,.75)-f(0,-.75)) / 1.5
        a, b, reed, clump, random_height = r.random((5,len(t)))
        lush, wax, grove = m[:,0], m[:,1], m[:,2]
        edge = 1.-smooth(1.6,4.2,t)
        high = 1.-smooth(3.76,10.25,t+3.46*(.6-wax)-2.4*grove)
        cover = np.clip((lush*.96+grove*.4)*(.57+.86*wax)+.017,0.,.962)
        probability = cover*high*(1.-smooth(.87,1.58,slope)*.98)
        probability *= smooth(-1.26,-.04,t)
        choose = a < probability
        for p in self.palms:
            choose &= (x-p[0])**2 + (z-p[2])**2 > 1.22**2
        for rx,rz,width in self.rocks:
            choose &= (x-rx)**2 + (z-rz)**2 > (.81*width)**2
        tall = b < .1 + edge * (.42+.271*wax)
        kinds = np.where(tall, 2+np.floor(3*clump), np.floor(2*clump)).astype(int)
        kinds[(reed<.125)&~tall] += 5
        kinds[(reed<.036)&tall&(t<2.58)&(wax>.52)&(slope<.82)] = REED
        length = (.872 + .88*random_height + .516*wax) * (1.-.39*smooth(4.5,9.,t))
        length *= np.where(tall,1.68,1.144) * (.918+.24*lush)
        length[kinds==REED] = 2.75+1.6*random_height[kinds==REED]
        length = np.maximum(length,.51-t)
        dry = np.clip(self.straw + .39*smooth(.0,7.,t) + .56*(.5-wax) + .19*(1.-lush),.0,.95)
        live = np.clip(.33*lush+.54*wax+.16*grove,0.,1.)
        return list(zip(kinds[choose], x[choose], y[choose], z[choose],
                        length[choose], live[choose], dry[choose])) + self.shallows(pitch) + self.hanging

    def patch(self, pitch, plants):
        rng = np.random.default_rng(self.seed + 313)
        mask = self.mask.copy()
        batches = {}
        # Separate low, medium and high shelves using a common, shuffled
        # prefix in each batch. No random choices happen during a race.
        cells = {}
        for k,x,y,z,height,green,straw in plants:
            angle = rng.uniform(-np.pi,np.pi)
            width = height*rng.uniform(1.23,1.81) if k not in (2,3,4) else height*rng.uniform(.916,1.46)
            if k==REED:
                width = height * rng.uniform(.98,1.22)/4.38
                height /= 4.38
            elif k==CANE:
                height /= 2.77
                width = height * rng.uniform(.976,1.33)
            elif k==PAD:
                width = height
            u,v = np.cos(angle)*width, np.sin(angle)*width
            bury = height * {REED:.08, CANE:.029, PAD:0.}.get(k,.056)
            values = [u,0.,v,x, 0.,height,0.,y-bury, -v,0.,u,z,
                      green,straw,rng.uniform(0.,1.),rng.uniform(.68,1.18)]
            bucket = (k,int((x-self.x)//138),int((z-self.z)//138))
            cells.setdefault(bucket,[]).append(values)
            if y < self.water+14.:
                r = width * {REED:4.12,CANE:2.17,PAD:1.324}.get(k,.814) + .39
                stamp(mask[:,:,3], *self.pixel(x,z), r/self.step, rng.uniform(.65,.978))
                if k==CANE:
                    stamp(mask[:,:,0], *self.pixel(x,z), r*1.56/self.step, .85)
        for key in sorted(cells):
            rows = np.array(cells[key],dtype="<f4")
            rng.shuffle(rows)
            batches[key] = rows
        return np.round(mask * 255).astype("u1"), batches

    def validate(self, pitch, plants):
        """Clearance on all branches, including the back of the rock towers."""
        from sky_lanes import parse
        _, raw = parse(ASSETS / "roads" / (self.key+".road"))
        road = raw.reshape(-1,15).astype(float)
        dist = np.linalg.norm(road[:,(0,2)]-np.array([self.x,self.z]),axis=1)
        k,x,y,z,height,green,straw = np.array(plants).T
        delta = y-self.water
        error = y-self.floor(x,z,pitch)
        assert np.isfinite(plants).all()
        assert np.count_nonzero(delta < 0) > 40 and np.count_nonzero(delta > 3.) > 120
        assert np.min(delta+height*np.where(k==REED,.89,.891)) > .14
        raft = k==PAD
        assert np.all(error[raft] > 1.44) and np.all(delta[raft]==0.)
        grounded = ~raft & (np.arange(len(k))<len(plants)-len(self.hanging))
        assert np.all(abs(error[grounded]) < .02)
        assert np.all(delta[k==CANE] < 1.43) and np.any(delta[k==CANE]<-.59)
        # Contain the complete clump, including its crown and displacement.
        # Compare with the swept lane at each road frame, not the centre line.
        spread = np.array([.50,.87,.53,.43,.33,.52,.73,.77,.94,1.25])[k.astype(int)]
        margin = np.where(k<PAD,np.where(k<CANE,1.81,1.06),1.)
        radius = np.hypot(height*margin*spread, height*np.where(raft,.08,1.))+.84
        gap = np.inf
        for row in road[dist < self.quarter*1.22]:
            near = ((abs(y-row[1]) < 22.) & (abs(x-row[0]) < row[9]+20.) &
                    (abs(z-row[2]) < row[9]+20.))
            if not near.any():
                continue
            vector = np.stack((x[near],y[near],z[near]),axis=1)-row[:3]
            lateral = np.abs(vector @ np.cross(row[3:6], row[6:9]))-row[9]
            normal = vector @ row[6:9]
            vertical = np.maximum(0.,np.maximum(-normal,normal-7.))
            length = np.maximum(0., np.abs(vector @ row[3:6])-3.)
            clearance = np.hypot(np.hypot(length,np.maximum(0.,lateral)),vertical) - radius[near]
            gap = min(gap, np.min(clearance))
        assert gap > 1., (self.key,pitch,"plant on course",gap)
        print(self.key,pitch,"underwater roots",np.count_nonzero(delta<0),"lane clearance",round(gap,1))

    def pack(self, verify=False):
        source = ASSETS / "Scenery" / (self.key+'.scape')
        crc = zlib.crc32(source.read_bytes())
        out = bytearray(struct.pack("<4sII4f", b"WRO2", SIDE, crc, self.x, self.z,
                                    .5/self.quarter, self.water))
        for pitch in (1,2):
            plants = self.select(pitch)
            if verify:
                self.validate(pitch, plants)
            mask, batches = self.patch(pitch, plants)
            kinds = np.bincount([int(p[0]) for p in plants], minlength=PAD+1)
            assert np.all(kinds>0) and len(plants)>400, (self.key,kinds)
            assert np.count_nonzero(mask[:,:,3])>2000
            payload = bytearray(mask.tobytes())
            payload += struct.pack("<I", len(batches))
            for (k,_,_), rows in batches.items():
                payload += struct.pack("<II", int(k), len(rows))
                roots = rows[:,(3,7,11)]
                radius = np.hypot(rows[:,0],rows[:,2]) * {REED:3.4,CANE:1.91}.get(k,1.28)
                up = rows[:,5]
                ext = np.stack((radius, up, radius),axis=1)
                low, high = roots-ext, roots+ext
                low[:,1] = roots[:,1] - up*(.46 if k in (REED,CANE) else .18)
                high[:,1] = roots[:,1] + up*{REED:4.44,CANE:2.8,PAD:.125}.get(k,1.)
                payload += np.array([low.min(axis=0), high.max(axis=0)],dtype="<f4").tobytes()
                payload += rows.tobytes()
            zipped = zlib.compress(payload, 5)
            out += struct.pack("<II", len(zipped),len(payload)) + zipped
            print(self.key,pitch,"plants",len(plants),"silver",kinds[REED],"reed",kinds[CANE],
                  "pads",kinds[PAD],"cliff",len(self.hanging),
                  "groups",len(batches),"<= %.2f MiB"%(len(zipped)/1048576),flush=True)
        return out


def main():
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--folder", type=Path, default=BANK)
    options = parser.parse_args()
    target = options.folder
    if not options.check:
        target.mkdir(parents=True,exist_ok=True)
    for name in ["tufts",*LAKES]:
        payload = pack_shapes() if name=="tufts" else Shore(name).pack(options.check)
        dst = target / (name+".shore")
        if options.check:
            if payload != dst.read_bytes():
                raise SystemExit("Outdated wetland data for "+name)
        else:
            dst.write_bytes(payload)
    print("Oasis groundcover, two terrain pitches, four basins, all brush assets OK.")


if __name__=="__main__":
    main()
