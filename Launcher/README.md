# World Race launcher

[**Download WorldRaceLauncher.exe for Windows x64**](https://github.com/joie96/world-race/releases/download/launcher-v1.0.4/WorldRaceLauncher.exe) · [Build from source](../docs/Build.md)

![World Race with patch notes, update status, Play, file verification and Uninstall](../docs/screenshots/launcher.png)

The launcher uses the standard Windows title bar. You can move, resize,
minimize, maximize and close the window as usual.

## Install and play

1. Open `WorldRaceLauncher.exe`. Select **Choose folder** to change the destination.
2. Select **Install** and confirm the location. The game downloads **5.17 GiB**.
   Allow **13 GiB** of free space during setup. If your connection drops,
   select **Install** again to resume.
3. Select **Play**. You can now delete the original download.
   Keep the launcher in the game folder.

Use **World Race** in the Start menu to play immediately without an update
check. Open **World Race Launcher** to check for updates, verify files or
uninstall the game.

| Installation | Location |
| --- | --- |
| **Just for me** | The default is `%LOCALAPPDATA%\Programs\World Race`. |
| **All users · Program Files** | The game and launcher go in `%ProgramFiles%\World Race`. Windows asks for approval to make changes. |
| **Browse…** | Choose a folder you can write to. The launcher adds a `World Race` subfolder if needed. |

A shield indicates that Windows may ask for administrator approval. Playing
and checking for updates work with a standard account.

## Updates and offline play

**Launcher updates** install automatically when you open the launcher.
It checks the signed update information and the new file before restarting.
If you decline a Windows prompt, you can keep playing and try again later.

**Game updates** are optional. Read the patch notes and select **Update**
or **Play without updating**. The launcher reuses unchanged data and you
can play offline after installation.

**Have an earlier installation?** Open the launcher in the game folder.
If it cannot update itself, close it and replace just `WorldRaceLauncher.exe`
with the download above. Keep `WorldRace.update` and your game files.
The installed launcher adds both Start entries when it updates a personal
installation. If **Add to Windows** appears, select it to register the game
and both shortcuts without downloading the game again. A shared installation
may require Windows approval.

## Repair

Close the game, connect to the internet and open the installed launcher.
Select **Verify game files**. If the launcher offers **Repair** or **Restore**,
select it to recover the installation.

## Uninstall

Close the game. Choose any one of these options.

- In the launcher, select **Uninstall…** below the patch notes.
- In **Settings → Apps → Installed apps**, find **World Race** and select **Uninstall**.
- In **Control Panel → Programs and Features**, select **World Race → Uninstall**.

Confirm the folder in the dialog. This removes the game, its launcher,
both Start menu shortcuts and the Windows app entry. A shared installation
is removed for everyone. Files you added yourself are left in place.

Your **settings, saved games, unlocks and shader cache** are kept by default.
To delete them permanently, check the box before confirming. This affects
all World Race versions for your current Windows account. Other players'
Windows profiles are left intact.

## Local builds

A copy built from source shows **Local build**. It stays in your build
folder and has no Windows installation entry. Follow the
[rebuild instructions](../docs/Build.md#rebuild-your-copy) to update it.
