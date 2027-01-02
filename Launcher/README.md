# World Race launcher for Windows

[Looking for the Linux launcher?](Linux.md)

[**Download WorldRaceLauncher.exe for Windows x64**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.11/WorldRaceLauncher.exe) · [Build from source](../docs/Build.md)

![World Race launcher with Play, the three-dot menu, GitHub link and active language](../docs/screenshots/launcher.png)

The title bar and window controls follow your Windows app theme. Select
**EN** or **DE** to switch languages. The button shows the active language.
The launcher uses the game's language, if available, until you pick one.
It saves your choice for your Windows account without changing the game.

The [GitHub icon](https://brand.github.com/foundations/logo) next to the
language button opens the [World Race project](https://github.com/joie96/world-race).

## Install and play

1. Open `WorldRaceLauncher.exe`. Select **Choose folder** to change the destination.
2. Select **Install** and confirm the location. The game downloads **6.77 GiB**.
   Allow **8 GiB** of free space during setup. If your connection drops,
   select **Install** again to resume.
3. Select **Play**. You can now delete the original download.
   Keep the launcher in the game folder.

Use **World Race** in the Start menu to play immediately without an update
check. Open **World Race Launcher** to check for updates or manage the game.

**Default installation folder** — `%LOCALAPPDATA%\Programs\World Race`. The launcher
copies itself into the game folder. The game keeps its
[settings and saves](../README.md#settings-and-saves) in your Windows profile.

| Installation | Location |
| --- | --- |
| **Just for me** | Uses the default folder for your Windows account. |
| **All users · Program Files** | The game and launcher go in `%ProgramFiles%\World Race`. Windows asks for approval to make changes. |
| **Browse…** | Choose a folder you can write to. The launcher adds a `World Race` subfolder if needed. |

A new download of the launcher finds your existing installation. To change
the location, uninstall the game first and keep your profile. Then install
it in the new folder.

## Updates and offline play

**Launcher updates** appear in a banner when you open the launcher. Check
your installed launcher version in the bottom left. Select **Update now**
to download the new version, verify it and restart the launcher. Select
**Later** to keep playing. You can reopen the banner using the link next
to the version number or wait until the next launch.

**Game updates** are optional. When an update is available, the yellow
**Play** button changes to **Update**. The new game version and download
size appear above it. Select **Update** to install it, or **… → Play** to
run your current version. The launcher reuses unchanged files. After the
update or when you are offline, **Play** is the main button again.

## Manage your installation

Select **…** beside the yellow button or press **Alt + Down**.

| Action | What it does |
| --- | --- |
| **Play** | Starts your installed game without updating. This menu option appears when the main button says **Update**. |
| **Open installation folder** | Opens the game folder in File Explorer. Hover over the menu item to see its path. |
| **Verify game files** | Checks your installed files offline. If any are damaged or missing, you can choose to repair them. |
| **Repair installation…** | Restores missing or damaged files for your installed version and fixes missing Start menu entries. Close the game first and connect to the internet for downloads. |
| **Uninstall…** | Opens a confirmation dialog where you can choose to keep or delete your profile. |

## Uninstall

Close the game. Choose **… → Uninstall…** in the launcher, **World Race →
Uninstall** in **Settings → Apps → Installed apps**, or **World Race →
Uninstall** in **Control Panel → Programs and Features**.

Confirm the folder in the dialog. This removes the game, its launcher,
both Start menu shortcuts and the Windows app entry. A shared installation
is removed for everyone. Files you added yourself are left in place.

Your **launcher language, game settings, saved games, unlocks and shader
cache** are kept by default. To delete them permanently, check the box
before confirming. This affects all World Race versions for your current
Windows account. Other players' Windows profiles are left intact.

## Local builds

A source build runs directly from its build folder without an installation
entry in Windows. If you also put the launcher there, it shows **Local build**. Follow the
[rebuild instructions](../docs/Build.md#rebuild-your-copy) to update it.
