# Models, tracks and tests

To build the game on Windows or Linux, follow the [build guide](../docs/Build.md). After setup, `Game/` contains all runtime resources. The following workflows are for editing the assets themselves. They require local Blender files, recordings or reference data kept in the workshop. Run commands from the repository root. They replace generated files, so back up hand-edited models first.

The production tools were tested with Blender 4.5.10 LTS and its glTF exporter, Godot 4.8 Stable with Forward+, Python with NumPy and Pillow, and FFmpeg for audio. The examples assume `blender` and `godot_console` are on the search path. The Blender wrapper also accepts `BLENDER_EXE` or the portable installation in `tools/blender.ps1`.

One unit equals one meter. Cars face +Y in Blender and −Z in Godot. Up is +Z in Blender and +Y in Godot. When editing meshes, preserve local axes for the wheel assemblies, glass, headlights and exhaust, and check the body origin.

## Tracks

The [eight special cups](Tour/README.md) combine 41 new circuits with all 15 classics. The plans keep another 39 designs in reserve. The build omits their large resources. Each active circuit has a road, scenery, lighting and preview. The special cups share the classics' material library and add Blender models from `Tour/landmarks.py`.

### Classic cup

| Source | Role |
| --- | --- |
| `Layouts/*.json` | Control points, tangents, banking, width, connections and orientation for rings and boost pads. |
| `roads.py`, `shortcuts.py`, `interchange.py` | Road network with continuous distance, landing zones, wall rides, switches and transitions. |
| `worlds.py` and theme modules | Blender library of buildings, machines, plants, rocks and supports. |
| `landscape.py`, `grounding.py`, `wayfinding.py` | Terrain and placed instances per circuit, including levels of detail and turn markers. |
| `clearance.py` | Check driving and flight clearance against solid scenery. |
| `Game/world/road_mesh.gd` | Build roads, walls and transitions at runtime. |
| `Game/world/radiance.gd`, `Game/tests/bake_light.gd` | Sample route lighting for road reflections. |

`Art/roads.py` and `Game/race/course.gd` define the order of the 15 classic codes. For example, `clng` is Volt Vault, `vc2` is Nimbus Rise and `vj1` is Wildwood. Rebuild in this order after changing the plans or scenery.

```powershell
python Art/roads.py
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/worlds.py
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/safety.py
python Art/landscape.py
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/clearance.py -- --fit --strict
godot_console --headless --path Game --import
```

After the base landscape, build the additional scenery, surfaces, track lighting and menu cards as described below.

`Worlds.blend` and `Safety.blend` live under `Art/Environment/`. Runtime output goes to `Game/assets/roads/*.road` and `Game/assets/Scenery/`, including the models and `.scape` and `.light` files. With `--fit`, Blender adjusts scenery to preserve clearance. Omit it to inspect the existing scenes without changing them.

To work on one world, pass its code to `landscape.py` and after `--` in `clearance.py`. For the lighting pass, supply the zero-based track index after `--silent`. Lighting requires a GPU.

### Branches and guardrails

During export, `Art/guardrails.py` checks each cross section for adjoining roads. `overlaps` stores openings and the matching positions on neighboring branches. `infill` closes short edge gaps. `lips` sets visible guardrail heights. The centerline, curves, jump arcs and widths stay intact. These checks work without Blender.

```powershell
python Art/guardrails.py --strict
godot_console --headless --path Game --script res://tests/test_guardrails.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_junction.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_fields.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_impacts.gd -- --test --silent
```

`--strict` recalculates the entries and compares the full files. `--write` updates the entries in the 15 existing files. Run `Art/roads.py` first if the route changed.

`Game/race/course.gd` supplies the same profiles to rendering and collision detection. `Game/race/guardrail.gd` tests the car outline against finite segments, including angled ends. `test_impacts.gd` covers offset hits, contact across branches and three cars pushing at once.

`tools/inspection.py` and `tools/survey.py` are optional tools for working with a locally supplied reference. **Running `survey.py` overwrites editable layouts.** After a new survey, `python tools/furniture.py` fits cones and barriers to the finished road widths and replaces `Art/furniture.json`. Then run `Art/roads.py` and refresh scenery and lighting. The normal build and Windows package tests work without the original game files.

`python tools/layout_check.py` optionally checks connections against the local PC reference. It measures the 3D distance from navigation points to the built centerline of the matching branch, using endpoints for takeoffs and landings and the curved shoulder for extra wall guides. It evaluates the road network only. Vehicle position and scenery are outside its scope.

## Scenery, materials and lighting

Improve existing objects first. Look for CC0 textures that suit the bold colors and clear shapes of World Race. Evaluate them from the driving camera in sunlight, backlight and shade. Create a texture only when no suitable CC0 source is available. Add objects where they fill a specific gap. To compare large trees on Jade Caldera, use Starburn and the same camera at 2,940 meters.

The eight Blender modules in `Art/Environment/` group hand-built assets by landscape. `reactor` builds the canyon plant, `sunbird` the solar gallery, `zephyr` the cloud city and `voyager` the space stations. `summit`, `pelagic`, `tundra` and `orchard` cover mountains, ocean, ice and jungle. `atelier.py` assembles libraries and writes placements to `.decor` files. `habitat.py` checks that each model rests on the proper surface. `setting.py` keeps the road and flight paths clear.

`collection.py` adds 17 [CC0 models from Poly Haven](https://polyhaven.com/license) and custom pieces. The sources in `Environment/Models/` reference the textures under `Game/assets/miniatures/`. The following manifests include author, source, license and checksum. Run `python tools/cc0_check.py` to verify entries against local files.

| Manifest | Contents |
| --- | --- |
| [models.csv](Environment/models.csv) | Poly Haven models and materials. |
| [surfaces.csv](Environment/surfaces.csv) | 33 Poly Haven sets for rock, bark, ground and metal. |
| [leaves.csv](Environment/leaves.csv) | Leaves, ferns and flowers from Poly Haven and ambientCG. |
| [specimens.csv](Environment/specimens.csv) | 34 [tevy](https://tevy.dev/models) models with three source files each, including [common reed](https://tevy.dev/models/common-reed) and [water lilies](https://tevy.dev/models/water-lily-pads). |
| [wetland.csv](Environment/wetland.csv) | Poly Haven [sparse grass](https://polyhaven.com/a/sparse_grass), [Bermuda grass](https://polyhaven.com/a/grass_bermuda_01) and [grass clumps](https://polyhaven.com/a/grass_medium_02). |
| [seabed.csv](Environment/seabed.csv) | [Mint kelp](https://mint.gg/free-3d-models/kelp-seaweed), Grab3D [fan coral](https://grab3d.com/models/nature/coral-fan-purple/) and [reed](https://grab3d.com/models/nature/reed/). |
| [moss.csv](Environment/moss.csv) | Moss for jungle banks. |
| [architecture.csv](Environment/architecture.csv) | Column source and end grain for sawn beams. |
| [plates.csv](Environment/plates.csv) | Tower panels. |
| [ice.csv](Environment/ice.csv) | [Ice with bubbles and cracks](https://tevy.dev/materials/ice) for glacier peaks. |
| [reef.csv](Environment/reef.csv) | [Reef rock](https://tevy.dev/materials/reef-rock) for the seabed. |
| [lava.csv](Environment/lava.csv) | Emission and relief for [liquid lava](https://ambientcg.com/view?id=Lava001). |

### Geometry and foliage

`Game/world/collection_import.gd` combines matched detail levels in a single Godot mesh. The nearest level retains the finest model. Three simpler versions share its materials and anchors. Each viewport selects a level from projected size. `Art/canopy.py` builds palm and large jungle tree levels. `Environment/conifer.py` handles the imported spruce.

On **Jade Caldera** and **Wildwood**, `Art/figwood.py` generates trunks, buttress roots, overhanging branches and small epiphytes. The bark grooves follow each branch's own axis. The first UV layer holds color index and fork brightness. The second follows branch length and circumference. All four levels preserve both layers.

`Environment/orchard.py` applies the same technique to acacias and also builds vines and bracket fungi. Vines keep their petiole positions as leaf outlines simplify. Each mushroom cap is checked against every tree level. Three more root shapes cover the back of high banks. `bank_roots()` samples `Loam` in the exported `Worlds.glb` for anchor points. Rebuild the base landscape before the jungle objects.

Twigs in `leaflets.py`, fronds in `pinnae.py` and ferns in `rosette.py` keep their attachment points across four levels. The fine mesh contracts toward the coarser one. For broadleaf trees, RGB vertex channels encode displacement and alpha identifies the level. Palms and ferns store the height change in UV2. `leaf_levels.gd` uses each active camera's field of view, width and LOD threshold. The shadow pass shares the leaf mask and camera parameters. Edge smoothing thresholds are in `leaf_motion.gdshaderinc` and the related shaders.

After import, run this test to count pixels meeting each shader's visibility threshold. It also checks that all four texture settings use the correct imported mipmaps even when geometry detail is set in the opposite direction.

```powershell
godot_console --headless --path Game --script res://tests/test_leaf_coverage.gd -- --test --silent
```

`Environment/sprays.gd` isolates branches from [Tree Small 02](https://polyhaven.com/a/tree_small_02), [Island Tree 02](https://polyhaven.com/a/island_tree_02), [Shrub 01](https://polyhaven.com/a/shrub_01) and [Jacaranda Tree](https://polyhaven.com/a/jacaranda_tree) on a 4K sheet. `--needles` processes pine and fir. `Environment/rime.gd` uses the needle masks for 16 snow caps based on [Snow 02](https://polyhaven.com/a/snow_02). Each patch follows the wind motion of `AlpineFir`. `audit_specimens.py --powder` checks contact with trunks or branches at all three levels across 1,219 wind poses, including rest positions.

For the thick greenhouse stems, `Environment/stipe.gd` extracts four lengthwise fiber strips from the 8K [gazania scan](https://polyhaven.com/a/flower_gazania). `Environment/boughs.gd` uses Island Tree 02 and Fern 02 for palm and fern fronds. Each leaf image has a second texture for slope, shading and gloss.

On both jungle tracks, `orchard.py` and `ivy.py` use five climbing plant shapes from [Leaf Set 017](https://ambientcg.com/view?id=LeafSet017). The edges follow the scanned mask. Each leaf has a curved stem joint and matching vein. `audit_grove.py` checks all 84 leaves against their shoots in 13 wind poses per level. `polypore.gd` precomputes pores, pale edges and growth rings for bracket fungi. Both sides share a 4,096 × 2,048 texture.

`Game/world/heartwood.gdshaderinc` maps Bark Brown 02 along branches. Curved palms have a local coordinate system for Palm Tree Bark. On banana and Calathea leaves one axis runs from base to tip and the other from −1 at the left edge through 0 at the midrib to +1 on the right. The midrib stays in place as polygon count drops.

**Texture Quality** selects a maximum image edge of 1,024, 2,048 or 4,096 pixels independently of **Level of Detail**. Lava uses a 3D field so glowing cracks continue over sharp rock edges. `basalt_cells.py` computes the field at three resolutions. The game loads the selected one.

### Models with custom levels of detail

For CC0 models under `Environment/Specimens/`, `specimens.mjs` combines the original geometry with two distance levels. `specimens.gd` writes `.res` resources under `Game/assets/Specimens/`. Each viewport makes its own detail choice. Four animal species use their own animations. Fins and tentacles move independently of the animal's path through the water. Players share the same scene. `Art/encounters.py` defines four encounters for Abyss Run and Sunken Grid.

The normal export uses prebuilt resources. To reimport source models, install Node.js with `three` and `pngjs`. Run the npm step once when setting up the workspace. Complete the whole sequence before geometry audits so geometry and motion data for all levels occupy the same directory.

```powershell
$env:WR_KIT = Join-Path (Get-Location) 'Build/Models'
npm.cmd install --prefix "$env:WR_KIT/toolkit" --no-save --ignore-scripts --no-audit --no-fund three@0.180.0 pngjs@7.0.0
node Art/Environment/specimens.mjs
godot_console --headless --path Game --script "$PWD/Art/Environment/specimens.gd" -- --test --silent
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/seabed.py --
godot_console --headless --path Game --script "$PWD/Art/Environment/specimens.gd" -- --test --silent
godot_console --headless --path Game --import
python tools/render_windows.py --path Game --resolution 320x180 --script res://tests/test_specimens.gd -- --test --silent --specimen-layout
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_specimens.py -- --strict
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_specimens.py -- --powder
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_tunnels.py -- --strict
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_footings.py -- --strict
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_gardens.py
python tools/render_windows.py --check
```

Run `specimens.gd` immediately after each geometry export. `specimens.mjs` and `seabed.py` each write a separate parts list to `$env:WR_KIT/assemblies/parts.json`, preserving the shared geometry library.

`pine_joints.py --strict` checks the final mesh connections for garden pine, juniper and staghorn coral. When changing source models, recalculate positions with `specimens.mjs --unjoined pruned-garden-pine juniper-shrub staghorn-coral` followed by `pine_joints.py --design`. Repeat the regular import with the finished joints.

### Check the plants

After import and `test_specimens.gd --specimen-layout`, run these checks on the final positions and in-game model data. `--strict` preserves planting angles and positions.

```powershell
$audits = 'pine_joints','seabed','audit_grove','bouquet','audit_leaflets','audit_marina','epiphytes','sockets','rock_garden','understory','verge','edge_ferns','oasis','racemes'
foreach ($name in $audits) {
    blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python "Art/Environment/$name.py" -- --strict
    if ($LASTEXITCODE) { throw $name }
}
```

- `bouquet.py` and `audit_leaflets.py` check flowers and trees in both domes. `plant_sweep.py` accounts for wind and bounds both endpoint positions of each moving triangle during detail changes.
- `epiphytes.py` and `sockets.py` check wall plants in both jungles. `understory.py` tests critical fern and palm fronds against nearby wood in 16 level combinations.
- `rock_garden.py` checks banks, rocks and seabed. `verge.py` covers beds, pot rims and epiphytes. `audit_marina.py` checks Cirrus Heights's roof gardens.
- `edge_ferns.py` checks 298 ferns in hanging beds along the two jungle tracks, including wind and transitions between all four levels. `--apply` rotates a fern in five-degree steps around its vertical axis when needed, preserving root, scale and pot.
- `oasis.py` tests agave stalks and rosettes in Sphinx Sands and Pyramid Dash against terrain, gate ruins, palms and quiver trees. Its envelope covers wind, both terrain resolutions and every detail level. In the jungles it follows curved palm trunks at quarter-meter intervals. Adjacent palm fronds may touch.
- `racemes.py` separates the two flower clusters into connected components. Each cup, filament and pollen head needs a path of touching triangles to the stalk under wind at all four levels. Flowers reuse the stems, petals and pollen from the dome plants.

Keep final placements for a model-only edit. After a full rebuild, generate the relevant base files first. For domes run `bouquet.py --apply` and `audit_leaflets.py --apply`. For jungles run `epiphytes.py --fit`, `rock_garden.py --apply`, `sockets.py --apply`, `verge.py --apply` and `edge_ferns.py --apply` in order. Export the final transforms again with the Godot test before auditing. Plan version checks flag placement changes. Reinspect affected locations when base files change.

When placements change in Abyss Run or Sunken Grid, `python -B Art/reef_shadows.py --write` recomputes contact shadows from the final reefs, plants and roads. It replaces only the shadow maps in `sc2.scape` and `sc1.scape`. Omit `--write` to compare existing and computed data. Sand ripples come from Rob Tuytel's [Aerial Beach 01](https://polyhaven.com/a/aerial_beach_01). The `aerial_beach_01` entry covers 4K color and normal maps and a 2K occlusion, roughness and metallic texture.

### Survey visible vegetation

`survey.gd` measures the driver view at seven-meter intervals by default, using actual arc length for every section, branch and jump path. Two independent color codes assign visible pixels to plants and their supports. The pass uses geometry, leaf masks and depth testing, with fog, postprocessing and antialiasing off. It writes measurements only. Inspect flagged views again with normal lighting.

```powershell
$survey = (Resolve-Path Art/Environment/survey.gd).Path
python tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --log-file "$PWD/Build/Vegetation.log" --script $survey -- --test --silent
python tools/render_windows.py --check
python -B tools/vegetation_check.py Build/Vegetation.log
python -B tools/vegetation_map.py Build/Vegetation.log --out Build/Vegetation.html
```

The offline map accepts `--gallery` to link individual images beneath the output folder. Use `check-track-car-meter@section.jpg` with zero-based numeric indices. Omit `@section` for the main path if needed. Each link opens the closest view on that section within 120 meters of race progress. Map section numbers start at one. CSV indices match the files.

The checker compares each sample with arc length and section position. It accepts multiple logs from separate `--courses=…` passes. The CSV samples every fifth pixel on each axis. A single tree may span several materials. The plant total excludes roots, beds and buildings. Fan corals, reefs and sponges have a separate column. These measurements suggest viewpoints worth inspecting. They cannot rate visual quality or count individual trees.

For a short pass, add `--courses=4,6,14 --step=50 --compact` after `--silent`. Use `--branches` to restrict the survey to paths outside the defined main route.

### Scenery placement and surfaces

On ice and volcano tracks, `audit_footings.py` checks each rock against both terrain resolutions or the rock face. `audit_tunnels.py` checks tunnels and glacier portals. Replace `--strict` with `--fit --strict` to lower individual crystals or basalt columns when needed. Export positions again with `test_specimens.gd --specimen-layout` and repeat the geometry audits.

To edit a library while preserving placements, pass an argument such as `-- orchard --geometry-only` to `atelier.py`. Check the existing positions against the revised models. `audit_grove.py` checks how fungi, vines and roots meet their supports.

The next steps require a finished base landscape. `orbits.py --fit` repositions individual asteroids as necessary. The subsequent audit checks them against static and moving station parts.

```powershell
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/atelier.py -- all
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/audit_grove.py
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/orbits.py -- --fit
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/orbits.py -- --audit --strict
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/collection.py -- all
python Art/twigs.py
python Art/Environment/coatings.py
godot_console --headless --path Game --import
```

`coatings.py` generates opaque and transparent road shaders and registers shader programs in `Game/world/material_bank.tres`. This lets Godot include materials created at track load time in the export. Rerun it after adding or removing shaders. `test_surfaces.gd` checks that each shader occurs exactly once in the registry.

Cloud, surface and reflection baking requires a GPU. The following Windows commands use temporary test desktops and Vulkan for precomputation. The Windows game defaults to DirectX 12.

```powershell
$runner = 'tools/render_windows.py'
$art = (Resolve-Path Art/Environment).Path
python $runner --path Game --rendering-driver vulkan --resolution 320x180 --script "$art/billows.gd" -- --test --silent --all
python $runner --path Game --rendering-driver vulkan --resolution 352x200 --script "$art/tempest.gd" -- --test --silent
foreach ($sheet in 'port','sawmill','dock','finish') {
    python $runner --path Game --rendering-driver vulkan --resolution 352x200 --script "$art/panels.gd" -- --test --silent "--sheet=$sheet"
}
python Art/Environment/basalt_cells.py
godot_console --headless --path Game --script "$art/corolla.gd" -- --test --silent
godot_console --headless --path Game --script "$art/stipe.gd" -- --test --silent
python $runner --path Game --resolution 480x270 --script "$art/sprays.gd" -- --test --silent
python $runner --path Game --resolution 480x270 --script "$art/sprays.gd" -- --test --silent --needles
python $runner --path Game --resolution 480x270 --script "$art/rime.gd" -- --test --silent
python $runner --path Game --resolution 480x270 --script "$art/polypore.gd" -- --test --silent
foreach ($leaf in '--fern','--palm') {
    python $runner --path Game --rendering-driver vulkan --resolution 352x200 --script "$art/boughs.gd" -- --test --silent $leaf
}
godot_console --headless --path Game --import
python $runner --path Game --rendering-driver vulkan --resolution 256x256 --disable-vsync --script res://tests/bake_light.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_light.gd -- --test --silent
python $runner --check
```

`billows.gd` renders 13 open-sky cloud panoramas at 8,192 × 2,048. `tempest.gd` builds 3D cloud fields at three resolutions. `panels.gd` creates material pairs for the station, sawmill, lock, car paint and carbon fiber. `corolla.gd` extracts gazania petals and derives anther relief from the second flower scan.

The light pass records six directions in linear brightness at 6,038 points along the roads. `prefilter.glsl` weights incoming light by roughness. The `.light` files contain levels from 128 × 128 down to 1 × 1. Branches share values at common entrances and exits. After visible scenery changes, repeat the light pass and then reshoot track photos.

### Track cards

`postcards.gd` renders a 4K image of each circuit. `map_cards.gd` projects the roads from each `.road` file and stores the vector graphic, arrow path, length and jump count. After changing a route, generate the SVGs and import them first. The second pass combines them with the photos. If only the photos changed, import them directly.

```powershell
python tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --script res://tests/postcards.gd -- --test --silent
godot_console --headless --path Game --script res://tests/map_cards.gd -- --test
godot_console --headless --path Game --import
godot_console --headless --path Game --script res://tests/map_cards.gd -- --test --cards
godot_console --headless --path Game --import
godot_console --headless --path Game --script res://tests/test_surfaces.gd -- --test --silent
```

Track selection uses an angled view at four times resolution. The in-race map uses an overhead view at five times resolution. Both SVG imports use lossless compression and mipmaps. Enable mipmaps on new circuits. `map_cards.gd --radar` generates only minimaps. Round joins prevent spikes when the route nearly reverses in a loop.

`radar.gd` uses the same coordinates for car markers and the map outline. `test_surfaces.gd` samples the imported color under each track point. Selection loads the current card, its neighbors and the first cards of adjacent groups. It releases image references on exit.

## Cars

`Art/Vehicles/` contains 35 Blender models and the shared chassis. Ghost 36 and Jawbreaker use their base models with dedicated graphics. `fleet.py` owns stable save IDs, racing numbers, ratings, axle positions and light positions. It generates `Game/race/fleet.gd`.

The five fixed values in `Performance(speed, braking, acceleration, handling, boost)` range from 1 to 6 and follow the garage bars. Physics and car comparison read `Fleet.RATINGS`. `WEIGHT` ranges from 1 to 7. `CHASSIS` controls suspension and rear-end behavior. Ghost 36 and Jawbreaker inherit their base ratings. See [Liveries](Liveries/README.md) for individual designs and body parts.

For ratings alone, run `python Art/fleet.py`, then `test_ratings`, `test_weight` and `test_chassis`. They measure acceleration, braking distance, cornering radius, drift angle, lateral push and boost duration. After `tools/release.ps1` runs the tests, `python tools/fleet_report.py` turns `Build/test_ratings.out` into the current car table. You can also pass an individual log path.

For a full model and decal rebuild, run these steps.

```powershell
python Art/fleet.py
python Art/tampos.py
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/cars.py -- --replace
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/garage.py -- --replace
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/underframe.py
blender -b -t 1 --factory-startup --disable-autoexec --python-exit-code 1 --python Art/paint_visibility.py -- --all
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Environment/silhouettes.py
godot_console --headless --path Game --import
```

For one model, append the number after `--replace`. `cars.py` uses internal indices 0–3 for Reefline GT, Snapfire, Double Barrel and Ton Breaker. `garage.py` uses the printed racing numbers for the remaining 31 models. `inspect_car.gd` uses internal indices. `coachwork.py`, `cockpit.py`, `bigblock.py`, `lampwork.py` and `alloys.py` provide shared parts.

After export, `paint_visibility.py` writes local paint and glass occlusion to existing GLB vertex colors. `silhouettes.py` builds dedicated body and wheel shadow geometry from the same models. Reimport the models into Godot. Paint, glass, lights and tires use separate shaders in `Game/race/`. In the same folder, `charge.gd` coordinates the front discharge and glowing trails with rotation, team, airtime and car dimensions.

## Surfaces and sound

- `python Art/fields.py` generates tileable noise channels. `python Art/matter.py` builds road and terrain surfaces. `python Art/vapour.py` computes the 3D cloud field.
- `python Art/tampos.py` draws car decals. `python Art/countdown.py` creates countdown digits.
- [Audio production](Audio/README.md) documents sources and rebuilds. `python -B Art/Audio/build.py` processes the base sounds offline. Use `--check` to verify existing files without changing them. The 71 race arrangements have a separate build.
- The older `sound.py`, `powertrain.py`, `charge_audio.py` and `acoustics.py` scripts write only to `Build/LegacyAudio`.
- Repeat the Godot import after graphics or audio resource changes.

## Tests

`./tools/release.ps1` runs the regular tests, Windows export and package checks. Add `-FullVerification` for longer test drives. Logs go to `Build/`. To run individual checks, use commands like these.

```powershell
godot_console --headless --path Game --script res://tests/test_graph.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_launch.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_handling.gd -- --test --silent --trace
godot_console --headless --path Game --fixed-fps 165 --script res://tests/test_presentation.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_keys.gd -- --test --silent --all
godot_console --headless --path Game --script res://tests/test_cars.gd -- --test --silent --all
```

| Area | Coverage |
| --- | --- |
| Routes | `test_graph`, `test_junction`, `test_routes` and `test_switches` check connections, lane changes, reachable shortcuts and switching. |
| Steering | `test_handling` checks direction in 3D, four assist levels and 120 seconds of throttle alone per track. `test_keys` drives only through keyboard events. With `--period 18 --car 3` it steers Ton Breaker every 150 ms. Add `--brake` to brake above 234 km/h from 215 to 62 m before takeoff. The comparison holds throttle with the same steering events. |
| Menus and multiplayer | `test_garage` checks five teams, comparison selection, designs and input ownership. `test_cups` runs all 15 results for each group size with fixed finish data. `test_duel` checks individual collectibles, pass-through, visibility and lap times in local Time Trial. |
| Performance | `test_ratings` measures boost duration and top speed per car. `test_chassis` compares drift response at different angles, impacts, road contact and energy recovery. `test_assistance` compares all four levels on ramps, at early rotation input release and at forks. |
| Roads and walls | `test_weight` compares steering, stopping distance and corner radius across the fleet. `test_fields` covers red markings and closed approaches. `test_banks` drives twelve wall rides with different cars and steering patterns. `test_abyss_run` compares exits from the same position, reproduces an old Big Bore 460 camera jolt and checks 777 wall exits. |
| Cameras | `test_camera` follows both flight paths of every ramp in three views, checking vehicle alignment on rotated landing areas. `test_subtick` checks interpolation and exact restoration of the physics state after rendering. `test_presentation` measures camera and car steps at a fixed frame rate. |
| Movement and collisions | `test_motion`, `test_launch`, `test_combo`, `test_contact` and `test_suspension --dense` cover landings, spins, contacts and suspension travel. `test_freeflight` checks free rolls, flips and six opponents per ramp. `test_impacts` tests angles, contact points, chain reactions and split roads. `test_traffic` hits cones and barriers and checks the resulting position, rotation and effect on a following car. `test_limits` covers AI. |
| Progress | `test_licences` and `test_licence_drive` cover driving school. `test_collection` uses ordinary driving inputs to collect 1,500 rings. `test_unlocks`, `test_unlock_menu`, `test_unlock_paths` and `test_unlock_saves` cover the requirements, display, availability and persistence of rewards. |
| Vehicles and controls | `test_cars --all` drives 37 cars on 15 classics. `test_nitrox` checks boost on ramps and `test_crests` checks brief airborne periods. `test_devices` and `test_haptics` cover input and vibration. `test_ownership` sends mouse, keyboard and gamepad events through the garage, track selection and pause, including disconnection and reconnection. |
| Rendering | `test_quality --all` checks all tracks. `test_visibility` requires a working renderer. |
| Sessions and settings | `test_sessions`, `test_race`, `simulate` and `test_release` cover menus, full races, local play, timing and results. `profile_migration` checks that old unlocks and cup progress stay out of a fresh version. `profile_roundtrip` checks saved data and ghosts across processes. `test_language` checks English and German, including the shared language setting. |

### Visibility checks

For separately loaded CC0 models, `sight.py` uses geometry in `Build/Work26/FieldTrip/assemblies` and actual positions from `test_specimens.gd --specimen-layout`. Import the models and export their placements first.

```powershell
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/clearance.py -- --strict
godot_console --headless --path Game --script res://tests/test_sight.gd -- --test --silent --fine
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/sight.py -- --strict
```

The second step writes rays from driving and intro cameras plus the built road geometry to `Build/Sight/`. Blender tests them against roads and placed parts from `.scape` and both `.decor` libraries. Each material part uses the finest geometry. These samples supplement visual checks in motion. They do not cover transparent effects, moving opponents or every possible camera angle.

A second test angles cars at both outside edges. Twelve degrees of countersteer can put the camera behind a rail or a neighboring ramp. These checks test the line of sight to the center of the car.

```powershell
godot_console --headless --path Game --script res://tests/test_sight.gd -- --test --silent --fine --steering
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/sight.py -- --steering
python tools/render_windows.py --path Game --resolution 320x180 --disable-vsync --script res://tests/test_sightline.gd -- --test --silent
```

The second pass records geometric hits, camera pose and field of view to `Build/Sight/*.angles.json`. The third compares GPU foreground depth with and without fading. It also checks the same guardrail in four simultaneous views. Use `--split-only` for that check without Blender. The test restores saved poses without writing images. Inspect body edges and translucent effects in motion as well.

`gallery.gd`, `drive_view.gd` and `inspect_car.gd` write separate images to `Build/Previews/` when run with graphics. `postcards.gd` replaces the 15 classic track previews. Reimport afterward. `showcase.gd` directs a recording with Godot's `--write-movie` and `--fixed-fps 60`.

### Gameplay captures

`./tools/gameplay.ps1 -Part scenery` records a 17-chapter 4K video at 60 fps. `Game/tests/scenery_drive.gd` drives from the start to each location using the regular chase camera. Sunken Grid uses Time Trial for the underwater branch. The other tracks use Quick Race with five opponents. The HUD stays hidden. Fixed-step capture does not measure live frame rate.

`tools/scenery_film.py` reads lossless frames during capture and sends them to FFmpeg in order. It removes each temporary frame after transfer and checks resolution, frame count, stereo audio and edit points at the end. `-Part scenerytest` runs a short local sample. Both modes need space for a project copy and run without `-KeepRaw`.

Windows recording requires Godot 4.8, Python 3, FFmpeg and FFprobe. Scenes use a fixed step on a separate test desktop. Full `both` or `demo` sessions temporarily keep raw frames, audio and a project copy in a dedicated folder beneath `Build/`. The script removes that folder after encoding or a handled error. Small logs remain in `Build/Tour26-last/`. Allow about 100 GB of free space for 4K recording.

```powershell
./tools/gameplay.ps1 -Part both
./tools/gameplay.ps1 -Part demo
```

The first command records an 18-chapter track tour in 4K. The second records a 22-chapter handling demo at 1080p. Both use 60 fps. The demo shows inputs and contacts from `handling_demo.gd`. Both scripts drive player cars through game controls. Rivals drive independently. Chapter times come from gameplay events.

Use `-KeepRaw` to retain source material for another edit. Separate `-Part first` and `-Part second` passes keep their data under `Build/Tour26/`. Re-encode with `-Part encode` or `-Part demoencode`.
