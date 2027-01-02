using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Threading;

namespace WorldRace
{
    internal static class Removal
    {
        public static bool Playing()
        {
            var processes = Process.GetProcessesByName("WorldRace");
#if TEST
            try { return processes.Any(Tests.IsTestGame); }
#else
            try { return processes.Length != 0; }
#endif
            finally { foreach (var process in processes) process.Dispose(); }
        }

        static void CheckParents(string path)
        {
            for (var dir = new DirectoryInfo(path); dir != null; dir = dir.Parent)
                Installation.CheckPath(dir.FullName);
        }

        // A server or the elevated worker never chooses whose saves to remove.
        // Validate the entire tree before deleting anything. Never follow links.
        static void InspectProfile(string folder, bool erase)
        {
            Installation.CheckPath(folder);
            foreach (var file in Directory.GetFiles(folder))
            {
                Installation.CheckPath(file);
                if (erase) File.Delete(file);
                else CheckFree(file);
            }
            foreach (var child in Directory.GetDirectories(folder)) InspectProfile(child, erase);
            if (erase) Directory.Delete(folder, false);
        }

        public static void Profile(bool erase)
        {
            var folder = WindowsInstall.Profile;
            CheckParents(folder);
            if (!Directory.Exists(folder)) return;
            if (Playing()) throw new IOException("Close World Race first.");
            InspectProfile(folder, false);
            if (erase) InspectProfile(folder, true);
        }

        static void CheckFree(string file)
        {
            if ((File.GetAttributes(file) & FileAttributes.ReadOnly) != 0)
                throw new IOException("Write-protected file: " + file);
            using (File.Open(file, FileMode.Open, FileAccess.Read, FileShare.None)) { }
        }

        static IEnumerable<string> Inventory(WindowsInstall game)
        {
            foreach (var name in Installation.Names)
                yield return Path.Combine(game.Root, name);
            yield return game.Launcher + ".wrprevious";
            foreach (var file in Directory.GetFiles(game.Root, Release.Launcher + ".*.new"))
                if (Regex.IsMatch(Path.GetFileName(file), @"\AWorldRaceLauncher\.exe\.[0-9a-f]{32}\.new\z"))
                    yield return file;
            string work = Path.Combine(game.Root, Installation.Work);
            if (Directory.Exists(work))
            {
                yield return Path.Combine(work, Installation.Journal);
                yield return Path.Combine(work, Installation.Journal + ".tmp");
                foreach (var name in Installation.Names)
                {
                    yield return Path.Combine(work, name + ".new");
                    yield return Path.Combine(work, name + ".bak");
                }
                foreach (var path in Directory.GetFiles(work, "*.wrpart"))
                    if (Regex.IsMatch(Path.GetFileName(path), @"\A[a-f0-9]{64}\.wrpart\z")) yield return path;
            }
            foreach (var link in game.OwnedLinks()) yield return link;
        }

        static void RemoveEmpty(string folder)
        {
            Installation.CheckPath(folder);
            if (Directory.Exists(folder) && !Directory.EnumerateFileSystemEntries(folder).Any())
                Directory.Delete(folder, false);
        }

        // A fixed resource runs in the system PowerShell, without a profile or
        // a script file on disk. Paths are data only. Require a ready signal
        // before removing the Windows entry or any game file.
        static Process WaitForExit(string root, string id, string image)
        {
            var script = Resources.Text("FinishRemoval.ps1");
            if (script.Contains("\"")) throw new InvalidDataException("Invalid cleanup resource.");
            var info = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory,
                @"WindowsPowerShell\v1.0\powershell.exe"), "-NoLogo -NoProfile -NonInteractive -Command \"& {\n" + script + "\n}\"")
            {
                UseShellExecute = false, CreateNoWindow = true, WindowStyle = ProcessWindowStyle.Hidden,
                WorkingDirectory = Environment.SystemDirectory,
                RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true
            };
            info.EnvironmentVariables["WR_RemovalRoot"] = root;
            info.EnvironmentVariables["WR_RemovalId"] = id;
            info.EnvironmentVariables["WR_RemovalHash"] = Digests.FileHash(image, CancellationToken.None);
            var worker = Process.Start(info);
            if (worker == null) throw new IOException("Cannot start Windows cleanup.");
            try
            {
                var ready = worker.StandardOutput.ReadLineAsync();
                if (!ready.Wait(12000) || ready.Result != "ready")
                    throw new IOException("Windows could not prepare launcher removal.");
                return worker;
            }
            catch
            {
                worker.StandardInput.Close();
                worker.Dispose();
                throw;
            }
        }

        public static void Game(string root)
        {
            var game = new WindowsInstall(root);
            CheckParents(game.Root);
            Installation.CheckLocation(game.Root);
            if (Playing()) throw new IOException("Close World Race first.");
            if (!game.Registered) game.CheckGame(); // older installations with a signed receipt
            var files = Inventory(game).Where(File.Exists).ToList();
            foreach (var path in files)
            {
                Installation.CheckPath(path);
                CheckFree(path);
            }
            if (Machine.Same(Environment.CurrentDirectory, game.Root))
                Environment.CurrentDirectory = Environment.SystemDirectory;

            string id = Guid.NewGuid().ToString("N");
            string retired = game.Launcher + "." + id + ".remove";
            bool launchedHere = Machine.Same(Assembly.GetExecutingAssembly().Location, game.Launcher);
            var moved = new List<KeyValuePair<string, string>>();
            Process finalizer = null;
            bool committed = false;
            try
            {
                if (File.Exists(game.Launcher))
                {
                    if (!launchedHere) CheckFree(game.Launcher);
                    File.Move(game.Launcher, retired);
                    moved.Add(new KeyValuePair<string, string>(game.Launcher, retired));
                    if (launchedHere) finalizer = WaitForExit(game.Root, id, retired);
                }
                // Renaming next to each original file preflights delete access,
                // even on redirected Start menus. Roll back any failed rename.
                foreach (var path in files)
                {
                    // Interrupted downloads already have long SHA-256 names.
                    // Give staged files a short sibling name, even on deep paths.
                    string staged = Path.Combine(Path.GetDirectoryName(path), id + "." + moved.Count + ".remove");
                    File.Move(path, staged);
                    moved.Add(new KeyValuePair<string, string>(path, staged));
                }
                game.Unregister();
                committed = true;
                if (finalizer != null)
                {
                    finalizer.StandardInput.WriteLine("commit");
                    finalizer.StandardInput.Close();
                }
                foreach (var item in moved)
                    if (finalizer == null || item.Key != game.Launcher) File.Delete(item.Value);
                RemoveEmpty(Path.Combine(game.Root, Installation.Work));
                if (finalizer == null) RemoveEmpty(game.Root);
            }
            finally
            {
                if (finalizer != null)
                {
                    if (!committed) finalizer.StandardInput.Close();
                    finalizer.Dispose();
                }
                if (!committed)
                    for (int i = moved.Count - 1; i >= 0; --i)
                        File.Move(moved[i].Value, moved[i].Key);
            }
        }
    }
}
