"""Fit and check the existing hanging ferns against the racing surface.

A leaf can enter the driving corridor during the fold into the next level of
detail even if the primary mesh is clear. Rotate only the affected rosettes
in their pots. Neither the supports nor any vertex of the course moves.
"""
from pathlib import Path
import math
import sys
import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
from plant_sweep import Road
from rock_garden import safe
from setting import ASSETS, Setting


def facing(road, original):
    def clear(m):
        return safe(road, "Ferns", "Worlds", m.astype(float))
    if clear(original):
        return original, 0
    for i in range(5, 181, 5):
        for turn in (i, -i):
            rad = math.radians(turn)
            a, b = math.cos(rad), math.sin(rad)
            basis = np.array([[a, 0., b], [0., 1., 0.], [-b, 0., a]])
            candidate = original.copy()
            candidate[:3] = basis @ original[:3].astype(float)
            if clear(candidate):
                return candidate, turn
    raise ValueError(f"No clear orientation at {original[3]}")


def verify(key, apply):
    scene = Setting(key, None)
    road = Road(scene)
    path = ASSETS / "Scenery" / (key + ".scape")
    buffer = bytearray(path.read_bytes())
    assert buffer[:4] == b"WRS2"
    table = scene.scene["table"]
    offset = 8 + int.from_bytes(buffer[4:8], "little")
    for item, number in table.items():
        if item == "Ferns":
            break
        offset += number * 48
    count = table["Ferns"]
    assert count == len(scene.anchors("Planter"))
    matrices = np.frombuffer(buffer, "<f4", count=count*12, offset=offset).reshape(count,4,3)
    assert np.array_equal(matrices, scene.anchors("Ferns"))
    changes = {}
    for i, plant in enumerate(matrices):
        fixed, turn = facing(road, plant)
        if turn:
            changes[i] = turn
            # Upright axis and origin remain bitwise identical. The fern
            # has uniform scale, so the turn preserves its full dimensions.
            assert np.array_equal(fixed[1::2], plant[1::2])
            assert np.allclose(fixed[:3].T @ fixed[:3], plant[:3].T @ plant[:3], atol=1e-6)
            plant[:] = fixed
    if changes and not apply:
        raise ValueError(f"{key} ferns reach the course: {changes}")
    print(key, count, "ferns, four levels with wind; turns", changes, flush=True)
    return path, buffer if changes else None


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    if args not in (["--strict"], ["--apply"]):
        raise SystemExit("Use --strict to check or --apply to fit")
    result = [verify(key, args == ["--apply"]) for key in ("vj1", "vj2")]
    for path, buffer in result:
        if buffer is not None:
            path.write_bytes(buffer)
