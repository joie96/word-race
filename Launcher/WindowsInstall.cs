using Microsoft.Win32;
using System;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Security.Cryptography;
using System.Text;

namespace WorldRace
{
    // Two Start menu entries share one Windows installation and uninstaller.
    internal sealed class WindowsInstall
    {
        internal readonly string Root, Game, Launcher, Key, Command;
        internal readonly bool Common;
        readonly string suffix;
        const string Prefix = "WorldRace.";
#if TEST
        // Every test process uses its own build tree and volatile registry keys.
        // No real Uninstall key, Start menu or player profile is used by tests.
        internal const string Parent = @"Software";
        internal const string Marker = "WorldRace.Test.";
        internal static string TestBase
        {
            get
            {
                var app = new DirectoryInfo(AppDomain.CurrentDomain.BaseDirectory);
                return app.Name == "World Race" && app.Parent.Name == "running-test" ?
                    app.Parent.Parent.FullName : app.FullName;
            }
        }
        internal static string Profile { get { return Path.Combine(TestBase, "Player", "World Race"); } }
        internal RegistryKey Hive { get { return Registry.CurrentUser; } }
        string Programs { get { return Path.Combine(TestBase, Common ? "Common menu" : "User menu"); } }
#else
        internal const string Parent = @"Software\Microsoft\Windows\CurrentVersion\Uninstall";
        internal const string Marker = Prefix;
        internal static string Profile { get { return Path.Combine(Special(Environment.SpecialFolder.ApplicationData), @"Godot\app_userdata\World Race"); } }
        internal RegistryKey Hive { get { return Common ? Registry.LocalMachine : Registry.CurrentUser; } }
        string Programs { get { return Special(Common ? Environment.SpecialFolder.CommonPrograms : Environment.SpecialFolder.Programs); } }

        static string Special(Environment.SpecialFolder kind)
        {
            string path = Environment.GetFolderPath(kind, Environment.SpecialFolderOption.DoNotVerify);
            if (String.IsNullOrEmpty(path) || !Path.IsPathRooted(path)) throw new IOException("Windows folder unavailable.");
            return path;
        }
#endif
        public static bool Supported(string folder)
        {
            if (String.IsNullOrEmpty(folder)) return false;
            var target = Path.GetFullPath(folder).TrimEnd('\\');
            return String.Equals(Path.GetFileName(target), "World Race", StringComparison.OrdinalIgnoreCase)
                && !Inside(target, Profile) && !Inside(Profile, target);
        }

        static bool Inside(string path, string folder)
        {
            return (Path.GetFullPath(path).TrimEnd('\\') + "\\").StartsWith(
                Path.GetFullPath(folder).TrimEnd('\\') + "\\", StringComparison.OrdinalIgnoreCase);
        }

        public WindowsInstall(string folder)
        {
            if (!Supported(folder)) throw new IOException("Choose a separate World Race installation folder.");
            Root = Path.GetFullPath(folder).TrimEnd('\\');
            Game = Path.Combine(Root, Release.Names[0]);
            Launcher = Path.Combine(Root, Release.Launcher);
            Common = Machine.Protected(Root);
#if TEST
            Common = Path.GetFileName(Path.GetDirectoryName(Root)) == "protected-test";
#endif
            using (var sha = SHA256.Create())
                suffix = Digests.Hex(sha.ComputeHash(Encoding.UTF8.GetBytes(Root.ToUpperInvariant()))).Substring(0, 16);
            Key = Parent + "\\" + Marker + suffix;
            Command = "\"" + Launcher + "\" --uninstall";
        }

        internal bool Owns(RegistryKey key)
        {
            return key != null && String.Equals(key.GetValue("InstallLocation") as string, Root, StringComparison.OrdinalIgnoreCase)
                && String.Equals(key.GetValue("UninstallString") as string, Command, StringComparison.OrdinalIgnoreCase);
        }

        public bool Registered
        {
            get { using (var key = Hive.OpenSubKey(Key)) return Owns(key); }
        }

        internal static string UserFolder()
        {
#if TEST
            return Path.Combine(TestBase, "default-test", "World Race");
#else
            return Path.Combine(Special(Environment.SpecialFolder.LocalApplicationData), "Programs", "World Race");
#endif
        }

        internal static string[] StandardFolders()
        {
#if TEST
            return new[] { UserFolder(), Path.Combine(TestBase, "protected-test", "World Race") };
#else
            return new[] { UserFolder(), Machine.ProgramFolder(false), Machine.ProgramFolder(true) };
#endif
        }

        // Resolve an installed copy before considering an unfinished download.
        // Never run an uninstall command or infer a privileged path from the registry.
        internal static string FindExisting()
        {
            string fallback = null;
            foreach (var target in StandardFolders())
            {
                if (String.IsNullOrEmpty(target) || !Directory.Exists(target)) continue;
                try
                {
                    if (new WindowsInstall(target).Registered) return target;
                    if (fallback == null && (Installation.Pending(target) || Release.ReadInstalled(target) != null))
                        fallback = target;
                }
                catch (Exception) { /* Leave an unrelated folder untouched. */ }
            }
            try
            {
                using (var keys = Registry.CurrentUser.OpenSubKey(Parent))
                {
                    if (keys == null) return fallback;
                    foreach (var name in keys.GetSubKeyNames().Where(n => n.StartsWith(Marker, StringComparison.Ordinal)))
                    {
                        try
                        {
                            using (var key = keys.OpenSubKey(name))
                            {
                                var folder = key == null ? null : key.GetValue("InstallLocation") as string;
                                if (String.IsNullOrEmpty(folder) || !Path.IsPathRooted(folder) || folder.StartsWith(@"\\") ||
                                    !Supported(folder) || Machine.Protected(folder)) continue;
#if TEST
                                if (!Inside(folder, TestBase)) continue;
#endif
                                var game = new WindowsInstall(folder);
                                // The launcher or a game file can be missing. Repair must
                                // still target this exact location, even from Downloads.
                                if (game.Key == Parent + "\\" + name && game.Owns(key) &&
                                    Directory.Exists(game.Root)) return game.Root;
                            }
                        }
                        catch (Exception) { /* One stale entry must not hide another installation. */ }
                    }
                }
            }
            catch (Exception) { /* Registry access may be restricted. */ }
            return fallback;
        }

        // Setup is also used by the elevated worker. Recheck there before
        // creating any files, and again just before committing a fresh game.
        internal static void RequireAvailable(string root)
        {
            if (!Supported(root)) return;
            var existing = FindExisting();
            if (existing != null && !Machine.Same(existing, root))
                throw new IOException("World Race is already installed in " + existing);
        }

        internal string Link(bool alternate)
        {
            return MenuPath("World Race", alternate);
        }

        internal string LauncherLink(bool alternate)
        {
            return MenuPath("World Race Launcher", alternate);
        }

        string MenuPath(string title, bool alternate)
        {
            return Path.Combine(Programs, title + (alternate ? " (" + suffix.Substring(0, 6) + ")" : "") + ".lnk");
        }

        // Do not touch a user's entry for another installation or a link
        // with custom arguments. The previous single shortcut opened setup.
        static bool PointsTo(string path, string target)
        {
            if (!File.Exists(path)) return false;
            Installation.CheckPath(path);
            try { return Machine.Same(Shortcut.Target(path), target); }
            catch (COMException) { return false; }
        }

        internal bool IsOurLink(string path)
        {
            if (Machine.Same(path, Link(false)) || Machine.Same(path, Link(true)))
                return PointsTo(path, Game) || PointsTo(path, Launcher);
            return (Machine.Same(path, LauncherLink(false)) || Machine.Same(path, LauncherLink(true)))
                && PointsTo(path, Launcher);
        }

        internal bool HasShortcuts
        {
            get
            {
                return (PointsTo(Link(false), Game) || PointsTo(Link(true), Game))
                    && (PointsTo(LauncherLink(false), Launcher) || PointsTo(LauncherLink(true), Launcher));
            }
        }

        string ShortcutPath(bool launcher)
        {
            var names = launcher ? new[] { LauncherLink(false), LauncherLink(true) } : new[] { Link(false), Link(true) };
            foreach (var name in names)
                if (PointsTo(name, launcher ? Launcher : Game)) return name;
            if (!launcher)
                foreach (var name in names)
                    if (PointsTo(name, Launcher)) return name;
            foreach (var name in names)
                if (!File.Exists(name) && !Directory.Exists(name)) return name;
            throw new IOException("A different shortcut already uses this name.");
        }

        // Publish the launcher first. During a single-link upgrade the old
        // shortcut stays available until its new counterpart has been saved.
        sealed class MenuEntry
        {
            readonly string path, target;
            string previous;
            bool created;

            internal MenuEntry(string path, string target)
            {
                this.path = path;
                this.target = target;
            }

            internal void Install(WindowsInstall app)
            {
                if (PointsTo(path, target)) return;
                string unique = Path.Combine(Path.GetDirectoryName(path), Guid.NewGuid().ToString("N"));
                string staging = unique + ".tmp";
                try
                {
                    Shortcut.Create(staging, target, app.Root);
                    if (File.Exists(path))
                    {
                        if (target != app.Game || !PointsTo(path, app.Launcher))
                            throw new IOException("The shortcut changed during setup.");
                        File.Move(path, unique + ".old");
                        previous = unique + ".old";
                    }
                    File.Move(staging, path);
                    created = true;
                    if (!PointsTo(path, target)) throw new IOException("Cannot verify Start menu entry.");
                }
                finally { if (File.Exists(staging)) File.Delete(staging); }
            }

            internal void Finish(bool committed)
            {
                if (committed)
                {
                    if (previous != null) File.Delete(previous);
                    return;
                }
                if (created && PointsTo(path, target)) File.Delete(path);
                if (previous != null && !File.Exists(path)) File.Move(previous, path);
            }
        }

        // Register with a launcher that can remove both Start menu entries.
        internal static readonly Version MenuVersion = new Version(1, 0, 4);

        internal static bool NeedsLauncher(string file)
        {
            Installation.CheckPath(file);
            return !File.Exists(file) || LauncherUpdate.ImageVersion(file) < MenuVersion;
        }

        internal Release CheckGame()
        {
            Installation.CheckLocation(Root);
            var receipt = Release.ReadInstalled(Root);
            if (receipt == null || !receipt.files.All(f => new FileInfo(Path.Combine(Root, f.name)).Length == f.size))
                throw new IOException("Verify World Race before adding it to Windows.");
            return receipt;
        }

        public void Register()
        {
            if (!Registered) RequireAvailable(Root);
            var receipt = CheckGame();
            if (NeedsLauncher(Launcher))
                throw new IOException("Update the installed launcher before adding the game to Windows.");
            using (var current = Hive.OpenSubKey(Key))
                if (current != null && !Owns(current)) throw new IOException("Windows entry belongs to another installation.");
            Installation.CheckPath(Programs);
            Directory.CreateDirectory(Programs);
            var setup = new MenuEntry(ShortcutPath(true), Launcher);
            var play = new MenuEntry(ShortcutPath(false), Game);
            bool registered = false;
            try
            {
                setup.Install(this);
                play.Install(this);
#if TEST
                using (var key = Hive.CreateSubKey(Key, RegistryKeyPermissionCheck.ReadWriteSubTree, RegistryOptions.Volatile))
#else
                using (var key = Hive.CreateSubKey(Key))
#endif
                {
                    key.SetValue("InstallLocation", Root);
                    key.SetValue("UninstallString", Command);
                    key.SetValue("DisplayIcon", "\"" + Launcher + "\",0");
                    key.SetValue("DisplayVersion", receipt.version);
                    key.SetValue("Publisher", Resources.Project.Split('/')[0]);
                    key.SetValue("URLInfoAbout", Resources.ProjectUrl);
                    if (key.GetValue("InstallDate") == null)
                        key.SetValue("InstallDate", DateTime.Now.ToString("yyyyMMdd", CultureInfo.InvariantCulture));
                    long bytes = receipt.files.Sum(f => f.size) + receipt.Signed.Length + new FileInfo(Launcher).Length;
                    key.SetValue("EstimatedSize", checked((int)((bytes + 1023)/1024)), RegistryValueKind.DWord);
                    key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                    key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
                    key.SetValue("DisplayName", "World Race");
                }
                registered = true;
            }
            finally
            {
                try { play.Finish(registered); }
                finally { setup.Finish(registered); }
            }
        }

        internal string[] OwnedLinks()
        {
            Installation.CheckPath(Programs);
            return new[] { Link(false), Link(true), LauncherLink(false), LauncherLink(true) }.Where(IsOurLink).ToArray();
        }

        internal void Unregister()
        {
            if (Registered) Hive.DeleteSubKey(Key, false);
        }
    }

    // Use Shell Link directly, including on machines where Windows Script Host
    // is disabled. Read the stored path without resolving or following the link.
    internal static class Shortcut
    {
        [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
        class ShellLink { }

        [ComImport, Guid("000214F9-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        interface ILink
        {
            void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, int size, IntPtr data, uint flags);
            void GetIDList(out IntPtr id);
            void SetIDList(IntPtr id);
            void GetDescription(IntPtr description, int size);
            void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string description);
            void GetWorkingDirectory(IntPtr directory, int size);
            void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string directory);
            void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder text, int size);
            void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string text);
            void GetHotKey(out short key);
            void SetHotKey(short key);
            void GetShowCmd(out int show);
            void SetShowCmd(int show);
            void GetIconLocation(IntPtr file, int size, out int index);
            void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string file, int index);
            void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string file, int flags);
            void Resolve(IntPtr owner, uint flags);
            void SetPath([MarshalAs(UnmanagedType.LPWStr)] string path);
        }

        internal static void Create(string file, string exe, string directory)
        {
            var link = (ILink)new ShellLink();
            try
            {
                link.SetPath(exe);
                link.SetWorkingDirectory(directory);
                link.SetDescription(Path.GetFileName(exe) == Release.Launcher ? "World Race Launcher" : "World Race");
                ((IPersistFile)link).Save(file, true);
            }
            finally { Marshal.FinalReleaseComObject(link); }
        }

        internal static string Target(string file)
        {
            var link = (ILink)new ShellLink();
            try
            {
                ((IPersistFile)link).Load(file, 0);
                var path = new StringBuilder(1024);
                var args = new StringBuilder(1024);
                link.GetPath(path, path.Capacity, IntPtr.Zero, 4);
                link.GetArguments(args, args.Capacity);
                return args.Length == 0 ? path.ToString() : null;
            }
            finally { Marshal.FinalReleaseComObject(link); }
        }
    }
}
