"""Publish the paired frames from the in-game camera and the surface lab.

This is a record of two particular rendering passes. It cannot be made from
the final shaders alone. After cleaning the raw frames, the finished HTML
contains the two intact source files of every pair.
"""
import argparse
import base64
import hashlib
import io
import json
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
BUILD = HERE.parents[1] / "Build"
NAME = "SurfaceComparison-3.1.0.html"

# Physical station and graph edge. Compare the same 3.1 road, camera, tyre
# placement and paint, even if the course did not exist in this form in 3.0.
SCENES = [
    ("ed2", "Pyramid Dash", "Moving dunes", "11-16-4266@19",
     "The former bands on the right of the turn have given way to individual wind ripples. The slope to the left of the pyramid also alternates between fine and coarse patches."),
    ("ic2", "Frostfall Rim", "Icefall", "9-16-4429@27",
     "The cliff beyond the arrows alternates between icy ledges, snow, and bare rock. Bright inclusions vary in size."),
    ("clng", "Volt Vault", "Canyon at night", "0-16-2595@11",
     "Beams on the right wall reveal the rock layers. Cracks taper off at different heights."),
    ("c02", "Copper Gorge", "Red sandstone", "86-16-1433@4",
     "Lighter rock layers break up along the sides of the cutting, particularly on the right wall."),
    ("vj1", "Wildwood", "Below the canopy", "14-16-3095@19",
     "Look right of the gate from the crest to see larger moss patches on the hillside. The lab view removes canopy shadows for comparison."),
    ("u03", "Crest Rider", "Above the water", "27-16-2800@17",
     "Long wave crests separate into smaller groups on the left of the bridge. Moving waves cast shifting bands of light on the water."),
    ("sc2", "Abyss Run", "View through the tube", "7-16-955@0",
     "The seafloor passes under the glass shortly after the dive. Pale sand patches lie between the rocks. The changes here are subtler than at the coast."),
    ("v07", "Cinder Coil", "Glowing crust", "81-16-1908@5",
     "Hot fissures alternate with cooled plates of different sizes on the right of the steep climb. The cracks follow the rock around the edges."),
]

PLANES = [
    ("sand", "Dune sand", "ed2", "11-0", "Sand ripples follow the wind, changing direction and fading into hollows."),
    ("schnee", "Snowfield", "ic2", "09-0", "Open areas and snow hollows form larger continuous shapes while retaining fine grain."),
    ("moos", "Mossy rock", "vj2", "06-1", "Moss covers selected bands of rock. The light layers stay aligned even on a vertical face."),
    ("erde", "Canyon floor", "clng", "00-0", "Red dust gathers in irregular patches. The old material repeated roughly every 25.5 meters."),
    ("kalk", "Pale sandstone", "ed2", "11-1", "Layers stretch farther across the wall. Fine nicks and pale weathering marks break up the long horizontal lines."),
]


def pair(source, before, after, **info):
    images = []
    sizes = []
    for path in (source / before, source / after):
        raw = path.read_bytes()
        with Image.open(io.BytesIO(raw)) as im:
            sizes.append(im.size)
            mime = Image.MIME[im.format]
            im.verify()
        images.append("data:" + mime + ";base64," + base64.b64encode(raw).decode("ascii"))
    assert sizes[0] == sizes[1] and images[0] != images[1], info["key"]
    return dict(info, size=list(sizes[0]), frames=images)


def pairs(source):
    for key, name, feature, station, text in SCENES:
        f = "check-" + station + ".jpg"
        after = "calm-" if key in ("u03", "sc2", "v07") else "after-"
        yield pair(source, "study-" + f, after + f, key=key, track=key,
                   group=0, title=name, label=feature, text=text)
    yield pair(source, "pine-before-6000.png", "pine-after-4959.png",
               key="fichte", track="ic2", title="Snowy spruce", label="46.56 m away", group=1,
               text="At this distance, a single detail transition used to remove almost three quarters of the bright pixels on the spruce. Snow is now visible all the way to the top. Both views show the same tree at the same distance and lighting.")
    for key, name, course, frame, text in PLANES:
        yield pair(source, "strata-old-" + frame + ".png", "strata-new-" + frame + ".png",
                   key=key, track=course, title=name, label="192 × 128 m", group=2, text=text)


def verify(path, source=None):
    raw = path.read_text(encoding="utf-8")
    payload = raw.split('<script id="pairs" type="application/json">', 1)[1].split('</script>', 1)[0]
    items = json.loads(payload)
    assert len(items) == len(SCENES) + len(PLANES) + 1
    assert len({p["key"] for p in items}) == len(items)
    unique = set()
    for item in items:
        assert len(item["frames"]) == 2
        for data in item["frames"]:
            blob = base64.b64decode(data.split(",", 1)[1], validate=True)
            unique.add(hashlib.sha256(blob).digest())
            with Image.open(io.BytesIO(blob)) as photo:
                photo.load()
                assert list(photo.size) == item["size"] and photo.width >= 1500
    assert len(unique) == 2 * len(items)
    if source:
        for a, b in zip(items, pairs(source), strict=True):
            assert a == b
    print(path, len(items), "pairs,", len(unique), "different full frames")


def publish(source, out):
    template = (HERE / "terrain_review.html.in").read_text(encoding="utf-8")
    items = list(pairs(source))
    doc = template.replace("/*PAIRS*/", json.dumps(items, ensure_ascii=False, separators=(",", ":")))
    temp = out.with_suffix(".html.part")
    temp.write_text(doc, encoding="utf-8")
    verify(temp, source)
    temp.replace(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=BUILD / "Review310")
    parser.add_argument("--out", type=Path, default=BUILD / NAME)
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args()
    if args.verify:
        verify(args.out)
    else:
        publish(args.source, args.out)
