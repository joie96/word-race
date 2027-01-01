"""Measure abrupt local changes while varying only the projected LOD threshold.

Run Game/tests/drive_view.gd with --test --study --solo --clean --lod=pass1
and course,car,metre markers. For example, 41,16,85 4,16,-54@1. Restrict
the capture to a disposable QA folder. A label starting with "ultra"
probes a smaller pixel-error threshold. It does not change window size.
Each exposure is 768x432 RGB. Use --study (1536x864) for comparison with
the baseline, or --uhd (3840x2160) to check native switches. Both sizes
are low-pass filtered. Two identical exposures measure the moving
background. A 4% change in projected size is small enough to reveal sudden
replacements. The quad plan only includes separate on-road camera poses.

python -B Art/Environment/test_lod.py --plan standard
python -B Art/Environment/test_lod.py pass1 [--reference | --against previous]
"""
import argparse
import csv
import json
from pathlib import Path
import re
import numpy as np

ROOT = Path(__file__).resolve().parents[2] / "Build" / "Review320"
SHAPE = (14, 432, 768, 3)


def compare(path, quadrants=False):
    if path.stat().st_size != np.prod(SHAPE):
        raise ValueError(f"{path.name} incomplete")
    images = np.memmap(path, dtype=np.uint8, mode="r", shape=SHAPE)
    direct = np.abs(np.diff(images.astype(np.int16), axis=0)).max(axis=3)
    raw = direct[[0, -1]].max(axis=0)
    d = np.maximum(0, direct[1:-1] - raw)
    result = local_change(d)
    result["noise"] = int((raw > 16).sum())
    if quadrants:
        # Only P1's switch threshold changes. Do not mix the edges of
        # neighbouring views in the filter near the viewport dividers.
        seats = []
        for y in (0, 216):
            for x in (0, 384):
                sub = d[:, y + 12:y + 204, x + 12:x + 372]
                seats.append(local_change(sub, cell=12))
        result['views'] = seats
    return result


def local_change(d, cell=24):
    # Ignore subtle quantisation. 48 px windows sliding by half a width
    # keep a small but high-contrast switch visible in the final metric.
    n, h, w = d.shape
    patch = np.maximum(0, d - 12).reshape(n, h // cell, cell, w // cell, cell).sum((2, 4))
    window = patch[:, 1:, 1:] + patch[:, :-1, 1:] + patch[:, 1:, :-1] + patch[:, :-1, :-1]
    step, y, x = np.unravel_index(window.argmax(), window.shape)
    return dict(patch=round(float(window.max() / (2 * cell)**2), 3),
                u=int((x + 1) * cell), v=int((y + 1) * cell), index=int(step + 2),
                mean=round(float(d.mean()), 5), changed=int((d > 24).sum()),
                peak=int((d > 24).sum((1, 2)).max()), bright=int((d > 60).sum()), pmax=int(d.max()))


def label(s):
    if not re.fullmatch(r"[a-zA-Z0-9_]+", s):
        raise argparse.ArgumentTypeError("Use a simple capture label")
    return s


def reference(fine, native=False):
    if fine and native:
        raise ValueError("The ultra probe already models the 4K threshold. Use an ordinary label for --uhd.")
    series = "native" if native else ("fine" if fine else "standard")
    with Path(__file__).with_name("lod_340.csv").open(newline="", encoding="utf-8") as file:
        poses = {f"{r['course']}-{r['car']}-{r['marker']}": float(r["patch_340"])
                 for r in csv.DictReader(file) if r["sample"] == series}
    if len(poses) != (74 if fine else 167):
        raise ValueError(f"Incomplete LOD baseline for {series}")
    return poses


def plan(fine, quad=False):
    # One argument per road and car. Preserve the marker order of the capture.
    groups = {}
    for key in reference(fine):
        course, car, marker = key.split("-", 2)
        if not quad or not marker.startswith("-"):
            groups.setdefault((course, car), []).append(marker)
    return [",".join((*pair, *markers)) for pair, markers in groups.items()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("label", type=label, nargs="?")
    parser.add_argument("--plan", choices=("standard", "fine", "quad"), help="Print recorded drive_view.gd marker groups")
    comparison = parser.add_mutually_exclusive_group()
    comparison.add_argument("--reference", action="store_true", help="Compare patch scores with the saved 3.4.0 survey")
    comparison.add_argument("--against", type=label)
    comparison.add_argument("--quad", action="store_true", help="Inspect each view separately in a 4-player capture")
    parser.add_argument("--folder", type=Path, default=ROOT)
    parser.add_argument("--limit", type=float, default=6.)
    parser.add_argument("--count", type=int)
    args = parser.parse_args()
    if args.plan:
        print(*plan(args.plan == "fine", args.plan == "quad"), sep="\n")
        return
    if not args.label:
        parser.error("Choose a capture label or --plan")
    result = {}
    native = None
    for path in sorted(args.folder.glob(args.label + "-*.frames")):
        uhd = "-uhd-check-" in path.name
        if native is None:
            native = uhd
        if uhd != native:
            raise ValueError("Do not mix native and standard resolutions in the same survey")
        key = path.stem.split("-check-")[-1]
        if key in result:
            raise ValueError(f"duplicate view {key}")
        result[key] = compare(path, args.quad)
    if not result or (args.count is not None and len(result) != args.count):
        raise ValueError(f"Unexpected number of views: {len(result)}")
    output = args.folder / (args.label + "-lod.json")
    output.write_text(json.dumps(result, indent=1) + "\n")
    print(len(result), "views | median mean P97 max")
    previous = None
    if args.against:
        previous = json.loads((args.folder / (args.against + "-lod.json")).read_text())
        if set(result) != set(previous):
            raise ValueError("Both runs must use exactly the same viewpoints")
    for stat in ["noise", "mean", "changed", "peak", "bright", "patch"]:
        for name, run in ((args.against, previous), (args.label, result)):
            if not run:
                continue
            a = np.array([v[stat] for v in run.values()])
            print(name, stat, *np.array([np.median(a), a.mean(), np.quantile(a, .97), a.max()]).round(5))
    if args.quad:
        for i in range(4):
            scores = [v['views'][i] for v in result.values()]
            patch = np.array([s["patch"] for s in scores])
            print(f"P{i+1} patch", *np.array([np.median(patch), patch.mean(),
                                                np.quantile(patch, .97), patch.max()]).round(5),
                  "changes", sum(s['changed'] for s in scores))
    if args.reference:
        old = reference(args.label.startswith("ultra"), native)
        if set(result) != set(old):
            raise ValueError("Current images do not match the saved camera positions")
        scores = np.array(list(old.values()))
        print("3.4.0 patch", *np.array([np.median(scores), scores.mean(), np.quantile(scores, .97), scores.max()]).round(5))
        delta = {key: result[key]["patch"] - value for key, value in old.items()}
        worst_key = max(delta, key=delta.get)
        print("Largest change from 3.4.0", worst_key, round(delta[worst_key], 3))
    worst = sorted(result, key=lambda k: -result[k]["patch"])
    for key in worst[:12]:
        row = result[key]
        print(key, row["u"], row["v"], "step", row["index"], "patch", row["patch"])
    if result[worst[0]]["patch"] > args.limit:
        raise SystemExit("Local jump exceeds limit")


if __name__ == "__main__":
    main()
