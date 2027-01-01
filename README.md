# World Race

An arcade racer for Windows and Linux with **37 cars, 56 tracks and nine cups**.
Race solo or play with up to three friends on one screen. Use NitroX to
reach upper routes, chain tricks in midair and unlock cars and body kits.

[**Play directly**](#play-directly) · [Windows launcher](#windows-launcher) · [Linux launcher](#linux-launcher) · [Build from source](#build-and-play) · [Screenshots](#screenshots) · [Artwork](Artwork/)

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
[allow execution](docs/Linux.md#play-directly) once and run `./WorldRace.x86_64`.
The game opens the main menu directly, even on the first offline start.

For smaller patch downloads, installation and repairs, choose the
[Windows launcher](#windows-launcher) or the [Linux launcher](#linux-launcher)
instead. Patch files (`.bin`) and update records (`.update`) are handled
automatically. For a manual upgrade, use the next full game download.

## Windows launcher

1. Download [WorldRaceLauncher.exe](https://github.com/joie96/world-race/releases/download/launcher-v1.0.9/WorldRaceLauncher.exe).
   This is the only file you need to download yourself.
2. Select **Install** for your account or use **Choose folder → All users ·
   Program Files** for a shared installation. The game downloads **6.77 GiB**.
   Allow **8 GiB** of free space for setup.
3. Select **Play**. Once setup finishes, you can delete the downloaded EXE.
   Your Start menu now has two entries.

   - **World Race** starts the game directly, including offline.
   - **World Race Launcher** checks for updates and lets you repair or uninstall the game.

If upgrading from 3.7.x, accept the launcher update to **1.0.9** or later first.
The launcher checks for updates when you open it. From launcher 1.0.6
onward, you choose when to update the launcher and the game separately.
The Windows launcher requires Windows x64 with .NET Framework 4.8.

When the main button says **Update**, choose **… → Play** to start your
installed game without updating. Use the same menu to open the game folder,
verify files, repair the installation or uninstall World Race.
To change the installation folder, uninstall the game first. You can also
remove it from **Settings → Apps → Installed apps**. Your profile is kept
unless you choose to delete it.

[Launcher preview, installation, updates and removal](Launcher/README.md)

## Linux launcher

Download [WorldRaceLauncher-Linux.pyz](https://github.com/joie96/world-race/releases/download/launcher-v1.0.9/WorldRaceLauncher-Linux.pyz)
and run it from its folder on a Linux x86-64 desktop with Vulkan, Python 3.11+,
Tk and OpenSSL.

```sh
python3 WorldRaceLauncher-Linux.pyz
```

Select **Install**, then **Play**. Allow **8 GiB** of free space for the
first installation. The launcher downloads **6.08 GiB**.
Update the launcher to **1.0.9** or later before upgrading a 3.7.x game.

Choose **Update and restart** to accept a launcher update or **Later** to
keep playing. If you have the first Linux launcher (1.0.0), replace its
`.pyz` file once. Your game stays installed.
See the [Linux guide](docs/Linux.md) for command-line options and updates.

## Build and play

On Linux, follow the [native Linux build instructions](docs/Linux.md#build-from-source).

### Windows

You need Windows x64, PowerShell, .NET Framework 4.8, [Git](https://git-scm.com/downloads/win)
and [Python 3.11 or later](https://www.python.org/downloads/windows/).
Allow **25 GiB** of free disk space. Open PowerShell and run the following
commands.

```powershell
git clone --branch main --single-branch https://github.com/joie96/world-race.git
Set-Location world-race
python tools/build.py
```

The build downloads the matching [game assets](https://github.com/joie96/world-race/tree/assets)
and any missing Godot tools. The first import can take more than 30 minutes.
When you see `Windows folder ready`, start the game directly.

```powershell
.\Build\WorldRace\WorldRace.exe
```

Keep `WorldRace.pck` next to the executable. Update a source build with
`git pull --ff-only` and `python tools/build.py`.

See the [Windows build guide](docs/Build.md) for a source ZIP, offline
setup, optional tests and troubleshooting.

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
