# World Race on Linux

[Download the Linux game](#play-directly) · [Download the Linux launcher](https://github.com/joie96/world-race/releases/download/launcher-v1.0.9/WorldRaceLauncher-Linux.pyz) · [Build from source](#build-from-source) · [Windows guide](../Launcher/README.md)

## Play directly

Download [**WorldRace.x86_64**](https://github.com/joie96/world-race/releases/download/v3.8.0/WorldRace.x86_64)
and [**all four shared .pck files**](../README.md#play-directly) from the same
full game version. Save them together, keeping their original names. Allow
**8 GiB** of free space. You need a Linux x86-64 desktop with Vulkan.
The native game runs offline without Python, Wine or a system installation.

Right-click the executable and allow execution in **Properties → Permissions**.
Open it from your file manager, or run these commands from its folder.

```sh
chmod +x WorldRace.x86_64
./WorldRace.x86_64
```

Run `chmod` once per download. If the file still will not start, check that
the filesystem allows execution. The game reads the four local packs and
opens the main menu. If a file is missing or belongs to a different version,
download that file again from the [full game](https://github.com/joie96/world-race/releases/tag/v3.8.0).

## Play with the Linux launcher

Use a 64-bit x86 Linux desktop with a Vulkan-capable GPU and current graphics
drivers. The launcher needs Python 3.11 or newer, OpenSSL and Tk for its window.
On Ubuntu 24.04, you can install those dependencies with
`sudo apt install python3 python3-tk openssl`. Run the launcher as your normal user.

1. Save **WorldRaceLauncher-Linux.pyz** in a writable folder in your home directory.
2. Open a terminal in that folder and run the following command.

   ```sh
   python3 WorldRaceLauncher-Linux.pyz
   ```

3. Choose **Install**, then **Play**. The first download is about **6.08 GiB**.
   Allow **8 GiB** of free space for setup. Keep another **7 GiB** available
   for updates or repairs. If interrupted, start the installation again to resume.

Keep the launcher to play, check for updates and manage the installation. You can
switch between **EN** and **DE** independently of the game. The launcher checks
for updates at startup. Use **…** to check the files, repair your current
version or remove the game while keeping your saves.

The launcher automatically retrieves the required parts of the shared game
packages and the small Linux-specific download. You do not need to download
any `.bin` files yourself, install Godot or use Wine.

## Updates

For World Race 3.8.0, update the launcher to **1.0.9** or later first.
The launcher checks for game and launcher updates separately. You can play
your existing game without installing either update.

Use **Update** to install a new game version or **… → Play** to skip it for now.

To update the launcher, choose **Update and restart** in the banner. The
launcher verifies the download and performs a test start before replacing
its current file. Choose **Later** to dismiss the banner. Use **↻** to check
again.

If you have the first Linux launcher (1.0.0), close it and replace the old
`.pyz` with the current download once. Your installed game, saves and settings
stay in place. Starting with 1.0.8 the launcher can update itself.

## Command line

These commands work without Tk. The game itself needs a graphical desktop.

| Command | Action |
| --- | --- |
| `python3 WorldRaceLauncher-Linux.pyz --version` | Show the launcher version. |
| `python3 WorldRaceLauncher-Linux.pyz update-launcher` | Check for a launcher update and ask before installing it. |
| `python3 WorldRaceLauncher-Linux.pyz check` | Read the latest signed game version. |
| `python3 WorldRaceLauncher-Linux.pyz install` | Install or update the game. |
| `python3 WorldRaceLauncher-Linux.pyz play` | Start the installed version, including offline. |
| `python3 WorldRaceLauncher-Linux.pyz verify` | Check installed files offline. |
| `python3 WorldRaceLauncher-Linux.pyz repair` | Restore damaged files for the installed version. |
| `python3 WorldRaceLauncher-Linux.pyz uninstall` | Remove the installed game immediately. Saves are kept. |

By default, the launcher stores game files in `~/.local/share/world-race`.
It honors `XDG_DATA_HOME`. Game saves and settings are separate, normally in
`~/.local/share/godot/app_userdata/World Race`.

## Build from source

You need Git, Python 3.11 or newer, and about 25 GiB of free space. On an
x86-64 Linux desktop, run the following commands.

```sh
git clone --branch main --single-branch https://github.com/joie96/world-race.git
cd world-race
python3 tools/build_linux.py
./Build/Linux/WorldRace.x86_64
```

The build downloads the pinned assets and Godot 4.8 tools, checks their hashes,
imports the project and exports a native Linux game. The first import can take
more than 30 minutes. Use `python3 tools/build_linux.py --headless` on a build
host without a display to skip shader baking. You can also cross-export the
Linux game from Windows x64 with `python tools/build_linux.py`.

Keep `WorldRace.x86_64`, `WorldRace.pck` and `Licenses.txt` together. A local
build runs independently from the installation managed by the launcher.
To update a source build, run `git pull --ff-only` and repeat the build command.
