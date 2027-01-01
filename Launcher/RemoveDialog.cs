using System;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace WorldRace
{
    internal sealed class RemoveDialog : WindowsFrame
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

        // Scroll the content only on very short screens. Both actions stay
        // visible, and the default Cancel button never scrolls the title away.
        readonly Panel body = new Panel { AutoScroll = true };
        readonly Label title = new Label { UseMnemonic = false };
        readonly Label intro = new Label { UseMnemonic = false };
        readonly TextBox pathLabel = new TextBox { ReadOnly = true, Multiline = true,
            WordWrap = true, BorderStyle = BorderStyle.FixedSingle, TabStop = false };
        Font titleFont;
        static int Unit(float scale, int value) { return (int)Math.Ceiling(value * scale); }

        public RemoveDialog(string path, bool de)
        {
            folder = path;
            german = de;
            Text = L("Uninstall World Race", "World Race deinstallieren");
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = MinimizeBox = false;
            ShowInTaskbar = true;
            StartPosition = FormStartPosition.CenterParent;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            // Do not mix fixed pixel bounds with WinForms' automatic font scaling.
            // Size the actual text at the active DPI, including accessibility fonts.
            AutoScaleMode = AutoScaleMode.None;
            Font = SystemFonts.MessageBoxFont;
            title.Text = Machine.Protected(folder) ?
                L("Remove World Race for everyone?", "World Race für alle deinstallieren?") :
                L("Remove World Race?", "World Race deinstallieren?");
            intro.Text = L("The game and launcher will be removed from this folder.",
                "Das Spiel und der Launcher werden aus diesem Ordner entfernt.");
            pathLabel.Text = path;
            pathLabel.AccessibleName = L("Installation folder", "Installationsordner");
            saves.Text = L("Also delete my settings, saved games and unlocks",
                "Auch meine Einstellungen, Spielstände und Freischaltungen löschen");
            saves.UseMnemonic = note.UseMnemonic = false;
            saves.TabIndex = 1;
            saves.CheckedChanged += delegate { SetNote(); };
            cancel.DialogResult = DialogResult.Cancel;
            cancel.Text = L("Cancel", "Abbrechen");
            cancel.TabIndex = 0;
            remove.Text = L("Uninstall", "Deinstallieren");
            remove.TabIndex = 2;
            remove.Click += async (s, e) => await Uninstall();
            body.Controls.AddRange(new Control[] { title, intro, pathLabel, saves, note });
            Controls.AddRange(new Control[] { body, cancel, remove });
            CancelButton = AcceptButton = cancel;
            ActiveControl = cancel;
            SetNote();
            using (var graphics = CreateGraphics())
                FitDialog(graphics.DpiX / 96f, Screen.FromControl(this).WorkingArea.Size);
        }

        static int TextHeight(string text, Font font, int width)
        {
            return TextRenderer.MeasureText(text, font, new Size(Math.Max(1, width), Int32.MaxValue),
                TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix | TextFormatFlags.TextBoxControl).Height;
        }

        internal void FitDialog(float scale, Size screen)
        {
            SuspendLayout();
            body.SuspendLayout();
            body.AutoScrollPosition = Point.Empty;
            body.AutoScrollMinSize = Size.Empty;
            var old = titleFont;
            title.Font = titleFont = new Font(Font.FontFamily, Font.SizeInPoints * 1.4f, FontStyle.Bold);
            if (old != null) old.Dispose();
            int edge = Unit(scale, 20), gap = Unit(scale, 10), pad = Unit(scale, 4);
            var border = SizeFromClientSize(Size.Empty);
            int available = screen.Width - border.Width - gap * 2 - SystemInformation.VerticalScrollBarWidth;
            int width = Math.Min(Math.Max(Unit(scale, 512), Font.Height * 29), available);
            int line = width - 2 * edge, y = edge;
            title.SetBounds(edge, y, line, TextHeight(title.Text, title.Font, line) + pad);
            y = title.Bottom + gap;
            intro.SetBounds(edge, y, line, TextHeight(intro.Text, Font, line) + pad);
            y = intro.Bottom + pad;
            pathLabel.ScrollBars = ScrollBars.None;
            pathLabel.Width = line;
            int rows = 1 + pathLabel.GetLineFromCharIndex(Math.Max(0, folder.Length - 1));
            if (rows > 4) pathLabel.ScrollBars = ScrollBars.Vertical;
            pathLabel.SetBounds(edge, y, line, Math.Min(rows, 4) * Font.Height + 2 * pad);
            pathLabel.SelectionStart = 0;
            y = pathLabel.Bottom + edge;

            int indent = Math.Max(Unit(scale, 22), Font.Height + pad);
            saves.SetBounds(edge, y, line, Math.Max(Unit(scale, 24),
                TextHeight(saves.Text, Font, line - indent) + 2 * pad));
            y = saves.Bottom + pad;
            int noteHeight = new[] { NoteText(false), NoteText(true), L("Removing World Race…",
                "World Race wird deinstalliert…") }.Max(s => TextHeight(s, Font, line - indent));
            note.SetBounds(edge + indent, y, line - indent, noteHeight + pad);

            int buttonWidth = Math.Max(Unit(scale, 120), Math.Max(
                TextRenderer.MeasureText(cancel.Text, Font).Width,
                TextRenderer.MeasureText(remove.Text, Font).Width) + 2 * gap);
            int buttonHeight = Math.Max(Unit(scale, 34), Font.Height + gap + 2 * pad);
            bool stacked = line < 2 * buttonWidth + gap;
            if (stacked) buttonWidth = line;
            int maxHeight = screen.Height - border.Height - gap * 2;
            int footer = buttonHeight + edge + gap + (stacked ? buttonHeight + gap : 0);
            int content = note.Bottom + gap;
            int visible = Math.Min(content, Math.Max(gap, maxHeight - footer));
            int clientWidth = width + (visible < content ? SystemInformation.VerticalScrollBarWidth : 0);
            ClientSize = new Size(clientWidth, visible + footer);
            body.SetBounds(0, 0, clientWidth, visible);
            body.AutoScrollMinSize = new Size(0, content);
            y = visible + gap;
            int right = clientWidth - edge - buttonWidth;
            cancel.SetBounds(stacked ? edge : right - gap - buttonWidth, y, buttonWidth, buttonHeight);
            remove.SetBounds(right, stacked ? cancel.Bottom + gap : y, buttonWidth, buttonHeight);
            body.ResumeLayout(true);
            body.AutoScrollPosition = Point.Empty;
            ResumeLayout(true);
        }

        string NoteText(bool erase)
        {
            return erase ?
                L("This permanently deletes your World Race profile for all versions on this Windows account.",
                  "Das Spielprofil dieses Windows-Kontos wird für alle Versionen endgültig gelöscht.") :
                L("Your profile will be kept. Other Windows accounts are unaffected.",
                  "Dein Profil bleibt erhalten. Andere Windows-Konten sind nicht betroffen.");
        }

        void SetNote()
        {
            note.ForeColor = SystemInformation.HighContrast ? SystemColors.ControlText :
                saves.Checked ? (DarkFrame ? Color.Salmon : Color.Firebrick) :
                (DarkFrame ? Color.FromArgb(188, 198, 211) : Color.FromArgb(73, 83, 95));
            note.Text = NoteText(saves.Checked);
        }

        protected override void OnFrameThemeChanged()
        {
            BackColor = DarkFrame ? Color.FromArgb(32, 32, 32) : SystemColors.Control;
            ForeColor = DarkFrame ? Color.WhiteSmoke : SystemColors.ControlText;
            pathLabel.BackColor = DarkFrame ? Color.FromArgb(45, 45, 45) : SystemColors.Window;
            pathLabel.ForeColor = DarkFrame ? ForeColor : SystemColors.WindowText;
            foreach (var button in new[] { cancel, remove })
            {
                button.FlatStyle = DarkFrame ? FlatStyle.Flat : FlatStyle.Standard;
                button.BackColor = DarkFrame ? Color.FromArgb(54, 54, 55) : SystemColors.Control;
                button.FlatAppearance.BorderColor = Color.FromArgb(119, 124, 131);
                button.UseVisualStyleBackColor = !DarkFrame;
            }
            if (!working) SetNote();
            else note.ForeColor = ForeColor;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && titleFont != null) { titleFont.Dispose(); titleFont = null; }
            base.Dispose(disposing);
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
            note.ForeColor = ForeColor;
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
