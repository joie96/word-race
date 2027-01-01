"""Detect repeated projections in actual neutral-light renders from test_strata.gd.

Remove lighting trends on scales over a few metres and search the correlation
of the residual in 2D (including inclined periods). Zero-pad rather than wrap
at the image border and compensate for the number of overlapping pixels.
Check contrast as well as correlation so a blur isn't counted as a fix.
"""
import argparse
import csv
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "Build" / "Review320"
SAMPLES_PER_METRE = 8
REFERENCE = Path(__file__).with_name("strata_300.csv")


def baseline(path=REFERENCE):
    # Keep the original measurements even when the temporary render folder
    # has been removed. Coordinates are physical course ID and plane index.
    with path.open(encoding="utf-8", newline="") as stream:
        rows = {r["key"]: (float(r["peak"]), float(r["contrast"]), float(r["light"]))
                for r in csv.DictReader(stream)}
    if len(rows) != 24:
        raise ValueError(f"Incomplete reference: {path}")
    return rows


def assess(path):
    image = np.asarray(Image.open(path).convert("L"), dtype=float)
    h, w = image.shape
    assert (h, w) == (128 * SAMPLES_PER_METRE, 192 * SAMPLES_PER_METRE), path
    # Difference from a 4 m moving average, with symmetric boundaries.
    n = 2 * SAMPLES_PER_METRE
    box = np.pad(image, n, mode="reflect").cumsum(0).cumsum(1)
    box = box[2*n:, :] - box[:-2*n, :]
    smooth = (box[:, 2*n:] - box[:, :-2*n]) / (4*n*n)
    detail = image - smooth
    # Linear (non-circular) autocorrelation. Only offsets smaller than half
    # the extent can be candidates, so 50% extra padding on each axis suffices.
    spectrum = np.fft.rfft2(detail, s=(3*h//2, 3*w//2))
    corr = np.fft.irfft2(np.abs(spectrum)**2)
    dx = np.arange(-w//2+1, w//2)[None, :]
    dy = np.arange(h//2)[:, None]
    field = corr[dy, dx] / ((w - np.abs(dx)) * (h - dy))
    norm = float((detail**2).mean())
    field /= max(1.e-6, norm)
    valid = (dx*dx + dy*dy >= (5*SAMPLES_PER_METRE)**2)
    index = np.unravel_index((field * valid).argmax(), field.shape)
    return (float(field[index]), float(detail.std()), float(image.mean()),
            dx[0,index[1]]/SAMPLES_PER_METRE, dy[index[0],0]/SAMPLES_PER_METRE)


def run():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", action="store_true")
    parser.add_argument("--compare", action="store_true")
    parser.add_argument("--folder", type=Path, default=ROOT)
    parser.add_argument("--reference", type=Path, help="Compare new renders with a saved material survey")
    args = parser.parse_args()
    if args.reference and (args.compare or args.before):
        parser.error("--reference is for comparing the new exposures with saved values")
    modes = ["old", "new"] if args.compare else ["old" if args.before else "new"]
    flags = []
    results = []
    for mode in modes:
        stats = {}
        for photo in sorted(args.folder.glob("strata-" + mode + "-*.png")):
            key = photo.stem.split("-", 2)[2]
            peak, contrast, light, x, y = assess(photo)
            print(f"{mode} {key} {peak:5.3f} {x:7.3f} {y:7.3f} m  contrast {contrast:5.2f}  mean {light:5.1f}")
            stats[key] = peak, contrast, light
            if contrast < .8 or light < 12. or light > 248.:
                flags.append((key, "exposure"))
        assert len(stats) == 24, (mode, len(stats))
        peaks = [s[0] for s in stats.values()]
        print(f"{mode} peak  mean {np.mean(peaks):.4f}  median {np.median(peaks):.4f}  max {max(peaks):.4f}")
        results.append(stats)
    if args.compare or not args.before:
        old, new = results if args.compare else (baseline(args.reference or REFERENCE), results[0])
        if old.keys() != new.keys():
            raise ValueError(f"Different samples: {sorted(old.keys() ^ new.keys())}")
        if args.reference:
            delta = np.array([new[key][0] - old[key][0] for key in new])
            print(f"Reference {args.reference.name}, difference in mean peak {delta.mean():+.5f}, "
                  f"largest increase {max(0., delta.max()):.5f}")
        for key,(peak,contrast,light) in new.items():
            previous, detail, mean = old[key]
            if peak > .13 or (previous > .13 and peak > previous*.6):
                flags.append((key, "periodicity", round(peak, 3)))
            if contrast < detail*.68:
                flags.append((key, "lost contrast", round(contrast/detail, 3)))
            if abs(light-mean) > 30.:
                flags.append((key, "brightness"))
    if flags:
        raise SystemExit("Check: " + repr(flags))
    print("Exposure and texture checks passed.")


if __name__ == "__main__":
    run()
