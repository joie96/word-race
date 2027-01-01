# World Race on Linux

[Download the Linux launcher](https://github.com/joie96/world-race/releases/download/v3.7.1/WorldRaceLauncher-Linux.pyz) · [Build from source](#build-from-source) · [Windows guide](../Launcher/README.md)

## Play the native game

Use a 64-bit x86 Linux desktop with a Vulkan-capable GPU and current graphics
drivers. The launcher needs Python 3.11 or newer, OpenSSL and Tk for its window.
On Ubuntu 24.04, you can install those dependencies with
`sudo apt install python3 python3-tk openssl`. Run the launcher as your normal user.

1. Save **WorldRaceLauncher-Linux.pyz** somewhere you want to keep it.
2. Open a terminal in that folder and run the following command.

   ```sh
   python3 WorldRaceLauncher-Linux.pyz
   ```

3. Choose **Install**, then **Play**. The first download is about **4.74 GiB**.
   Allow **7 GiB** of free space for the first installation and **13 GiB** during
   updates or repairs. If interrupted, start the installation again to resume.

Keep the launcher to play, check for updates and manage the installation. You can
switch between **EN** and **DE** independently of the game. The launcher checks
for updates at startup. When the main button says **Update**, choose **… → Play**
to play your installed version instead. The same menu lets you check the files,
repair your current version or remove the game while keeping your saves.

The launcher automatically retrieves the required parts of the shared game
packages and the small Linux-specific download. You do not need to download
any `.bin` files yourself, install Godot or use Wine.

## Command line

These commands work without Tk. The game itself needs a graphical desktop.

| Command | Action |
| --- | --- |
| `python3 WorldRaceLauncher-Linux.pyz check` | Read the latest signed game version. |
| `python3 WorldRaceLauncher-Linux.pyz install` | Install or update the game. |
| `python3 WorldRaceLauncher-Linux.pyz play` | Start the installed version, including offline. |
| `python3 WorldRaceLauncher-Linux.pyz verify` | Check installed files offline. |
| `python3 WorldRaceLauncher-Linux.pyz repair` | Restore damaged files for the installed version. |
| `python3 WorldRaceLauncher-Linux.pyz uninstall` | Remove the installed game immediately. Saves are kept. |

By default, the launcher stores game files in `~/.local/share/world-race`.
It honors `XDG_DATA_HOME`. Game saves and settings are separate, normally in
`~/.local/share/godot/app_userdata/World Race`. To replace the launcher itself,
download the current `.pyz` and replace your old copy.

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
