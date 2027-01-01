using Microsoft.Win32;
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace WorldRace
{
    // Windows owns the caption, window menu, system buttons and Snap Layouts.
    // Opt into its app theme for both the launcher and the uninstall dialog.
    internal class WindowsFrame : Form
    {
        const int WmSettingChange = 0x001A, WmThemeChanged = 0x031A;
        const int WmSysColorChange = 0x0015, WmCompositionChanged = 0x031E;
        const int UseImmersiveDarkMode = 20;
        internal bool DarkFrame { get; private set; }

        [DllImport("dwmapi.dll")]
        static extern int DwmSetWindowAttribute(IntPtr hwnd, int attribute, ref int enabled, int size);

        [DllImport("user32.dll")]
        static extern bool RedrawWindow(IntPtr hwnd, IntPtr rect, IntPtr region, uint flags);

        internal static bool DarkApps()
        {
            if (SystemInformation.HighContrast) return false;
            try
            {
                using (var key = Registry.CurrentUser.OpenSubKey(
                    @"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"))
                    return key != null && Object.Equals(key.GetValue("AppsUseLightTheme", 1), 0);
            }
            catch (UnauthorizedAccessException) { return false; }
            catch (System.IO.IOException) { return false; }
            catch (System.Security.SecurityException) { return false; }
        }

        internal void ApplyFrame(bool dark)
        {
            DarkFrame = dark;
            int value = dark ? 1 : 0;
            // Windows 10 before 20H1 uses the previous attribute number.
            if (DwmSetWindowAttribute(Handle, UseImmersiveDarkMode, ref value, sizeof(int)) != 0 &&
                Environment.OSVersion.Version.Major == 10 && Environment.OSVersion.Version.Build < 19041)
                DwmSetWindowAttribute(Handle, 19, ref value, sizeof(int));
            OnFrameThemeChanged();
            if (Visible) RedrawWindow(Handle, IntPtr.Zero, IntPtr.Zero, 0x0401); // FRAME | INVALIDATE
        }

        protected virtual void OnFrameThemeChanged() { }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            ApplyFrame(DarkApps());
        }

        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if ((m.Msg == WmSettingChange || m.Msg == WmThemeChanged ||
                m.Msg == WmSysColorChange || m.Msg == WmCompositionChanged) &&
                IsHandleCreated && !Disposing && !IsDisposed)
                ApplyFrame(DarkApps());
        }
    }
}
