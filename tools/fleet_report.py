"""Build the vehicle reference from a successful test_ratings log."""
import argparse
import json
from pathlib import Path
import re
import sys
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'Art'))
from fleet import CARS, CHASSIS, ORDER, PROFILES, TEAMS, WEIGHT

STYLES = {
    'Touring': 'All-rounder',
    'Light': 'Lightweight',
    'Aero': 'Race Car',
    'Drift': 'Drift',
    'Muscle': 'Muscle Car',
    'Truck': 'Heavyweight',
    'Speed': 'Sprint',
}


class Metrics(NamedTuple):
    speed: float
    stop: float
    acceleration: float
    radius: float
    tank: float
    ring: float
    duration: float
    boosted: float


def measurements(path: Path):
    log = path.read_text(encoding="utf-8-sig")
    if "ERROR:" in log or not re.search(r'^Ratings \d+ checks, 0 failures$', log, re.M):
        raise ValueError(f"No successful garage benchmark in {path}")
    samples = {}
    for line in log.splitlines():
        if line.startswith("BENCH "):
            _, model, *data = line.split()
            key = int(model)
            if key in samples:
                raise ValueError(f"Duplicate row for {key}")
            samples[key] = Metrics(*map(float, data))
    if set(samples) != set(ORDER):
        raise ValueError("Missing or unexpected garage measurements")
    for i, row in samples.items():
        if row.duration <= 0 or row.boosted <= row.speed:
            raise ValueError(f"Inconsistent measurements for {CARS[i].name}")
    return samples


def cars(log: Path):
    samples = measurements(log)
    generated = (ROOT / 'Game/race/fleet.gd').read_text(encoding='utf-8-sig')
    block = generated.split("const RATINGS := ", 1)[1]
    if json.JSONDecoder().raw_decode(block)[0] != [c.ratings._asdict() for c in CARS]:
        raise ValueError("Run python Art/fleet.py and test_ratings again")
    for i in ORDER:
        model = CARS[i]
        base = PROFILES[i]
        yield dict(id=i, name=model.name, number=str(model.number).zfill(2) if model.number else '★',
                   style=STYLES[CHASSIS[base]], team=TEAMS[model.team], weight=WEIGHT[base],
                   ratings=model.ratings, metrics=samples[i])


def fmt(value, digits=1):
    return f"{value:.{digits}f}"


def markdown(rows, version):
    lines = [f"# Car comparison · World Race {version}", "",
        "Press **Tab**, press **View** on an Xbox controller, or click **Compare** in the garage to pin a car. "
        "Change teams with LB and RB or Page Up and Page Down. Each difference is relative to the pinned car.", "",
        "## Which car fits your style?", "",
        "- **Snapfire** turns quickly and tends to lift over crests at speed.",
        "- **Ton Breaker** needs more room in turns. It holds its line under contact and recovers NitroX under braking.",
        "- **Afterhours** slides easily. A larger drift angle earns more NitroX.",
        "- **Double Barrel** is fast and needs a long braking zone. **Undertow** brakes harder at the same weight.",
        "- **Starburn** launches quickly and sustains long boosts. Its weight and wheelbase call for early turn-in.", "",
        "## Garage ratings", "",
        "The five performance ratings range from 1 to 6 and stay fixed across races. "
        "Weight ranges from 1 to 7. At level 5 and above, braking from high speed partially refills the tank. "
        "Ghost 36 drives like Snapfire, and Jawbreaker drives like Overcrank.", ""]
    for team in TEAMS:
        lines += [f"### {team}", "",
                  "| No. | Car | Style | Speed | Braking power | Acceleration | Handling | NitroX | Weight |",
                  "| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |"]
        for row in rows:
            if row["team"] != team:
                continue
            fields = [row['number'], row['name'], row['style'], *row['ratings'], row['weight']]
            lines.append("| " + " | ".join(map(str, fields)) + " |")
        lines.append("")
    lines += ["## Driving tests", "",
        "Tests run the game physics at 120 Hz with steering assist off and no opponents. "
        "Speed is the straight-line maximum. Acceleration starts at rest and ends at 200 km/h. "
        "Braking distance starts at 200 km/h and excludes reaction time. "
        "Turning radius is measured after half a second at full lock following an approach at about 266 km/h. "
        "All distances use in-game meters.", "",
        "The NitroX test starts at top speed with a full tank. Boost duration measures continuous use until empty. "
        "Ring yield excludes combo bonuses.", "",
        "| Car | Speed km/h | 0–200 s | Braking m | Radius m | Tank NX | NX per ring | Boost s | Boosted km/h |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for row in rows:
        a = row['metrics']
        fields = [row['name'], fmt(a.speed), fmt(a.acceleration, 2), fmt(a.stop), fmt(a.radius),
                  fmt(a.tank, 0), fmt(a.ring, 2), fmt(a.duration, 2), fmt(a.boosted)]
        lines.append("| " + " | ".join(fields) + " |")
    lines += ["", "## Sources", "",
        "The five ratings cover speed, braking, acceleration, handling, and NitroX. "
        "Reefline GT has a more balanced setup for beginners. Every car offers variable-duration NitroX. "
        "World Race has its own mass, chassis, and performance tuning.", "",
        "Measurements come from the Godot [ratings test](../Game/tests/test_ratings.gd). "
        "See [fleet.py](../Art/fleet.py) for the car ratings."]
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, default=ROOT / 'Build/test_ratings.out')
    args = parser.parse_args()
    version = re.search(r'config/version="(\d+\.\d+)', (ROOT/'Game/project.godot').read_text(encoding='utf-8'))[1]
    output = ROOT / f"Build/Cars-{version}.md"
    rows = list(cars(args.log))
    output.write_text(markdown(rows, version), encoding='utf-8')
    print(f"{len(rows)} vehicles, {len(rows)} measurements, {output.name}")


if __name__ == '__main__':
    main()
