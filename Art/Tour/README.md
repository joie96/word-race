# The eight special cups

The [normal game build](../../docs/Build.md) needs only the pinned asset pack. The workflows here also refer to local production files, captured media and earlier test reports.

After setup, you can [build the offline atlas and music player](../Audio/README.md#build-the-local-player-from-a-checkout) directly from a checkout. The optional driving study in `Build/DrivingStudy-3.3.0.md` uses additional local measurements.

## Selection and unlocks

[The cup picker](../../Game/menu/world_picker.gd) presents nine tiles. Once a cup is available, all of its races are available. The next screen previews just the chosen schedule. A tile and its large preview share one mipmapped BC7 texture of the finale. All nine use about 27 MiB of video memory. Resuming a cup shows the next course instead.

Each class has a dedicated [emblem](../../Game/ui/cups). Rookie has a wing, Pro a lightning bolt, Elite a crown and Wildcard two playing cards. Cup selection shows only the overall class. In the race schedule and track list, one to five [chevrons](../../Game/ui/cups/chevron.svg) indicate circuit difficulty. Their number and color stay the same in every cup. The selected track's level also appears above the list.

[plan.py](plan.py) defines level colors and cup classes. [atlas.py](atlas.py) embeds the same icons in the atlas so it can be read away from the project directory.

[challenge.py](challenge.py) evaluates the built roads on a 100-point scale. Steering demand in the tire plane accounts for up to 45 points. Bottlenecks, changes of orientation, branches, walls and jumps account for 30. Sustained demand accounts for 25. The level boundaries at 35, 46, 52 and 59 were calibrated on these 56 tracks. Reordering races leaves them unchanged. Neither AI difficulty nor player progress affects the score.

[test_progression.py](test_progression.py) checks each cup's progression and can compare measured steering time for five cars on every course. Both Wildcard special cups span all five levels with several changes in difficulty. The other six build up in stages.

[test_cup_marks.gd](../../Game/tests/test_cup_marks.gd) checks emblems and the number, shape, spacing and color of chevrons at five window sizes. It reads render data directly from memory without saving images.

```powershell
python -B tools/render_windows.py --path Game --resolution 1280x720 --rendering-driver d3d12 --disable-vsync --script res://tests/test_cup_marks.gd -- --test --silent
```

A fresh profile starts with Highway 35, Sky to Sea and Sun Chaser. Each remaining cup has one qualifying result.

| Cup | Requirement |
| --- | --- |
| Polar Rush | Finish three different tracks. |
| Magma Rising | Win on Thunder Falls. |
| Core Breaker | Finish the Absolute Zero Time Trial in 7:45 or less. |
| Gravity Shift | Finish in the top three on Cloud Crossing. |
| Wild Voltage | Complete Sky to Sea. |
| Final Orbit | Finish in the top three overall in Core Breaker. |

`QUALIFIERS` in [plan.py](plan.py) defines the requirements. [compile_tour.py](compile_tour.py) writes names and rules to [world_tour.gd](../../Game/core/world_tour.gd). The atlas reads the same plan. [Progress tracking](../../Game/core/tour_progress.gd) uses stable physical IDs so multiple menu entries, repeats and guest drivers cannot inflate the count of distinct finishes. The plan checks that a new profile can reach every cup.

## Change the order or names

[The race schedule](lineup.txt) has one row per special cup. Each row gives a code, name, accent, class and seven physical track keys. Scenery changes between consecutive races. Each finale uses a different world. Every classic appears once across the special cups. Highway 35 preserves its original order.

In [plan.py](plan.py), `families()` maps each track to its world and `championships()` supplies the eight schedules independently. The 15 classics share the schedules with 41 of the 80 new designs. The other 39 remain in the plans. Windows export excludes their roads, scenery, lighting, photos and maps.

Move keys in `lineup.txt` to change race order. Edit cup names there and track names in `routes.txt`. **Keep the design order in `routes.txt` stable.** It determines the physical track numbers within a version. Run the following from the repository root for a schedule-only change. The `--lineup` flag leaves all road files untouched.

```powershell
python -B -X utf8 Art/Tour/compile_tour.py --lineup
python -B -X utf8 Art/Tour/test_progression.py
godot_console --headless --path Game --script res://tests/cup_covers.gd -- --test --silent
```

Keep the existing cup artwork if the finale stays the same. For a new finale, set the track ID, cars, photo location and camera in [cup_portraits.gd](../../Game/tests/cup_portraits.gd). The tool photographs existing models and samples 24 exposure phases over 91 cm of travel. The camera follows the first car. PNGs stay in the temporary review directory. `cup_covers.gd` imports compressed 2,048 × 1,152 images into the game.

```powershell
New-Item -ItemType Directory -Force -Path Build/Review320
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --rendering-driver d3d12 --verbose --log-file Build/Review320/covers.log --script res://tests/cup_portraits.gd -- --test --silent --full
godot_console --headless --path Game --script res://tests/cup_covers.gd -- --test --silent --portraits
godot_console --headless --path Game --script res://tests/test_tour_menu.gd -- --test --silent
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 3840x2160 --disable-vsync --verbose --log-file Build/Review320/focus.log --script res://tests/test_cup_focus.gd -- --test --silent --stress
python -B tools/render_windows.py --check
```

Then refresh the atlas and music player using existing photos as shown below. For changes to track names, use this longer sequence.

```powershell
New-Item -ItemType Directory -Force -Path Build/Review320
godot_console --headless --path Game --import
python -B -X utf8 Art/Tour/compile_tour.py --catalog
godot_console --headless --path Game --script res://tests/postcards.gd -- --test --silent --atlas-existing
godot_console --headless --path Game --script res://tests/cup_covers.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_tour_progress.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_tour_menu.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_tour_flow.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_profile_play.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_finish_line.gd -- --test --silent
python -B -X utf8 Art/Tour/atlas.py --roads --photos --driving-photos
node Art/Tour/test_atlas.cjs
python -B -X utf8 Art/Audio/album.py
node Art/Audio/test_album.cjs
```

`--catalog` checks all eight schedules, updates titles in road headers and generates menu data and export filters. It preserves the measured line. `--atlas-existing` reads existing photos and writes small copies under `Build/Review320`.

When only cup names or qualifications change, use the commands below instead of generating previews and rebuilding the atlas from scratch. They reuse all 56 photos if the track IDs and names still match.

```powershell
python -B -X utf8 Art/Tour/atlas.py --roads --reuse-photos
node Art/Tour/test_atlas.cjs
python -B -X utf8 Art/Audio/album.py
node Art/Audio/test_album.cjs
```

### Compare steering before and after the curve changes

The steering comparison covers five drives on each of 56 tracks, with reference data from 3.2.1. The 75 unchanged classic runs are stored once. The test samples steering before each physics step. The map follows measured positions, including jumps and branches. The two traces use a shared scale from 0 to 100 percent of their respective lap times. They do not represent two cars running side by side. Measurements also work headlessly.

The previous comparison page supplies the old signals for a refresh. The following commands write new signals to the review directory and rebuild the page.

```powershell
$signals = [System.IO.Path]::GetFullPath("Build/Review320/SteeringSignals")
New-Item -ItemType Directory -Force -Path $signals
godot_console --headless --path Game --log-file "$signals.log" --script res://tests/test_stick_load.gd -- --test --silent --all "--telemetry=$signals"
python -B -X utf8 Art/Tour/test_steering.py --log "$signals.log"
python -B -X utf8 Art/Tour/test_progression.py --log "$signals.log"
python -B -X utf8 Art/Tour/laps.py "$signals"
node Art/Tour/test_laps.cjs
```

For the first build, point [laps.py](laps.py) at a second measurements directory with `--before`. It checks the summary against [reference_321.json](reference_321.json) and verifies all 75 classic runs. Subsequent builds read the old traces and unchanged classics directly from the comparison page. The report counts periods of at least three seconds of quiet steering on the ground and measures the longest such stretch from 3D positions.

[test_laps.cjs](test_laps.cjs) tests the generated page's measurements, map bounds and controls without opening a browser. Refresh the atlas afterward with `--roads --reuse-photos`.

**Ramp approaches.** The first descent in Red Rock Run transitions into the ramp over 175 m. In Jungle Rush, the first bend ends 60 m before the lip and the later double ramp begins on the climb. Its transition carries the car through the last bend. Run `test_tour_drive.gd -- --test --silent --approaches` on the regular line, then add `--early-line` for early alignment. The test flags unintended loss of contact within the last 85 m before each of the three jumps for all 37 cars. It leaves other crests and jump physics alone.

**Landings.** `test_landings.gd` drives the opening jumps of Neptune's Knot, Crush Depth and Mount Mayhem and the double ramp of Solar Eclipse. Each car and track has one run with the pilot's chosen NitroX use and one with no boost input. Both start on the grid with steering assist off and continue for 1.88 seconds after the last landing. The test checks 296 approaches and 370 landings for missed jumps and rail contact.

### Driving camera and branches

The 194 individual 4K JPEGs live in `Build/Scenes-3.3.0`. [views.txt](views.txt) gives the section, progress, mode and car for each shot. The atlas computes distance from the start along each drivable path. Use the map link to jump to the photographed position. Changing the branch before a shot preserves all other choices. The **1:1** view lets you pan at original resolution.

[moments.txt](moments.txt) selects two driver views per new track. Press **1** or **2** to switch between them and the arrows to browse. At the eight long forks the atlas checks whether the two camera locations actually correspond to the left and right exits. A deep link identifies the track, selected line and one-based photo number. Zero selects the cover.

The local `films.json` records chapters, chosen branches and shared race progress in tenths of a second. MP4 files under `Scenes-3.3.0` are optional. The atlas offers video playback or a two-route comparison when the files exist at build time. On Neptune's Knot, switching between harbor and deep sea seeks the matching point in the other video. The map link follows the current playback position in the 3D view.

### Record atlas videos

[drive_reel.gd](../../Game/tests/drive_reel.gd) drives from the start for 19 short clips. The two Cloud Crossing runs marked `race` use Quick Race with opponents on the first difficulty. One activates both fire wheels and the other stays on the main road. The remaining 17 use Time Trial. Recording starts at the specified location. FFmpeg and FFprobe process 60 video frames per second from 120 physics steps, without sound or menus.

The `capture` field in `films.json` gives the car number, pilot's route choice, start and end in race meters and any ramps to boost on. The two Aurora City lines end in `frozen,9` and `ridge,9`. One crosses the icy center of the bend and the other changes sides. Both cross the last puddle. The measured effect exceeds 2% for roughly five seconds on the center line and one second on the alternate line. Switching views preserves road position.

`ice` stores ice effect in percent and absolute slip angle in degrees per frame, directly from the driving model. Atlas route numbers enumerate every reachable combination of exits and landings and may differ from the pilot's route number.

```powershell
python -B -X utf8 Art/Tour/test_ice.py --probe Build/Review320/ice-paths.json
$env:WORLD_RACE_FFMPEG = (Get-Command ffmpeg.exe).Source
$clips = @(python -B -X utf8 Art/Tour/driver_reels.py --args)
python -B tools/render_windows.py --path Game --resolution 1920x1080 --disable-vsync --rendering-driver d3d12 --fixed-fps 60 --script res://tests/drive_reel.gd -- --test --silent @clips
python -B -X utf8 Art/Tour/driver_reels.py --gather Build/Review320/Reels
python -B -X utf8 Art/Tour/driver_reels.py --check
```

[driver_reels.py](driver_reels.py) checks resolution, frame rate, decodable frame count and driving progress before collecting clips. For one track, append its code, such as `u06`, after `--args` and after the directory following `--gather`. After a geometry change, first update the route, chapters and distances in `films.json`.

### Capture driver views

Regenerate images as needed. Both passes use temporary Windows test desktops. [driver_views.py](driver_views.py) uses Pillow to check completeness, resolution and duplicates. It preserves the original JPEG data.

```powershell
$solo = @(python -B -X utf8 Art/Tour/driver_views.py --args solo)
$race = @(python -B -X utf8 Art/Tour/driver_views.py --args race)
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --uhd --solo --hunt --clean @solo
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --uhd --clean @race
python -B -X utf8 Art/Tour/driver_views.py --gather Build/Review320
python -B -X utf8 Art/Tour/driver_views.py --check
```

For a fresh build with `--roads --photos`, add `--driving-photos` to include the images alongside the atlas. `--roads --reuse-photos` picks them up automatically if the folder exists. Recheck distances and pictures after changing the road. `test_atlas.cjs` compares them with actual branches in the road data and tests switching between them.

## Steering demand and routes

The local `Build/DrivingStudy-3.3.0.md` describes the redesign. The game and [reference_321.json](reference_321.json) are sufficient to repeat the measurements. The original local study of the 15 classics documents lines driven in the video. The [track catalogue](track_catalog.py) now examines all drivable branches, including lower landings, intermediate walls and nested forks.

[steering_study.py](steering_study.py) projects the change of direction onto the local lateral axis. The road's actual orientation at each meter supplies the reference. A vertical loop therefore does not count as a tight steering turn. The comparison excludes airborne stretches and connects the two ends of the main line across the start line.

[bends.txt](bends.txt) specifies local shapes. For example, `0/109/271/hook-/-9.9` adds a reversed hook with left offset between meters 109 and 271 of segment 0. [bends.py](bends.py) matches offset, direction and curvature at the join. Distances refer to the layout before modification. A second survey measures the final driving length. Parallel inverted roads get matching suspension structures.

- [junctions.py](junctions.py) adds secondary forks and walls to selectable branches. The driver decides at the physical fork.
- [succession.py](succession.py) builds a second takeoff after a landing or adds a separate ramp to the previously continuous opposite route.
- [aerobatics.py](aerobatics.py) includes four double loops. The second arc sits beside the first, using the existing road section with room for its full width. [steep.py](steep.py) brings the vertical legs closer on 12 of 25 vertical hairpins. It preserves height, connecting directions and the other turns. Both tools move the associated track markers.
- [turn_pads.py](turn_pads.py) places pads after rings and obstacles. The six classic vertical hairpins each have two center pads about 74 m apart. For 25 new hairpins the compiler derives placement from the completed elevation profile. In a valley turn both pads sit on the climb after the reversal. The 13 wide arcs have a third inside pad after the apex. Another 29 positions in flatter hairpins are hand-fitted around obstacles, forks and bridges.
- [test_stunt_mix.py](test_stunt_mix.py) measures the compiled surfaces. Each loop group counts as one single or double loop. The test measures apex steering radius, pad position and clearance to rings and obstacles on vertical hairpins. Each physical half ramp counts once, regardless of landing options.
- [compile_tour.py](compile_tour.py) links fire wheels to multiple gates and next-lap entrances. [course.gd](../../Game/race/course.gd) manages physical access and lane choice.

[examples.txt](examples.txt) pairs two tracks for each feature. [study_links.py](study_links.py) finds the matching line on each road and computes distance from the start through the chosen branches. Without arguments it checks the local study table. Run `--write` to refresh the comparison table after changes. Measure the test cars separately.

The automated drive uses each of the five starter cars on every course with steering assist off. It compares steering input, braking, contacts and landings. The coverage check also requires the new designs to include every recorded feature of the classic tracks.

```powershell
$check = (New-Item -ItemType Directory -Force -Path Build/Review320).FullName
godot_console --headless --path Game --log-file "$check/steering.log" --script res://tests/test_stick_load.gd -- --test --silent --all
python -B -X utf8 Art/Tour/test_steering.py --log "$check/steering.log"
python -B -X utf8 Art/Tour/test_stunt_mix.py
python -B -X utf8 Art/Tour/study_links.py
python -B -X utf8 Art/Tour/test_progression.py
```

## Crossings and separate routes

All 41 new courses have at least one overpass where a single lap uses both levels. The jump on Crystal Cut is one example. Select the upper or lower pass in the atlas to move the marker. The arrows beside **3D** rotate the map. After the track code, the address stores the route, view, one-based crossing number and level. This works even when branch lengths differ.

[interlace.txt](interlace.txt) defines control points in local road coordinates. [interlace.py](interlace.py) shapes curves before the final survey, keeping entry and exit positions and tangents fixed. [tandem.py](tandem.py) adds a second independent takeoff to ten tracks. The merge and next fork are 88–136 m apart. Cloud Crossing, Phase Shift and Mount Mayhem require a separate fire wheel for each takeoff. The other seven leave one ramp open.

[crossovers.txt](crossovers.txt) and [crossovers.py](crossovers.py) define crossing exits at twelve forks. A branch switches sides in the world. The physical positions of the approaches still determine entry choice.

[weave_check.py](weave_check.py) intersects projected centerlines. It separates near-parallel and vertical sections from actual crossings and checks for 18 m of elevation difference. Two passes must be more than 135 progress meters apart and reachable in sequence. Crossings of mutually exclusive exits count separately. [test_weaving.py](test_weaving.py) also checks main-line access to both levels, independent landings, long parallel paths and fork positions. It enumerates 11,442 combinations across the 41 new tracks.

For 3D separation, `separate_ribbons` also examines near-parallel, inverted and vertical segments. A sphere around each pair of control points encloses both road cross sections. For sections at least 90 m apart in lap progress, the spheres need 7 m of clearance. This matches the airborne vehicle contact filter. The lap boundary counts as adjacent. Jumps use the planned flight path. Separate drives test real short and long landings.

For lighting comparisons, Godot samples local weather and shadows at intervals of at most 3.5 m. The point is 3.1 m above the road in its local frame, including inverted sections. The analysis assigns measured sections at least 35 m long to the chosen route and measures distance along the road to the next overpass. It can detect a second visit to the same hall at a different height.

```powershell
godot_console --headless --path Game --log-file "$PWD/Build/Review320/footprint.log" --script res://tests/test_districts.gd -- --test --silent --coverage
python -B -X utf8 Art/Tour/test_weaving.py --districts Build/Review320/footprint.log
```

## Read and edit a design

### Maps and finish lines

[The finish line](../../Game/tests/map_cards.gd) consists of two rows of eight squares. Track selection projects elevation. The radar uses a top-down view. Both follow the road at lap start. [test_finish_line.gd](../../Game/tests/test_finish_line.gd) checks position, margins and center brightness of each square in three resolutions for both maps of every active track. Clicking the line in the atlas jumps to the start and pauses playback.

[map_overpasses.gd](../../Game/tests/map_overpasses.gd) computes overpasses separately for each projection. It outlines the upper road first and draws the finish line last. After `map_cards.gd`, import the SVGs with `--import` and resave the cards with `--cards`. The test also compares every pixel of both maps for each additional course with freshly computed projections.

### Road plans

[The 80 designs](routes.txt) specify the route, elevations, features in driving order and a race tip. A row starting with `@` begins a design group. Each course has two lines. The first gives the Highway 35 environment, design length in meters, name, key features and tip. The second defines the closed control polygon. A point's optional third value is elevation level and defaults to zero.

For example, **Cloud Crossing** uses `s13 B33 l59 b68 s85+46`. The capital B marks a gated fork. Two separate half ramps follow at that location in the built course. The left wall and next fork are in the second half of the lap. Numbers are target percentages. A suffix such as `+54` requests a straight approach for the last 54 m before a ramp. It leaves the flight path and steering assist unchanged. The builder preserves feature order while finding suitable curvature and space. The finished atlas shows measured meters along the main line.

| Code | Maneuver |
| --- | --- |
| `s` | Ramp with short and long landings. |
| `h` | Jump to a high route with a separate lower road. |
| `b` or `B` | Shortcut along a second branch. |
| `l` or `L`, `r` or `R` | Left or right wall ride. |
| `t` | Gallery or ocean pressure tube. |
| `q` | Full roll around the road's longitudinal axis. |

Uppercase codes require a fire wheel before entry. The shared approach determines position and opening time. Ring rows on branches, walls and flight paths belong to the same set of 100 rings. Later designs tend to be longer and narrower. Classic placement also considers three-lap times, route choices and maneuver order.

[switchbacks.txt](switchbacks.txt) adds turns and alternative paths to the control polygons. `2/blade/61/109` creates a hairpin at the second vertex with a 61 m radius and 109 m straight. `screw` interprets the last value as elevation change per revolution. A minus sign after the shape mirrors entry and exit. `weave/786` spans 786 m of shared progress. The measured road may be longer.

[Turns](switchbacks.py) and [branches](divides.py) are checked separately. A `mirror` fork inverts one route so the roads face each other in the middle. [aerobatics.txt](aerobatics.txt) specifies loop dimensions. [aerobatics.py](aerobatics.py) measures the positions of loops and opposing roads after smoothing.

The original study and [track_study.py](track_study.py) distinguish side ramps, narrowings, rapid bank changes, inverted roads and vertical passages. Counts come from the generated road.

- [split_ramps.py](split_ramps.py) defines the outside path, gate, flight length and landing height. The continuous and takeoff lanes start in the same plane. A catch surface joins the early and long landings. The red wall covers only the jumping side.
- [steep.py](steep.py) builds vertical hairpins and steep passages. The road surface faces sideways during the hairpin, so the driver must steer. Longer inverted stretches and flat passages replace some short rolls from the first draft.
- [causeways.py](causeways.py) adds the inverted fork on Tidal Twist, six middle lanes with independent connections and road narrowings. [ribbon.py](ribbon.py) limits ordinary banking outside intentional steep turns to about 11°.
- [pressure.py](pressure.py) sets elevations before a fork. The branches can run at different depths and a flight path can cross the surface twice.

### Ice and tire grip

[glaciers.py](glaciers.py) distributes 48 puddles over twelve sections of Crystal Cut, Ice Station 7, Split Peak, Aurora City and Absolute Zero. On the last three tracks the edges join across the full width at seven low spots. `CROSSINGS` defines longitudinal position, half-length, slope and curvature. The dry line disappears briefly. Each exit leaves space for grip recovery before the next patch.

Shapes use local road coordinates. Each entry in `tour.frost.links` stores the edge, start, end and first row in the distance texture. The R8 value encodes distance to the ice edge. The same compressed table feeds [road rendering](../../Game/world/road_mesh.gd) and [tire queries](../../Game/race/course.gd), keeping grip effects on the right road even in stacked bends.

[The driver](../../Game/race/driver.gd) locates each tire using wheelbase, track width and yaw. Ice reduces lateral grip, braking and traction. With two tires on dry pavement some grip remains. Steering input stays free. The effect builds within a few physics steps and fades a little more slowly on dry ground.

[test_glacier.gd](../../Game/tests/test_glacier.gd) compares steering input, lateral speed, braking, drive force and grip recovery across all 37 cars. [test_ice.py](test_ice.py) checks outlines and optionally writes a test line for [test_ice_line.gd](../../Game/tests/test_ice_line.gd). Only the tests and atlas need this file. For each edge, `line` contains control points and `crossing` the acceptable window. The game samples the distance texture separately for each tire.

For the twelve road plans, [atlas.py](atlas.py) reads the same R8 table. It samples 50% effect crossings at half-meter intervals. Positive lateral values are to the driver's right and below the map centerline. [test_atlas.cjs](test_atlas.cjs) reads the field independently from the road files and compares every section. It also checks direct navigation through forks such as the Split Peak grotto. The last link number is a percentage of the section. The Aurora City video overlays the actual line on the map. Both recordings use shared progress to switch views.

```powershell
$probe = Join-Path (Get-Location) 'Build/Review320/ice-paths.json'
python -B -X utf8 Art/Tour/test_ice.py --probe $probe
godot_console --headless --path Game --script res://tests/test_glacier.gd -- --test --silent
foreach ($tempo in 43,50) {
    godot_console --headless --path Game --script res://tests/test_ice_line.gd -- --test --silent --pace $tempo --probe $probe
}
# Drive 110 m on dry pavement from 245 km/h, then brake normally to 180 km/h.
godot_console --headless --path Game --script res://tests/test_ice_line.gd -- --test --silent --pace 50 --entry 68 --probe $probe
```

### Save separation

[The project version](../../Game/project.godot) separates progress, active cups, ghosts and car challenges. [Profile](../../Game/core/profile.gd) accepts files only when both filename and stored identifier match the current version and mode. Test Mode opens every car, track and cup and stores results separately. The shared options file preserves language independently. Change the full version number for a new release.

[profile_migration.gd](../../Game/tests/profile_migration.gd) and [test_access.gd](../../Game/tests/test_access.gd) check isolation and switching in Options. [test_profile_play.gd](../../Game/tests/test_profile_play.gd) uses temporary files to finish a cup with test cars and then verifies saved grids, positions and points in the regular profile for one and four players.

### Scenery and underwater routes

[Art direction](art_direction.txt) supplies light direction and color, fog, density and three main motif groups per track. The builder uses the game's model and material libraries.

[pressure.py](pressure.py) defines water entry and exit. [hulls.py](hulls.py) builds continuous shells around driving and flying paths. Parallel branches share a chamber at both ends. Cables follow both centerlines. Cross braces follow the outer profile. At seams with different angles, the builder locates each brace on the continuous glass. Steel panels and portholes stay clear of seams. [test_pressure.py](test_pressure.py) checks brace continuity and clear viewing windows for marine animals.

Each of the five new underwater tracks has one encounter. Tidal Twist retains the full kraken. On Neptune's Knot, [pelagic.gd](../../Game/world/pelagic.gd) draws four moving arms with suction cups outside the tube.

[encounters.csv](../Environment/encounters.csv) lists sources for the humpback whale, kraken, volcano and tyrannosaur. [specimens.csv](../Environment/specimens.csv) covers peaks and sandstone arches. [pelagics.py](../Environment/pelagics.py), [caldera.py](../Environment/caldera.py) and [tyrant.py](../Environment/tyrant.py) prepare models for Godot.

[springs.py](springs.py) shapes the banks of three oases and two ice lakes. [calderas.py](calderas.py) fits volcanic cones to the ground. [arches.py](arches.py) places rock arches in Copper Canyon and Red Rock Run. [flora.py](flora.py) distributes jungle plants. [systems.gd](../../Game/race/systems.gd) gives each space sector distinct planets, moons and rings.

The earlier local environment comparison is `Build/Environments-2.9.1.html`.

## Environments of the 41 new tracks

[arcades.txt](arcades.txt) assigns 219 active passages to specific roads and positions. Terrain cuts and open building sides reveal earlier or later stretches of the circuit. There are 76 forks under cover and eight places where two roads share a room at different heights. A negative start reaches back into the shared approach. The end then identifies the exit on each branch. Two road IDs joined by `+` attach the structure to both levels.

[arcades.py](arcades.py) builds `Game/assets/Scenery/Passes` after the landscape and before flight paths. [arcade_footings.py](arcade_footings.py) places foundations on the terrain. [arcade_architecture.py](arcade_architecture.py) and [arcade_rock.py](arcade_rock.py) shape rooms along the road. [arcade_roofs.py](arcade_roofs.py) and [arcade_details.py](arcade_details.py) add roofs and local details. Every setting preserves the main silhouette. Smaller fittings appear from **High** Level of Detail onward.

Moving parts in turbines, water wheels, gondolas, freight cars and small orbits store their axis number alongside the material number in UV2. [The shader](../../Game/world/arcade.gdshader) uses the same game clock at both levels and for all cameras. Cable cars stop before the next support and reverse while their floors remain level. [arcade_motion.py](arcade_motion.py) calculates the full swept volume from saved vertices. Clearance checks for landing approaches, other roads and flight paths include space swept between frames.

Each file stores geometry and zones for weather shelter, light tint and acoustics. [arcades.gd](../../Game/world/arcades.gd) evaluates 3D position. At equal race progress, one car may be in a storm while another shelters under a roof. [test_arcades.py](test_arcades.py) compares both levels' triangles with car and camera clearance. Rails and gates handle collisions. Buildings add no extra collision planes.

[Four districts per track](districts.txt) define the motif and paint color. Examples include harbors, palm oases, glacier lifts and sawmills. Scenery generation treats road geometry as read-only. Galleries and industrial structures obey the same clearances on every branch.

- `landmarks.py` builds eleven assemblies in `Detail/Tour.glb` using the existing Blender library's materials, edge treatment and shading. Each track's two `.decor` files store only the names, coatings and positions it uses.
- `finishing.py` places plants on actual raised rock triangles, keeps structures oriented and fits passages to the road profiles. `works.py` mounts moving assemblies. Paired gears offset the second axis by half a tooth. Planet models rotate with game time. A bounding sphere includes every orbital position for clearance testing.
- `surfaces.py` derives terrain masks from ground and surroundings. Red encodes growth and moisture, green installations, blue rubble and alpha wind deposits. The linear RGBA8 data sits immediately before the height field in WRS2. The shader blends these weights with high-resolution CC0 materials. Cloud and space environments require no additional height field.
- `live_meshes.py` checks actual positions of the CC0 replacements loaded in Godot. Measurements are produced only with `--survey`. `clearance_tour.py` also checks roads and visibility of landing areas against the Blender track model.

### Oasis shores and vegetation

On Nile High, Obelisk Alley and Guardian Valley, [wetland.py](wetland.py) measures water level over both terrain meshes. A second run with `--check` rebuilds every file in memory, compares bytes and verifies clearance from all branches.

- `tufts.shore` contains seven shapes derived from complete Poly Haven grass models. The [manifest](../Environment/wetland.csv) also covers grass color, normal and material maps.
- Each basin has a separate `.shore` file for vegetation at both levels. The four map channels store plant density, moisture, proximity to palms and ground darkening. Shore, water and ground shadows share coordinates.
- Grass clumps sit on individual ground triangles. Above Nile High the exporter samples the top of each placed rock. Reeds form groups in shallow bays. Lily pads follow the same triangles as the waves. Each viewport controls vegetation detail independently.
- The fourth basin, `s05`, belongs to a reserve track. The full local workshop also checks it. The Windows build distributes only the three active basins.

Rebuild oases after changing `.scape`, palms or shore rocks. The [model import guide](../README.md) supports separate exports of the two tevy models with `common-reed water-lily-pads`.

```powershell
python -B Art/Tour/wetland.py
python -B Art/Tour/wetland.py --check
python -B tools/cc0_check.py
python -B tools/render_windows.py --path Game --resolution 1536x864 --rendering-driver d3d12 --script res://tests/test_wetland.gd -- --test --silent
python -B tools/render_windows.py --check
```

### Broad surfaces and snow-covered conifers

After height field or schedule changes, [watershed.py](../Environment/watershed.py) reads WRS2 files for every active course. For each track with terrain it writes a `.wth` file to `Game/assets/Scenery/Survey`. Four channels encode drainage, exposed slopes, stone and rubble. They supplement the local masks from `surfaces.py`. A coarse mesh under both terrain resolutions occludes objects behind slopes without affecting collisions or road geometry.

```powershell
python -B Art/Environment/watershed.py
python -B Art/Environment/watershed.py --check
```

Append a track key, such as `s04` for Nile High, to update one world. Checks cover elevation checksum, sample spacing, mask range and occluder position. The Windows export omits terrain files for inactive reserve courses.

[leaf_levels.gd](../../Game/world/leaf_levels.gd) draws both geometries in a narrow transition band between detailed and simpler models. Complementary pixel masks depend on the local camera. Peaks keep their silhouettes within the selected level. [test_form_levels.gd](../../Game/tests/test_form_levels.gd) checks model boundaries. [test_lod.py](../Environment/test_lod.py) compares rendered views from a stationary camera.

The local 3.4.0 comparison is `Build/SurfaceComparison-3.4.0.html`. The [sample points and reference data](../Environment/lod_340.csv) record the strongest local change at each camera position before and after the revision. Give new captures a unique label. Raw data is needed only until analysis completes. The standard series uses about 2.3 GB and the fine series about 1.0 GB in `Build/Review320`.

```powershell
$standard = python -B Art/Environment/test_lod.py --plan standard
python -B tools/render_windows.py --path Game --resolution 1536x864 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --study --solo --clean --lod=comparison $standard
python -B Art/Environment/test_lod.py comparison --reference
$fine = python -B Art/Environment/test_lod.py --plan fine
python -B tools/render_windows.py --path Game --resolution 1536x864 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --study --solo --clean --lod=ultraComparison $fine
python -B Art/Environment/test_lod.py ultraComparison --reference
python -B tools/render_windows.py --check
```

Including `ultra` in the label selects the finer model threshold at the same image size. Both passes isolate changes during model transitions.

Additional native 4K checks render one or four views at 3,840 × 2,160. The test camera creates mipmaps before analysis. Reducing width and height to one fifth then captures the fine transition patterns. In four-player mode only the top-left threshold changes. The other three views are evaluated independently as controls. A twelve-pixel border inside each view is excluded to avoid sampling adjacent images.

```powershell
$single = python -B Art/Environment/test_lod.py --plan standard
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --uhd --solo --clean --lod=solo4k $single
python -B Art/Environment/test_lod.py solo4k --count 167
$quad = python -B Art/Environment/test_lod.py --plan quad
python -B tools/render_windows.py --path Game --resolution 3840x2160 --disable-vsync --rendering-driver d3d12 --script res://tests/drive_view.gd -- --test --silent --uhd --multi --clean --settle --lod=quad4k $quad
python -B Art/Environment/test_lod.py quad4k --count 112 --quad
python -B tools/render_windows.py --check
```

`--settle` holds each new pose for 18 extra frames before measurement. This separates changes immediately after a cut from the model transition. Add `--hold` to keep even the first driver's threshold unchanged in a split-screen control run. Give it a new label such as `--lod=control4k`.

[The four-view comparison](../Environment/lod_split_340.csv) lists the largest local change per camera over three passes. `initial` starts at the cut, `stable` follows the settling interval and `hold` uses the same interval without changing the threshold.

[scans.gdshaderinc](../../Game/world/scans.gdshaderinc) offsets samples from the CC0 textures on a triangular grid. Color, roughness and normal maps use matching coordinates. Directional fissures retain their layering. [stone_fields.gdshaderinc](../../Game/world/stone_fields.gdshaderinc) adds broad variation in world space. Each of the 24 rendered test surfaces covers 192 × 128 m. [test_strata.py](../Environment/test_strata.py) checks for recurring patterns in any direction at offsets of at least five meters. It also compares brightness and detail contrast.

[conifers.mjs](../Environment/conifers.mjs) simplifies snow along distant branches and preserves the middle crown. [test_snow_lod.gd](../../Game/tests/test_snow_lod.gd) measures visible canopy and snow fraction from four directions at two image sizes. Use `--lod 1` through `--lod 4` for individual levels and `--split` for four cameras. `--angles` also checks the switch points of overlapping models on angled approaches, near screen edges and in larger groups.

```powershell
python -B tools/render_windows.py --path Game --resolution 1536x864 --disable-vsync --script res://tests/test_snow_lod.gd -- --test --silent --angles
python -B tools/render_windows.py --path Game --resolution 1536x864 --disable-vsync --script res://tests/test_strata.gd -- --test --silent
python -B -X utf8 Art/Environment/test_strata.py
python -B -X utf8 Art/Tour/track_study.py
python -B -X utf8 Art/Tour/terrain_review.py --verify
node Art/Tour/test_terrain_review.cjs
python -B tools/render_windows.py --check
```

The standard run compares new captures with [24 baseline measurements](../Environment/strata_300.csv). Use `--reference Art/Environment/strata_340.csv` to compare with [3.4.0](../Environment/strata_340.csv). Columns ending in `_330` contain the 3.3.0 data. The first number in the key identifies the world. The second distinguishes ground (0), wall (1) and jungle ceiling (2). Measurements include peak response, detail contrast, brightness, offset and source image hash.

`test_strata.py --compare` requires another set of 24 images from the old shaders. Godot's `--before` names the run only. It does not change the shaders. The earlier comparison in `Build/SurfaceComparison-3.1.0.html` embeds 14 image pairs. Rebuilding with [terrain_review.py](terrain_review.py) requires both capture sets and the two matching tree views.

## Module responsibilities

- `plan.py` interpolates the road and positions maneuvers. `ribbon.py` builds branches, elevations, wall rides and bank angles.
- `survey_check.py` verifies geometry before export. `compile_tour.py` places surfaces, obstacles, rings and switches, then writes `.road` files and menu data in `Game/core/world_tour.gd`.
- `scenes.py` distributes terrain, buildings, vegetation, structures and details. `clearance_tour.py` checks driving and flying clearance in Blender.
- `Course.track_id` is the unique key for tracks, times, ghosts, previews and lighting. IDs 0–14 are classics. IDs 15–94 include all additional designs and reserves. `Course.id` selects the base theme for materials, lighting and audio. `Tour.ACTIVE` contains 56 distinct tracks in cup order, `Tour.EXTRAS` the 41 active additions and `Tour.CATALOG` 71 rows because the 15 classics also have a separate cup. Only `Profile.track_row` denotes a selection row. `Profile.track` is always a physical course. The current stage determines the race number in a cup.
- `atlas.py` fills the atlas template. The browser combines measured roads into laps. Counting landing choices, the new designs have 11,442 routes and the classics 3,953. Each change remaps elevation, fire wheels, waterline and driver views. Switching to the same track's other entry preserves the route. Playback uses the matching Ogg file in `../Game/assets/audio/cups/` offline. Preserve this relative path to share the atlas with music. Embedded photos and routes work on their own.
- [Music editing](../Audio/editions.py) gives each venue and track its own arrangement. Classics have one Highway 35 version and a second environmental version. The [audio guide](../Audio/README.md) explains how to build the loops.

## Generate new tracks

The playable version already includes the runtime data. The following PowerShell commands edit source material. Start at the repository root with the [development setup](../README.md). Atlas captures go temporarily to `Build/Review320`.

The first command replaces an existing atlas with the planning view. Skip it for a refresh of an existing atlas.

```powershell
python -B -X utf8 Art/Tour/atlas.py
```

The following pass builds the 41 active additions. Without explicit keys, `compile_tour.py` follows the current calendar. To change one track, replace `@keys` with a code such as `w05` in `compile_tour.py` and `scenes.py`. Blender accepts it after `--strict`. Lighting and camera tests take the corresponding numeric ID, such as 19 for Cloud Crossing.

```powershell
New-Item -ItemType Directory -Force -Path Build/Review320
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Tour/landmarks.py
godot_console --headless --path Game --import
$keys = python -B -c "import sys; sys.path.insert(0,'Art/Tour'); from plan import calendar,load; r=load(); print(*[r[i-15].key for row in calendar(r) for i in row if i>=15],sep=chr(10))"
python -B -X utf8 Art/Tour/compile_tour.py @keys
python -B -X utf8 Art/Tour/hulls.py
python -B -X utf8 Art/Tour/scenes.py @keys
python -B -X utf8 Art/Tour/arcades.py @keys
python -B -X utf8 Art/Tour/sky_lanes.py
python -B -X utf8 Art/Tour/skyline.py
python -B -X utf8 Art/Tour/climate.py
python -B -X utf8 Art/Tour/test_progression.py
python -B -X utf8 Art/Tour/test_weaving.py
python -B -X utf8 Art/Tour/test_arcades.py
python -B -X utf8 Art/Tour/test_pressure.py
python -B -X utf8 Art/Tour/test_springs.py
python -B -X utf8 Art/Tour/test_calderas.py
python -B -X utf8 Art/Environment/coatings.py
python -B -X utf8 Art/Tour/race_lines.py Game/assets/roads Build/Review320/linien.json
godot_console --headless --path Game --script res://tests/test_tour_sight.gd -- --test --silent --sightlines
blender -b --factory-startup --python-exit-code 1 --python Art/Tour/clearance_tour.py -- --sightlines --strict
godot_console --headless --path Game --script res://tests/map_cards.gd -- --test --silent
```

`sky_lanes.py` finds clear flight corridors for aircraft and taxis using the final scenery. `skyline.py` places mountains outside those corridors. `climate.py` positions the 184 active [weather events](climate.txt) along roads and jumps. Each event anchors to a specific road. Even in split-screen, visibility, weather and sound follow each car independently while animals move the same way for every player.

[hunting.py](hunting.py) reserves the space swept by the jungle tyrannosaur. After a model change, run `python -B -X utf8 Art/Environment/tyrant.py`, then import into Godot. [encounters.csv](../Environment/encounters.csv) identifies the source.

The sight test writes a ray from the driving camera to the landing for every short and long jump. Blender tests the rays against the scenery. By default the check covers the 41 active designs.

Captures and moving model measurements require a real GPU. The Windows helper uses a separate invisible test desktop. Light sample positions and photos must match the final road. Image imports use the existing collection settings.

```powershell
$ids = python -B -c "import sys; sys.path.insert(0,'Art/Tour'); from plan import calendar; print(*[i for row in calendar() for i in row if i>=15],sep=chr(10))"
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/test_pressure.gd -- --test --silent --samples
python -B -X utf8 Art/Tour/test_pelagic.py
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/test_tour_worlds.gd -- --test --silent --survey @ids
blender -b --factory-startup --disable-autoexec --python-exit-code 1 --python Art/Tour/clearance_tour.py -- --sightlines --live --strict
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/bake_light.gd -- --test --silent @ids
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/postcards.gd -- --test --silent --atlas @ids
python -B tools/render_windows.py --check
python -B -X utf8 Art/Tour/import_artwork.py
godot_console --headless --path Game --import
godot_console --headless --path Game --script res://tests/map_cards.gd -- --test --silent --cards
godot_console --headless --path Game --script res://tests/cup_covers.gd -- --test --silent
godot_console --headless --path Game --script res://tests/postcards.gd -- --test --silent --atlas-existing
python -B -X utf8 Art/Tour/atlas.py --roads --photos --driving-photos
```

Optionally run `node Art/Tour/test_atlas.cjs` to check all 15,395 routes and the links between cup entries. Opening the finished atlas only requires a browser.

The archived `Build/Environments-2.9.1.html` uses positions on the routes of that release. For new comparisons, specify each shot separately by track ID, road section and distance in `drive_view.gd`.

The atlas reads four location markers from each new scenery header and adds events from the weather plan. Main-road position is shared progress. `atlas.py` converts it to the actual length of the chosen branches. [atlas_features.py](atlas_features.py) derives colored elevation markers from surfaces, roads and scenery. [test_progression.py](test_progression.py) compares the opening two, middle three and closing two races of each special cup using distance, maneuvers and total direction change.

`Flyby.VISTAS` defines selected opening camera moves. Refresh the opening photo after moving a camera. `test_flyby_clear.gd` reads depth at 135 points per view, reports nearby objects and checks for obstructions at the center. It saves no images. Inspect individual flagged positions afterward. For example, `10,106` identifies Magma Switch, 6% into the second camera move.

```powershell
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/test_flyby_clear.gd -- --test --silent --fine
python -B tools/render_windows.py --path Game --rendering-driver d3d12 --resolution 1152x648 --script res://tests/tour.gd -- --test --silent --clips --clean --study=10,106
python -B tools/render_windows.py --check
```

The comparison page works independently of the temporary measurement images in `Build/Review320`.

## Compare rendering cost

[Performance runs](../../Game/core/benchmark.gd) with `--benchmark --timings` produce logs. [frame_times.py](frame_times.py) checks for native 4K at the High preset and 100% render scale. Incomplete runs, resolution changes and inactive track IDs fail validation. Use `--all` to require the entire calendar for each tested player count. Omit it for individual circuits.

For full laps measured in several sessions, combine the logs with `--join`. GPU, graphics settings and screen layout must match. Each track may appear only once per player count. `--all` then validates the combined calendar.

```powershell
python -B -X utf8 Art/Tour/frame_times.py --all --table Build/Benchmark/4k.log
python -B -X utf8 Art/Tour/frame_times.py --join --all --table Build/Benchmark/lap1.log Build/Benchmark/lap2.log
python -B -X utf8 Art/Tour/frame_times.py --join-sectors --all --table Build/Benchmark/part1.log Build/Benchmark/part2.log
```

Section tests use the same frame count per track, so the script takes the harmonic mean of the frame rates. With `--lap` it verifies totals from 100 m sectors and divides total frames by measured driving time. It reports classics and new circuits separately.

## Check opponents and unlock tasks

[The starting grid](../../Game/core/profile.gd) uses the five starter cars and first reward group on Easy, the two middle groups on Medium and the last group on Hard. Body identity comes from `Fleet.FILES`. Human players may pick the same car. AI skips any occupied body. Cup points and the active grid are saved together.

`--compare-levels` runs the AI on an empty track at all three levels in the same Reefline GT and reports cases where a higher level ties or loses. Use `--grid --level=0`, `1` or `2` for full fields. All six seats use the autopilot, with the last five filled by the drawn opponents.

```powershell
godot_console --headless --path Game --script res://tests/test_rival_grid.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_fair_play.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_rival_pace.gd -- --test --silent --tour --compare-levels
godot_console --headless --path Game --script res://tests/test_event_tasks.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_task_panel.gd -- --test --silent --intro
```

[Event tasks](../../Game/core/event_tasks.gd) use the highlighted AI level during cup setup. Car and seat choices are known by the track intro. The goal test checks 32 car tasks and 148 design tasks. The input test also checks navigation and starting a race while the list is expanded.

## Main tests

```powershell
godot_console --headless --path Game --script res://tests/test_tour_worlds.gd -- --test --silent --final
godot_console --headless --path Game --script res://tests/test_finish_line.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_tour_menu.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_podium.gd -- --test --silent --finish
godot_console --headless --path Game --script res://tests/test_airways.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_districts.gd -- --test --silent --all
godot_console --headless --path Game --script res://tests/test_wall_impact.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_combo.gd -- --test --silent --all
godot_console --headless --path Game --audio-driver Dummy --script res://tests/test_cup_music.gd -- --test --mix --native
godot_console --headless --path Game --script res://tests/test_quality.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_cup_entries.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_cups.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_tour_save.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_ghost.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_routes.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_guardrails.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_clearance.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_airfleet.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_camera.gd -- --test --silent --tour --metered
godot_console --headless --path Game --script res://tests/test_assistance.gd -- --test --silent --tour-ramps
godot_console --headless --path Game --script res://tests/test_freeflight.gd -- --test --silent --trace
godot_console --headless --path Game --script res://tests/test_tour_lines.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_side_lanes.gd -- --test --silent --fleet
godot_console --headless --path Game --script res://tests/test_vertical.gd -- --test --silent --fleet
godot_console --headless --path Game --script res://tests/test_route_pairs.gd -- --test --silent --fleet
godot_console --headless --path Game --script res://tests/test_tour_drive.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_landings.gd -- --test --silent
godot_console --headless --path Game --script res://tests/test_tour_drive.gd -- --test --silent --fleet 34 4
godot_console --headless --path Game --script res://tests/test_tour_drive.gd -- --test --silent --fleet --early-line 34 4
godot_console --headless --path Game --script res://tests/test_pickups.gd -- --test --silent --tour
godot_console --headless --path Game --script res://tests/test_sessions.gd -- --test --silent --tour --hard-only
godot_console --headless --path Game --script res://tests/test_licence_drive.gd -- --test --silent --all
godot_console --headless --path Game --script res://tests/test_rival_pace.gd -- --test --silent --tour --three-laps --pilot --ramp-report
```

### Driving and cameras

[test_vertical.gd](../../Game/tests/test_vertical.gd) checks loops, vertical hairpins and parallel inverted roads in four camera views. With `--fleet`, all 37 cars drive the four compact double loops and 25 vertical hairpins. Cars approach at 80 m/s. The pilot steers and brakes without assist. The 1,073 drives verify that every expected boost pad activates. Missed pads, rail contacts, interruptions between loops and leaving the road are errors.

`test_tour_lines.gd` drives 814 combinations of route choices, three-way forks and separate high and low roads. The pilot collects its own fire wheels. Half ramps count only when the car leaves the surface. The atlas also distinguishes different jump lengths onto a common landing road. `test_airfleet.gd` checks both distances for every car.

[test_route_pairs.gd](../../Game/tests/test_route_pairs.gd) measures both paths at eight long forks. Add `--fleet` for all 37 cars. A ramp fork also gets a short-landing pass. Each `PAIR` row identifies the track, car and variant (0 main, 1 long alternate landing, 2 short alternate landing), then split-to-merge time, elapsed race time, planned length in meters, rail hits in the section and exit speed. The 3.2.1 baseline used light steering assist on the routes available then.

`--fleet --wide-entry` repeats the four ramps with an entry target 1.45 m farther out. The driver steers back to center by meter 55 of the approach. Only steering input changes.

`test_side_lanes.gd` starts on the grid with assist off, drives to each side ramp and collects the fire wheel for any closed entrance. It first slows before the lip and then repeats the approach with NitroX. The test checks the actual landing and difference in jump lengths. The default cars are Reefline GT, Ton Breaker and Kitehawk. Use `--fleet` for all 37 cars and `--trace` for takeoff values.

The two `test_tour_drive.gd --fleet` passes compare all 37 cars over three laps on Crush Depth and Orbit Break. With `--early-line` the driver releases NitroX earlier, brakes when necessary and aligns to center. Boost remains available at the lip. Assist stays off. The output uses `off deck` for missed landings. `MISS` rows give track, car, lap, flight path, lane offset, lateral speed, takeoff speed and lateral offset at the end of flight.

`test_sessions.gd` sends regular keyboard events. `--tour --hard-only` drives 56 tracks against five Hard opponents. `--stops` logs red gate states on approach.

`test_licence_drive.gd --all` starts with the five starter cars and drives the 32 tasks. Individual probes such as `--cups --only 20` assume prerequisite tasks are complete. `--coast` omits extra in-air boost for this cup run.

The final test drives the first car with normal inputs every eight physics steps. Without `--pilot`, six AI drivers run. Use the results to compare lap lengths and find road errors. With `--ramp-report`, each `HALF` row lists track number, takeoff edge, AI launches, short and long jumps and missed landings. Controller feel, side-by-side legibility and the balance between driving styles still need playtesting.

### Time half ramps

The local `Build/Shortcuts-3.4.3.md` links each measured takeoff and, for gated ramps, the fire wheel. [test_shortcut_time.gd](../../Game/tests/test_shortcut_time.gd) uses the same car, starting pose, speed and boost reserve for each pair. The pilot sends normal commands at 30 Hz to physics running at 120 Hz. Both routes start open. [test_tour_lines.gd](../../Game/tests/test_tour_lines.gd) checks the approach to the wheel separately.

Timing starts on the same feeder road. The first comparison is at the merge and the second up to 90 m farther along the shared road. The advantage must remain at least one physics step at both points after landing. With boost, manual consumption must agree within one physics step. Normal pads remain active and steering assist stays off.

`--classic` drives the fire-wheel-gated half ramps on all 15 classics. `--reference` omits the local takeoff and exit corrections. `--successive` checks all four combinations of short and long landings on Mistfall Pass. Boost on the first jump should leave the second choice independent. [test_motion.gd](../../Game/tests/test_motion.gd) with `--strips` checks speed at takeoff and rotation windows.

```powershell
$drive = @('--headless','--path','Game','--script','res://tests/test_shortcut_time.gd','--','--test','--silent','--fleet','--speed','85,62,96','--trace')
godot_console --log-file "$PWD/Build/Reference.log" @drive --classic --reference
godot_console --log-file "$PWD/Build/Classic.log" @drive --classic
godot_console --log-file "$PWD/Build/Tour.log" @drive
godot_console @drive --successive
godot_console --headless --path Game --script res://tests/test_motion.gd -- --test --silent --strips
python -B Art/Tour/test_shortcuts.py --reference Build/Reference.log --classic Build/Classic.log --tour Build/Tour.log
```

[The analysis](test_shortcuts.py) requires all 37 models, three entry speeds, both boost variants and at least one comparison free of rail hits on both paths for every route choice. Classic ramps that were already consistently faster must retain identical measurements. Split a run across processes by replacing `--fleet` with selections such as `--model 0,1,2`. The analysis accepts multiple non-overlapping logs in each group.

### Interactive comparison

In `Build/Shortcuts-3.4.3.html` select a ramp, car, approach speed and boost. The closest-run control selects the smallest lead at either checkpoint for the current ramp. Each state has a shareable address. If a ramp has several landings or side paths, the route selector lists them.

The chart uses lines recorded with Reefline GT. The timing figures refer to the selected car. These commands add reference positions to the logs above and build the offline HTML file.

```powershell
$line = @('--headless','--path','Game','--script','res://tests/test_shortcut_time.gd','--','--test','--silent','--model','0','--speed','85','--paths')
godot_console --log-file "$PWD/Build/ClassicPaths.log" @line --classic
godot_console --log-file "$PWD/Build/TourPaths.log" @line
python -B -X utf8 Art/Tour/shortcut_view.py --reference Build/Reference.log --classic Build/Classic.log --tour Build/Tour.log --paths Build/ClassicPaths.log Build/TourPaths.log
```

### Recheck close outcomes

[test_shortcuts.py](test_shortcuts.py) also compares main-road time, rail contacts and manual boost use with the matching reference. For previously slower classic paths it requires a median gap of at most 5%, with at least 95% of gaps below 10%.

A second pass selects ramps with a lead below 0.25 seconds from the first table. It picks up to three distinct cars per ramp with the smallest margins. The repeat covers all routes and both boost variants at 67, 71, 75, 79, 82, 88, 92 and 94 m/s. These commands use the three logs above.

```powershell
$sets = @('--reference','Build/Reference.log','--classic','Build/Classic.log','--tour','Build/Tour.log')
python -B -X utf8 Art/Tour/test_shortcuts.py @sets --write-sweep Build/CloseRuns.json
$repeat = @('--headless','--path','Game','--script','res://tests/test_shortcut_time.gd','--','--test','--silent','--trace','--sweep',"$PWD/Build/CloseRuns.json")
godot_console --log-file "$PWD/Build/CloseClassic.log" @repeat --classic
godot_console --log-file "$PWD/Build/CloseTour.log" @repeat
python -B -X utf8 Art/Tour/test_shortcuts.py @sets --sweep Build/CloseClassic.log Build/CloseTour.log
```

### Compare two driving-camera recordings

Switch between main road and half ramp to see the other recording at the same time. Both Pyramid Dash drives use the same starting position, car, design and boost. The videos run at 60 fps. Timings use 120 Hz physics and interpolation at the checkpoint. The final video frame is unsuitable for precise timing.

`--record-inputs` saves a sequence of throttle, brake, steering, drift, boost and both rotation axes per branch. [The recorder](../../Game/tests/shortcut_reel.gd) replays only the controls and verifies position, speed and road at every physics step. Both recordings are silent. Temporary files go to `Build/Review320/Reels`.

```powershell
godot_console --headless --path Game --script res://tests/test_shortcut_time.gd -- --test --silent --classic --track ed2 --lip 7 --model 18 --speed 85 --mode 1 --record-inputs --trace
$views = @('ed2-7-0-18-85-1-main,Pyramid-Dash-Main','ed2-7-0-18-85-1-jump,Pyramid-Dash-Half-Ramp')
godot_console --headless --path Game --script res://tests/shortcut_reel.gd -- --test --silent @views
$env:WORLD_RACE_FFMPEG = (Get-Command ffmpeg.exe).Source
python -B tools/render_windows.py --path Game --resolution 1920x1080 --rendering-driver d3d12 --disable-vsync --script res://tests/shortcut_reel.gd -- --test --silent @views
```
