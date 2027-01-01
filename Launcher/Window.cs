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
        public bool Strong;
        public bool TopBar;
        public bool Muted;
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
            Color fg = Enabled ? (hover ? Color.White : Muted ? Window.Dim : Window.Ink) : Window.Dim;
            if (Strong)
            {
                Point[] outline = { new Point(10, 0), new Point(w, 0), new Point(w - 10, h), new Point(0, h) };
                using (var fill = new LinearGradientBrush(ClientRectangle,
                    Enabled ? (hover ? Color.FromArgb(255, 242, 154) : Color.FromArgb(255, 221, 80)) : Window.Dim,
                    Enabled ? Color.FromArgb(255, 175, 20) : Window.Dim, 90f))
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
            if (Muted)
            {
                // A quiet maintenance action, aligned with the patch notes.
                float u = Font.Size / 13f;
                var state = g.Save();
                g.TranslateTransform(10*u, (h - 14*u) / 2);
                g.ScaleTransform(u, u);
                using (var pen = new Pen(fg, 1.25f) { LineJoin = LineJoin.Round })
                {
                    g.DrawLines(pen, new[] { new Point(2, 4), new Point(3, 13), new Point(11, 13), new Point(12, 4) });
                    g.DrawLine(pen, 0, 3, 14, 3);
                    g.DrawLine(pen, 5, 1, 9, 1);
                    g.DrawLine(pen, 5.5f, 5.5f, 5.5f, 11);
                    g.DrawLine(pen, 8.5f, 5.5f, 8.5f, 11);
                }
                g.Restore(state);
                int inset = (int)Math.Round(31*u);
                label.X += inset;
                label.Width -= inset;
            }
            TextRenderer.DrawText(g, Text, Font, label, fg,
                (Muted ? TextFormatFlags.Left | TextFormatFlags.NoPadding : TextFormatFlags.HorizontalCenter) |
                TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.NoPrefix);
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
        ActionButton main, other, locale, refresh, remove, register;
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
            other = Add("", Secondary);
            refresh = Add("↻", async () => await Check());
            remove = Add("", Uninstall);
            remove.Muted = true;
            register = Add("", RegisterWindows);
            locale = Add("", () => { german = !german; RefreshState(); }, false, true);
            FitWindow();
            KeyPreview = true;
            KeyDown += (s, e) => { if (e.KeyCode == Keys.Escape) Close(); };
            RefreshState();
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (locale != null && !Disposing && WindowState != FormWindowState.Minimized)
                FitWindow();
        }

        void FitWindow()
        {
            scale = Math.Max(0.1f, Math.Min(ClientSize.Width/900f, ClientSize.Height/494f));
            leftPad = (ClientSize.Width-U(900))/2;
            topPad = (ClientSize.Height-U(494))/2;
            SuspendLayout();
            main.Place(Area(618, 365, 250, 58), U(23));
            other.Place(Area(624, 432, 235, 34), U(14));
            refresh.Place(Area(825, 315, 40, 40), U(22));
            locale.Place(Area(831, 14, 53, 32), U(14));
            remove.Place(Area(24, 455, 139, 31), U(13));
            register.Place(Area(165, 455, 229, 31), U(13));
            ResumeLayout(false);
            Invalidate();
        }

        void Tip(Control c, string value)
        {
            if (c.AccessibleName != value) { tips.SetToolTip(c, value); c.AccessibleName = value; }
        }

        void RefreshState()
        {
            var shown = custom ? Resources.Bundled : latest ?? installed ?? Resources.Bundled;
            locale.Text = german ? "EN" : "DE";
            Tip(locale, german ? "English" : "Deutsch");
            Tip(refresh, L("Check for updates", "Nach Updates suchen"));
            refresh.Enabled = !checking && !busy;
            remove.Visible = removable && !busy;
            register.Visible = needsRegistration && !busy;
            register.Enabled = remove.Enabled = !checking && !busy;
            remove.Text = L("Uninstall…", "Deinstallieren…");
            register.Text = L("Add to Windows", "In Windows einrichten");
            register.Shield = Machine.Protected(folder);
            Tip(remove, L("Uninstall World Race", "World Race deinstallieren"));
            Tip(register, L("Add the game and launcher to Start and register World Race", "Spiel und Launcher im Startmenü eintragen und World Race registrieren"));
            main.Enabled = busy ? phase != Phase.Switch && operation != null && !operation.IsCancellationRequested :
                canPlay || !checking;
            other.Visible = !busy;
            other.Enabled = !checking || (canPlay && !OfferLocations);
            other.Text = OfferLocations ? L("Choose folder", "Ordner wählen") :
                HasUpdate && canPlay ? L("Play without updating", "Ohne Update spielen") :
                custom || latest == null ? L("Check for updates", "Nach Updates suchen") :
                L("Verify game files", "Spieldateien prüfen");
            if (custom || (latest == null && canPlay && !OfferLocations)) other.Visible = false;
            Tip(other, OfferLocations ? folder : other.Text);
            string start = L("PLAY", "SPIELEN");
            main.Shield = !busy && !blocked && Machine.Protected(folder) &&
                (pending || (latest != null && (!canPlay || HasUpdate)));
            main.Text = blocked ? "DETAILS" : pending ? L("RESTORE", "REPARIEREN") :
                (canPlay && (!HasUpdate || custom)) ? start : latest == null ?
                (checking ? L("CHECKING", "PRÜFEN") : L("RETRY", "ERNEUT PRÜFEN")) :
                installed == null ? L("INSTALL", "INSTALLIEREN") : HasUpdate ? "UPDATE" : L("REPAIR", "REPARIEREN");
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
            else if (pending) status = L("Recovery needed", "Reparatur nötig");
            else if (error != null)
            {
                status = L("Check failed", "Prüfung fehlgeschlagen");
                indicator = Yellow;
            }
            else if (checking) status = L("Checking for updates", "Suche nach Updates");
            else if (offline) { status = L("Offline", "Offline"); indicator = Dim; }
            else if (custom) status = latest != null && latest.IsNewer(Resources.Bundled) ?
                L("New release  ", "Neue Version  ") + latest.version : L("Local build", "Lokaler Build");
            else if (latest != null && (installed == null || HasUpdate))
            {
                indicator = Yellow;
                status = (installed == null ? "Download  " : "Update  ") + FormatSize(amount);
            }
            else if (installed != null && canPlay) status = L("Up to date", "Aktuell");
            else status = L("Ready", "Bereit");
            if (custom && latest != null && latest.IsNewer(Resources.Bundled) && !busy)
            {
                other.Visible = true;
                other.Text = L("View release", "Release öffnen");
                Tip(other, other.Text);
            }
            caption = (german ? "PATCHNOTIZEN" : "PATCH NOTES") + "   /   " + shown.version;
            main.AccessibleName = main.Text;
            main.Invalidate();
            AccessibleDescription = caption + ". " + String.Join(" ", german ? shown.de : shown.en) + " " + status;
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
            if (locale == null || WindowState == FormWindowState.Minimized || ClientSize.Width < 30) return;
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
            using (var fade = new LinearGradientBrush(Area(0, 250, 900, 51), Color.FromArgb(0, Night), Night, 90f))
                g.FillRectangle(fade, Area(0, 250, 900, 50));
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
            string hint = notice ?? (!busy && OfferLocations && !pending ? folder : null);
            int offset = remove.Visible ? 169 : 34;
            if (hint != null && !register.Visible) Label(g, hint, Area(offset, 461, 573-offset, 22), 12, Dim);
            using (var fill = new SolidBrush(indicator)) g.FillEllipse(fill, Area(631, 332, 8, 8));
            Label(g, status, Area(649, 317, 176, 36), 15, Ink, true);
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
                art.Dispose();
                tips.Dispose();
                life.Dispose();
            }
            base.Dispose(disposing);
        }
    }
}
