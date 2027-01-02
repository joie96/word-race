# World Race audio

The [normal game build](../../docs/Build.md) uses the pinned asset pack. The offline production steps below also require the local recording sessions, sources and review files. They are kept outside the Godot project. The Windows and Linux builds use the same processed game audio.

The local `ElevenLabs/manifest.json` lists the generation ID, parameters and SHA-256 hash of each selected take. Earlier sources are documented in `sources.json` and `Kenney/README.md`.

## Build the local player from a checkout

After [installing the game assets](../../docs/Build.md#optional-checks), install NumPy and make FFmpeg available on your search path. These commands build an offline track atlas and an English music player from the local game files. They use the [track list](tracklist.py) for titles, tempos and listening notes. No recording sessions are needed.

```powershell
python -B -X utf8 Art/Tour/atlas.py --roads
python -B -X utf8 Art/Audio/album.py
```

Open `Build/RaceMusic-3.3.0.html` in a browser with Ogg support. Leave it next to `Build/TrackAtlas.html` so their links work. The player uses regular track previews when no driving photos are installed. **In race** appears only if you have captured the complete set of optional excerpts. To check the player and atlas without opening a browser, use Node.js.

```powershell
node Art/Audio/test_album.cjs
node Art/Tour/test_atlas.cjs Build/TrackAtlas.html --preview
```

## Race music since 3.3.0

A venue determines its musical family. Moving a race between the eight special cups leaves its music intact. Highway 35 has a separate championship recording for each of the 15 classics.

- The 56 special cup entries and 15 Highway 35 entries each have a distinct ElevenLabs instrumental. The local `CupSessions/eleven.json` contains 71 unique generation IDs and hashes. Each result reports 48 seconds and 360 credits, a total of 56 minutes 48 seconds and 25,560 credits. The `prompt` field contains an excerpt from the generation log. The optional `direction` field records the musical brief.
- `CupSessions/edits.txt` gives the measured tempo, starting cue, sequence of four-bar phrases and instrumentation. [editions.py](editions.py) overlaps adjacent phrases and [studio.py](studio.py) builds the second half and the return to the opening. The loops run for 81–97 seconds each, or 104.5 minutes in total. Rebuilding them locally costs no additional credits.
- The nine selectable tracks are drawn from these recordings. The quieter menu mix still uses the earlier take of *Solar Wind*. This update left engines, ambience and race cues unchanged.
- [circuits.txt](circuits.txt) and [arrangements.txt](arrangements.txt) document earlier drafts. Each recording in the current edit list appears exactly once in the race schedule.

### Build and compare the race mixes

Run from the repository root with the local production files in place.

```powershell
python -B -X utf8 Art/Audio/cup_scores.py
python -B -X utf8 Art/Audio/check_scores.py
python -B -X utf8 Art/Audio/test_variety.py
godot_console --headless --path Game --import
godot_console --headless --path Game --audio-driver Dummy --script res://tests/test_cup_music.gd -- --test --mix --native
python -B -X utf8 Art/Audio/album.py
node Art/Audio/test_album.cjs
```

Append a track code such as `ss04` to the first command to rebuild one piece. [check_scores.py](check_scores.py) decodes all 71 stereo files. It checks duration against bar count, levels, 344 edits, source assignments and duplicates.

[test_variety.py](test_variety.py) finds the closest four-bar match between pieces. It normalizes bar duration, subtracts each piece's mean spectrum and compares changes across 48 frequency bands. The report lists each group's closest pair and the bars to audition. A common rhythm can also produce a high correlation.

The local player opens at `Build/RaceMusic-3.3.0.html`. **8 bars per track** plays the current list once from the selected piece. It starts near a four-bar boundary, fades both ends of each excerpt and respects pause and volume. This does not affect race playback.

**In race** plays a 20-second game mix from the selected event with Reefline GT and five rivals. The excerpt covers seconds 4–24 of the music. Switching to the solo recording preserves the musical position. Switching back outside the excerpt starts the mix at second 4. Each waveform comes from the file being played.

### Capture new race examples

[The recording test](../../Game/tests/audio_capture.gd) uses the silent Dummy driver to record the game's own mix. [race_samples.py](race_samples.py) calculates the offset to the solo track in three independent windows and rechecks the encoded Vorbis excerpt after trimming. It keeps the game levels and fades just the first and last 55 ms.

```powershell
python -B -X utf8 Art/Audio/race_samples.py --capture --jobs 3
python -B -X utf8 Art/Audio/race_samples.py --print-mixes --jobs 3
python -B -X utf8 Art/Audio/race_samples.py --check
python -B -X utf8 Art/Audio/album.py
node Art/Audio/test_album.cjs --require-mixes
```

The first command creates a temporary profile for each race and stores recordings in `Build/Review320/Mixes`. Use `--resume` to continue an interrupted pass of the same version. Append a track code to the first two commands to process a single piece. The player reads the music from `Game/assets/audio/cups` and the 71 excerpts from `Build/Scenes-3.3.0/In-Race`. Keep those relative paths intact when reviewing locally. The excerpts are excluded from the Windows package.

## Earlier recordings

### Music in 3.1.0

Each cup originally had one musical source. Sound provided five new instrumentals. The [arrangement plan](arrangements.txt) lists the 79 variations active at the time. Three tracks from retired circuits remained available in the manual music selector through 3.2.1.

| Cup | Title | Recording |
| --- | --- | --- |
| Highway 35 | Starting Line | Sound · Startline |
| Cloud Rush | Updraft | Sound · Jetstream |
| Ocean Surge | Aurora | ElevenLabs via Higgsfield · ice |
| Glacier Storm | Ice Spark | Sound · Whiteout |
| Desert Heat | Mirage | Sound · Mirage |
| Jungle Roar | Wild Current | ElevenLabs via Higgsfield · jungle |
| Space Raiders | Solar Wind | ElevenLabs via Higgsfield · solar |
| Volcano Run | Ember Trail | ElevenLabs via Higgsfield · melt |
| Voltage Canyon | Arc Flash | Sound · Arcflash |

The five WAVs and their session files live in `CupSessions`. Each arrangement specified tempo, the order of eight-bar sections, accompaniment, rhythm and density. [Acoustic zones](../../Game/core/acoustic_space.gd) controlled wind, ambience and reverb around local events. At this stage the dinosaur and storm scenes had no separate effects recordings.

### Sources and costs through 2.8.7

| Source | Files | Seconds | Higgsfield credits |
| --- | ---: | ---: | ---: |
| Mirelo SFX 2.0 via Higgsfield | 19 | 134.1 | 63.90 |
| ElevenLabs Music v2.5 via Higgsfield | 4 | 383 | 55.68 |
| Higgsfield total as of 2.8.0 | 23 | 517.1 | 119.58 |
| Kenney Impact Sounds, CC0 1.0 | 2 | 0.98 | 0 |

2.8.1 used no further credits. The following Sound Effects v2 sessions ran directly through ElevenLabs. Each request returned four variants. Durations refer to the requested length of the selected takes. Costs are sums of the price fields in all results, without separate account verification.

| Version | Requests | Variants | Selected seconds | Estimate | Reported credits |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2.8.2 | 12 | 48 | 33.87 | 677.4 | 226.13 |
| 2.8.3 | 5 | 20 | 10.90 | 218 | 73.8 |
| 2.8.4 | 6 | 24 | 4.89 | 97.8 | 32.6 |

The menu remix used an existing instrumental. The engine names describe designed arcade timbres rather than measured engines. No effects or music were copied from the reference games.

### Selected sounds in 2.8.7

The local selection file `Feinwahl/Favoriten-2.8.7.json` covers 19 events. It assigns five ring sounds, six menu actions, two starting signals and three impact strengths each for front and side contacts. The other 95 files, including all engines and music, stayed unchanged.

`Feinwahl/uebernehmen.py` rebuilds individual events from the original listening samples and verifies their PCM hashes against the catalogue. Use `--check` to verify installed WAVs. `Feinwahl/README.md` covers the local rebuild. No new recordings were ordered.

### Engines and comparisons in 2.8.6

The mix raises the player's idle, exhaust, manifold and intake by 1.8 dB. Each AI car has a separate engine with synchronized manifold, idle and pass-by audio. Distance comes from the closest local driver. View directions and screen layout determine stereo position. An opponent audible to two local drivers plays once. The group level is limited when cars bunch up.

The local comparison at `Build/Audio-2.8.6/Hoervergleich.html` includes 38 alternatives. Each group starts with the 2.8.5 sound as A. In the engine comparison B is the new mix. The underlying 114 game files were unchanged. See `Feinwahl/README.md` for sources and verification.

### Selected sounds in 2.8.5

The nine groups in `Auswahl/Favoriten-2.8.5.json` use 27 WAVs. The other 87 files came from 2.8.4. The local `Auswahl/Quellen.json` lists the sources. The selection required no new generation jobs.

`Auswahl/favoriten.py` uses the same recordings and envelopes as the comparison. The 27 original sounds in `Auswahl/Basis284` remain the level reference and variant A even after installing the new versions. Run `python -B -X utf8 Art/Audio/Auswahl/favoriten.py --check` to compare the WAVs with an in-memory rebuild. Since 2.8.7, 19 references live in `Feinwahl/Basis286` and the eight still in use live in the game folder. The older build writes only to those two destinations, preserving later selections.

## Rebuild the audio locally

Install Python with NumPy, FFmpeg with libvorbis and Godot 4.8. The game itself uses the processed assets. Only run these commands if you have the local source library.

```powershell
python -B Art/Audio/build.py
python -B -X utf8 Art/Audio/cup_scores.py
python -B -X utf8 Art/Audio/check_scores.py
godot_console.exe --headless --path Game --import
```

The first command writes effects and five older music tracks to `Game/assets/audio`. The next two build and verify 71 race tracks in `cups`. To check existing files without writing to them, run `python -B Art/Audio/build.py --check`. It tests levels, DC offset, duplicate signals, loop seams, stereo and music bar lengths. A seam is measured after decoding against ordinary changes between adjacent samples.

| Module | Responsibility |
| --- | --- |
| [engines.py](engines.py) | Seven engine profiles, each with phase-aligned idle, exhaust, low manifold and intake loops. Resonance and level distinguish the profiles. |
| [foley.py](foley.py) | Rolling noise, tires, transmission, NitroX, flight, landing, impacts and cues. |
| `Auswahl/favoriten.py` | Reference sounds for the second comparison, lap and finish signals, spins, bonuses, fire wheel, slip and drift. |
| `Feinwahl/uebernehmen.py` | The 19 selected ring, menu, countdown and car contact sounds. |
| [locations.py](locations.py) | 15 stereo ambiences, ten close-range layers and the transition underwater. |
| [score.py](score.py) | Four earlier instrumentals and the quieter *Solar Wind* menu mix. |
| [cup_scores.py](cup_scores.py) | 71 race cuts for eight special cups and Highway 35. Nine are directly selectable. |
| [dsp.py](dsp.py) | Editing, filtering, mixing, looping and 44.1 kHz output. |

The result includes 84 uncompressed PCM16 WAVs for short effects and RPM-dependent sounds. Ogg Vorbis carries 25 ambiences, the five earlier music tracks including the menu mix and 71 race tracks.

## Runtime playback

[Game/core](../../Game/core/) contains the mixer in `sound.gd`, acoustic transmission in `gearbox.gd`, spatial queries in `acoustic_space.gd` and music selection in `playlist.gd`. [fleet.py](../fleet.py) writes tuning into the car table. Seven engine families cover turbo four, inline six, V8, V10, heavy diesel, turbine and twin V8. The 35 base cars differ in timbre, idle, rev limit and level. Ghost 36 shares Snapfire's tuning and Jawbreaker shares Overcrank's.

### Choosing music

**Automatic** plays a dedicated recording for each race. For example, Nimbus Rise uses *Starting Line* in Highway 35 and *Updraft* in Sky to Sea, Quick Race and Time Trial. Choose a title manually to loop the same recording on every circuit.

| Title | Tempo | Fixed recording under `audio/cups` |
| --- | ---: | --- |
| Solar Wind | 152 BPM | `osp1` |
| Aurora | 140 BPM | `usc2` |
| Wild Current | 144 BPM | `jvj2` |
| Ember Trail | 148 BPM | `vom2` |
| Updraft | 136 BPM | `wvc2` |
| Ice Spark | 154 BPM | `eic2` |
| Mirage | 128 BPM | `sed1` |
| Arc Flash | 130 BPM | `cclng` |
| Starting Line | 148 BPM | `hvc2` |

Each race loads one piece and loops it at a bar boundary. Only menu previews use two players for crossfades. The shared settings store volume and track selection.

The menu mix runs for 80 seconds at 96 BPM. Spectral processing softens short drum transients, keeps sustained synth notes and spreads reflections across the loop boundary. Bar-level gain smooths the lead melody. The menu plays at −10.6 dB relative to the music slider, 7.5 dB below 2.8.3. Race tracks and previews use −2.6 dB. Each source retains its trim through a crossfade. Going back immediately reverses the fade.

## Vehicles and cues in 2.8.4

These notes describe the earlier sound design. The selection history above identifies later replacements.

Of the 23 selected takes in `ElevenLabs/manifest.json`, 19 entered the build. `glass`, `bing`, `select` and `confirm` remained archived. `airbox` and `pipes` supplied intake and exhaust. `tick` and `sweep` supplied menu feedback. `prism`, `flux` and `motes` formed the ring cue. `fender`, `bumper` and `chassis` supplied rubber, bumper and body sounds.

### Engines and loop boundaries

The recordings and tuning carried over from 2.8.3. The build removes narrow whistles from intake and exhaust. High frequencies follow the engine pulse and intake rises under load. The 21 idle, engine and intake loops keep the low manifold layers. Full throttle reduces the low component by up to 1.4 dB while coasting preserves the original balance.

The twin V8 mixes two slightly offset V8 runs. Rocket propulsion combines a pressure layer with the turbine. The V10 processes out-of-phase bass separately before mono output. The offline checks cover level jumps, saturation and mono compatibility across 28 layers.

An upshift briefly dips by at most 1.72 dB while the engine glides to its next ratio. Controller feedback is independent. A garage preview lasts 2.52 seconds. Changing cars quickly fades out the previous voices over 84 ms.

The 37 PCM loops each span exactly 176,400 active frames at 44.1 kHz. A duplicate first frame just beyond the loop removed a click in Godot 4.8 testing. [Godot issue 119778](https://github.com/godotengine/godot/issues/119778) describes a related boundary problem. `test_audio.gd` compares each loop with two concatenated PCM copies at five fixed speeds and during acceleration. Buffer sizes alternate between 512, 223, 256 and 105 frames. The test verifies that playback actually crosses the boundary.

Each local car uses an `AudioStreamSynchronized` for exhaust and manifold. Both start on the same sample and follow the same RPM. Throttle, load and rev blips also affect the low layer. Exhaust continues after throttle release. Intake follows RPM over a narrower pitch range. Distant cars originally used a single spatial exhaust track.

### Pickups, menus and impacts

The ring attack combines an electric transient, a rising layer and a quiet shimmer. Its dominant overtone is near 1,551 Hz. Each player has an independent sequence of five recordings. From the sixth closely spaced ring the attack alternates. Pitch rises 16.3% over the first four steps and resets after half a second. Active NitroX ring amplification adds 2.8%. Stunt cues leave the sequence intact. **Race Cues** controls its level.

| Time since previous pickup | Recording | Duration at base pitch |
| --- | --- | ---: |
| First ring or at least 300 ms | `ring` | 292 ms |
| 105 to under 300 ms | `chain` or `chain_alt` | 154 ms |
| Under 105 ms | `rush` or `rush_alt` | 98 ms |

Selection, confirmation, back, value change, group switch and locked selection share three dedicated voices. **Menu Sounds** also affects the pause menu. Selection lasts 69 ms and a setting step 50 ms. Rapid steps get quieter. Loading a race lets confirmation finish.

In **Options → Audio**, press **V**, **RT** or the button on the right to preview cars, ambience, race cues or menu sounds. Moving a slider keeps the current engine or ambience position. The short engine preview lasts 1.42 seconds. The pickup preview plays one ring followed by five more, with spacing dropping from 151 to 90 ms. Moving to another row stops the sequence.

Car contacts select one of six recordings. Light knocks, heavy impacts and body crunches each have a side variant with added scraping. A single recording carries all components, with pitch and level influenced by both cars' masses.

Two stereo channels place single-player impacts on the struck side. Glancing corner hits retain the bumper sound. In split-screen, contact with an AI car plays on the affected driver's side. Two local drivers share one centered hit. Guardrails retain separate touch, impact and scrape sounds.

The start light briefly lowers vehicle sound only during each signal. Ring pitch climbs in four small steps. The lower stunt cue stays distinct during a chain.

## Check audio silently

```powershell
godot_console.exe --headless --path Game --audio-driver Dummy --script res://tests/test_mix.gd -- --test --mix
godot_console.exe --headless --path Game --audio-driver Dummy --script res://tests/test_audio.gd -- --test --mix
godot_console.exe --headless --path Game --audio-driver Dummy --script res://tests/audio_capture.gd -- --test --mix --track 3 --car 1 --time 23
```

The first two tests cover car tuning, sources, spatial sound, musical loops, menus and channel lifetime. The third captures the game's internal stereo mix to `Build/AudioQA28`. It never uses the microphone or system output.

| Capture arguments | Scenario |
| --- | --- |
| `--bench 1 --body --time 7` | Three center hits followed by three side hits. |
| `--menu --with-music --time 14` | Menu cues and garage music. |
| `--bench 2` | Double Barrel on a test straight. |
| `--seats 4 --loud` | Four players at maximum volume. |
| `--bench 1 --cues --time 12` | Three car contacts, one guardrail hit, single and chained rings and countdown. |
| `--track 14 --time 112` | Music looping during a long race. |
| `--intro` | Keep the track preview active. |
| `--tour --track 48 --time 108` | Nile High, written separately to `Build/Review320/Mixes`. |
| `--menu --time 10` | Menu navigation and two garage revs. |
| `--bench 1 --engine-only --time 9` | Idle, exhaust, manifold and intake alone. |

`--track` accepts all active circuit IDs, including the 41 additions. For a fixed-step comparison, Godot's Movie Maker needs a renderer. The Windows helper uses a temporary test desktop and the silent Dummy driver. Create `Build/AudioQA28` before running it.

```powershell
python -B tools/render_windows.py --path Game --write-movie "$PWD/Build/AudioQA28/mix.avi" --fixed-fps 120 --disable-vsync --resolution 256x144 --script res://tests/audio_capture.gd -- --test --mix --fixed-mix --bench 1 --time 10
```

The audio is saved as `bench1_fixed.wav`. The temporary AVI can be removed after measurement.
