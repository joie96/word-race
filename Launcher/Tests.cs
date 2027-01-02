#if TEST
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows.Forms;

namespace WorldRace
{
    internal sealed partial class Window
    {
        [DllImport("user32.dll", EntryPoint = "GetWindowLongW")]
        static extern int GetWindowStyle(IntPtr hwnd, int index);

        [DllImport("dwmapi.dll")]
        static extern int DwmGetWindowAttribute(IntPtr hwnd, int attribute, out int value, int size);

        [DllImport("user32.dll", EntryPoint = "SendMessageW")]
        static extern IntPtr NotifyWindow(IntPtr hwnd, int message, IntPtr wparam, IntPtr lparam);

        internal static void TestFrame(WindowsFrame form)
        {
            // Exercise the window attribute, never change the user's Windows preferences.
            int successfulReads = 0;
            foreach (bool dark in new[] { false, true, false })
            {
                form.ApplyFrame(dark);
                int active;
                if (DwmGetWindowAttribute(form.Handle, 20, out active, sizeof(int)) == 0)
                {
                    if ((active != 0) != dark) throw new Exception("Unexpected DWM title bar preference.");
                    successfulReads++;
                }
            }
            form.ApplyFrame(!DarkApps());
            NotifyWindow(form.Handle, 0x001A, IntPtr.Zero, IntPtr.Zero);
            if (form.DarkFrame != DarkApps()) throw new Exception("Did not follow Windows theme change.");
            Console.WriteLine("{0} follows Windows app theme, {1} native DWM readbacks.", form.GetType().Name, successfulReads);
        }

        void CheckUpdateChoice(string where, byte[] game, byte[] available, byte[] current, byte[] earlier)
        {
            // Run the real checks with signed fixtures. No network or executable
            // replacement is allowed on the private preview desktop.
            byte[] channel = available;
            var expected = LauncherUpdate.Verify(available);
            int downloads = 0;
            bool gameOffline = false;
            Transport.Sample = url =>
            {
                if (url == Resources.Releases + "latest/download/" + Release.Manifest)
                {
                    if (gameOffline) throw new System.Net.WebException("Offline test");
                    return game;
                }
                if (url == Resources.LauncherFeed) return channel;
                if (url == expected.Url)
                {
                    Interlocked.Increment(ref downloads);
                    throw new OperationCanceledException();
                }
                throw new IOException("Unexpected URL " + url);
            };
            try
            {
                Action check = () =>
                {
                    var task = Check();
                    WaitFor(() => task.IsCompleted);
                    task.GetAwaiter().GetResult();
                };
                foreach (var record in new[] { earlier, current, new byte[] { 1, 2 } })
                {
                    channel = record;
                    check();
                    if (ShowLauncherOffer || later.Visible || acceptLauncher.Visible || downloads != 0)
                        throw new Exception("Stale, current or invalid metadata offered an update.");
                }
                channel = available;
                check();
                if (downloads != 0 || !acceptLauncher.Visible || !later.Visible || !main.Enabled ||
                    !OfferGameUpdate || other.Visible || main.Text != "UPDATE" || !launcherTitle.Contains(expected.version))
                    throw new Exception("Expected two independent updates and no download.");
                SaveClient(Path.Combine(where, "offer-en.png"));
                CheckLayout();
                locale.PerformClick();
                if (!german || later.Text != "Später" || acceptLauncher.Text != "Aktualisieren")
                    throw new Exception("Offer did not follow the selected language.");
                SaveClient(Path.Combine(where, "offer-de.png"));
                var start = Size;
                Size = MinimumSize;
                CheckLayout();
                SaveClient(Path.Combine(where, "offer-minimum.png"));
                Size = start;
                later.PerformClick();
                if (ShowLauncherOffer || acceptLauncher.Visible || !version.Text.Contains(expected.version) ||
                    version.LinkArea.Length == 0 || !main.Enabled || !manage.Enabled || other.Visible || downloads != 0)
                    throw new Exception("Later must leave the launcher usable and the update available.");
                SaveClient(Path.Combine(where, "postponed.png"));
                check();
                ConfirmLauncher();
                if (downloads != 0 || ShowLauncherOffer)
                    throw new Exception("A repeated check bypassed postponement.");
                ((IButtonControl)version).PerformClick();
                if (!ShowLauncherOffer || downloads != 0) throw new Exception("Review must ask again.");
                acceptLauncher.PerformClick();
                ConfirmLauncher();
                WaitFor(() => !busy);
                if (downloads != 1 || ShowLauncherOffer || !main.Enabled || version.LinkArea.Length == 0)
                    throw new Exception("Expected one confirmed request and a retry after cancellation.");
                channel = current;
                check();
                if (downloads != 1 || version.LinkArea.Length != 0 || ShowLauncherOffer)
                    throw new Exception("A superseded notification remained active.");
                gameOffline = true;
                check();
                if (OfferGameUpdate || !main.Enabled || main.Text != "SPIELEN" || other.Visible)
                    throw new Exception("Stale game metadata must not replace Play while offline.");
                CheckMaintenance(false);
                gameOffline = false;
                check();
                if (!OfferGameUpdate || main.Text != "UPDATE" || other.Visible)
                    throw new Exception("Reconnecting did not restore the main Update action.");
                Console.WriteLine("Signed update offer: no download on check, Later or review, one on approval, safe cancellation.");
            }
            finally { Transport.Sample = null; }
        }

        static void WaitFor(Func<bool> complete)
        {
            var timer = Stopwatch.StartNew();
            while (!complete() && timer.ElapsedMilliseconds < 20000)
            {
                Application.DoEvents();
                Thread.Sleep(10);
            }
            if (!complete()) throw new TimeoutException("Launcher did not finish in time.");
        }

        public void CheckRealMenu(string target, Release update, string where)
        {
            ShowInTaskbar = false;
            if (!Machine.Same(folder, target)) throw new Exception("The download missed a registered game.");
            german = false;
            latest = update;
            Inspect();
            if (OfferLocations || !OfferGameUpdate || !manage.Visible || other.Visible || main.Text != "UPDATE")
                throw new Exception("The registered copy must offer Update with Play in the menu.");
            CheckMaintenance(false);
            var selection = folder;
            SelectLocation(WindowsInstall.UserFolder());
            if (!Machine.Same(folder, selection)) throw new Exception("Changed an active installation path.");
            var original = Release.ReadInstalled(target);
            manage.PerformClick();
            openMenu.Items["verify"].PerformClick();
            WaitFor(() => !busy);
            if (busy || notice != "Files verified" || !HasUpdate || !Release.ReadInstalled(target).Same(original))
                throw new Exception("Local verification applied the optional update.");
            Console.WriteLine("The menu verifies installed files offline without switching versions.");
            string store = WindowsInstall.TestBase;
            var next = File.ReadAllText(Path.Combine(store, "next.txt"));
            CheckUpdateChoice(where, update.Signed, Tests.Ticket(store, next),
                Tests.Ticket(store, LauncherUpdate.Current.ToString(3)), Tests.Ticket(store, "1.0.3"));
            CheckMaintenance(false);
            manage.PerformClick();
            openMenu.Items["play"].PerformClick();
            string marker = Path.Combine(target, "started.txt");
            WaitFor(() => File.Exists(marker) && !Removal.Playing());
            if (!IsDisposed || !Machine.Same(File.ReadAllText(marker), target) || !Release.ReadInstalled(target).Same(original))
                throw new Exception("Play must open the installed version without applying the pending update.");
            Console.WriteLine("Play in the three-dot menu launched the previous game unchanged.");
        }

        public void CheckGamePatch(Release update, ITransport server)
        {
            gameTransport = server;
            latest = update;
            Inspect();
            if (!OfferGameUpdate || main.Text != "UPDATE" || !main.Enabled || other.Visible ||
                !status.Contains(update.version) || !status.Contains(FormatSize(amount)))
                throw new Exception("The main game update action is missing.");
            main.PerformClick();
            WaitFor(() => !busy);
            if (!installed.Same(update) || !canPlay || OfferGameUpdate || other.Visible ||
                main.Text != (german ? "SPIELEN" : "PLAY") || !main.Enabled)
                throw new Exception("A successful update did not restore Play.");
            CheckMaintenance(false);
            Console.WriteLine("The primary button installed only the game update and returned to Play.");
        }

        public void CheckOccupiedFolder(string fixture)
        {
            // The stand-alone launcher must offer another folder when an
            // unrelated developer build is already in its default location.
            ShowInTaskbar = false;
            Show();
            folder = fixture;
            german = false;
            Inspect();
            if (!blocked || canPlay || !other.Visible || !other.Enabled || other.Text != "Choose folder")
                throw new Exception("No safe way to change a preoccupied install location.");
            german = true;
            RefreshState();
            if (other.Text != "Ordner wählen") throw new Exception("Missing German folder action.");
            Console.WriteLine("Occupied installation folder offers another location in both languages.");
            blocked = false;
            installed = latest = Resources.Bundled;
            canPlay = removable = true;
            RefreshState();
            CheckMaintenance(false);
            if (OfferLocations || other.Visible || !manage.Visible)
                throw new Exception("A separate download must manage the existing installation.");
            string original = folder;
            SelectLocation(WindowsInstall.UserFolder());
            if (!Machine.Same(folder, original)) throw new Exception("Installed folder could be changed.");
            folder = self;
            RefreshState();
            CheckMaintenance(false);
            if (OfferLocations || other.Visible || !manage.Visible)
                throw new Exception("Installed launcher lost maintenance menu.");
            if (!Resources.ProjectUrl.Equals("https://github.com/" + Resources.Project) ||
                project.Symbol == null || !project.Visible || project.Right > locale.Left)
                throw new Exception("Missing GitHub shortcut beside the selected language.");
            foreach (bool de in new[] { false, true })
            {
                string gameSettings = Path.Combine(WindowsInstall.Profile, "world-race-options.cfg");
                Directory.CreateDirectory(WindowsInstall.Profile);
                string initialSettings = de ? "language=\"en\"" : "language=\"de\"";
                File.WriteAllText(gameSettings, initialSettings);
                locale.PerformClick();
                using (var reopened = new Window())
                    if (reopened.german != de || reopened.locale.Text != (de ? "DE" : "EN") ||
                        German() != de || File.ReadAllText(gameSettings) != initialSettings)
                        throw new Exception("Launcher language was not kept independently of the game.");
                if (german != de || locale.Text != (de ? "DE" : "EN"))
                    throw new Exception("Language button does not reflect the active language.");
                using (var menu = LocationMenu())
                {
                    if (menu.Items.Count != 4 || !menu.Items[1].Text.Contains(de ? "Programme" : "Program Files") ||
                        menu.Items[1].ToolTipText != Machine.ProgramFolder(false))
                        throw new Exception("Missing Program Files menu item.");
                }
            }
            installed = null;
            canPlay = removable = false;
            pending = true;
            RefreshState();
            if (OfferLocations || !manage.Visible || other.Visible) throw new Exception("Cannot move pending repair.");
            pending = false;
            removable = blocked = true;
            RefreshState();
            if (OfferLocations || !manage.Visible || other.Visible) throw new Exception("Cannot move damaged installation.");
            removable = blocked = false;
            RefreshState();
            if (!OfferLocations || manage.Visible || !other.Visible) throw new Exception("Missing setup after removal.");
            Console.WriteLine("Only uninstalled games offer folder selection. Downloads and installed copies share maintenance.");
            Console.WriteLine("German and English survive reopening without modifying game options.");
        }

        void CheckMaintenance(bool expectsRegistration)
        {
            using (var menu = MaintenanceMenu())
            {
                var play = menu.Items["play"];
                if ((play != null) != OfferGameUpdate || (play != null &&
                    (menu.Items[0] != play || play.Text != (german ? "Spielen" : "Play") ||
                    !play.ToolTipText.Contains(installed.version))))
                    throw new Exception("Play must be first in the menu only while the main action is Update.");
                if (menu.Items["verify"] == null || menu.Items["repair"] == null ||
                    menu.Items["uninstall"] == null || menu.Items["folder"].ToolTipText != folder ||
                    menu.Items["verify"].Text != (german ? "Spieldateien prüfen" : "Verify game files") ||
                    (menu.Items["register"] != null) != expectsRegistration ||
                    menu.Items.OfType<ToolStripItem>().Any(item => item.Text == "Choose folder" || item.Text == "Ordner wählen"))
                    throw new Exception("Unexpected installation actions.");
            }
        }

        void SaveClient(string file)
        {
            Refresh();
            using (var buffer = new Bitmap(Width, Height))
            {
                DrawToBitmap(buffer, new Rectangle(0, 0, Width, Height));
                // WM_PRINT can supply a legacy caption that is not the OS
                // compositor's live frame. Publish the exact client area.
                var topLeft = PointToScreen(Point.Empty);
                using (var client = buffer.Clone(new Rectangle(topLeft.X - Left, topLeft.Y - Top,
                    ClientSize.Width, ClientSize.Height), buffer.PixelFormat))
                    client.Save(file, ImageFormat.Png);
            }
        }

        public void Preview(string file, string state, bool useGerman)
        {
            german = useGerman;
            latest = Resources.Bundled;
            amount = 5269926039;
            if (state == "installed" || state == "update" || state == "offline")
            {
                installed = Resources.Bundled;
                folder = self;
                canPlay = removable = true;
                needsRegistration = state == "update";
            }
            if (state == "update")
            {
                installed = new Release { version = "3.5.0" };
                amount = 82929152;
            }
            offline = state == "offline";
            if (state == "progress")
            {
                operation = new CancellationTokenSource();
                busy = true;
                phase = Phase.Download;
                total = amount;
                done = total / 3;
            }
            if (state == "install") folder = Machine.ProgramFolder(false);
            if (state == "source") { custom = true; canPlay = true; }
            RefreshState();
            ShowInTaskbar = false;
            Show();
            SaveClient(file);
            const int overlappedWindow = 0x00CF0000; // WS_OVERLAPPEDWINDOW
            if ((GetWindowStyle(Handle, -16) & overlappedWindow) != overlappedWindow ||
                FormBorderStyle != FormBorderStyle.Sizable || !ControlBox || !MaximizeBox || !MinimizeBox)
                throw new Exception("Missing Windows title bar.");
            if (main.Shield != (state == "install")) throw new Exception("Incorrect Windows permission hint.");
            bool managed = state == "installed" || state == "update" || state == "offline";
            if (manage.Visible != managed || OfferLocations != (!managed && !custom))
                throw new Exception("Unexpected maintenance controls.");
            if (managed)
            {
                CheckMaintenance(state == "update");
                if (main.Text != (state == "update" ? "UPDATE" : german ? "SPIELEN" : "PLAY") || other.Visible)
                    throw new Exception("Game updates belong on the main button, otherwise show Play.");
                manage.PerformClick();
                Application.DoEvents();
                if (openMenu == null || !openMenu.Visible) throw new Exception("Manage button did not open its menu.");
                if (state != "offline")
                using (var bitmap = new Bitmap(openMenu.Width, openMenu.Height))
                {
                    openMenu.DrawToBitmap(bitmap, new Rectangle(0, 0, bitmap.Width, bitmap.Height));
                    bitmap.Save(Path.Combine(Path.GetDirectoryName(file), german ? "menu-de.png" : "menu.png"), ImageFormat.Png);
                }
                openMenu.Close();
                Application.DoEvents();
                if (openMenu != null) throw new Exception("Menu still open");
            }
            CheckLayout();
            if (state == "installed")
            {
                TestFrame(this);
                foreach (bool de in new[] { true, false })
                {
                    german = de;
                    RefreshState();
                    CheckLayout();
                }
                Size start = Size;
                WindowState = FormWindowState.Minimized;
                Application.DoEvents();
                if (WindowState != FormWindowState.Minimized) throw new Exception("Minimize failed");
                WindowState = FormWindowState.Normal;
                Application.DoEvents();
                WindowState = FormWindowState.Maximized;
                Application.DoEvents();
                if (WindowState != FormWindowState.Maximized) throw new Exception("Maximize failed");
                CheckLayout();
                WindowState = FormWindowState.Normal;
                Application.DoEvents();
                if (Size != start) throw new Exception("Window did not restore its previous size");
                foreach (var test in new[] { MinimumSize, new Size(1440, 600), new Size(950, 1140), start })
                {
                    Size = test;
                    CheckLayout();
                }
            }
            Console.WriteLine("{0} / {1} / {2}", state, status, main.Text);
        }

        void CheckLayout()
        {
            if (!version.Text.StartsWith("Launcher " + LauncherUpdate.Current) ||
                !ClientRectangle.Contains(version.Bounds) || !version.Visible || version.Top < Y(452))
                throw new Exception("Launcher version missing or clipped.");
            var visible = new[] { main, other, locale, refresh, manage, project, later, acceptLauncher }.Where(c => c.Visible).ToArray();
            foreach (var control in visible)
            {
                if (!control.IsHandleCreated || control.InvokeRequired)
                    throw new Exception("Missing UI thread handle for " + control.Text);
                if (!ClientRectangle.Contains(control.Bounds) || control.Width <= 0 ||
                    TextRenderer.MeasureText(control.Text, control.Font).Width +
                        (control.Shield ? (int)control.Font.Size + 4 : 0) > control.Width)
                    throw new Exception("Clipped " + control.Text + " at " + control.Bounds + " within " + ClientRectangle);
                if (version.Bounds.IntersectsWith(control.Bounds) ||
                    visible.Any(otherControl => control != otherControl && control.Bounds.IntersectsWith(otherControl.Bounds)))
                    throw new Exception("Overlapping " + control.Text + " at " + control.Bounds +
                        " with " + String.Join(", ", visible.Cast<Control>().Concat(new[] { version })
                            .Where(c => c != control && control.Bounds.IntersectsWith(c.Bounds))
                            .Select(c => c.Text + " " + c.Bounds)));
            }
            if (locale.Text != (german ? "DE" : "EN") || (manage.Visible && main.Right >= manage.Left))
                throw new Exception("Language or maintenance layout error.");
        }
    }

    internal static class Tests
    {
        // The disposable test installation has its own files and registry keys.
        // Leave a user's real game or another test run out of its process check.
        internal static bool IsTestGame(Process process)
        {
            try
            {
                string prefix = WindowsInstall.TestBase.TrimEnd(Path.DirectorySeparatorChar)
                                + Path.DirectorySeparatorChar;
                return process.MainModule.FileName.StartsWith(prefix, StringComparison.OrdinalIgnoreCase);
            }
            catch (InvalidOperationException) { return false; } // Already exited.
            catch (System.ComponentModel.Win32Exception) { return false; } // Another account.
        }

        sealed class MockDownload : Transport
        {
            public string store;
            public long fetched, resumed;
            public bool interrupt, tamper;
            protected override void Transfer(Package package, string path, long offset, Action<long> received, CancellationToken token)
            {
                resumed += offset;
                var src = Path.Combine(store, package.version, package.name);
                if (!File.Exists(src)) src = Path.Combine(store, "v" + package.version, package.name);
                using (var input = File.OpenRead(src))
                using (var output = new FileStream(path, FileMode.Append))
                {
                    if (output.Length != offset) throw new Exception("Bad resume offset");
                    input.Position = offset;
                    if (interrupt)
                    {
                        output.WriteByte((byte)input.ReadByte());
                        throw new OperationCanceledException();
                    }
                    if (tamper)
                    {
                        input.ReadByte();
                        output.WriteByte((byte)(File.ReadAllBytes(src)[0] ^ 1));
                    }
                    input.CopyTo(output);
                    fetched += output.Length - offset;
                    received(output.Length);
                }
            }
        }

        static int checks;
        static void Expect(bool ok, string description)
        {
            checks++;
            if (!ok) throw new Exception(description);
            Console.WriteLine("OK   " + description);
        }

        static void ExpectFailure(Action action, string description)
        {
            bool refused = false;
            try { action(); } catch { refused = true; }
            Expect(refused, description);
        }

        static Installer Setup(string root, Release next, ITransport server)
        {
            return new Installer(root, Release.ReadInstalled(root), next, server, CancellationToken.None, (p, n, z) => {});
        }

        static bool Matches(string root, Release r)
        {
            return Release.ReadInstalled(root).Same(r) && r.files.All(f =>
                Digests.FileHash(Path.Combine(root, f.name), CancellationToken.None) == f.sha);
        }

        internal static byte[] Ticket(string store, string version)
        {
            return File.ReadAllBytes(Path.Combine(store, "launcher-" + version, "WorldRaceLauncher.update"));
        }

        static string ImagePath(string store, string version)
        {
            return Path.Combine(store, "launcher-" + version, Release.Launcher);
        }

        static void PackageTests(string store, Release first, Release second)
        {
            string root = Path.Combine(store, "protected-test", "World Race");
            string oldNumber = LauncherUpdate.Current.ToString(3);
            var oldProof = Ticket(store, oldNumber);
            var newer = File.ReadAllText(Path.Combine(store, "next.txt"));
            var nextProof = Ticket(store, newer);
            var exe = File.ReadAllBytes(ImagePath(store, newer));
            var record = LauncherUpdate.Verify(nextProof);
            Expect(record.Number > LauncherUpdate.Current &&
                record.Url.EndsWith("/download/launcher-v" + newer + "/" + Release.Launcher),
                "Separate launcher version, tag and fixed URL");
            ExpectFailure(() => LauncherUpdate.Verify(first.Signed), "Reject game metadata on the launcher channel");
            ExpectFailure(() => Release.Verify(nextProof), "Reject launcher metadata on the game channel");
            var bad = nextProof.ToArray();
            bad[0] = bad[0] == 'M' ? (byte)'B' : (byte)'M';
            ExpectFailure(() => LauncherUpdate.Verify(bad), "Reject changed launcher signature");
            ExpectFailure(() => LauncherUpdate.Verify(new byte[LauncherUpdate.Limit+1]), "Limit launcher metadata size");
            var corrupt = exe.ToArray();
            corrupt[1] ^= 32;
            ExpectFailure(() => record.CheckBytes(corrupt), "Reject mismatched launcher bytes");
            ExpectFailure(() => record.CheckBytes(new byte[0]), "Reject truncated download");
            string app = Path.Combine(store, "user copy.exe");
            File.Copy(ImagePath(store, oldNumber), app);
            ExpectFailure(() => record.Install(app, corrupt), "Do not replace an executable with corrupt data");
            Expect(LauncherUpdate.ImageVersion(app) == LauncherUpdate.Current, "Old EXE preserved on a failed check");
            record.Install(app, exe);
            Expect(LauncherUpdate.ImageVersion(app) == record.Number, "Install the signed update in a user folder");
            ExpectFailure(() => record.Install(app, exe), "Do not update to the same launcher version");
            ExpectFailure(() => LauncherUpdate.Verify(oldProof).Install(app, File.ReadAllBytes(ImagePath(store, oldNumber))),
                "Refuse a launcher downgrade");
            LauncherUpdate.Restore(app);
            Expect(LauncherUpdate.ImageVersion(app) == LauncherUpdate.Current, "Restore after a failed restart");
            record.Install(app, exe);
            LauncherUpdate.RetireBackup(app);
            Expect(!File.Exists(app + ".wrprevious"), "Remove backup after restart");
            var common = Machine.ProgramFolder(false);
            Expect(Machine.Same(Machine.Target(Path.GetDirectoryName(common)), common) &&
                Machine.Same(Machine.Target(common), common) &&
                Machine.Same(Machine.Target(Path.Combine(Path.GetPathRoot(common), "Programme")), common),
                "Resolve Program Files and Programme to one World Race directory");
            Machine.ValidateDirectory(Path.GetDirectoryName(common));
            Console.WriteLine("Windows Program Files permissions accepted without writing.");
            Expect(!Machine.Protected(store) && !Machine.Protected(common + " 2") &&
                !Machine.Protected(Path.Combine(common, "Downloads")), "No privileged custom destinations");
            ExpectFailure(() => Machine.Command(store, Maintenance.Game, Guid.NewGuid().ToString("N")),
                "Never elevate an arbitrary install path");
            var start = Machine.Command(common, Maintenance.Game, Guid.NewGuid().ToString("N"));
            Expect(start.Verb == "runas" && start.UseShellExecute &&
                start.Arguments.StartsWith("--machine 64 Game ") && !start.Arguments.Contains(common),
                "Protected setup uses UAC with fixed arguments only");
            Expect(Machine.Run(new[] { "--machine", store, "Game", Guid.NewGuid().ToString("N") }) == 2,
                "Maintenance process rejects a path argument");

            // Same two-process protocol as the Windows helper, confined to a
            // temporary directory. Never use runas or modify Program Files in QA.
            int updates = 0;
            Progress report = (stage, done, all) => { ++updates; };
            ExpectFailure(() => Send(Maintenance.Game, first.Signed, bad, report, null),
                "System installation rejects unsigned launcher metadata");
            Expect(!Directory.Exists(root), "Bad bootstrap does not create an installation");
            using (var cancellation = new CancellationTokenSource())
            {
                bool stopped = false;
                try
                {
                    Send(Maintenance.Game, first.Signed, oldProof, (phase, n, z) =>
                    {
                        if (phase == Phase.Download) cancellation.Cancel();
                    }, null, cancellation.Token);
                }
                catch (OperationCanceledException) { stopped = true; }
                Expect(stopped && !File.Exists(Path.Combine(root, Release.Names[0])),
                    "Cancel the separate worker without installing partial game files");
            }
            Send(Maintenance.Game, first.Signed, oldProof, report, null);
            var real = Path.Combine(root, Release.Launcher);
            Expect(updates > 1 && Matches(root, first) &&
                File.ReadAllBytes(real).SequenceEqual(File.ReadAllBytes(ImagePath(store, oldNumber))),
                "Install through an isolated maintenance process and report progress");
            Expect(Installation.Matches(root, first, CancellationToken.None, report) &&
                !Directory.Exists(Path.Combine(root, Installation.Work)), "Verify healthy protected files read-only");
            Send(Maintenance.Game, second.Signed, null, report, null);
            Expect(Matches(root, second), "Update protected game with separate worker");
            using (var file = File.OpenWrite(Path.Combine(root, Release.Names[1]))) file.WriteByte(221);
            Expect(!Installation.Matches(root, second, CancellationToken.None, report), "Read-only scan finds damage");
            Send(Maintenance.Game, second.Signed, null, report, null);
            Expect(Matches(root, second), "Repair protected installation");
            string work = Path.Combine(root, Installation.Work);
            Directory.CreateDirectory(work);
            string engine = Path.Combine(root, Release.Names[0]);
            File.WriteAllText(Path.Combine(work, Installation.Journal), "1WorldRace.exe\n");
            File.Move(engine, Path.Combine(work, "WorldRace.exe.bak"));
            File.WriteAllText(engine, "interrupted");
            Send(Maintenance.Recover, null, null, report, null);
            Expect(!Installation.Pending(root) && Matches(root, second), "Restore interrupted protected installation");
            ExpectFailure(() => Send(Maintenance.Launcher, nextProof, corrupt, report, null),
                "Installer verifies signed executable again");
            ExpectFailure(() => Send(Maintenance.Launcher, nextProof, exe, report,
                () => { throw new IOException("Simulated restart failure"); }), "Simulate launch failure after swap");
            for (int i = 0; i < 80 && File.Exists(real + ".wrprevious"); i++) Thread.Sleep(50);
            Expect(LauncherUpdate.ImageVersion(real) == LauncherUpdate.Current, "Worker rolls back an unconfirmed restart");
            bool restarted = false;
            Send(Maintenance.Launcher, nextProof, exe, report, () => { restarted = true; });
            Expect(restarted && LauncherUpdate.ImageVersion(real) == record.Number && Matches(root, second),
                "Only the original process starts the new launcher and game files stay intact");
            var commonApp = new WindowsInstall(root);
            Expect(Machine.Same(Window.StartingFolder(store), root),
                "A downloaded launcher detects the existing shared installation");
            using (var key = commonApp.Hive.OpenSubKey(commonApp.Key))
                Expect(commonApp.Owns(key) && (string)key.GetValue("DisplayVersion") == second.version &&
                    commonApp.Common && commonApp.HasShortcuts && commonApp.OwnedLinks().Length == 2 &&
                    Machine.Same(Shortcut.Target(commonApp.Link(false)), commonApp.Game) &&
                    Machine.Same(Shortcut.Target(commonApp.LauncherLink(false)), commonApp.Launcher),
                    "Machine installation has a single Windows app and two correct shortcuts after update and repair");
            ExpectFailure(() => Send(Maintenance.Uninstall, nextProof, null, report, null),
                "Refuse paths or extra payload in machine removal");
            Expect(commonApp.Registered && File.Exists(real), "Refused removal leaves the game registered");
            commonApp.Unregister();
            File.Copy(ImagePath(store, "1.0.2"), commonApp.Launcher, true);
            ExpectFailure(() => commonApp.Register(), "Do not register a launcher that cannot uninstall");
            ExpectFailure(() => Send(Maintenance.Register, null, bad, report, null),
                "Refuse unsigned replacement when registering an older installation");
            Expect(!commonApp.Registered && WindowsInstall.NeedsLauncher(commonApp.Launcher),
                "Keep older installation untouched on failed verification");
            Send(Maintenance.Register, null, oldProof, report, null);
            Expect(LauncherUpdate.ImageVersion(commonApp.Launcher) == LauncherUpdate.Current,
                "Upgrade an early launcher before adding the uninstall command");
            Send(Maintenance.Register, null, null, report, null);
            Expect(commonApp.Registered && commonApp.HasShortcuts, "Register an earlier protected installation without a download");
            File.Delete(commonApp.Link(false));
            File.Delete(commonApp.LauncherLink(false));
            Shortcut.Create(commonApp.Link(false), commonApp.Launcher, root);
            Expect(!commonApp.HasShortcuts && commonApp.OwnedLinks().Length == 1, "Recognize the original shared single shortcut");
            Send(Maintenance.Register, null, null, report, null);
            Expect(commonApp.HasShortcuts && commonApp.OwnedLinks().Length == 2,
                "The protected registration worker converts an existing launcher-only shortcut");
            Send(Maintenance.Uninstall, null, null, report, null);
            Expect(!Directory.Exists(root) && !commonApp.Registered && !File.Exists(commonApp.Link(false)) &&
                !File.Exists(commonApp.LauncherLink(false)), "Remove both Start entries from the shared installation");
        }

        static void WindowsTests(string store, Release first, ITransport server)
        {
            string root = Path.Combine(store, "User (Ä & Ö) 'files'", "World Race");
            string oldNumber = LauncherUpdate.Current.ToString(3);
            var app = new WindowsInstall(root);
            Expect(!WindowsInstall.Supported(store) && !WindowsInstall.Supported(WindowsInstall.Profile),
                "Only a dedicated game folder can be registered");
            ExpectFailure(() => Removal.Game(root), "No removal without an installation or signed receipt");
            Setup(root, first, server).Run();
            File.Copy(ImagePath(store, oldNumber), app.Launcher);
            string personal = Path.Combine(root, "Keep my screenshots.txt");
            File.WriteAllText(personal, "unchanged");
            string profile = WindowsInstall.Profile;
            Directory.CreateDirectory(Path.Combine(profile, "Graphics26", "cache"));
            string option = Path.Combine(profile, "world-race-options.cfg");
            Expect(!Window.German() && !File.Exists(Window.LanguageFile), "First launch needs no settings file");
            File.WriteAllText(option, "language=\"de\"");
            Expect(Window.German(), "German game supplies the launcher default");
            File.WriteAllText(Window.LanguageFile, "unknown");
            Expect(Window.German(), "Malformed launcher choice falls back to the game");
            File.WriteAllText(option, "language=\"en\"");
            Expect(!Window.German(), "English game supplies the launcher default");
            File.WriteAllText(Window.LanguageFile, "de");
            Expect(Window.German(), "A saved preference overrides a later game language change");
            File.WriteAllText(Path.Combine(profile, "world-race-1.0.0.cfg"), "player");
            File.WriteAllText(Path.Combine(profile, "Graphics26", "cache", "data"), "world");
            string neighbor = Path.Combine(Path.GetDirectoryName(profile), "another game.cfg");
            File.WriteAllText(neighbor, "keep");
            string work = Path.Combine(root, Installation.Work);
            Directory.CreateDirectory(work);
            string part = Path.Combine(work, new string('a',64)+".wrpart");
            File.WriteAllText(part, "interrupted download");
            File.WriteAllText(Path.Combine(work, "pending.tmp"), "stale");
            File.WriteAllText(app.Launcher + ".wrprevious", "last copy");
            string stray = Path.Combine(work, "notes.txt");
            File.WriteAllText(stray, "keep");
            app.Register();
            app.Register();
            string partial = Path.Combine(WindowsInstall.UserFolder(), Installation.Work);
            Directory.CreateDirectory(partial);
            Expect(Machine.Same(Window.StartingFolder(store), root),
                "A custom registered folder takes priority over an abandoned default download");
            string otherFolder = Path.Combine(store, "second", "World Race");
            ExpectFailure(() => new Installer(otherFolder, null, first, server, CancellationToken.None,
                (phase, n, total) => { }).Run(), "Worker rejects a second installation outside the UI");
            Expect(!Directory.Exists(otherFolder), "A rejected copy leaves no second folder");
            Directory.CreateDirectory(otherFolder);
            File.WriteAllBytes(Path.Combine(otherFolder, Release.Manifest), first.Signed);
            Expect(Machine.Same(Window.StartingFolder(otherFolder), root),
                "A copied receipt does not override the registered installation");
            File.Move(app.Launcher, app.Launcher + ".missing");
            Expect(Machine.Same(Window.StartingFolder(store), root),
                "A missing installed launcher still offers maintenance of the original copy");
            File.Move(app.Launcher + ".missing", app.Launcher);
            using (var key = app.Hive.OpenSubKey(app.Key))
                Expect(app.Owns(key) && !app.Common && (string)key.GetValue("DisplayName") == "World Race" &&
                    (string)key.GetValue("DisplayVersion") == first.version &&
                    (int)key.GetValue("EstimatedSize") >= first.files.Sum(f => f.size)/1024 &&
                    (string)key.GetValue("UninstallString") == "\"" + app.Launcher + "\" --uninstall" &&
                    (int)key.GetValue("NoRepair") == 1 && (int)key.GetValue("NoModify") == 1,
                    "Windows details use game version and size, quoted installed launcher and interactive uninstall");
            Expect(app.HasShortcuts && app.OwnedLinks().Length == 2 && !File.Exists(app.Link(true)) &&
                !File.Exists(app.LauncherLink(true)) && Path.GetFileName(app.Link(false)) == "World Race.lnk" &&
                Path.GetFileName(app.LauncherLink(false)) == "World Race Launcher.lnk" &&
                Machine.Same(Shortcut.Target(app.Link(false)), Path.Combine(root, "WorldRace.exe")) &&
                Machine.Same(Shortcut.Target(app.LauncherLink(false)), Path.Combine(root, "WorldRaceLauncher.exe")),
                "Direct game and launcher entries target different files, without arguments or duplicates");
            Expect(WindowsInstall.NeedsLauncher(ImagePath(store, "1.0.3")),
                "A launcher that can only remove its old single shortcut requires an update");
            File.Delete(app.Link(false));
            File.Delete(app.LauncherLink(false));
            Shortcut.Create(app.Link(false), app.Launcher, root);
            Expect(!app.HasShortcuts && app.Registered && app.OwnedLinks().Length == 1,
                "Single launcher shortcut is recognized as an incomplete registration");
            using (new FileStream(app.Link(false), FileMode.Open, FileAccess.Read, FileShare.Read))
                ExpectFailure(() => app.Register(), "Locked legacy link prevents switching the Start entries");
            Expect(!app.HasShortcuts && !File.Exists(app.LauncherLink(false)) &&
                Machine.Same(Shortcut.Target(app.Link(false)), app.Launcher), "Switch failure preserves the original and rolls back the new link");
            app.Register();
            Expect(app.HasShortcuts && app.OwnedLinks().Length == 2 && Machine.Same(Shortcut.Target(app.Link(false)), app.Game),
                "Existing World Race link starts the game directly after upgrading the launcher");
            File.Delete(app.LauncherLink(false));
            app.Register();
            Expect(app.HasShortcuts && app.OwnedLinks().Length == 2, "Repair a missing launcher link without duplicating the game");
            using (File.OpenRead(app.LauncherLink(false)))
                ExpectFailure(() => Removal.Game(root), "Locked launcher shortcut prevents partial removal");
            Expect(app.Registered && app.HasShortcuts && Matches(root, first), "Both links and all app files survive a blocked removal");
            using (File.OpenRead(Path.Combine(root, Release.Names[1])))
                ExpectFailure(() => Removal.Game(root), "Locked game files prevent partial uninstall");
            Expect(app.Registered && File.Exists(app.Launcher) && Matches(root, first),
                "Blocked uninstall keeps Windows registration and all game files");
            using (File.OpenRead(option))
                ExpectFailure(() => Removal.Profile(true), "Locked settings stop profile deletion");
            Removal.Profile(false);
            Expect(File.Exists(option) && File.Exists(neighbor), "Preflight never deletes settings");
            File.WriteAllText(Path.Combine(root, Release.Manifest), "broken");
            Expect(Machine.Same(Window.StartingFolder(store), root), "Damaged registration stays in place");
            Removal.Game(root);
            Expect(WindowsInstall.FindExisting() == null, "Removal unlocks folder selection without deleting other files");
            Expect(!app.Registered && !File.Exists(app.Link(false)) && !File.Exists(app.LauncherLink(false)) && !File.Exists(app.Launcher) &&
                !File.Exists(app.Launcher + ".wrprevious") && !File.Exists(part) &&
                Installation.Names.All(n => !File.Exists(Path.Combine(root,n))),
                "Remove registered game, launcher and interrupted download even with a damaged receipt");
            Expect(Window.German(), "Default uninstall keeps launcher language");
            Expect(File.Exists(option) && File.ReadAllText(personal) == "unchanged" && File.Exists(stray),
                "Keep settings by default and do not remove other files inside the install folder");
            Removal.Profile(true);
            Expect(!Window.German() && !File.Exists(Window.LanguageFile), "Optional profile removal resets the launcher language");
            Expect(!Directory.Exists(profile) && File.ReadAllText(neighbor) == "keep",
                "Opt-in clears this player's versions, options and caches only");

            // The test runner launches a second instance from its own disposable
            // installation. This exercises the Windows image lock, not a mock.
            string live = Path.Combine(store, "running-test", "World Race");
            var running = new WindowsInstall(live);
            Setup(live, first, server).Run();
            File.Copy(ImagePath(store, oldNumber), running.Launcher);
            Shortcut.Create(running.Link(false), app.Game, app.Root);
            Shortcut.Create(running.LauncherLink(false), ImagePath(store, "1.0.3"), store);
            running.Register();
            running.Register();
            Expect(running.HasShortcuts && running.OwnedLinks().Length == 2 &&
                Machine.Same(Shortcut.Target(running.Link(true)), running.Game) &&
                Machine.Same(Shortcut.Target(running.LauncherLink(true)), running.Launcher),
                "Use unoccupied alternate names when different applications already own the Start entries");
            File.Copy(Assembly.GetExecutingAssembly().Location, running.Launcher, true);
            using (var worker = Process.Start(new ProcessStartInfo(running.Launcher, "remove-running-fixture")
                { UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = live }))
                Expect(worker.WaitForExit(30000) && worker.ExitCode == 0,
                    "Uninstall from the running copy without UAC or a second visible window");
            for (int i = 0; i < 150 && Directory.Exists(live); ++i) Thread.Sleep(100);
            Expect(!Directory.Exists(live) && !running.Registered && !File.Exists(running.Link(true)) &&
                !File.Exists(running.LauncherLink(true)), "Locked launcher image and both managed shortcuts disappear after exit");
            Expect(Machine.Same(Shortcut.Target(running.Link(false)), app.Game) &&
                Machine.Same(Shortcut.Target(running.LauncherLink(false)), ImagePath(store, "1.0.3")),
                "Removal keeps unrelated shortcuts with matching names");
            File.Delete(running.Link(false));
            File.Delete(running.LauncherLink(false));
            Expect(!Directory.EnumerateFiles(Path.GetDirectoryName(running.Link(false))).Any(),
                "The Start menu has no leftover staging files");
        }

        static void Send(Maintenance action, byte[] proof, byte[] image, Progress progress, Action restart,
            CancellationToken token = default(CancellationToken))
        {
            string id = Guid.NewGuid().ToString("N");
            var command = new ProcessStartInfo(Assembly.GetExecutingAssembly().Location, "worker-test " + id + " " + action)
                { UseShellExecute = false, CreateNoWindow = true };
            Machine.Exchange(command, id, proof, image, token, progress, restart);
        }

        static int Simulate(string id, Maintenance action)
        {
            var store = AppDomain.CurrentDomain.BaseDirectory;
            var root = Path.Combine(store, "protected-test", "World Race");
            return Machine.Worker(id, root, action, new MockDownload { store = store },
                action == Maintenance.Launcher ? Path.Combine(root, Release.Launcher) :
                    ImagePath(store, LauncherUpdate.Current.ToString(3)));
        }

        static void Cycle(string store)
        {
            var root = Path.Combine(store, "offline-test");
            if (Directory.Exists(root)) throw new IOException("Use a new empty QA directory");
            var server = new MockDownload { store = store };
            var first = Release.ReadInstalled(Path.Combine(store, "1.0.0"));
            var second = Release.ReadInstalled(Path.Combine(store, "1.0.1"));
            var legacy = Release.ReadInstalled(Path.Combine(store, "0.9.9"));
            var transition = Path.Combine(store, "previous game");
            Setup(transition, legacy, server).Run();
            var oldPack = Path.Combine(transition, "WorldRace.pck");
            File.WriteAllText(Path.Combine(transition, "player.txt"), "keep");
            using (File.OpenRead(oldPack))
                ExpectFailure(() => Setup(transition, first, server).Run(), "Locked legacy PCK interrupts promotion");
            Expect(Matches(transition, legacy) && !File.Exists(Path.Combine(transition, Release.Names[1])),
                "Restore the complete legacy installation on a failed format change");
            Setup(transition, first, server).Run();
            Expect(Matches(transition, first) && !File.Exists(oldPack) &&
                   File.ReadAllText(Path.Combine(transition, "player.txt")) == "keep",
                "Switch from the old single PCK to four verified packs without leaving stale data");
            var broken = first.Signed.ToArray();
            broken[60] = (byte)(broken[60] == 'M' ? 'B' : 'M');
            ExpectFailure(() => Release.Verify(broken), "Reject a changed manifest signature");
            server.interrupt = true;
            ExpectFailure(() => Setup(root, first, server).Run(), "Interrupt the first download");
            Expect(!File.Exists(Path.Combine(root, "WorldRace.exe")), "No partial game at destination");
            server.interrupt = false;
            Setup(root, first, server).Run();
            Expect(server.resumed == 1 && Matches(root, first), "Resume and verify the full base game");
            server.tamper = true;
            ExpectFailure(() => Setup(root, second, server).Run(), "Reject altered payload");
            Expect(Matches(root, first), "Downloading corrupt bytes cannot modify an installed game");
            server.tamper = false;
            var patch = Setup(root, second, server);
            long expected = second.packages.Where(p => p.version == second.version).Sum(p => p.size);
            Expect(expected == patch.Estimate && expected < first.packages.Sum(p => p.size), "Patch downloads changed blocks only");
            using (var locked = File.Open(Path.Combine(root, "Licenses.txt"), FileMode.Open, FileAccess.Read, FileShare.Read))
                ExpectFailure(() => patch.Run(), "Simulate a locked last file during the file swap");
            Expect(Matches(root, first), "Roll back previous replacements after a failed swap");
            server.fetched = 0;
            Setup(root, second, server).Run();
            Expect(Matches(root, second) && server.fetched == 0, "Retry from the verified cache");
            ExpectFailure(() => Setup(root, first, server).Run(), "Refuse a downgrade");
            string work = Path.Combine(root, Installation.Work);
            Directory.CreateDirectory(work);
            string engine = Path.Combine(root, Release.Names[0]);
            File.WriteAllText(Path.Combine(work, Installation.Journal), "1WorldRace.exe\n");
            File.Move(engine, Path.Combine(work, "WorldRace.exe.bak"));
            File.WriteAllText(engine, "interrupted");
            Installation.Recover(root);
            Expect(Matches(root, second), "Recover on next start after an interrupted transaction");
            using (var corrupt = File.OpenWrite(Path.Combine(root, Release.Names[1]))) corrupt.WriteByte(221);
            Expect(!Matches(root, second), "Detect damage to local data");
            Setup(root, second, server).Run();
            Expect(Matches(root, second), "Repair corrupted data");
            server.fetched = 0;
            Setup(root, second, server).Run();
            Expect(server.fetched == 0, "Verifying a healthy install transfers no data");
            var fresh = Path.Combine(store, "late-join");
            Setup(fresh, second, server).Run();
            Expect(Matches(fresh, second), "A new player installs directly from the patch release");
            var custom = Path.Combine(store, "local");
            Directory.CreateDirectory(custom);
            File.WriteAllText(Path.Combine(custom, "WorldRace.exe"), "my build");
            ExpectFailure(() => Setup(custom, first, server).Run(), "Do not replace an unmanaged local build");
            var sandbox = new[] { "protected-test", "User (Ä & Ö) 'files'", "running-test" }
                .Select(p => new WindowsInstall(Path.Combine(store, p, "World Race"))).ToArray();
            try
            {
                PackageTests(store, first, second);
                WindowsTests(store, first, server);
            }
            finally
            {
                foreach (var app in sandbox) app.Unregister();
            }
            Console.WriteLine("Verified " + checks + " launcher checks, 0 failures");
        }

        static void RegisteredPreview(string where)
        {
            var store = WindowsInstall.TestBase;
            var first = Release.ReadInstalled(Path.Combine(store, "1.0.0"));
            if (first == null) return; // A UI-only pass has no packaged fixtures.
            var update = Release.ReadInstalled(Path.Combine(store, "1.0.1"));
            var app = new WindowsInstall(Path.Combine(store, "preview-test", "World Race"));
            try
            {
                Setup(app.Root, first, new MockDownload { store = store }).Run();
                File.Copy(ImagePath(store, LauncherUpdate.Current.ToString(3)), app.Launcher);
                app.Register();
                RunPreview(probe => probe.CheckRealMenu(app.Root, update, where));
                var server = new MockDownload { store = store };
                RunPreview(probe => probe.CheckGamePatch(update, server));
                Expect(server.fetched > 0 && Matches(app.Root, update), "The primary action applies the signed game patch");
            }
            finally { app.Unregister(); }
        }

        static void RunPreview(Action<Window> test)
        {
            // Async continuations must see the real WinForms message loop.
            using (var probe = new Window { ShowInTaskbar = false })
            {
                Exception failure = null;
                probe.Shown += delegate
                {
                    try { test(probe); }
                    catch (Exception ex) { failure = ex; }
                    finally { if (!probe.IsDisposed) probe.Close(); }
                };
                Application.Run(probe);
                if (failure != null) throw new Exception("Registered launcher preview failed.", failure);
            }
        }

        static void CheckDialogLayout(RemoveDialog form)
        {
            var body = form.Controls.OfType<Panel>().Single();
            var fields = body.Controls.Cast<Control>().Concat(form.Controls.OfType<Button>()).ToArray();
            if (body.AutoScrollPosition != Point.Empty || body.HorizontalScroll.Visible)
                throw new Exception("Dialog starts scrolled or requires horizontal scrolling.");
            foreach (var field in fields)
            {
                bool footer = field.Parent == form;
                if (field.Left < 0 || field.Top < 0 || field.Right > field.Parent.ClientSize.Width ||
                    (footer && (field.Top < body.Bottom || field.Bottom > form.ClientSize.Height)) ||
                    (!footer && field.Bottom > Math.Max(body.ClientSize.Height, body.AutoScrollMinSize.Height)) ||
                    fields.Any(c => c != field && c.Parent == field.Parent && c.Bounds.IntersectsWith(field.Bounds)))
                    throw new Exception("Clipped or overlapping dialog control " + field.Text + " at " + field.Bounds);
                if (field is TextBox)
                {
                    var path = (TextBox)field;
                    int rows = path.GetLineFromCharIndex(path.TextLength - 1) + 1;
                    if (path.ScrollBars == ScrollBars.None && rows * path.Font.Height > path.ClientSize.Height)
                        throw new Exception("Clipped installation folder");
                    continue;
                }
                int width = field.Width - (field is CheckBox ? field.Font.Height + 4 : 0);
                Size label = TextRenderer.MeasureText(field.Text, field.Font, new Size(width, Int32.MaxValue),
                    TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix | TextFormatFlags.TextBoxControl);
                if (label.Height > field.Height || (field is Button && TextRenderer.MeasureText(field.Text, field.Font).Width > field.Width))
                    throw new Exception("Clipped dialog text " + field.Text + " at " + field.Bounds + " needs " + label);
            }
        }

        static void DialogScaleTests(string where, bool de)
        {
            var path = Path.Combine(where, new string('A', 72), "A long folder name", "World Race");
            foreach (float scale in new[] { 1f, 1.25f, 1.5f, 1.75f, 2f })
            foreach (float zoom in new[] { 1f, 1.75f })
            using (var form = new RemoveDialog(path, de))
            {
                form.ShowInTaskbar = false;
                form.Show();
                float actual;
                using (var g = form.CreateGraphics()) actual = g.DpiX / 96f;
                using (var text = new Font(form.Font.FontFamily, form.Font.SizeInPoints * scale * zoom / actual))
                {
                    form.Font = text;
                    form.FitDialog(scale, new Size(1366, 768));
                    var choice = form.Controls.OfType<Panel>().Single().Controls.OfType<CheckBox>().Single();
                    foreach (bool erase in new[] { false, true })
                    {
                        form.ApplyFrame(erase);
                        choice.Checked = erase;
                        form.Refresh();
                        CheckDialogLayout(form);
                        if (scale == 1.5f && zoom == 1.75f && de == erase)
                        using (var image = new Bitmap(form.Width, form.Height))
                        {
                            form.DrawToBitmap(image, new Rectangle(0, 0, image.Width, image.Height));
                            image.Save(Path.Combine(where, de ? "large-de.png" : "large-en.png"), ImageFormat.Png);
                        }
                    }
                    form.Close();
                }
            }
            Console.WriteLine("Dialog layout {0} with 100-200% scale, 100/175% text, both themes and long paths.", de ? "DE" : "EN");
        }

        public static int Run(string[] args)
        {
            try
            {
                if ((args.Length == 2 || args.Length == 3) && args[0] == "preview")
                {
                    var log = new StreamWriter(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "preview.log"));
                    log.AutoFlush = true;
                    Console.SetOut(log);
                    Console.SetError(log);
                    // Exercise the same Close + Dispose sequence as Program.Main.
                    // This test runs only on the private preview desktop.
                    using (var window = new Window())
                    {
                        window.ShowInTaskbar = false;
                        window.Shown += delegate { window.BeginInvoke(new Action(window.Close)); };
                        Application.Run(window);
                        Expect(window.IsDisposed, "Closing the launcher releases the form");
                    }
                    Console.WriteLine("Launcher closed without an exception.");
                    Control.CheckForIllegalCrossThreadCalls = true;
                    foreach (var de in new[] { false, true })
                    using (var confirm = new RemoveDialog(Path.Combine(args[1], "World Race"), de))
                    {
                        confirm.ShowInTaskbar = false;
                        confirm.Show();
                        Window.TestFrame(confirm);
                        confirm.Refresh();
                        var choice = confirm.Controls.OfType<Panel>().Single().Controls.OfType<CheckBox>().Single();
                        Expect(!confirm.RemoveSaves && confirm.AcceptButton == confirm.CancelButton &&
                            confirm.FormBorderStyle == FormBorderStyle.FixedDialog && choice.Text.Contains(de ? "Spielstände" : "saved games"),
                            "Uninstall requires confirmation, keeps saves by default and identifies the affected profile");
                        choice.Checked = de;
                        CheckDialogLayout(confirm);
                        using (var buffer = new Bitmap(confirm.Width, confirm.Height))
                        {
                            confirm.DrawToBitmap(buffer, new Rectangle(0,0,buffer.Width,buffer.Height));
                            buffer.Save(Path.Combine(args[1], de ? "uninstall-de.png" : "uninstall.png"), ImageFormat.Png);
                        }
                        ((Button)confirm.CancelButton).PerformClick();
                        Expect(confirm.DialogResult == DialogResult.Cancel, "Cancel is the safe default");
                        confirm.Close();
                    }
                    RegisteredPreview(args[1]);
                    foreach (var de in new[] { false, true }) DialogScaleTests(args[1], de);
                    if (args.Length == 3)
                        using (var probe = new Window()) probe.CheckOccupiedFolder(args[2]);
                    foreach (var state in new[] { "installed", "update", "offline", "install", "progress", "source" })
                        using (var window = new Window())
                            window.Preview(Path.Combine(args[1], state + ".png"), state,
                                state == "update" || state == "install" || state == "source");
                }
                else if (args.Length == 1 && args[0] == "remove-running-fixture")
                {
                    var app = new WindowsInstall(Path.Combine(WindowsInstall.TestBase, "running-test", "World Race"));
                    if (!app.Registered || !Machine.Same(Application.ExecutablePath, app.Launcher)) return 2;
                    Removal.Game(app.Root);
                }
                else if (args.Length == 3 && args[0] == "worker-test")
                    return Simulate(args[1], (Maintenance)Enum.Parse(typeof(Maintenance), args[2]));
                else if (args.Length == 2 && args[0] == "cycle") Cycle(args[1]);
                else if (args.Length == 2 && args[0] == "live")
                {
                    var remote = Transport.Latest(CancellationToken.None);
                    if (Directory.Exists(args[1])) throw new IOException("Use a clean target");
                    Console.WriteLine("Latest: " + remote.version);
                    var setup = new Installer(args[1], null, remote, new Transport(), CancellationToken.None,
                        (phase, done, total) => { if (done == total || (done % 67108864) < 262144) Console.WriteLine("{0}  {1} / {2}", phase, done, total); });
                    setup.Run();
                    Expect(Matches(args[1], remote), "Downloaded public game equals signed release");
                }
                else if (args.Length == 3 && args[0] == "verify-release")
                {
                    var signed = Release.ReadInstalled(args[1]);
                    if (Directory.Exists(args[2])) throw new IOException("Use a clean target");
                    Setup(args[2], signed, new MockDownload { store = Path.GetDirectoryName(Path.GetFullPath(args[1])) }).Run();
                    Expect(Matches(args[2], signed), "The staged game matches the signed version");
                }
                else if (args.Length == 1 && args[0] == "check-launcher")
                {
                    var current = LauncherUpdate.Latest(CancellationToken.None);
                    if (current.Number != LauncherUpdate.Current)
                        throw new InvalidDataException("Channel does not match this launcher source version.");
                    var content = Transport.Download(current.Url, current.size, 30000, CancellationToken.None);
                    current.CheckBytes(content);
                    string proof = current.Url.Substring(0, current.Url.LastIndexOf('/')+1) + "WorldRaceLauncher.update";
                    var releaseProof = Transport.Download(proof, LauncherUpdate.Limit, 10000, CancellationToken.None);
                    Expect(releaseProof.SequenceEqual(current.Signed), "Signed release matches the public launcher channel");
                    Console.WriteLine("Verified public launcher {0}, SHA-256 {1}", current.version, current.sha);
                }
                else if (args.Length == 1 && args[0] == "check")
                    Console.WriteLine("Current public version: " + Transport.Latest(CancellationToken.None).version);
                else throw new ArgumentException("Expected a test action and its directory.");
                return 0;
            }
            catch (Exception ex) { Console.Error.WriteLine(ex.ToString()); return 1; }
        }
    }
}
#endif
