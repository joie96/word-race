using System;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace WorldRace
{
    internal sealed class RemoveDialog : Form
    {
        readonly bool german;
        readonly string folder;
        readonly CheckBox saves = new CheckBox();
        readonly Button cancel = new Button();
        readonly Button remove = new Button();
        readonly Label note = new Label();
        bool working;
        internal bool RemoveSaves { get { return saves.Checked; } }

        string L(string en, string de) { return german ? de : en; }

        public RemoveDialog(string path, bool de)
        {
            folder = path;
            german = de;
            bool shared = Machine.Protected(folder);
            Text = L("Uninstall World Race", "World Race deinstallieren");
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = MinimizeBox = false;
            ShowInTaskbar = true;
            StartPosition = FormStartPosition.CenterParent;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoScaleDimensions = new SizeF(96, 96);
            Font = SystemFonts.MessageBoxFont;
            ClientSize = new Size(522, 254);
            SuspendLayout();
            var title = new Label { Text = shared ?
                L("Remove World Race for everyone?", "World Race für alle deinstallieren?") :
                L("Remove World Race?", "World Race deinstallieren?"),
                Bounds = new Rectangle(19, 17, 484, 32),
                Font = new Font("Segoe UI", 13, FontStyle.Bold) };
            var intro = new Label {
                Text = L("The game and its installed launcher will be removed from",
                    "Das Spiel und der installierte Launcher werden hier entfernt"),
                Bounds = new Rectangle(20, 54, 482, 22) };
            var pathLabel = new TextBox { Text = path, ReadOnly = true, BorderStyle = BorderStyle.None,
                Bounds = new Rectangle(21, 78, 480, 22), TabStop = false,
                AccessibleName = L("Installation folder", "Installationsordner") };
            // The folder name remains visible even on a long custom path.
            pathLabel.SelectionStart = path.Length;
            Shown += delegate { pathLabel.ScrollToCaret(); };
            saves.Text = L("Also delete my settings, saved games and unlocks",
                "Auch meine Einstellungen, Spielstände und Freischaltungen löschen");
            saves.Bounds = new Rectangle(20, 109, 488, 27);
            saves.TabIndex = 1;
            saves.CheckedChanged += delegate { SetNote(); };
            SetNote();
            note.Bounds = new Rectangle(37, 139, 465, 46);
            cancel.DialogResult = DialogResult.Cancel;
            cancel.Text = L("Cancel", "Abbrechen");
            cancel.Bounds = new Rectangle(220, 202, 119, 32);
            cancel.TabIndex = 0;
            remove.Text = L("Uninstall", "Deinstallieren");
            remove.Bounds = new Rectangle(349, 202, 152, 32);
            remove.TabIndex = 2;
            remove.Click += async (s, e) => await Uninstall();
            Controls.AddRange(new Control[] { title, intro, pathLabel, saves, note, cancel, remove });
            CancelButton = AcceptButton = cancel;
            ActiveControl = cancel;
            ResumeLayout(false);
            FormClosing += (s, e) => { if (working) e.Cancel = true; };
        }

        void SetNote()
        {
            note.ForeColor = saves.Checked ? Color.Firebrick : SystemColors.GrayText;
            note.Text = saves.Checked ?
                L("This permanently deletes your World Race profile for all versions on this Windows account.",
                  "Das Spielprofil dieses Windows-Kontos wird für alle Versionen endgültig gelöscht.") :
                L("Your profile will be kept. Other Windows accounts are unaffected.",
                  "Dein Profil bleibt erhalten. Andere Windows-Konten sind nicht betroffen.");
        }

        async Task Uninstall()
        {
            if (working) return;
            if (Removal.Playing())
            {
                MessageBox.Show(this, L("Close World Race before uninstalling.", "Schließe World Race vor der Deinstallation."),
                    Text, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            bool erase = RemoveSaves;
            working = true;
            saves.Enabled = cancel.Enabled = remove.Enabled = false;
            UseWaitCursor = true;
            note.Text = L("Removing World Race…", "World Race wird deinstalliert…");
            note.ForeColor = SystemColors.ControlText;
            bool uninstalled = false;
            try
            {
                if (Machine.Same(Environment.CurrentDirectory, folder))
                    Environment.CurrentDirectory = Environment.SystemDirectory;
                await Task.Run(() =>
                {
                    if (erase) Removal.Profile(false);
                    if (Machine.Protected(folder))
                        Machine.Invoke(folder, Maintenance.Uninstall, null, null, CancellationToken.None,
                            (phase, n, total) => { });
                    else Removal.Game(folder);
                });
                uninstalled = true;
                if (erase) await Task.Run(() => Removal.Profile(true));
            }
            catch (OperationCanceledException) { }
            catch (Exception ex)
            {
                string description = uninstalled ?
                    L("The game was removed. Windows could not remove the entire profile.",
                      "Das Spiel wurde entfernt. Das Profil konnte nicht vollständig gelöscht werden.") :
                    L("Windows could not uninstall World Race.", "Windows konnte World Race nicht deinstallieren.");
                MessageBox.Show(this, description + "\n\n" + ex.Message, Text, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
            finally
            {
                working = false;
                UseWaitCursor = false;
                if (uninstalled) DialogResult = DialogResult.OK;
                else { saves.Enabled = cancel.Enabled = remove.Enabled = true; SetNote(); }
            }
        }
    }

    internal sealed partial class Window
    {
        bool removable, needsRegistration;

        internal static bool German()
        {
            string settings = Path.Combine(WindowsInstall.Profile, "world-race-options.cfg");
            try
            {
                return File.Exists(settings) && !File.ReadLines(settings).Any(l => l.Trim() == "language=\"en\"");
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
        }

        // Control Panel and Settings launch this path directly, without the
        // main window, network access, or an automatic update before removal.
        internal static int FromWindows()
        {
            string root = Application.StartupPath;
            if (!WindowsInstall.Supported(root) || !Machine.Same(Application.ExecutablePath, Path.Combine(root, Release.Launcher))
                || !new WindowsInstall(root).Registered) return 2;
            using (var dialog = new RemoveDialog(root, German()))
            {
                dialog.StartPosition = FormStartPosition.CenterScreen;
                return dialog.ShowDialog() == DialogResult.OK ? 0 : 1;
            }
        }

        void InspectWindows()
        {
            removable = needsRegistration = false;
            if (!WindowsInstall.Supported(folder)) return;
            try
            {
                var app = new WindowsInstall(folder);
                removable = app.Registered;
                if (!canPlay || installed == null) return;
                if (removable && !WindowsInstall.NeedsLauncher(app.Launcher) && app.HasShortcuts) return;
                app.CheckGame();
                removable = needsRegistration = true;
                // Upgrade an old per-user installation in place. Never show a
                // Windows elevation prompt just for opening an older game.
                if (!app.Common && Machine.Same(launcherPath, app.Launcher))
                {
                    app.Register();
                    needsRegistration = false;
                }
            }
            catch (Exception)
            {
                notice = L("Windows setup incomplete", "Windows-Einrichtung unvollständig");
            }
        }

        async void RegisterWindows()
        {
            if (checking || busy || !needsRegistration) return;
            BeginWork(Phase.Switch);
            try
            {
                var report = Reporter();
                await Task.Run(() =>
                {
                    if (Machine.Protected(folder))
                    {
                        bool copy = WindowsInstall.NeedsLauncher(Path.Combine(folder, Release.Launcher));
                        Machine.Invoke(folder, Maintenance.Register, null, copy ? BootstrapProof(CancellationToken.None) : null,
                            CancellationToken.None, report);
                    }
                    else RegisterUser(CancellationToken.None);
                });
                InspectWindows();
            }
            catch (OperationCanceledException) { }
            catch (Exception ex) { Alert(ex.Message); }
            finally { EndWork(); }
        }

        void Uninstall()
        {
            if (busy || checking || !removable) return;
            using (var dialog = new RemoveDialog(folder, german))
            {
                dialog.ShowInTaskbar = false;
                if (dialog.ShowDialog(this) == DialogResult.OK) Close();
            }
        }
    }
}
