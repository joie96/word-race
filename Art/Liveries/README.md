# Paint and body kits

> These production notes also cover local working files and older test
> reports. To [build the game](../../docs/Build.md), follow the instructions for the automatic asset download.

Each of the 37 cars has five designs. The first is the original. The second
changes its base color and keeps the team graphics and stock wheels. Two
subtle conversions change one or two parts each. The final body kit changes
three or four. All three conversions include their own artwork and wheels.
The optional offline gallery (`Build/Unlocks-3.5.3.html`) shows all
185 variants with their unlock requirements.

## Design choices

The selection of individual components draws on
[Gran Turismo 7](https://www.gran-turismo.com/us/gt7/manual/gtauto/02).
[Need for Speed Unbound](https://www.ea.com/games/need-for-speed/need-for-speed-unbound/news/the-world-is-your-canvas)
informed the combination of wraps and full conversions.
[Forza Horizon 5](https://forza.net/news/forza-horizon-5-american-automotive)
provided examples of matching wheels to different body styles.
World Race builds its parts locally from the project's Blender files.

- On low sports cars, a narrow front splitter, diffuser, or wing preserves
  the roofline. Snapfire's **Apex Rush** combines a rear wing, side vents,
  hood vents, front splitter, and Y-spoke wheels.
- Trucks and off-road vehicles suit bull bars, auxiliary lights, and heavier
  wheels. Both surfboards remain visible above the four extra lights on
  Reefline GT's **Moon Pool**.
- Wheel and accessory shapes fit each base model. Tire dimensions, steering,
  suspension, collision bounds, and performance ratings stay fixed.

## Edit in Blender

`Workshop.blend` contains one collection per racing number with four flat
print templates. The first template supplies the name and palette for the
color variant. Its print and thumbnail stay in the workshop. The other
three prints appear on the conversions. The game uses model indices.
Use the **racing number** from [fleet.py](../fleet.py) in source files.

1. Choose the correct number and variant. Edit the faces in Edit Mode.
   The nose points up. The center covers the hood and roof, and the outer
   strips extend to the side skirts. Z order determines which color is on top.
2. The exporter reads five colors from the full-size materials. Set the
   design name in `title`. Keep `edition`, `car_number`, and `projection`.
3. `Bodyshop.blend` contains 111 assemblies named `KitNN_2`, `KitNN_3`,
   and `KitNN_4`, and eight wheels named `Insert0` through `Insert7`.
   The workshop positions are for browsing. Change geometry in Edit Mode.
   `rim` selects the wheel, and `label` describes the parts. The shader
   depends on the order of the ten material slots. Use English component
   names separated by ` & `. The exporter recognizes the original German
   component names in older workshop files.
4. To update an edited file, run its export command with `--export`.
   Run the following commands at the repository root. The production tools
   were tested with Blender 4.5.10 and Godot 4.8.

```powershell
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Liveries/studio.py -- --export
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Liveries/bodywork.py -- --export
blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Liveries/check_fit.py
godot_console --headless --path Game --import
```

**Omitting `--export` from either of the first two commands regenerates
the corresponding Blender file and overwrites manual edits.**

Keep permanent artwork and palette changes in [catalog.py](catalog.py)
and [drawing.py](drawing.py). [hardware.py](hardware.py) lists the parts
and dimensions by racing number. [fabrication.py](fabrication.py) and
[inserts.py](inserts.py) construct the geometry. A fresh build measures
the paint surfaces, mounting points, and space needed for a full turn.
Check the camera framing whenever the silhouette changes substantially.

## Outputs and checks

- The 111 prints use 2048 × 2048 textures with mipmaps. Garage controls
  load separate 192 × 96 crops. Texture quality sets the resolution of
  the active design.
- `Game/assets/data/designs/Bodywork.glb` contains accessories and wheels.
  The wheels retain the base tires and follow steering and rotation.
  Each assembly uses one material surface per object.
- Export generates `design_art.gd` and `design_parts.gd`.
  [Unlock rules](../../Game/core/unlocks.gd) apply per model and variant.
  The first bit corresponds to the first additional design. The original
  needs no unlock bit.
- `check_fit.py` reads the saved parts and all 37 base cars. It samples
  wheel clearance at vertices and face centers at five steering angles.
  It flags intersections deeper than 3 mm with the estimated tire profile
  and detached parts at least 5 cm away. Inspect exhausts and NitroX
  outlets visually as well.

```powershell
godot_console --headless --path Game --script res://tests/test_bodywork.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_design_grid.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_unlock_menu.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_design_drives.gd -- --test --silent
```

The final test drives 148 races using regular steering inputs. It assumes
the selected car and track are available. Each award depends on the actual
race result. To build the offline reference after importing the game,
run the following commands from the repository root. The optional
`--photos` argument takes a directory of 185 individual garage images
named `NN-0.webp` through `NN-4.webp`.

```powershell
New-Item -ItemType Directory -Force -Path Build
godot_console --headless --path Game --script ../tools/unlock_guide.gd -- --output "$PWD\Build"
```

For performance comparisons, `--design=0` through `--design=4` set one
variant for all human seats. Use 0 for stock, 1 for the color change,
2 or 3 for the smaller conversions, and 4 for the full body kit. The
test leaves regular saves alone. Change `--views=1` to `--views=4`
for four players.

```powershell
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --script res://tests/benchmark.gd -- --test --silent --4k --views=1 --timings --tour --only=38,38,38 --design=4
```
