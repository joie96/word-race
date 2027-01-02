# Build World Race

[Windows](#windows) · [Linux](#linux) · [Rebuild](#rebuild-your-copy) · [Offline builds](#prepare-an-offline-build) · [Launchers](#build-just-the-launcher)

To play without compiling, [download the game](../README.md#play-directly)
or use the [Windows launcher](../Launcher/README.md) or
[Linux launcher](../Launcher/Linux.md).

## Before you start

Allow **25 GiB** of free disk space. Both builds use Python 3.11 or newer
and the Python standard library. The prepared assets include models,
textures, tracks and audio. You can build without Blender, FFmpeg or Git LFS.

The commands below clone only `main`. You can also
[download a source ZIP](https://github.com/joie96/world-race/archive/refs/heads/main.zip),
extract it and open a terminal in the folder containing `Game` and `tools`.
If you use the ZIP, skip the clone and directory change.

The build reads [tools/assets.json](../tools/assets.json), downloads about
**3.55 GiB** from the matching [assets branch](https://github.com/joie96/world-race/tree/assets)
revision and verifies each archive before extracting it into `Game/assets/`.
It discards the temporary archives and saves the required Godot 4.8 tools
in `Build/Godot/`. You do not need a GitHub account. The first import can
take more than 30 minutes.

## Windows

Use Windows x64 with PowerShell, .NET Framework 4.8,
[Python for Windows](https://www.python.org/downloads/windows/) and
[Git for Windows](https://git-scm.com/downloads/win). Run these commands
in PowerShell.

```powershell
git clone --branch main --single-branch https://github.com/joie96/world-race.git
Set-Location world-race
python tools/build.py
```

By default the build precompiles DirectX 12 shaders on a temporary hidden
Windows desktop. When you see `Windows folder ready`, start the game.

```powershell
.\Build\WorldRace\WorldRace.exe
```

## Linux

Use an x86-64 Linux system with Git and Python 3.11 or newer. To play,
you need a graphical desktop with a Vulkan-capable GPU and current drivers.

```sh
git clone --branch main --single-branch https://github.com/joie96/world-race.git
cd world-race
python3 tools/build_linux.py
./Build/Linux/WorldRace.x86_64
```

The Linux build prepares Vulkan shaders and tests the native executable.
On a build machine without a display, use `python3 tools/build_linux.py --headless`
to skip shader preparation. You can also export the Linux game on Windows
with `python tools/build_linux.py`.

## Rebuild your copy

Keep the executable, `WorldRace.pck` and `Licenses.txt` together in the output
folder. A source build runs offline and uses a single data file. The four
shared files from the full download belong with its matching executable.

For a clone, run `git pull --ff-only` from the repository root, then repeat
`python tools/build.py` on Windows or `python3 tools/build_linux.py` on Linux.
For a source ZIP, extract a fresh copy to a new folder and repeat the build.
Keep local edits in a separate backup.

## Prepare an offline build

On a connected computer, clone the asset packages and select the revision
listed in `tools/assets.json`. Run the commands for your system from the
matching source checkout.

**Windows PowerShell**

```powershell
$packages = 'D:\WorldRace-Packages'
$revision = (Get-Content -Raw tools/assets.json | ConvertFrom-Json).commit
git clone --branch assets --single-branch https://github.com/joie96/world-race.git $packages
git -C $packages switch --detach $revision
```

**Linux**

```sh
packages="$HOME/WorldRace-Packages"
revision=$(python3 -c 'import json; print(json.load(open("tools/assets.json"))["commit"])')
git clone --branch assets --single-branch https://github.com/joie96/world-race.git "$packages"
git -C "$packages" switch --detach "$revision"
```

Copy the package subdirectories, including split volumes, to the target
computer. Keep the directory structure intact. The package folder's `.git`
directory is optional. Place the unopened Godot downloads next to the
package subdirectories.

- Download the [Windows editor](https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip)
  or [Linux editor](https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip)
  for the machine doing the build.
- Download the [export templates](https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz)
  for both systems.

Copy the matching source checkout to the target computer. From its root,
run the command for your system and adjust the package path if needed.

| System | Command |
| --- | --- |
| Windows | `python tools/build.py --offline 'D:\WorldRace-Packages'` |
| Linux | `python3 tools/build_linux.py --offline "$HOME/WorldRace-Packages"` |

## Troubleshooting

- **Interrupted download** — Repeat the build command. Verified files are
  reused. If a download stays unavailable, try the offline setup above.
- **Changed assets** — The build tracks restored files in `Build/verified-assets.json`.
  It stops if it finds local edits. Move your edited files outside `Game/assets/`
  before running the build again.
- **Import or export failed** — Check `Build/import.out`, `Build/export.out`
  and `Build/export-isolation.out` on Windows or `Build/LinuxLogs/` on Linux.
  Add `--headless` to the build command if shader preparation is unavailable.
  The game will compile more shaders the first time you play.

## Build just the launcher

You can build either launcher from the source checkout without downloading
the game assets or Godot.

**Windows**

```powershell
powershell.exe -NoProfile -File tools/build_launcher.ps1 -Target Build\Launcher
```

The output is `Build\Launcher\WorldRaceLauncher.exe`. For an all-users
installation in Program Files, use the [official Windows launcher](../Launcher/README.md).

**Linux**

```sh
python3 tools/build_linux_launcher.py Build/Launcher
python3 Build/Launcher/WorldRaceLauncher-Linux.pyz
```

The [Linux launcher guide](../Launcher/Linux.md) covers runtime dependencies,
installation and command-line options. The build tool expects an empty output
path for the `.pyz` file. Choose a new output directory for another build.

## Optional checks

| Task | Command |
| --- | --- |
| Download just the assets for the Godot editor | `python tools/assets.py` |
| Check the local assets offline | `python tools/assets.py --check` |
| Check the build tools | `python tools/test_build.py` |
| Test the Windows launcher | `python tools/test_launcher.py` |
| Test the Linux installer | `python3 tools/test_linux.py` |
| Test the Linux application menu | `python3 tools/test_linux_desktop.py` |
| Test Linux launcher updates | `python3 tools/test_linux_update.py` |
| Build and run the extended game tests on Windows | `python tools/build.py --tests` |

On Linux, use `python3` for the asset and build tools. The extended game tests
require NumPy. Install it with `python -m pip install numpy`. To work in Godot
4.8 Stable, download the assets first and open [Game/project.godot](../Game/project.godot).
