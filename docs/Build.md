# Build World Race on Windows

To play without compiling, [download the game directly](../README.md#play-directly)
or [download the launcher](https://github.com/joie96/world-race/releases/download/launcher-v1.0.9/WorldRaceLauncher.exe)
and follow the [installation guide](../Launcher/README.md).

## Requirements

- Windows x64 with PowerShell and .NET Framework 4.8
- [Python 3.11 or later](https://www.python.org/downloads/windows/) available as `python`
- [Git for Windows](https://git-scm.com/downloads/win) for the clone method
- About **25 GiB** of free space for the assets, import cache and game

The standard build uses the Python standard library. The prepared game
assets include the models, textures, tracks and audio, so you can build
without Blender, FFmpeg or Git LFS.

## Get the source

In PowerShell, clone only `main` to skip the large asset history.

```powershell
git clone --branch main --single-branch https://github.com/joie96/world-race.git
Set-Location world-race
```

You can also [download a ZIP of main](https://github.com/joie96/world-race/archive/refs/heads/main.zip).
Extract it and open PowerShell in the folder containing `Game` and `tools`.

## Build and start

```powershell
python tools/build.py
```

The build reads [tools/assets.json](../tools/assets.json) to find the
matching [assets branch](https://github.com/joie96/world-race/tree/assets)
revision. It downloads about **3.55 GiB**, verifies the checksums and extracts
the files into `Game/assets/`. The temporary archives are discarded. The build
also downloads up to **1.33 GiB** of Godot 4.8 tools into `Build/Godot/` if
needed. No GitHub account is required.

The first import can take more than 30 minutes. The default build precompiles
DirectX 12 shaders on a temporary hidden Windows desktop. Wait until the
console shows `Windows folder ready`, then run the game.

```powershell
.\Build\WorldRace\WorldRace.exe
```

Keep `WorldRace.exe`, `WorldRace.pck` and `Licenses.txt` together. A local build
uses one data file and runs offline. The four files from the full download
are only needed with its matching executable.

## Rebuild your copy

If you cloned the repository, run these commands from its root.

```powershell
git pull --ff-only
python tools/build.py
```

For a ZIP checkout, extract a fresh source ZIP to a new folder and repeat
the build. Keep any local edits in a separate backup.

## Prepare an offline build

On a connected PC, run these commands from the matching source checkout.
They copy the exact asset revision into a separate directory.

```powershell
$packages = 'D:\WorldRace-Packages'
$revision = (Get-Content -Raw tools/assets.json | ConvertFrom-Json).commit
git clone --branch assets --single-branch https://github.com/joie96/world-race.git $packages
git -C $packages switch --detach $revision
```

Copy the package subdirectories including split volumes to the target PC,
preserving their names. The package folder's `.git` is optional on that PC.
Place these two unopened downloads next to the subdirectories.

- The [Godot 4.8 Windows editor](https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip)
- The [Godot 4.8 export templates](https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz)

Copy the matching source checkout to the target computer as well.
From its root, run the following command using Python 3.11+ and PowerShell.

```powershell
python tools/build.py --offline 'D:\WorldRace-Packages'
```

The build reuses verified files after extraction. For an editor-only setup,
run `python tools/assets.py --from 'D:\WorldRace-Packages'`.

## Troubleshooting

- **Interrupted download** — Run `python tools/build.py` again. It reuses
  files that match the expected checksums. If a download stays unavailable,
  try the offline setup above.
- **Changed assets** — The build tracks the files it restored in
  `Build/verified-assets.json`. It updates previously verified files and
  stops if it finds local edits. To restore the original inputs, first move
  your edited files outside `Game/assets/`, then run the build again.
- **Import or export failed** — Check `Build/import.out`, `Build/export.out`
  and `Build/export-isolation.out`. If DirectX 12 shader preparation is
  unavailable, run `python tools/build.py --headless`. More shaders will
  compile when you first start the game.

## Build just the launcher

You can compile the launcher from the source checkout without downloading
the game assets or Godot. Run this command in PowerShell.

```powershell
powershell.exe -NoProfile -File tools/build_launcher.ps1 -Target Build\Launcher
```

The output is `Build\Launcher\WorldRaceLauncher.exe`. For an all-users
installation in Program Files, use the official download above.

## Optional checks

| Task | PowerShell command |
| --- | --- |
| Download just the assets for the Godot editor | `python tools/assets.py` |
| Check the local assets offline | `python tools/assets.py --check` |
| Check the build tools | `python tools/test_build.py` |
| Test the launcher with sample files | `python tools/test_launcher.py` |
| Build and run the extended game tests | `python tools/build.py --tests` |

The extended game tests require NumPy. Install it with
`python -m pip install numpy`. To work in Godot 4.8 Stable, download the
assets first and open [Game/project.godot](../Game/project.godot).
