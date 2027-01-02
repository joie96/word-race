using System;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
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
[assembly: AssemblyVersion("1.0.11.0")]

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

    internal sealed partial class Window : WindowsFrame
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
        // The caption, primary action and menu must agree, even during a recheck.
        bool OfferGameUpdate
        {
            get
            {
                return canPlay && !custom && !busy && !checking && !offline && !pending &&
                    !blocked && !closing && error == null && HasUpdate;
            }
        }
        bool Managed { get { return installed != null || pending || removable; } }
        bool OfferLocations { get { return !custom && !Managed; } }

        public Window(bool restarted = false)
        {
            german = German();
            skipSelf = restarted;
            folder = StartingFolder(self);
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

        internal static string StartingFolder(string self)
        {
            // Developer builds run in place. A separate download manages the
            // registered installation, even when a partial download exists.
            if (WindowsInstall.Supported(self) && new WindowsInstall(self).Registered) return self;
            bool local = LocalFiles(self);
            if (local && !File.Exists(Path.Combine(self, Release.Manifest)) && !Installation.Pending(self))
                return self;
            var existing = WindowsInstall.FindExisting();
            if (existing != null) return existing;
            if (local || Machine.Protected(self)) return self;
            foreach (var target in WindowsInstall.StandardFolders())
                if (!String.IsNullOrEmpty(target) && (LocalFiles(target) ||
                    Directory.Exists(Path.Combine(target, Installation.Work)))) return target;
            return WindowsInstall.UserFolder();
        }

        // Recheck before changing destinations and after confirming setup.
        // Another Windows session may have completed an installation meanwhile.
        bool UseExisting()
        {
            string existing = WindowsInstall.FindExisting();
            if (existing == null) return false;
            folder = existing;
            Inspect();
            return true;
        }

        static bool LocalFiles(string path)
        {
            return File.Exists(Path.Combine(path, Release.Manifest)) ||
                Release.LegacyNames.Concat(Release.Names).Any(n =>
                    n != "Licenses.txt" && File.Exists(Path.Combine(path, n))) || Installation.Pending(path);
        }

        // A launcher choice takes precedence over the game's initial default.
        // This profile is writable for standard users, including shared installs.
        internal static string LanguageFile
        {
            get { return Path.Combine(WindowsInstall.Profile, "launcher-language.txt"); }
        }

        internal static bool German()
        {
            try
            {
                var file = new FileInfo(LanguageFile);
                if (file.Exists && file.Length <= 16)
                {
                    string choice = File.ReadAllText(file.FullName).Trim();
                    if (choice == "de" || choice == "en") return choice == "de";
                }
                string settings = Path.Combine(WindowsInstall.Profile, "world-race-options.cfg");
                return File.Exists(settings) && !File.ReadLines(settings).Any(l => l.Trim() == "language=\"en\"");
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
            catch (System.Security.SecurityException) { return false; }
        }

        void ChangeLanguage()
        {
            german = !german;
            notice = null;
            try
            {
                string path = LanguageFile;
                Installation.CheckPath(WindowsInstall.Profile);
                Directory.CreateDirectory(WindowsInstall.Profile);
                Installation.CheckPath(path);
                // Replace a complete preference so a restart never reads a partial file.
                string temp = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
                try
                {
                    File.WriteAllText(temp, german ? "de" : "en");
                    if (File.Exists(path)) File.Replace(temp, path, null);
                    else File.Move(temp, path);
                }
                finally { if (File.Exists(temp)) File.Delete(temp); }
            }
            catch (Exception ex)
            {
                if (!(ex is IOException || ex is UnauthorizedAccessException || ex is System.Security.SecurityException)) throw;
                notice = L("Language not saved", "Sprache nicht gespeichert");
            }
            RefreshState();
        }

        string L(string en, string de) { return german ? de : en; }
        string FormatSize(long bytes)
        {
            var culture = german ? CultureInfo.GetCultureInfo("de-DE") : CultureInfo.InvariantCulture;
            if (bytes >= 1073741824L) return (bytes / 1073741824.0).ToString("0.00", culture) + " GiB";
            if (bytes >= 1048576L) return (bytes / 1048576.0).ToString("0.0", culture) + " MiB";
            if (bytes >= 1024) return (bytes / 1024.0).ToString("0.0", culture) + " KiB";
            return bytes.ToString(culture) + " B";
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
                    canPlay = installed == null
                        ? custom && new[] { Release.LegacyNames, Release.Names }.Any(names =>
                            names.Where(n => n != "Licenses.txt").All(n => File.Exists(Path.Combine(folder, n))))
                        : installed.files.Where(f => f.name != "Licenses.txt").All(f => {
                            var file = new FileInfo(Path.Combine(folder, f.name));
                            return file.Exists && file.Length == f.size;
                        });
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
            if (removable && !pending && installed == null)
            {
                // A missing receipt is not permission to overwrite a registered
                // directory with an unrelated build or start a second install.
                custom = canPlay = false;
                blocked = true;
                error = L("The signed installation record is missing or damaged. Restore WorldRace.update or uninstall this copy first.",
                    "Der Installationsnachweis fehlt oder ist beschädigt. Stelle WorldRace.update wieder her oder deinstalliere diese Kopie zuerst.");
            }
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
            // A recheck invalidates the previous offer until its signature is verified.
            stable = null;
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
                if (channel != null) stable = await channel;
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

        Version postponedLauncher;
        bool HasLauncherOffer
        {
            get
            {
                return !busy && !checking && !closing && !custom && !pending && !blocked &&
                    stable != null && stable.Number > LauncherUpdate.Current;
            }
        }
        bool ShowLauncherOffer { get { return HasLauncherOffer && stable.Number != postponedLauncher; } }

        void PostponeLauncher()
        {
            if (!ShowLauncherOffer) return;
            postponedLauncher = stable.Number;
            RefreshState();
        }

        void ReviewLauncher()
        {
            if (!HasLauncherOffer) return;
            postponedLauncher = null;
            RefreshState();
            later.Focus();
        }

        // Only the explicit confirmation button can start a binary download.
        // Capture the exact signed offer displayed at the time of the click.
        async void ConfirmLauncher()
        {
            if (!ShowLauncherOffer || !acceptLauncher.Visible || life.IsCancellationRequested) return;
            var update = stable;
            postponedLauncher = update.Number;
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
                notice = L("Update failed", "Update fehlgeschlagen");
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
                if (!OfferLocations || busy || checking || String.IsNullOrEmpty(target) || UseExisting()) return;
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
            var user = WindowsInstall.UserFolder();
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

        sealed class MenuColors : ProfessionalColorTable
        {
            static readonly Color Surface = Color.FromArgb(17, 34, 52);
            public override Color ToolStripDropDownBackground { get { return Surface; } }
            public override Color ImageMarginGradientBegin { get { return Surface; } }
            public override Color ImageMarginGradientMiddle { get { return Surface; } }
            public override Color ImageMarginGradientEnd { get { return Surface; } }
            public override Color MenuItemSelected { get { return Color.FromArgb(37, 65, 92); } }
            public override Color MenuItemBorder { get { return MenuItemSelected; } }
            public override Color MenuBorder { get { return Color.FromArgb(68, 96, 123); } }
            public override Color SeparatorDark { get { return MenuBorder; } }
            public override Color SeparatorLight { get { return Surface; } }
        }

        sealed class ActionMenuRenderer : ToolStripProfessionalRenderer
        {
            public ActionMenuRenderer(bool dark) : base(dark ? new MenuColors() : new ProfessionalColorTable())
            {
                RoundedEdges = false;
            }

            // WinForms grows padded menu items without centering the text.
            protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e)
            {
                var rect = e.TextRectangle;
                rect.Y = 0;
                rect.Height = e.Item.Height;
                e.TextRectangle = rect;
                e.TextFormat = (e.TextFormat & ~TextFormatFlags.Bottom) | TextFormatFlags.VerticalCenter;
                base.OnRenderItemText(e);
            }
        }

        ContextMenuStrip MaintenanceMenu()
        {
            var menu = new ContextMenuStrip { ShowImageMargin = false, ShowItemToolTips = true };
            if (OfferGameUpdate)
            {
                var play = menu.Items.Add(L("Play", "Spielen"), null, (s, e) => StartGame());
                play.Name = "play";
                play.ToolTipText = L("Play version " + installed.version + " without updating",
                    "Version " + installed.version + " ohne Update spielen");
                menu.Items.Add(new ToolStripSeparator());
            }
            var browse = menu.Items.Add(L("Open installation folder", "Installationsordner öffnen"),
                null, (s, e) => OpenFolder());
            browse.ToolTipText = folder;
            browse.Name = "folder";
            browse.Enabled = Directory.Exists(folder);
            if (installed != null && !pending && !blocked)
                menu.Items.Add(L("Verify game files", "Spieldateien prüfen"),
                    null, (s, e) => VerifyGame()).Name = "verify";
            if ((installed != null || pending) && !blocked)
                menu.Items.Add(L("Repair installation…", "Installation reparieren…"),
                    null, (s, e) => Repair(false)).Name = "repair";
            if (needsRegistration)
                menu.Items.Add(L("Add to Windows…", "In Windows einrichten…"),
                    null, (s, e) => RegisterWindows()).Name = "register";
            if (removable)
            {
                menu.Items.Add(new ToolStripSeparator());
                menu.Items.Add(L("Uninstall…", "Deinstallieren…"),
                    null, (s, e) => Uninstall()).Name = "uninstall";
            }
            return menu;
        }

        void ShowMaintenance()
        {
            if (busy || checking || !Managed || custom || closing) return;
            ShowMenu(manage, MaintenanceMenu());
        }

        void ShowMenu(ActionButton anchor, ContextMenuStrip menu)
        {
            if (openMenu != null)
            {
                menu.Dispose();
                openMenu.Close();
                return;
            }
            if (!SystemInformation.HighContrast) menu.Renderer = new ActionMenuRenderer(DarkFrame);
            if (DarkFrame) menu.ForeColor = Ink;
            foreach (ToolStripItem item in menu.Items)
            {
                if (item is ToolStripSeparator) continue;
                item.Padding = new Padding(U(8), U(7), U(8), U(7));
                if (item.Name == "uninstall" && !SystemInformation.HighContrast)
                    item.ForeColor = DarkFrame ? Color.LightSalmon : Color.Firebrick;
            }
            openMenu = menu;
            menu.Closed += delegate
            {
                if (openMenu == menu) openMenu = null;
                if (IsHandleCreated && !Disposing && !IsDisposed) BeginInvoke((Action)menu.Dispose);
                else menu.Dispose();
            };
            menu.Show(anchor, new Point(anchor.Width, -U(5)), ToolStripDropDownDirection.AboveLeft);
        }

        void ChooseLocation()
        {
            if (!OfferLocations || busy || checking || UseExisting()) return;
            ShowMenu(other, LocationMenu());
        }

        async void Primary()
        {
            if (busy) { if (phase != Phase.Switch) operation.Cancel(); return; }
            if (blocked) { Alert(error); return; }
            if (pending || OfferGameUpdate) { await Apply(); return; }
            if (canPlay) { StartGame(); return; }
            if (installed != null) { Repair(true); return; }
            if (latest == null) { await Check(); return; }
            await Apply();
        }

        void OpenLink(string target)
        {
            try { using (Process.Start(new ProcessStartInfo(target) { UseShellExecute = true })) { } }
            catch (Exception ex) { Alert(ex.Message); }
        }

        void OpenFolder()
        {
            if (Managed && Directory.Exists(folder)) OpenLink(folder);
        }

        void Secondary()
        {
            if (busy || checking || closing) return;
            if (OfferLocations) ChooseLocation();
            else if (custom) OpenLink(Resources.Releases + "latest");
        }

        async void VerifyGame()
        {
            if (busy || checking || closing || blocked || pending || installed == null) return;
            // Purely local verification. Repair is a separate, explicit action
            // and uses the signed version on disk, even if an update exists.
            bool damaged = false;
            BeginWork(Phase.Verify);
            try
            {
                var report = Reporter();
                var token = operation.Token;
                damaged = !await Task.Run(() => Installation.Matches(folder, installed, token, report));
                if (!damaged)
                {
                    canPlay = true;
                    notice = L("Files verified", "Dateien geprüft");
                }
            }
            catch (OperationCanceledException) { }
            catch (Exception ex) { if (!closing) Alert(ex.Message); }
            finally { EndWork(); }
            if (!closing && !IsDisposed && damaged)
            {
                canPlay = false;
                RefreshState();
                Repair(true);
            }
        }

        async void Repair(bool damaged)
        {
            if (busy || checking || closing || blocked) return;
            if (pending) { await Apply(); return; }
            if (installed == null) return;
            string message = damaged ?
                L("Some files are damaged or missing. Repair this installation now?",
                  "Dateien fehlen oder sind beschädigt. Installation jetzt reparieren?") :
                L("Check this installation and restore any missing or damaged files?",
                  "Diese Installation prüfen und fehlende oder beschädigte Dateien wiederherstellen?");
            if (MessageBox.Show(this, message + "\n\n" + folder + "\n\n" +
                L("Game version  ", "Spielversion  ") + installed.version,
                L("Repair World Race", "World Race reparieren"), MessageBoxButtons.OKCancel,
                MessageBoxIcon.Question) == DialogResult.OK)
                await Apply(true);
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

        ITransport gameTransport = new Transport();

        void InstallGame(Release desired, CancellationToken token, Progress report)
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
                if (!missing && desired.Same(installed) && Installation.Matches(folder, installed, token, report))
                {
                    var app = new WindowsInstall(folder);
                    if (!app.Registered || !app.HasShortcuts)
                        Machine.Invoke(folder, Maintenance.Register, null, null, token, report);
                    return;
                }
                Machine.Invoke(folder, Maintenance.Game, desired.Signed,
                    missing ? BootstrapProof(token) : null, token, report);
            }
            else
            {
                new Installer(folder, installed, desired, gameTransport, token, report).Run();
                if (WindowsInstall.Supported(folder)) RegisterUser(token);
                else if (!File.Exists(target)) File.Copy(launcherPath, target, false);
            }
        }

        async Task Apply(bool repair = false)
        {
            var target = repair ? installed : latest;
            if (busy || checking || (!pending && target == null) || custom || blocked) return;
            if (Removal.Playing())
            {
                Alert(L("Close World Race before updating.", "Schließe World Race vor dem Update."));
                return;
            }
            bool fresh = !pending && installed == null;
            bool verify = !pending && target.Same(installed);
            if (fresh && (!OfferLocations || UseExisting())) return;
            if (fresh && !WindowsInstall.Supported(folder))
            {
                Alert(L("Choose a World Race installation folder.", "Wähle einen Installationsordner für World Race."));
                return;
            }
            if (fresh && MessageBox.Show(this,
                L("Install World Race and add the game and launcher to Start?", "World Race installieren und Spiel und Launcher ins Startmenü aufnehmen?") + "\n\n" + folder + "\n\n" +
                L("Download  ", "Download  ") + FormatSize(amount) + "\n" +
                L("Space needed during setup  ", "Während der Installation benötigt  ") +
                FormatSize(amount + target.files.Sum(f => f.size) + 32*1024*1024),
                "World Race", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            if (fresh && UseExisting()) return;
            BeginWork(Phase.Verify);
            try
            {
                var token = operation.Token;
                var progress = Reporter();
                await Task.Run(() => InstallGame(target, token, progress));
                Inspect();
                if (verify && canPlay) notice = L("Installation repaired", "Installation repariert");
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
                if (!closing && !fresh) Alert(L("Windows denied access to the game folder.", "Windows verweigert den Zugriff auf den Spielordner."));
                else if (!closing) Alert(L("Select All users for Program Files or choose a folder you can write to.",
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
