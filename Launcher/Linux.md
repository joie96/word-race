# World Race launcher for Linux

[**Download WorldRaceLauncher-Linux.pyz for Linux x86-64**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.11/WorldRaceLauncher-Linux.pyz) · [Windows launcher](README.md) · [Build from source](../docs/Build.md)

![World Race Launcher on Linux with the installed game's patch notes and Play button](../docs/screenshots/launcher-linux.png)

## Install and play

Use a Linux x86-64 desktop with a Vulkan-capable GPU and current graphics
drivers. The launcher needs Python 3.11 or newer, OpenSSL and Tk for its window.
On Ubuntu 24.04 you can install the dependencies with
`sudo apt install python3 python3-tk openssl`.

1. Download the file above and open a terminal in its folder.
2. Run `python3 WorldRaceLauncher-Linux.pyz` as your regular user.
3. Choose **Install**, then **Play**. The first download is about **6.08 GiB**.
   Allow **8 GiB** of free space for setup. Choose **Install** again to resume
   an interrupted download.

**Default installation folder** — `~/.local/share/world-race/`. If you have set
an absolute `$XDG_DATA_HOME`, the installer uses `$XDG_DATA_HOME/world-race/`.
The launcher copies itself to this folder as `WorldRaceLauncher-Linux.pyz`.
Once installation succeeds you can delete the copy from Downloads.

The installer adds two entries to the applications menu for your account.

| Entry | Action |
| --- | --- |
| **World Race** | Start the native game directly, including offline. |
| **World Race Launcher** | Check for updates, play, verify or repair files, or uninstall. |

If your desktop has no applications menu, run the installed launcher from
its folder. Opening it also restores missing menu entries on supported desktops.

```sh
python3 "${XDG_DATA_HOME:-$HOME/.local/share}/world-race/WorldRaceLauncher-Linux.pyz"
```

**First visit to a track** — You may notice brief pauses while the graphics
driver prepares Vulkan shaders. The driver can reuse this work on later visits.
A graphics driver update or clearing its cache can make the pauses return.

The **EN** or **DE** button shows the current launcher language. Changing
it leaves the game's language unchanged.

## Updates and repair

Game and launcher updates are optional. The launcher checks for both when
you open it. Select **↻** to check again.

- **Game** — Choose **Update** to install the new version or **… → Play**
  to start your installed game. The launcher reuses unchanged data.
- **Launcher** — Choose **Update and restart** to verify and install the
  new launcher. Choose **Later** to keep using your current version.
- **Game files** — Choose **… → Verify game files** to check your installation
  offline. Choose **… → Repair installation** to restore missing or damaged files.

Allow another **7 GiB** of temporary space for an update or repair.
The launcher verifies the replacement files before switching to them.

## Uninstall

Close World Race, then choose **… → Uninstall…** in the launcher.
The confirmation window shows the installation folder. **Cancel** leaves
everything in place, even if you have selected the checkbox.

- Leave **Also delete my World Race profile** unchecked to keep your
  [settings and saves](../README.md#settings-and-saves) for a later installation.
- Check it to permanently delete saves, unlocks, ghost laps, game and launcher
  settings, logs and the game's own shader and Vulkan pipeline caches for
  **all versions on this account**.
  This includes progress shared with the direct download.

Choose **Uninstall** to remove the game, its installed launcher, incomplete
downloads and both generated menu entries. The original download, other
games, your custom files and the graphics driver's shared cache stay in place.

## Command line

These commands work from the installed launcher folder without Tk.
Playing the game requires a graphical desktop.

| Command | Action |
| --- | --- |
| `python3 WorldRaceLauncher-Linux.pyz --version` | Show the launcher version. |
| `python3 WorldRaceLauncher-Linux.pyz update-launcher` | Check for a launcher update and ask before installing it. |
| `python3 WorldRaceLauncher-Linux.pyz check` | Read the latest signed game version. |
| `python3 WorldRaceLauncher-Linux.pyz install` | Install or update the game and refresh the menu entries. |
| `python3 WorldRaceLauncher-Linux.pyz play` | Start the installed game offline. |
| `python3 WorldRaceLauncher-Linux.pyz verify` | Check the game files offline. |
| `python3 WorldRaceLauncher-Linux.pyz repair` | Repair the installed game and restore missing menu entries. |
| `python3 WorldRaceLauncher-Linux.pyz uninstall` | Remove the game, launcher and menu entries immediately. Saves are kept. |
