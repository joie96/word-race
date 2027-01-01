using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

[assembly: AssemblyTitle("World Race")]
[assembly: AssemblyDescription("World Race Launcher")]
[assembly: AssemblyProduct("World Race")]
[assembly: AssemblyVersion("1.0.4.0")]

namespace WorldRace
{
    internal static class Program
    {
        [DllImport("user32.dll")] static extern bool SetProcessDPIAware();

        public const string ReadyName = @"Local\WorldRace.Launcher.Ready.";

        [STAThread]
        public static int Main(string[] args)
        {
            SetProcessDPIAware();
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12;
#if TEST
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            return Tests.Run(args);
#else
            Guid handshake;
            bool restart = args.Length == 2 && args[0] == "--after-update" && Guid.TryParseExact(args[1], "N", out handshake);
            bool uninstall = args.Length == 1 && args[0] == "--uninstall";
            if (args.Length != 0 && !restart && !uninstall) return Machine.Run(args);
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (var guard = new Mutex(false, @"Local\WorldRace.Windows.Launcher"))
            {
                bool acquired = false;
                try
                {
                    if (!restart)
                    {
                        try { acquired = guard.WaitOne(0); }
                        catch (AbandonedMutexException) { acquired = true; }
                        if (!acquired)
                        {
                            if (uninstall)
                                MessageBox.Show(Window.German() ?
                                    "Schließe den Launcher oder wähle dort „Deinstallieren“." :
                                    "Close the launcher or select Uninstall there.", "World Race",
                                    MessageBoxButtons.OK, MessageBoxIcon.Information);
                            return uninstall ? 1 : 0;
                        }
                        if (uninstall) return Window.FromWindows();
                    }
                    using (var window = new Window(restart))
                    {
                        if (restart)
                        {
                            // Only acknowledge the replacement when its form and
                            // resources are ready. Keep a single visible window.
                            using (var ready = EventWaitHandle.OpenExisting(ReadyName + args[1]))
                                ready.Set();
                            try { acquired = guard.WaitOne(20000); }
                            catch (AbandonedMutexException) { acquired = true; }
                            if (!acquired) return 1;
                        }
                        Application.Run(window);
                    }
                }
                catch (Exception ex)
                {
                    if (!restart || acquired)
                        MessageBox.Show(ex.Message, "World Race", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    return 1;
                }
                finally { if (acquired) guard.ReleaseMutex(); }
            }
            return 0;
#endif
        }
    }

    internal sealed partial class Window : Form
    {
        readonly string self = Path.GetFullPath(Application.StartupPath);
        readonly string launcherPath = Application.ExecutablePath;
        readonly CancellationTokenSource life = new CancellationTokenSource();
        readonly ToolTip tips = new ToolTip();
        string folder, error, notice;
        Release installed, latest;
        LauncherUpdate stable;
        bool german, checking, offline, busy, canPlay, custom, blocked, closing, pending, skipSelf;
        CancellationTokenSource operation;
        Phase phase;
        long done, total, amount;
        bool HasUpdate { get { return installed != null && latest != null && latest.IsNewer(installed); } }
        bool OfferLocations
        {
            get { return !custom && (installed == null || (!Machine.Same(self, folder) && !(HasUpdate && canPlay))); }
        }

        public Window(bool restarted = false)
        {
            german = German();
            skipSelf = restarted;
            folder = LocalFiles(self) || Machine.Protected(self) ||
                (WindowsInstall.Supported(self) && new WindowsInstall(self).Registered) ? self : DefaultFolder();
            BuildWindow();
#if !TEST
            Inspect();
            Shown += async delegate
            {
                if (!custom && !Machine.Protected(self) && File.Exists(launcherPath + ".wrprevious"))
                {
                    // The old process releases the mutex just before Windows
                    // unlocks its image. Retry briefly without blocking the UI.
                    for (int i = 0; i < 10 && !IsDisposed; ++i)
                    {
                        try { LauncherUpdate.RetireBackup(launcherPath); break; }
                        catch (IOException) { }
                        catch (UnauthorizedAccessException) { }
                        catch (BadImageFormatException) { break; }
                        await Task.Delay(100);
                    }
                }
                if (!IsDisposed) await Check();
            };
#endif
            FormClosing += (s, e) =>
            {
                if (!busy) { life.Cancel(); return; }
                e.Cancel = true;
                closing = true;
                if (phase != Phase.Switch) operation.Cancel();
            };
        }

        static string UserFolder()
        {
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Programs", "World Race");
        }

        static string DefaultFolder()
        {
            foreach (var target in new[] { UserFolder(), Machine.ProgramFolder(false), Machine.ProgramFolder(true) })
                if (!String.IsNullOrEmpty(target) && (LocalFiles(target) ||
                    Directory.Exists(Path.Combine(target, Installation.Work)))) return target;
            return WindowsInstall.FindUserGame() ?? UserFolder();
        }

        static bool LocalFiles(string path)
        {
            return File.Exists(Path.Combine(path, Release.Manifest)) ||
                Release.Names.Take(2).Any(n => File.Exists(Path.Combine(path, n))) || Installation.Pending(path);
        }

        string L(string en, string de) { return german ? de : en; }
        static string FormatSize(long bytes)
        {
            return bytes >= 1073741824L ? (bytes / 1073741824.0).ToString("0.00") + " GiB" :
                (bytes / 1048576.0).ToString("0.0") + " MiB";
        }

        void Inspect()
        {
            error = notice = null;
            canPlay = blocked = custom = pending = false;
            installed = null;
            try
            {
                Installation.CheckLocation(folder);
                pending = Machine.Protected(folder) && Installation.Pending(folder);
                if (!pending)
                {
                    Installation.Recover(folder);
                    installed = Release.ReadInstalled(folder);
                    custom = installed == null && LocalFiles(folder);
                    canPlay = Release.Names.Take(2).All(n => File.Exists(Path.Combine(folder, n))) &&
                        (custom || (installed != null && installed.files.Take(2).All(f => new FileInfo(Path.Combine(folder, f.name)).Length == f.size)));
                    if (custom && (!canPlay || !Machine.Same(folder, self)))
                        throw new IOException(L("Choose an empty installation folder.", "Wähle einen leeren Installationsordner."));
                    if (latest != null) amount = new Installer(folder, installed, latest, null, life.Token, null).Estimate;
                }
            }
            catch (Exception ex)
            {
                blocked = true;
                custom = canPlay = false;
                installed = null;
                error = ex.Message;
            }
            InspectWindows();
            RefreshState();
        }

        async Task Check()
        {
            if (checking || busy || closing) return;
            checking = true;
            offline = false;
            notice = null;
            if (!blocked) error = null;
            RefreshState();
            var token = life.Token;
            var channel = (!custom && !skipSelf && !pending && !blocked)
                ? Task.Run(() => LauncherUpdate.Latest(token)) : null;
            skipSelf = false;
            try
            {
                var update = await Task.Run(() => Transport.Latest(token));
                if (token.IsCancellationRequested) return;
                if (installed != null && !update.Same(installed) && !update.IsNewer(installed))
                    throw new InvalidDataException("A previous or conflicting version was refused.");
                latest = update;
                amount = new Installer(folder, installed, latest, null, token, null).Estimate;
            }
            catch (WebException) { offline = true; }
            catch (Exception ex) { error = ex.Message; }
            try
            {
                if (channel != null)
                {
                    stable = await channel;
                    if (!token.IsCancellationRequested && stable.Number > LauncherUpdate.Current)
                        await UpdateLauncher(stable);
                }
            }
            catch (WebException) { /* Playing and game updates work independently. */ }
            catch (OperationCanceledException) { }
            catch (Exception)
            {
                notice = L("Launcher update unavailable", "Launcher-Update nicht verfügbar");
            }
            finally
            {
                checking = false;
                if (!token.IsCancellationRequested) RefreshState();
            }
        }

        void BeginWork(Phase initial)
        {
            busy = true;
            error = notice = null;
            phase = initial;
            done = total = 0;
            operation = new CancellationTokenSource();
            RefreshState();
        }

        void EndWork()
        {
            busy = false;
            operation.Dispose();
            operation = null;
            RefreshState();
            if (closing) Close();
        }

        Progress Reporter()
        {
            var current = operation;
            var clock = Stopwatch.StartNew();
            return (p, value, sum) =>
            {
                if (value != sum && value != 0 && clock.ElapsedMilliseconds < 100) return;
                clock.Restart();
                BeginInvoke((Action)delegate
                {
                    if (!busy || current != operation) return;
                    phase = p;
                    done = value;
                    total = sum;
                    RefreshState();
                });
            };
        }

        void RestartLauncher()
        {
            string key = Guid.NewGuid().ToString("N");
            using (var ready = new EventWaitHandle(false, EventResetMode.ManualReset, Program.ReadyName + key))
            using (var child = Process.Start(new ProcessStartInfo(launcherPath, "--after-update " + key)
                { UseShellExecute = false, WorkingDirectory = self }))
            {
                var timeout = Stopwatch.StartNew();
                while (!ready.WaitOne(100))
                    if (child == null || child.HasExited || timeout.ElapsedMilliseconds >= 12000)
                        throw new IOException("Cannot restart the launcher.");
            }
        }

        async Task UpdateLauncher(LauncherUpdate update)
        {
            BeginWork(Phase.Launcher);
            try
            {
                var token = operation.Token;
                var content = await Task.Run(() => update.Download(token));
                token.ThrowIfCancellationRequested();
                if (Machine.Protected(self))
                {
                    if (!Machine.Same(launcherPath, Path.Combine(self, Release.Launcher)))
                        throw new IOException("Use the installed launcher.");
                    var progress = Reporter();
                    await Task.Run(() => Machine.Invoke(self, Maintenance.Launcher, update.Signed,
                        content, token, progress, RestartLauncher));
                }
                else
                {
                    phase = Phase.Switch;
                    RefreshState();
                    await Task.Run(() =>
                    {
                        update.Install(launcherPath, content);
                        try { RestartLauncher(); }
                        catch { LauncherUpdate.Restore(launcherPath); throw; }
                    });
                }
                closing = true;
            }
            catch (OperationCanceledException) { }
            catch (Exception)
            {
                notice = L("Launcher update deferred", "Launcher-Update ausstehend");
            }
            finally { EndWork(); }
        }

        void StartGame()
        {
            if (!canPlay || busy) return;
            try
            {
                if (Installation.Pending(folder)) throw new IOException("Incomplete update.");
                var file = Path.Combine(folder, Release.Names[0]);
                using (Process.Start(new ProcessStartInfo(file) { WorkingDirectory = folder, UseShellExecute = false })) { }
                Close();
            }
            catch (Exception ex) { Alert(ex.Message); }
        }

        void Alert(string message)
        {
            MessageBox.Show(this, message, "World Race", MessageBoxButtons.OK, MessageBoxIcon.Warning);
        }

        void SelectLocation(string target)
        {
            try
            {
                if (String.IsNullOrEmpty(target)) return;
                if (!WindowsInstall.Supported(target))
                {
                    Alert(L("Select a location outside the player profile.", "Wähle einen Ordner außerhalb des Spielerprofils."));
                    return;
                }
                if (File.Exists(target) || (Directory.Exists(target) && Directory.EnumerateFileSystemEntries(target).Any() &&
                    !File.Exists(Path.Combine(target, Release.Manifest)) && !Directory.Exists(Path.Combine(target, Installation.Work)) &&
                    !(Machine.Same(target, self) && Directory.EnumerateFileSystemEntries(target).All(p => Machine.Same(p, launcherPath)))))
                {
                    Alert(L("This folder already contains files. Choose a different location.",
                        "Dieser Ordner enthält bereits Dateien. Wähle einen anderen Speicherort."));
                    return;
                }
                folder = target;
                Inspect();
            }
            catch (Exception ex) { Alert(ex.Message); }
        }

        void Browse()
        {
            using (var choose = new FolderBrowserDialog())
            {
                choose.Description = L("Choose where to put the World Race folder.", "Wähle den Speicherort für den Ordner World Race.");
                choose.SelectedPath = Directory.Exists(folder) ? folder : Path.GetDirectoryName(folder);
                if (choose.ShowDialog(this) == DialogResult.OK) SelectLocation(Machine.Target(choose.SelectedPath));
            }
        }

        ContextMenuStrip LocationMenu()
        {
            var menu = new ContextMenuStrip { ShowCheckMargin = true, ShowImageMargin = false };
            var user = UserFolder();
            var common = Machine.ProgramFolder(false);
            menu.Items.Add(new ToolStripMenuItem(L("Just for me", "Nur für mich"), null,
                (s, e) => SelectLocation(user)) { Checked = Machine.Same(user, folder), ToolTipText = user });
            if (common != null)
                menu.Items.Add(new ToolStripMenuItem(L("All users · Program Files", "Alle Benutzer · Programme"), null,
                    (s, e) => SelectLocation(common)) { Checked = Machine.Same(common, folder), ToolTipText = common });
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add(L("Browse…", "Durchsuchen…"), null, (s, e) => Browse());
            return menu;
        }

        void ChooseLocation()
        {
            var menu = LocationMenu();
            menu.Closed += delegate
            {
                if (IsHandleCreated) BeginInvoke((Action)menu.Dispose);
                else menu.Dispose();
            };
            menu.Show(other, new Point(0, other.Height));
        }

        async void Primary()
        {
            if (busy) { if (phase != Phase.Switch) operation.Cancel(); return; }
            if (blocked) { Alert(error); return; }
            if (pending) { await Apply(); return; }
            if (canPlay && (!HasUpdate || custom)) { StartGame(); return; }
            if (latest == null) { await Check(); return; }
            await Apply();
        }

        async void Secondary()
        {
            if (busy) return;
            if (OfferLocations) { ChooseLocation(); return; }
            if (HasUpdate && canPlay) { StartGame(); return; }
            if (custom && latest != null && latest.IsNewer(Resources.Bundled))
            {
                try { Process.Start(new ProcessStartInfo(Resources.Releases + "latest") { UseShellExecute = true }); }
                catch (Exception ex) { Alert(ex.Message); }
                return;
            }
            if (custom || latest == null || checking) { await Check(); return; }
            if (MessageBox.Show(this, L("Check all game files and download any missing or damaged data?",
                "Alle Dateien prüfen und fehlende oder beschädigte Daten neu laden?"),
                "World Race", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) == DialogResult.OK)
                await Apply();
        }

        byte[] BootstrapProof(CancellationToken token)
        {
            if (stable != null && stable.Number == LauncherUpdate.Current) return stable.Signed;
            var url = Resources.Releases + "download/launcher-v" + LauncherUpdate.Current + "/WorldRaceLauncher.update";
            return LauncherUpdate.Verify(Transport.Download(url, LauncherUpdate.Limit, 10000, token)).Signed;
        }

        void RegisterUser(CancellationToken token)
        {
            var app = new WindowsInstall(folder);
            app.CheckGame();
            if (!File.Exists(app.Launcher)) File.Copy(launcherPath, app.Launcher, false);
            else if (WindowsInstall.NeedsLauncher(app.Launcher))
                Machine.PrepareLauncher(app.Launcher, launcherPath, BootstrapProof(token))();
            app.Register();
        }

        void InstallGame(CancellationToken token, Progress report)
        {
            string target = Path.Combine(folder, Release.Launcher);
            if (Machine.Protected(folder))
            {
                if (pending)
                {
                    Machine.Invoke(folder, Maintenance.Recover, null, null, token, report);
                    return;
                }
                bool missing = WindowsInstall.NeedsLauncher(target);
                if (!missing && latest.Same(installed) && Installation.Matches(folder, installed, token, report))
                {
                    var app = new WindowsInstall(folder);
                    if (!app.Registered || !app.HasShortcuts)
                        Machine.Invoke(folder, Maintenance.Register, null, null, token, report);
                    return;
                }
                Machine.Invoke(folder, Maintenance.Game, latest.Signed,
                    missing ? BootstrapProof(token) : null, token, report);
            }
            else
            {
                new Installer(folder, installed, latest, new Transport(), token, report).Run();
                if (WindowsInstall.Supported(folder)) RegisterUser(token);
                else if (!File.Exists(target)) File.Copy(launcherPath, target, false);
            }
        }

        async Task Apply()
        {
            if (busy || checking || (!pending && latest == null) || custom || blocked) return;
            if (Removal.Playing())
            {
                Alert(L("Close World Race before updating.", "Schließe World Race vor dem Update."));
                return;
            }
            bool fresh = !pending && installed == null;
            bool verify = !pending && latest.Same(installed);
            if (fresh && !WindowsInstall.Supported(folder))
            {
                Alert(L("Choose a World Race installation folder.", "Wähle einen Installationsordner für World Race."));
                return;
            }
            if (fresh && MessageBox.Show(this,
                L("Install World Race and add the game and launcher to Start?", "World Race installieren und Spiel und Launcher ins Startmenü aufnehmen?") + "\n\n" + folder + "\n\n" +
                L("Download  ", "Download  ") + FormatSize(amount) + "\n" +
                L("Space needed during setup  ", "Während der Installation benötigt  ") +
                FormatSize(amount + latest.files.Sum(f => f.size) + 32*1024*1024),
                "World Race", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            BeginWork(Phase.Verify);
            try
            {
                var token = operation.Token;
                var progress = Reporter();
                await Task.Run(() => InstallGame(token, progress));
                Inspect();
                if (verify && canPlay) notice = L("Files verified", "Dateien geprüft");
                if (fresh && canPlay && !closing)
                {
                    string message = L("In Start, choose World Race to play directly or World Race Launcher for updates.",
                        "Wähle im Startmenü „World Race“ zum direkten Spielen oder „World Race Launcher“ für Updates.");
                    if (!Machine.Same(self, folder))
                        message += "\n\n" + L("You can now delete the downloaded launcher.",
                            "Du kannst den heruntergeladenen Launcher jetzt löschen.");
                    MessageBox.Show(this, message, "World Race", MessageBoxButtons.OK, MessageBoxIcon.Information);
                }
            }
            catch (OperationCanceledException) { Inspect(); }
            catch (UnauthorizedAccessException)
            {
                Inspect();
                if (!closing) Alert(L("Select All users for Program Files or choose a folder you can write to.",
                    "Wähle „Alle Benutzer“ für Programme oder einen Ordner mit Schreibzugriff."));
            }
            catch (Exception ex)
            {
                Inspect();
                error = ex.Message;
                if (!closing) Alert(L("Installation interrupted. Retry to resume.", "Installation unterbrochen. Versuche es erneut.") + "\n\n" + ex.Message);
            }
            finally { EndWork(); }
        }
    }
}
