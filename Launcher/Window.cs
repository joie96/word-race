using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace WorldRace
{
    internal sealed class ActionButton : Button
    {
        public bool Strong, Accent;
        public bool TopBar;
        public bool More;
        public Image Symbol;
        public bool Shield;
        bool hover;
        Font ownFont;

        public void Place(Rectangle bounds, int pixels)
        {
            Bounds = bounds;
            if (ownFont != null && ownFont.Size == pixels) return;
            var old = ownFont;
            Font = ownFont = new Font(Strong ? "Segoe UI Black" : "Segoe UI Semibold", Math.Max(1, pixels),
                Strong ? FontStyle.Italic : FontStyle.Regular, GraphicsUnit.Pixel);
            if (old != null) old.Dispose();
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing && ownFont != null) { ownFont.Dispose(); ownFont = null; }
            base.Dispose(disposing);
        }

        public ActionButton()
        {
            FlatStyle = FlatStyle.Flat;
            FlatAppearance.BorderSize = 0;
            Cursor = Cursors.Hand;
            BackColor = Window.Night;
            ForeColor = Window.Ink;
            TabStop = true;
            UseMnemonic = false;
            DoubleBuffered = true;
            MouseEnter += (s, e) => { hover = true; Invalidate(); };
            MouseLeave += (s, e) => { hover = false; Invalidate(); };
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            int w = Width, h = Height;
            g.Clear(TopBar ? Color.FromArgb(8, 24, 45) : Window.Night);
            Color fg = Enabled ? (hover ? Color.White : Window.Ink) : Window.Dim;
            if (Strong)
            {
                Point[] outline = { new Point(10, 0), new Point(w, 0), new Point(w - 10, h), new Point(0, h) };
                using (var fill = new LinearGradientBrush(ClientRectangle,
                    !Enabled ? Window.Dim : Accent ? (hover ? Color.White : Color.FromArgb(147, 240, 255)) :
                        hover ? Color.FromArgb(255, 242, 154) : Color.FromArgb(255, 221, 80),
                    !Enabled ? Window.Dim : Accent ? Color.FromArgb(41, 195, 234) : Color.FromArgb(255, 175, 20), 90f))
                    g.FillPolygon(fill, outline);
                fg = Window.Night;
            }
            else if (hover && Enabled)
            {
                using (var brush = new SolidBrush(Color.FromArgb(29, 59, 83))) g.FillRectangle(brush, ClientRectangle);
            }
            Rectangle label = ClientRectangle;
            if (Shield)
            {
                int side = Math.Max(14, (int)Font.Size);
                int start = Math.Max(side/2, (w - side - TextRenderer.MeasureText(Text, Font).Width)/2);
                g.DrawIcon(SystemIcons.Shield, new Rectangle(start, (h-side)/2, side, side));
                label.X += side + 4;
                label.Width -= side + 4;
            }
            if (More)
            {
                var outline = hover && Enabled ? Window.Ink : Color.FromArgb(62, 92, 118);
                using (var border = new Pen(outline, Math.Max(1f, w/36f)))
                    g.DrawRectangle(border, 1, 1, w-3, h-3);
                using (var dot = new SolidBrush(fg))
                {
                    float d = Math.Max(3f, w / 10f);
                    for (int i = -1; i <= 1; i++)
                        g.FillEllipse(dot, (w-d)/2f + i*w/5f, (h-d)/2f, d, d);
                }
            }
            else if (Symbol != null)
            {
                int side = (int)Math.Round(Math.Min(w, h) * .63f);
                int height = (int)Math.Round(side * Symbol.Height / (double)Symbol.Width);
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(Symbol, (w-side)/2, (h-height)/2, side, height);
            }
            else
                TextRenderer.DrawText(g, Text, Font, label, fg,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                    TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
            if (Focused && ShowFocusCues)
            {
                using (var pen = new Pen(fg) { DashStyle = DashStyle.Dot })
                    g.DrawRectangle(pen, Strong ? 13 : 2, 3, w - (Strong ? 26 : 5), h - 7);
            }
        }
    }

    internal sealed partial class Window
    {
        internal static readonly Color Night = Color.FromArgb(6, 19, 35);
        internal static readonly Color Ink = Color.FromArgb(224, 237, 247);
        internal static readonly Color Dim = Color.FromArgb(144, 172, 194);
        static readonly Color Aqua = Color.FromArgb(85, 219, 255);
        static readonly Color Yellow = Color.FromArgb(255, 202, 44);
        ActionButton main, other, locale, refresh, manage, project, later, acceptLauncher;
        LinkLabel version;
        Font versionFont;
        string launcherTitle, launcherQuestion;
        readonly Bitmap github = new Bitmap(Resources.Open("GitHub.png"));
        ContextMenuStrip openMenu;
        bool layoutHasMenu;
        int leftPad, topPad;
        readonly Bitmap art = new Bitmap(Resources.Open("AbyssRun.png"));
        float scale;
        string status, caption;
        Color indicator;

        int U(int n) { return (int)Math.Round(n * scale); }
        int X(int n) { return leftPad + U(n); }
        int Y(int n) { return topPad + U(n); }
        Rectangle Area(int x, int y, int w, int h) { return new Rectangle(X(x), Y(y), U(w), U(h)); }

        ActionButton Add(string label, Action click, bool strong = false, bool topBar = false)
        {
            var button = new ActionButton { Text = label, Strong = strong, TopBar = topBar };
            button.Click += (s, e) => click();
            Controls.Add(button);
            return button;
        }

        void BuildWindow()
        {
            Text = "World Race";
            // The complete non-client area, including Snap Layouts and the
            // system menu, is managed by Windows. Draw only the client area.
            FormBorderStyle = FormBorderStyle.Sizable;
            ControlBox = MinimizeBox = MaximizeBox = true;
            AutoScaleMode = AutoScaleMode.None;
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Night;
            DoubleBuffered = ResizeRedraw = true;
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            var screen = Screen.FromPoint(Cursor.Position).WorkingArea;
            using (var g = CreateGraphics())
                scale = Math.Min(Math.Min(2f, g.DpiX / 96f), Math.Min((screen.Width-40)/900f, (screen.Height-96)/494f));
            scale = Math.Max(0.6f, scale);
            MinimumSize = SizeFromClientSize(new Size(U(684), U(376)));
            ClientSize = new Size(U(900), U(494));
            main = Add("", Primary, true);
            manage = Add("", ShowMaintenance);
            manage.More = true;
            manage.AccessibleRole = AccessibleRole.ButtonMenu;
            other = Add("", Secondary);
            refresh = Add("↻", async () => await Check());
            project = Add("", () => OpenLink(Resources.ProjectUrl), false, true);
            project.Symbol = github;
            project.AccessibleRole = AccessibleRole.Link;
            locale = Add("", ChangeLanguage, false, true);
            later = Add("", PostponeLauncher);
            acceptLauncher = Add("", ConfirmLauncher, true);
            acceptLauncher.Accent = true;
            version = new LinkLabel {
                AutoSize = false, TextAlign = ContentAlignment.MiddleLeft, UseMnemonic = false,
                ForeColor = Dim, BackColor = Night, LinkColor = Aqua, ActiveLinkColor = Color.White,
                VisitedLinkColor = Aqua, LinkBehavior = LinkBehavior.HoverUnderline
            };
            version.LinkClicked += (s, e) => ReviewLauncher();
            Controls.Add(version);
            FitWindow();
            KeyPreview = true;
            KeyDown += (s, e) =>
            {
                if (e.KeyCode == Keys.Escape)
                {
                    if (openMenu != null) openMenu.Close();
                    else if (ShowLauncherOffer) PostponeLauncher();
                    else Close();
                    e.SuppressKeyPress = true;
                }
                else if (manage.Visible && manage.Enabled &&
                    (e.KeyCode == Keys.Apps || (e.Alt && e.KeyCode == Keys.Down)))
                {
                    ShowMaintenance();
                    e.SuppressKeyPress = true;
                }
            };
            RefreshState();
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (version != null && !Disposing && WindowState != FormWindowState.Minimized)
                FitWindow();
        }

        void FitWindow()
        {
            scale = Math.Max(0.1f, Math.Min(ClientSize.Width/900f, ClientSize.Height/494f));
            leftPad = (ClientSize.Width-U(900))/2;
            topPad = (ClientSize.Height-U(494))/2;
            SuspendLayout();
            main.Place(Area(618, 365, layoutHasMenu ? 193 : 250, 58), U(23));
            manage.Place(Area(820, 370, 48, 48), U(15));
            other.Place(Area(624, 432, 235, 34), U(14));
            refresh.Place(Area(825, 315, 40, 40), U(22));
            project.Place(Area(790, 14, 36, 34), U(14));
            locale.Place(Area(830, 14, 54, 34), U(14));
            later.Place(Area(542, 247, 112, 42), U(15));
            acceptLauncher.Place(Area(664, 247, 204, 42), U(15));
            version.Bounds = Area(32, 457, 542, 29);
            int px = Math.Max(10, U(13));
            if (versionFont == null || versionFont.Size != px)
            {
                var old = versionFont;
                version.Font = versionFont = new Font("Segoe UI", px, FontStyle.Regular, GraphicsUnit.Pixel);
                if (old != null) old.Dispose();
            }
            ResumeLayout(false);
            Invalidate();
        }

        void Tip(Control c, string value)
        {
            if (c.AccessibleName != value) { tips.SetToolTip(c, value); c.AccessibleName = value; }
        }

        void RefreshLauncherOffer()
        {
            bool show = ShowLauncherOffer;
            later.Visible = acceptLauncher.Visible = show;
            later.Text = L("Later", "Später");
            acceptLauncher.Text = L("Update now", "Aktualisieren");
            acceptLauncher.Shield = show && Machine.Protected(self);
            launcherTitle = show ? "Launcher " + stable.version +
                L(" available", " verfügbar") : "";
            launcherQuestion = show ? L("Download ", "") + FormatSize(stable.size) +
                L(" and restart the launcher now?", " herunterladen und den Launcher neu starten?") : "";
            acceptLauncher.AccessibleName = launcherTitle + ". " + launcherQuestion + " " + acceptLauncher.Text;
            later.AccessibleName = L("Postpone launcher update", "Launcher-Update verschieben");

            string current = "Launcher " + LauncherUpdate.Current;
            string link = HasLauncherOffer && !show ? stable.version + L(" available", " verfügbar") : "";
            string label = link.Length == 0 ? current : current + "    ·    " + link;
            if (version.Text != label)
            {
                version.Text = label;
                version.LinkArea = new LinkArea(label.Length - link.Length, link.Length);
                version.TabStop = link.Length > 0;
                version.AccessibleName = label;
            }
        }

        void RefreshState()
        {
            var shown = custom ? Resources.Bundled : latest ?? installed ?? Resources.Bundled;
            // The language button identifies the active locale. Its tooltip
            // describes what clicking it will do.
            locale.Text = german ? "DE" : "EN";
            Tip(locale, L("English · Switch to German", "Deutsch · Auf Englisch wechseln"));
            Tip(project, L("World Race on GitHub", "World Race auf GitHub"));
            Tip(refresh, L("Check for updates", "Nach Updates suchen"));
            bool gameUpdate = OfferGameUpdate;
            Tip(manage, gameUpdate ? L("Play without updating or manage installation", "Ohne Update spielen oder Installation verwalten") :
                L("Manage installation", "Installation verwalten"));
            refresh.Enabled = !checking && !busy;
            bool showMenu = Managed && !busy && !custom;
            if (showMenu != layoutHasMenu)
            {
                layoutHasMenu = showMenu;
                FitWindow();
            }
            manage.Visible = showMenu;
            manage.Enabled = !checking && !busy;
            main.Enabled = busy ? phase != Phase.Switch && operation != null && !operation.IsCancellationRequested :
                canPlay || !checking;
            bool sourceUpdate = custom && latest != null && latest.IsNewer(Resources.Bundled);
            other.Visible = !busy && (OfferLocations || sourceUpdate);
            other.Enabled = !checking && !busy;
            other.Text = OfferLocations ? L("Choose folder", "Ordner wählen") :
                sourceUpdate ? L("View release", "Release öffnen") : "";
            Tip(other, OfferLocations ? folder : other.Text);
            main.Shield = !busy && !blocked && (!canPlay || gameUpdate) && Machine.Protected(folder) &&
                (pending || installed != null || latest != null);
            main.Text = blocked ? "DETAILS" : gameUpdate ? "UPDATE" : canPlay ? L("PLAY", "SPIELEN") :
                pending || installed != null ? L("REPAIR", "REPARIEREN") :
                latest != null ? L("INSTALL", "INSTALLIEREN") :
                checking ? L("CHECKING", "PRÜFEN") : L("RETRY", "ERNEUT PRÜFEN");
            indicator = Aqua;
            if (busy)
            {
                main.Text = L("CANCEL", "ABBRECHEN");
                status = phase == Phase.Launcher ? L("Updating launcher", "Launcher-Update") :
                    phase == Phase.Permission ? L("Windows approval", "Windows-Freigabe") :
                    phase == Phase.Download ? L("Downloading", "Laden") :
                    phase == Phase.Assemble ? L("Installing", "Installieren") :
                    phase == Phase.Switch ? L("Finishing", "Abschluss") : L("Checking files", "Dateien prüfen");
                if (total > 0) status += "   " + (100L * done / total) + "%";
            }
            else if (pending || (installed != null && !canPlay)) status = L("Recovery needed", "Reparatur nötig");
            else if (error != null)
            {
                status = L("Check failed", "Prüfung fehlgeschlagen");
                indicator = Yellow;
            }
            else if (checking) status = L("Checking for updates", "Suche nach Updates");
            else if (notice != null) status = notice;
            else if (offline) { status = L("Offline", "Offline"); indicator = Dim; }
            else if (custom) status = latest != null && latest.IsNewer(Resources.Bundled) ?
                L("New release  ", "Neue Version  ") + latest.version : L("Local build", "Lokaler Build");
            else if (latest != null && (installed == null || gameUpdate))
            {
                indicator = Yellow;
                status = (gameUpdate ? "v" + latest.version + "  ·  " : "Download  ") + FormatSize(amount);
            }
            else if (installed != null && canPlay) status = L("Up to date", "Aktuell");
            else status = L("Ready", "Bereit");
            RefreshLauncherOffer();
            Tip(main, gameUpdate ? L("Update World Race to " + latest.version,
                "World Race auf " + latest.version + " aktualisieren") : main.Text);
            caption = (german ? "PATCHNOTIZEN" : "PATCH NOTES") + "   /   " + shown.version;
            main.Invalidate();
            AccessibleDescription = version.Text + ". " + (ShowLauncherOffer ? launcherTitle + ". " + launcherQuestion + " " : "") +
                caption + ". " + String.Join(" ", german ? shown.de : shown.en) + " " + status;
            Invalidate();
        }

        void Label(Graphics g, string value, Rectangle area, int px, Color color, bool bold = false, bool italic = false)
        {
            using (var font = new Font(bold ? "Segoe UI Semibold" : "Segoe UI", U(px),
                italic ? FontStyle.Italic : FontStyle.Regular, GraphicsUnit.Pixel))
                TextRenderer.DrawText(g, value, font, area, color,
                    TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis |
                    TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (version == null || WindowState == FormWindowState.Minimized || ClientSize.Width < 30) return;
            Graphics g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            if (leftPad > 0 || topPad > 0)
            {
                // Extend the colour of the banner at unusual aspect ratios. Keep
                // the logo and cars at their original proportions in the centre.
                g.DrawImage(art, new Rectangle(0, 0, ClientSize.Width, Y(300)));
                using (var shade = new SolidBrush(Color.FromArgb(220, Night)))
                    g.FillRectangle(shade, 0, 0, ClientSize.Width, Y(300));
            }
            g.DrawImage(art, Area(0, 0, 900, 300));
            int fadeStart = ShowLauncherOffer ? 184 : 250;
            using (var fade = new LinearGradientBrush(Area(0, fadeStart, 900, 51), Color.FromArgb(0, Night), Night, 90f))
                g.FillRectangle(fade, Area(0, fadeStart, 900, 50));
            var shown = custom ? Resources.Bundled : latest ?? installed ?? Resources.Bundled;
            string[] lines = german ? shown.de : shown.en;
            using (var pen = new Pen(Color.FromArgb(36, 67, 93), Math.Max(1f, scale)))
                g.DrawLine(pen, X(586), Y(322), X(586), Y(463));
            using (var fill = new SolidBrush(Yellow))
            {
                for (int i = 0; i < 3; i++)
                {
                    var x = 33 + i*7;
                    g.FillPolygon(fill, new[] { new Point(X(x), Y(339)), new Point(X(x+5), Y(324)),
                        new Point(X(x+9), Y(324)), new Point(X(x+4), Y(339)) });
                }
            }
            Label(g, caption, Area(68, 315, 500, 33), 17, Color.White, true, true);
            for (int i = 0; i < lines.Length; i++)
            {
                using (var fill = new SolidBrush(Aqua))
                    g.FillEllipse(fill, Area(36, 371+32*i, 5, 5));
                Label(g, lines[i], Area(54, 358+32*i, 514, 30), 15, Ink);
            }
            using (var fill = new SolidBrush(indicator)) g.FillEllipse(fill, Area(631, 332, 8, 8));
            Label(g, status, Area(649, 317, 176, 36), 15, Ink, true);
            if (ShowLauncherOffer)
            {
                // In-window notification. Leave the game controls and patch notes available.
                using (var fill = new SolidBrush(Night)) g.FillRectangle(fill, Area(0, 234, 900, 67));
                using (var stripe = new SolidBrush(Aqua)) g.FillRectangle(stripe, Area(34, 247, 3, 42));
                Label(g, launcherTitle, Area(52, 242, 478, 25), 17, Aqua, true);
                Label(g, launcherQuestion, Area(52, 266, 478, 27), 14, Ink);
            }
            if (busy)
            {
                using (var fill = new SolidBrush(Color.FromArgb(34, 58, 84))) g.FillRectangle(fill, Area(628, 442, 229, 5));
                if (total > 0)
                    using (var fill = new SolidBrush(Aqua)) g.FillRectangle(fill, Area(628, 442, (int)(229L * done / total), 5));
                if (phase == Phase.Download && total > 0)
                    Label(g, FormatSize(done) + "  /  " + FormatSize(total), Area(628, 451, 230, 23), 12, Dim);
            }
        }

        protected override void Dispose(bool disposing)
        {
            // WinForms disposes the modeless form when it closes. Main's using
            // block can then dispose the same instance a second time.
            if (disposing && !IsDisposed)
            {
                life.Cancel();
                if (openMenu != null) openMenu.Dispose();
                if (versionFont != null) versionFont.Dispose();
                github.Dispose();
                art.Dispose();
                tips.Dispose();
                life.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
