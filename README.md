# World Race

An arcade racer for Windows and Linux with **37 cars, 56 tracks and nine cups**.
Race solo or play with up to three friends on one screen. Use NitroX to
reach upper routes, chain tricks in midair and unlock cars and body kits.

[**Play directly**](#play-directly) · [Windows launcher](#windows-launcher) · [Linux launcher](#linux-launcher) · [Build](#build) · [Screenshots](#screenshots) · [Artwork](Artwork/)

[![The Reefline GT follows five rivals between giant turbines on the glass track at Nimbus Rise](docs/screenshots/nimbus-rise.webp)](docs/screenshots/nimbus-rise.webp)

## Play directly

[**World Race 3.8.0 · Full game**](https://github.com/joie96/world-race/releases/tag/v3.8.0)

Save **five files** in one folder. Allow **8 GiB** of free space.
No installation, extraction or internet connection is required to play.

**1. Choose the game for your system.**

| System | Download | Total with data |
| --- | --- | ---: |
| Windows x64 | [**WorldRace.exe**](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace.exe) | 6.77 GiB |
| Linux x86-64 with Vulkan | [**WorldRace.x86_64**](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace.x86_64) | 6.08 GiB |

**2. Download all four shared data files.**

[WorldRace-Data-01.pck](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace-Data-01.pck) ·
[WorldRace-Data-02.pck](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace-Data-02.pck) ·
[WorldRace-Data-03.pck](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace-Data-03.pck) ·
[WorldRace-Data-04.pck](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace-Data-04.pck)

Keep the original filenames. Both systems can use the same four files.
Use a fresh folder for each full version. [Credits and licenses](https://github.com/joie96/world-race/releases/download/v3.8.0/Licenses.txt)

**3. Start the game.** On Windows, double-click `WorldRace.exe`. On Linux,
allow execution in **Properties → Permissions** or run these commands
from the game folder. You only need `chmod` once per download.

```sh
chmod +x WorldRace.x86_64
./WorldRace.x86_64
```

**Linux first run** — When you open a track for the first time, you may
notice brief pauses while the graphics driver prepares Vulkan shaders.
Subsequent visits can reuse the cached data.

If the game reports a missing file, download that file again from the
[full game](https://github.com/joie96/world-race/releases/tag/v3.8.0).
For smaller updates and repairs, use one of the launchers below.

### Settings and saves

Direct play and launcher installations use the same profile for your account.
The game stores controls, graphics, sound and language in `world-race-options.cfg`.
Progress and unlocks are separate for each version in `world-race-<version>.cfg`.

| System | Default profile folder |
| --- | --- |
| Windows | `%APPDATA%\Godot\app_userdata\World Race` |
| Linux | `~/.local/share/Godot/app_userdata/World Race/` |

On Linux, an absolute `$XDG_DATA_HOME` replaces `~/.local/share` if set.

## Windows launcher

Download [**WorldRaceLauncher.exe**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.10/WorldRaceLauncher.exe)
for Windows x64 with .NET Framework 4.8. Open it, choose **Install**, then
**Play**. Allow **8 GiB** of free space.

**Default installation folder** — `%LOCALAPPDATA%\Programs\World Race`.
Choose **All users · Program Files** to install in `%ProgramFiles%\World Race`.
The installer copies the launcher into the game folder. You can delete the
download after installation.

Open **World Race** in the Start menu to play directly or **World Race Launcher**
to check for updates, repair files or uninstall.

[Launcher preview, installation, updates and removal](Launcher/README.md)

## Linux launcher

Download [**WorldRaceLauncher-Linux.pyz**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.10/WorldRaceLauncher-Linux.pyz)
for Linux x86-64 with Vulkan. The launcher uses Python 3.11+, Tk and OpenSSL.
Run this command from the download folder, then choose **Install** and **Play**.
Allow **8 GiB** of free space.

```sh
python3 WorldRaceLauncher-Linux.pyz
```

**Default installation folder** — `~/.local/share/world-race/` or
`$XDG_DATA_HOME/world-race/` when configured. The installer copies the
launcher there. You can delete the download after installation.

Open **World Race** in your applications menu to play directly or
**World Race Launcher** to manage the installation.

[Launcher preview, installation, updates and removal](Launcher/Linux.md)

## Build

[Build World Race from source on Windows or Linux](docs/Build.md)

## Screenshots

Select a screenshot to see it at full size. Guardian Valley was captured in 4K.

| Guardian Valley | Neptune's Knot |
| :---: | :---: |
| [<img src="docs/screenshots/guardian-valley.webp" alt="A black and orange coupe follows the pack toward a climb between desert monuments in Guardian Valley" width="800">](docs/screenshots/guardian-valley.webp) | [<img src="docs/screenshots/neptunes-knot.webp" alt="Giant tentacles wrap around the glass tunnel beneath the sea" width="800">](docs/screenshots/neptunes-knot.webp) |

| Twin Suns | Lava Coil |
| :---: | :---: |
| [![Cars race up a blue and yellow track in front of a turquoise planet](docs/screenshots/twin-suns.webp)](docs/screenshots/twin-suns.webp) | [![The pack turns left beneath a wall ride inside a volcanic canyon, with the race map and NitroX gauge visible](docs/screenshots/lava-coil.webp)](docs/screenshots/lava-coil.webp) |

| Garage | Four-player split-screen |
| :---: | :---: |
| [![The Reefline GT in the garage with its Moon Pool body kit and roof lights](docs/screenshots/garage.webp)](docs/screenshots/garage.webp) | [![Four local players racing on Frostfall Rim with a separate HUD for each driver](docs/screenshots/split-screen.webp)](docs/screenshots/split-screen.webp) |

## Credits and rights

World Race is an independent fan project. Trademarks and third-party content
belong to their respective owners. See the [environment asset credits](Art/Environment)
and [credits and third-party licenses](docs/Licenses.txt) for details
on the assets and engine.
