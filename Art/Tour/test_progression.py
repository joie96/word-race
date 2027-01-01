"""Audit cup variety against the driving surface and the shipped menu.
A mixed series should actually change pace repeatedly. A graduated series
should climb in bands, not simply put the longest circuit last.
"""
import argparse
from collections import Counter, defaultdict
from pathlib import Path
import json
from statistics import mean

from challenge import ratings, stages
from plan import (ROOT, QUALIFIERS, CLASSIC_ORDER, STYLES, RACES_PER_CUP,
                  championships, calendar, load)
from race_lines import survey_all


def exported(name):
    source = (ROOT / 'Game/core/world_tour.gd').read_text(encoding='utf-8')
    data = source.split(f'const {name} := [', 1)[1].split('\n]', 1)[0].strip()
    return json.loads('[' + data.removesuffix(',') + ']')


def verify(log=None):
    tracks = load()
    cups = championships()
    active = [i for group in calendar(tracks) for i in group]
    values = ratings()
    bands = stages(values)
    names = ['Wildcard'] + [cup.profile for cup in cups]
    assert exported('CLASSIC') == CLASSIC_ORDER
    assert exported('ACTIVE') == active
    assert exported('PROFILES') == names and exported('DEMAND') == bands
    assert len(set(active)) == len(values) == 8 * RACES_PER_CUP == 56
    assert set(values) == {k for c in cups for k in c.keys}
    assert set(names[1:]) == {'Rookie', 'Pro', 'Elite', 'Wildcard'}
    assert [(c.number,c.profile) for c in cups if c.number not in QUALIFIERS] == [(1,'Rookie'), (3,'Wildcard')]
    assert Counter(names[1:])['Wildcard'] >= 2
    assert len(set(tuple(g) for g in bands)) == len(bands)
    assert all(1 <= level <= 5 for group in bands for level in group)
    bends = {row['track']: row for row in survey_all(ROOT/'Game/assets/roads')}
    assert all(r['forks'] for key,r in bends.items() if key not in STYLES)
    positions = dict(zip(CLASSIC_ORDER, bands[0], strict=True))
    for group, levels in zip(calendar(tracks), bands[1:], strict=True):
        assert len(levels) == RACES_PER_CUP
        assert all(positions.get(i, level) == level for i,level in zip(group, levels))
    scores = defaultdict(list)
    # A longer race alone should never be enough to create a harder series.
    technical = ratings(endurance=False)
    controls = defaultdict(list)
    by_car = defaultdict(list)
    samples = None
    if log is not None:
        from test_steering import readings
        samples = readings(log)
        assert set(samples) == set(values)
        models = {row[0] for row in next(iter(samples.values()))}
        assert len(models) == 5
        assert all(len(rows) == 5 and {r[0] for r in rows} == models for rows in samples.values())
    for cup,levels in zip(cups, bands[1:], strict=True):
        profile = cup.profile
        score = mean(values[key] for key in cup.keys)
        scores[profile].append(score)
        controls[profile].append(mean(technical[key] for key in cup.keys))
        if profile == 'Wildcard':
            changes = [b-a for a,b in zip(levels, levels[1:])]
            assert set(levels) == {1, 2, 3, 4, 5}, cup.name
            assert 0 not in changes and sum(d<0 for d in changes) >= 2, cup.name
            assert sum(a*b < 0 for a,b in zip(changes, changes[1:])) >= 4
            assert max(levels[:4]) == 5 and levels[-1] >= 4
        else:
            assert levels == sorted(levels) and levels[0] < levels[-1], cup.name
            if profile == 'Rookie':
                assert levels[1] == 1 and levels[-1] <= 3 and mean(levels) < 2
            elif profile == 'Pro':
                assert levels[1] <= 2 and levels[-1] in (3, 4) and 2 <= mean(levels) <= 3.2
            else:
                assert levels[-2:] == [5, 5] and levels[-3] >= 4 and mean(levels) >= 3.5
        details = ''
        if samples is not None:
            # Independent validation, using actual input from five car builds.
            # Not used to set a single rating in challenge.py.
            rows = [row for key in cup.keys for row in samples[key]]
            for model in models:
                # The pilot samples the steering input at 15 Hz.
                by_car[profile, model].append(sum(row[3] for row in rows if row[0] == model) / 15)
            hard = mean(by_car[profile, model][-1] for model in models)
            changes = sum(row[6] for row in rows) / len(models)
            minutes = sum(row[10] for row in rows) * 3 / (60 * len(models))
            details = f'   {hard:.1f} s firm   {changes:.1f} changes   {minutes:.1f} min at three laps'
        print(f'{cup.name:14} {profile:10} {levels}   {score:.1f}{details}')
    for easy,hard in [('Rookie', 'Pro'), ('Pro', 'Elite')]:
        assert max(scores[easy]) + 3 < min(scores[hard]), (easy,hard)
        assert max(controls[easy]) < min(controls[hard]), (easy, hard, 'without endurance')
        if samples is not None:
            for model in models:
                assert max(by_car[easy, model]) < min(by_car[hard, model]), (easy, hard, model)
    if samples is not None:
        print('Technical scores and all five individual steering traces agree on the tier ordering')
    print('56 courses, 9 consistent calendars, 0 failures')


if __name__ == '__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--log', type=Path, help='Output of test_stick_load.gd --all')
    verify(args.parse_args().log)
