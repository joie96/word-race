"""Material entry points for the Windows shader baker.

Run after editing Course.KEYS or the band styles in RoadMesh. The shaders
contain no copied painting logic, only the constants needed to discard the
other themes at compile time. The two polar roads have no glass chunks.
"""
from pathlib import Path
import json
import re

GAME = Path(__file__).resolve().parents[2] / "Game"
TARGET = GAME / "world/coatings"


def values(path, field):
    src = (GAME / path).read_text(encoding="utf-8-sig")
    match = re.search(rf"^const {field} := (\[.*?\])", src, re.M | re.S)
    if not match:
        raise ValueError(f"{field} in {path}")
    return json.loads(match.group(1))


def variants():
    keys = values("race/course.gd", "KEYS")
    themes = values("world/road_mesh.gd", "STYLE")
    for number, (key, style) in enumerate(zip(keys, themes, strict=True)):
        for glass in (False, True):
            if glass and key in ("ic1", "ic2"):
                continue
            name = key + ("_glass" if glass else "") + ".gdshader"
            program = "shader_type spatial;\n"
            if glass:
                program += "render_mode depth_prepass_alpha;\n#define GLAZED\n"
            program += f"#define COURSE_ID {number}\n#define ROAD_STYLE {style}\n"
            program += '#include "res://world/ribbon.gdshaderinc"\n'
            yield name, program


def material_bank():
    """Expose the runtime ShaderMaterials to Godot's PC shader baker.

    Export visits serialized Material resources. Loading a Shader in script
    does not create one for the exporter. This index has no texture bindings
    and is never loaded by the race or the garage.
    """
    sources = sorted(path.relative_to(GAME).as_posix()
                     for folder in ("world", "menu", "race")
                     for path in (GAME / folder).rglob("*.gdshader"))
    lines = ['[gd_resource type="Resource" format=3]', '']
    refs = []
    for i, name in enumerate(sources, 1):
        lines.append(f'[ext_resource type="Shader" path="res://{name}" id="{i}"]')
    for i in range(1, len(sources) + 1):
        lines.extend(('', f'[sub_resource type="ShaderMaterial" id="Finish_{i}"]',
                      f'shader = ExtResource("{i}")'))
        refs.append(f'SubResource("Finish_{i}")')
    lines.extend(('', '[resource]', 'metadata/materials = [' + ', '.join(refs) + ']', ''))
    dest = TARGET.parent / 'material_bank.tres'
    content = '\n'.join(lines)
    if not dest.exists() or dest.read_text(encoding="utf-8") != content:
        dest.write_text(content, encoding="utf-8", newline="\n")
    print(f"{len(sources)} material references")


def main():
    TARGET.mkdir(exist_ok=True)
    desired = dict(variants())
    for name, program in desired.items():
        path = TARGET / name
        if not path.exists() or path.read_text(encoding="utf-8") != program:
            path.write_text(program, encoding="utf-8", newline="\n")
    for path in TARGET.glob("*.gdshader"):
        if path.name not in desired:
            raise ValueError(f"Unmatched shader {path}")
    print(f"{len(desired)} road shaders ready")
    material_bank()


if __name__ == "__main__":
    main()
