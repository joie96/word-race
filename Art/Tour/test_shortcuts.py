"""Audit paired 120 Hz physical drives from Game/tests/test_shortcut_time.gd.
Each log is one whole run or a shard selected with --model. Order is irrelevant.
"""
import argparse
import json
from collections import defaultdict
from itertools import product
from math import isfinite
from pathlib import Path
from statistics import median
from typing import NamedTuple

from plan import ROOT
from test_stunt_mix import inventory


class Drive(NamedTuple):
    key: str
    lip: int
    path: int
    car: int
    speed: int
    burst: int


class Times(NamedTuple):
    merge: float
    after: float
    main: float
    ramp: float
    main_hits: int
    ramp_hits: int
    upper: int
    main_fuel: float
    ramp_fuel: float
    grade: int

    def minimum(self):
        return min(self.merge, self.after)


def measured(paths):
    rows = {}
    for path in paths:
        count = 0
        finished = False
        for line in Path(path).read_text(encoding="utf-8-sig").splitlines():
            if line.startswith("SHORTCUTS "):
                finished = line.endswith(" 0 failures") and int(line.split()[6].rstrip(",")) == count
            if not line.startswith("SPLIT "):
                continue
            fields = line.split()
            index = Drive(fields[1], *map(int, fields[2:7]))
            values = Times(*map(float, fields[7:11]), *map(int, fields[11:14]),
                           *map(float, fields[14:16]), int(fields[16]))
            assert index not in rows, ("duplicate", index)
            assert all(map(isfinite, values)), index
            assert values.ramp > 0 and values.main > 0 and values.grade >= 3, index
            assert abs(values.main-values.ramp-values.after) < .00004, index
            assert abs(values.main_fuel-values.ramp_fuel) < .0084, index
            assert (values.ramp_fuel > 0) == bool(index.burst), index
            rows[index] = values
            count += 1
        assert count and finished, ("incomplete trace", path, count)
    return rows


def by_lip(rows):
    groups = defaultdict(list)
    for i, t in rows.items():
        groups[i.key, i.lip].append((i,t))
    return groups


def complete(rows, original):
    groups = defaultdict(set)
    tracks = defaultdict(set)
    clean = set()
    for i, t in rows.items():
        branch = i.key, i.lip, i.path
        groups[branch, i.burst].add((i.car,i.speed))
        tracks[i.key].add(i.lip)
        if t.main_hits == 0 and t.ramp_hits == 0:
            clean.add(branch)
        assert t.minimum() > 1/120, (i,t)
    assert len(groups) == (58 if original else 122)
    grid = set(product(range(37), (62,85,96)))
    for k,v in groups.items():
        assert v == grid, ("vehicle or speed missing", k, grid-v)
    assert {k for k,_ in groups} == clean, "missing clean example"
    for r in inventory(ROOT/'Game/assets/roads'):
        if r["original"] != original:
            continue
        lips = tracks.pop(r["key"],set())
        assert len(lips) == r["locked" if original else "half"], r["key"]
        if not original:
            assert lips == {lip for lip,_,_ in r["margins"]}, r["key"]
    assert not tracks
    print(len(rows), "pairs on",len(by_lip(rows)),"ramps, smallest lead at merge %.4f, after %.4f, median %.4f" %
          (min(t.merge for t in rows.values()),min(t.after for t in rows.values()),
           median(t.after for t in rows.values())))


def verify(reference, classic, tour):
    assert reference.keys() == classic.keys()
    complete(classic, True)
    complete(tour, False)
    required = {k for k,g in by_lip(reference).items() if any(t.minimum()<0 for _,t in g)}
    changed = {(i.key,i.lip) for i,t in classic.items() if reference[i] != t}
    assert changed == required, ("ambiguous corrections",changed-required,required-changed)
    # The through route is the control. A shortcut must never win because
    # a shared lead-in, an obstruction or a change to the main road held it up.
    for i, t in classic.items():
        prev = reference[i]
        assert (t.main,t.main_hits,t.main_fuel) == (prev.main,prev.main_hits,prev.main_fuel), (
            "through route changed",i,prev,t)
    print(len(changed),"original ramps with a measured deficit, all unaffected pairs identical")
    # Keep the original close calls close. Measure this only in the cases
    # which actually lost time before, never against a genuine old shortcut.
    fixes = [t for i,t in classic.items() if reference[i].minimum() < 0]
    if fixes:
        margins = sorted(t.after/t.main for t in fixes)
        p95 = margins[(len(margins)*95-1)//100]
        print(len(classic),"matched main-road times,",len(fixes),"recovered deficits, "
              "median %.3f s (%.2f%%), 95th percentile %.2f%%" %
              (median(t.after for t in fixes),100*median(margins),100*p95))
        assert median(margins) <= .05 and p95 <= .10, "recheck classic shortcut balance"
    for k,g in by_lip(classic).items():
        if k not in required:
            continue
        old = [t.minimum() for _,t in by_lip(reference)[k]]
        delta = [t.after for i,t in g if reference[i].minimum()<0]
        print("%s.%d  %d deficits, worst %.3f, corrected median %.3f" %
              (*k,len(delta),min(old),median(delta)))


SPEED_SWEEP = (67,71,75,79,82,88,92,94)


def sweep_plan(observed):
    """Repeat the narrowest margins between the three regular approach speeds."""
    plan = {}
    for (key,lip),cases in by_lip(observed).items():
        ordered = sorted((t.minimum(),i.car) for i,t in cases if t.minimum()<.25)
        models = list(dict.fromkeys(car for _,car in ordered))[:3]
        if models:
            plan[f"{key}_{lip}"] = models
    return plan


def check_sweep(observed, plan, actual):
    expected = {i._replace(speed=v)
                for i in observed if i.car in plan.get(f"{i.key}_{i.lip}",())
                for v in SPEED_SWEEP}
    assert set(actual) == expected, ("incomplete speed sweep",len(actual),len(expected))
    worst = min((t.minimum(),i) for i,t in actual.items())
    assert worst[0] > 1/120, worst
    print(len(plan),"close ramps,",len(actual),"additional pairs, minimum %.5f s"%worst[0])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("reference", "classic", "tour"):
        parser.add_argument("--"+name, type=Path, nargs="+", required=True)
    parser.add_argument("--write-sweep", type=Path, help="Write the selected ramp and car pairs as JSON")
    parser.add_argument("--sweep", type=Path, nargs="+", help="Check all intermediate speed runs")
    opt = parser.parse_args()
    classic = measured(opt.classic)
    tour = measured(opt.tour)
    verify(measured(opt.reference), classic, tour)
    observed = classic | tour
    plan = sweep_plan(observed)
    if opt.write_sweep:
        opt.write_sweep.write_text(json.dumps(plan,sort_keys=True),encoding="utf-8")
    if opt.sweep:
        check_sweep(observed, plan, measured(opt.sweep))
