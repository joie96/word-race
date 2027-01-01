# World Race

An arcade racer for Windows and Linux with **37 cars, 56 tracks and nine cups**.
Race solo or play with up to three friends on one screen. Use NitroX to
reach upper routes, chain tricks in midair and unlock cars and body kits.

[**Download the Windows launcher**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.8/WorldRaceLauncher.exe) · [**Download the Linux launcher**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.8/WorldRaceLauncher-Linux.pyz) · [Build from source](#build-and-play) · [Screenshots](#screenshots) · [Artwork](Artwork/)

[![The Reefline GT follows five rivals between giant turbines on the glass track at Nimbus Rise](docs/screenshots/nimbus-rise.webp)](docs/screenshots/nimbus-rise.webp)

## Play on Windows

1. Download [WorldRaceLauncher.exe](https://github.com/joie96/world-race/releases/download/launcher-v1.0.8/WorldRaceLauncher.exe).
   This is the only file you need to download yourself.
2. Select **Install** for your account or use **Choose folder → All users ·
   Program Files** for a shared installation. The game downloads **5.17 GiB**.
   Allow **13 GiB** during setup and **6.3 GiB** for the installed game.
3. Select **Play**. Once setup finishes, you can delete the downloaded EXE.
   Your Start menu now has two entries.

   - **World Race** starts the game directly, including offline.
   - **World Race Launcher** checks for updates and lets you repair or uninstall the game.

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

## Play on Linux

Download [WorldRaceLauncher-Linux.pyz](https://github.com/joie96/world-race/releases/download/launcher-v1.0.8/WorldRaceLauncher-Linux.pyz)
and run it from its folder on a Linux x86-64 desktop with Vulkan, Python 3.11+,
Tk and OpenSSL.

```sh
python3 WorldRaceLauncher-Linux.pyz
```

Select **Install**, then **Play**. Allow **7 GiB** of free space for the
first installation. The launcher downloads about **4.74 GiB** from the shared
game packages and the Linux-specific files.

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
When you see `Windows folder ready`, start your copy.

```powershell
.\Build\WorldRace\WorldRaceLauncher.exe
```

Your copy appears as **Local build**. Update it with `git pull --ff-only`
and `python tools/build.py`. The launcher leaves your local changes intact.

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
