// LARP Full: the Windows app that shows the LARP Full desktop (Hyprland in a VMware VM).
//
// One window, nothing of VMware on screen. The app starts (or resumes) the VM through vmrun;
// VMware Workstation opens it in a window that is caught the moment it appears (WinEvent hook) and
// never shown. Only its VM view - the host of vmware-vmx's own, GPU-accelerated display window - is
// moved into this window. The guest side (legacy/vm, larp-autofit and larp-clipboard) talks
// back through VMware Tools guest variables:
//   larp.size      this window -> guest: view size in pixels, applied by larp-autofit
//   larp.ready     guest -> this window: the desktop is up (lift the start screen)
//   larp.clip      guest -> this window: Wayland clipboard (read when this window loses focus)
//   larp.hostclip  this window -> guest: Windows clipboard (sent when it gets focus back)
// Closing the window hides it at once and suspends the VM in the background.
//
// Built by build-window.ps1 with the C# compiler of the .NET Framework (C# 5): no SDK needed.
// Decision record: docs/decisions/0009-larp-full-vm.md.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Net.Sockets;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Larp
{
    // LARP's words in French or English: the language chosen in LARP Setup (%LOCALAPPDATA%\LARP\language,
    // "fr" or "en"), else Windows' display language or formats (as LARP Setup does)
    static class Words
    {
        public static readonly bool Fr = Pick();
        static bool Pick()
        {
            try
            {
                string f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"LARP\language");
                if (File.Exists(f)) return File.ReadAllText(f).Trim().StartsWith("fr");
            }
            catch { }
            return System.Globalization.CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "fr"
                || System.Globalization.CultureInfo.CurrentCulture.TwoLetterISOLanguageName == "fr";
        }
        public static string S(string en, string fr) { return Fr ? fr : en; }
    }

    // The taskbar's own list of buttons: a Workstation window that shows for a moment loses its button.
    [ComImport, Guid("56FDF342-FD6D-11d0-958A-006097C9A090"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ITaskbarList { void HrInit(); void AddTab(IntPtr h); void DeleteTab(IntPtr h); void ActivateTab(IntPtr h); void SetActiveAlt(IntPtr h); }
    [ComImport, Guid("56FDF344-FD6D-11d0-958A-006097C9A090")] class TaskbarList { }

    static class N
    {
        public delegate bool EnumProc(IntPtr h, IntPtr l);
        public delegate void WinEventProc(IntPtr hook, uint ev, IntPtr hwnd, int idObject, int idChild, uint thread, uint time);

        [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
        [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
        [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc f, IntPtr l);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
        [DllImport("user32.dll")] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
        [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
        [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
        [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
        [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
        [DllImport("user32.dll")] public static extern bool AllowSetForegroundWindow(uint pid);
        [DllImport("user32.dll")] public static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
        [DllImport("user32.dll")] public static extern bool SetWindowDisplayAffinity(IntPtr h, uint affinity);
        public const int GWL_EXSTYLE = -20;
        public const long WS_EX_LAYERED = 0x00080000L;

        // Fully transparent (and so invisible wherever Windows puts it).
        public static void MakeInvisible(IntPtr h)
        {
            long ex = GetWindowLongPtr(h, GWL_EXSTYLE).ToInt64();
            if ((ex & WS_EX_LAYERED) == 0) SetWindowLongPtr(h, GWL_EXSTYLE, new IntPtr(ex | WS_EX_LAYERED));
            SetLayeredWindowAttributes(h, 0, 0, 0x2 /* LWA_ALPHA */);
        }
        [DllImport("user32.dll")] public static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc proc, uint pid, uint tid, uint flags);
        [DllImport("user32.dll")] public static extern bool UnhookWinEvent(IntPtr hook);
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
        [DllImport("dwmapi.dll")] public static extern int DwmFlush();
        [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);
        public static float ScaleOf(IntPtr h)
        {
            try { uint d = GetDpiForWindow(h); return d == 0 ? 1f : d / 96f; } catch { return 1f; }
        }

        public struct RECT { public int Left, Top, Right, Bottom; }
        [StructLayout(LayoutKind.Sequential)]
        public struct WINDOWPOS { public IntPtr hwnd, after; public int x, y, cx, cy; public uint flags; }

        public const int GWL_STYLE = -16;
        public const long WS_CHILD = 0x40000000L, WS_POPUP = 0x80000000L, WS_VISIBLE = 0x10000000L;
        public const long WS_CAPTION = 0x00C00000L, WS_THICKFRAME = 0x00040000L, WS_SYSMENU = 0x00080000L;
        public const long WS_MINMAX = 0x00030000L, WS_MAXIMIZE = 0x01000000L, WS_MINIMIZE = 0x20000000L;
        public const uint SWP_NOSIZE = 0x1, SWP_NOMOVE = 0x2, SWP_NOZORDER = 0x4, SWP_NOACTIVATE = 0x10;
        public const uint SWP_FRAMECHANGED = 0x20, SWP_SHOWWINDOW = 0x40;
        public const uint WM_CLOSE = 0x10;

        public static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
        public static string Txt(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
        public static long Style(IntPtr h) { return GetWindowLongPtr(h, GWL_STYLE).ToInt64(); }
        public static bool HasVisibleStyle(IntPtr h) { return (Style(h) & WS_VISIBLE) != 0; }
        public static void Dwm(IntPtr h, int attr, int value) { try { DwmSetWindowAttribute(h, attr, ref value, 4); } catch { } }

        public static List<IntPtr> Frames()
        {
            var l = new List<IntPtr>();
            EnumWindows(delegate(IntPtr h, IntPtr x) { if (Cls(h) == "VMUIFrame") l.Add(h); return true; }, IntPtr.Zero);
            return l;
        }

        // True when the Workstation window holds a running VM display (vmware-vmx's window inside a
        // guest window). Style bits, not IsWindowVisible: the frame itself is kept hidden.
        public static bool ShowsGuest(IntPtr frame)
        {
            bool found = false;
            EnumChildWindows(frame, delegate(IntPtr h, IntPtr l)
            {
                if (Cls(h) == "MKSEmbedded" && HasVisibleStyle(h))
                {
                    IntPtr p = GetAncestor(h, 1);
                    if (Cls(p) == "VMware.GuestWindow" && HasVisibleStyle(p)) { found = true; return false; }
                }
                return true;
            }, IntPtr.Zero);
            return found;
        }

        // The VM view: the ActiveX host (AtlAxWin*) around the guest window that shows the VM.
        public static IntPtr FindView(IntPtr frame)
        {
            IntPtr guest = IntPtr.Zero;
            EnumChildWindows(frame, delegate(IntPtr h, IntPtr l)
            {
                if (Cls(h) != "VMware.GuestWindow") return true;
                guest = h;
                return !HasVisibleStyle(h);
            }, IntPtr.Zero);
            for (IntPtr h = guest; h != IntPtr.Zero && h != frame; h = GetAncestor(h, 1))
                if (Cls(h).StartsWith("AtlAxWin")) return h;
            return IntPtr.Zero;
        }
    }

    static class Log
    {
        static readonly object gate = new object();
        public static string Path;
        public static void Write(string msg)
        {
            try
            {
                lock (gate) File.AppendAllText(Path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff ") + msg + Environment.NewLine);
            }
            catch { }
        }
    }

    // vmrun without a console window. Run() waits; Start() returns the running process.
    class Vmrun
    {
        public readonly string Exe;
        public readonly string Vmx;
        public Vmrun(string exe, string vmx) { Exe = exe; Vmx = vmx; }

        public Process Start(string args)
        {
            var psi = new ProcessStartInfo(Exe, "-T ws " + args);
            psi.UseShellExecute = false; psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true; psi.RedirectStandardError = true;
            try { return Process.Start(psi); }
            catch (Exception e) { Log.Write("vmrun failed to start: " + e.Message); return null; }
        }

        public string Run(string args, int timeoutMs)
        {
            using (var p = Start(args))
            {
                if (p == null) return "";
                string output = p.StandardOutput.ReadToEnd();
                if (!p.WaitForExit(timeoutMs)) { try { p.Kill(); } catch { } }
                return output.Trim();
            }
        }

        public string Q(string s) { return "\"" + s + "\""; }

        // Finished (or never started / already released): safe on any Process reference.
        public static bool Done(Process p)
        {
            if (p == null) return true;
            try { return p.HasExited; } catch { return true; }
        }
        public static string Output(Process p)
        {
            try { return p.StandardOutput.ReadToEnd().Trim(); } catch { return ""; }
            finally { try { p.Dispose(); } catch { } }
        }
        public Process Write(string name, string value) { return Start("writeVariable " + Q(Vmx) + " guestVar " + name + " " + value); }
        public Process Read(string name) { return Start("readVariable " + Q(Vmx) + " guestVar " + name); }

        // vmware.exe (the Workstation UI) next to vmrun.exe.
        public string Workstation { get { return System.IO.Path.Combine(System.IO.Path.GetDirectoryName(Exe), "vmware.exe"); } }

        // Workstation UIs left without a window (a LARP Full that was killed took the window with
        // it): they keep the VM "open" and stop a new window from appearing. Closing such a UI does
        // not stop the VM, which runs in vmware-vmx.
        public static void EndOrphans()
        {
            var withFrame = new HashSet<uint>();
            foreach (IntPtr f in N.Frames())
            {
                uint pid; N.GetWindowThreadProcessId(f, out pid);
                withFrame.Add(pid);
            }
            foreach (Process p in Process.GetProcessesByName("vmware"))
            {
                try
                {
                    if (!withFrame.Contains((uint)p.Id)) { Log.Write("ending Workstation UI without a window, pid " + p.Id); p.Kill(); p.WaitForExit(5000); }
                }
                catch (Exception e) { Log.Write("could not end pid " + p.Id + ": " + e.Message); }
                finally { p.Dispose(); }
            }
        }

        public static string Find()
        {
            foreach (string key in new[] { @"SOFTWARE\WOW6432Node\VMware, Inc.\VMware Workstation", @"SOFTWARE\VMware, Inc.\VMware Workstation" })
            {
                try
                {
                    using (var k = Registry.LocalMachine.OpenSubKey(key))
                    {
                        string dir = k == null ? null : k.GetValue("InstallPath") as string;
                        if (dir != null && File.Exists(System.IO.Path.Combine(dir, "vmrun.exe"))) return System.IO.Path.Combine(dir, "vmrun.exe");
                    }
                }
                catch { }
            }
            foreach (string pf in new[] { Environment.GetEnvironmentVariable("ProgramFiles"), Environment.GetEnvironmentVariable("ProgramFiles(x86)") })
            {
                if (pf == null) continue;
                string p = System.IO.Path.Combine(pf, @"VMware\VMware Workstation\vmrun.exe");
                if (File.Exists(p)) return p;
            }
            return null;
        }
    }

    // The two buttons of the error: rounded, over the picture; the first one is gold.
    class SoftButton : Button
    {
        public bool Primary;
        bool over;
        public SoftButton()
        {
            SetStyle(ControlStyles.SupportsTransparentBackColor | ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer, true);
            BackColor = Color.Transparent;
            FlatStyle = FlatStyle.Flat; FlatAppearance.BorderSize = 0;
            MouseEnter += delegate { over = true; Invalidate(); };
            MouseLeave += delegate { over = false; Invalidate(); };
        }
        protected override void OnPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            InvokePaintBackground(this, e);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            float d = Height * 0.5f;
            var r = new RectangleF(0.75f, 0.75f, Width - 2f, Height - 2f);
            using (var p = new GraphicsPath())
            {
                p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
                p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
                p.CloseFigure();
                Color fill = Primary ? (over ? Color.FromArgb(0xf2, 0xdc, 0xa0) : Color.FromArgb(0xd7, 0xb4, 0x6a))
                                     : Color.FromArgb(over ? 235 : 200, 0x12, 0x1d, 0x47);
                using (var b = new SolidBrush(fill)) g.FillPath(b, p);
                if (!Primary || Focused)
                    using (var pen = new Pen(Focused ? Color.FromArgb(0xee, 0xf3, 0xf8) : Color.FromArgb(90, 0xd9, 0xde, 0xe9), 1.5f)) g.DrawPath(pen, p);
            }
            using (var fmt = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
            using (var b = new SolidBrush(Primary ? Color.FromArgb(0x0a, 0x10, 0x29) : Color.FromArgb(0xee, 0xf3, 0xf8)))
                g.DrawString(Text, Font, b, new RectangleF(0, 0, Width, Height), fmt);
        }
    }

    // The start screen: the Jade & Tide wallpaper as the desktop shows it a moment later, under a veil
    // that is darker behind the text; the logo, the name, the current step and an animated bar.
    // In error mode it shows the problem and two buttons instead of the bar.
    class StartScreen : Control
    {
        Image wallpaper, logo;
        Bitmap background;            // the wallpaper and its veil, for the current size
        public string Status = "Starting";
        public string Title = "LARP Full";   // the name drawn under the logo
        public string Error;          // null: normal mode
        readonly Stopwatch clock = Stopwatch.StartNew();
        readonly System.Windows.Forms.Timer anim = new System.Windows.Forms.Timer();
        public readonly Button Retry = new SoftButton { Primary = true }, Close = new SoftButton();
        static readonly Color Ink = Color.FromArgb(0x0b, 0x12, 0x30), Pearl = Color.FromArgb(0xee, 0xf3, 0xf8);
        static readonly Color Silver = Color.FromArgb(0xd9, 0xde, 0xe9), Mist = Color.FromArgb(0x8a, 0x97, 0xb3);
        static readonly Color Gold = Color.FromArgb(0xd7, 0xb4, 0x6a), Jade = Color.FromArgb(0x5d, 0xbb, 0xa6);
        static readonly Color Hydro = Color.FromArgb(0x4c, 0xc6, 0xee);

        public StartScreen()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint | ControlStyles.ResizeRedraw, true);
            BackColor = Ink;
            wallpaper = LoadImage("Larp.wallpaper.jpg");
            logo = LoadImage("Larp.logo.png");
            foreach (Button b in new[] { Retry, Close })
            {
                b.Visible = false;
                Controls.Add(b);
            }
            Retry.Text = Words.S("Retry", "Réessayer"); Close.Text = Words.S("Close", "Fermer");
            anim.Interval = 16;
            anim.Tick += delegate { Invalidate(BarRect()); };
            anim.Start();
        }

        static Image LoadImage(string name)
        {
            try
            {
                Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(name);
                return s == null ? null : Image.FromStream(s);
            }
            catch { return null; }
        }

        float UiScale { get { return IsHandleCreated ? N.ScaleOf(Handle) : 1f; } }

        Rectangle BarRect()
        {
            int w = (int)(240 * UiScale), h = (int)(4 * UiScale);
            return new Rectangle(Width / 2 - w / 2, Height / 2 + (int)(118 * UiScale), w, h + 2);
        }

        public void SetStatus(string status) { Status = status; Error = null; ShowButtons(false); Invalidate(); }
        public void SetError(string error) { Error = error; ShowButtons(true); Invalidate(); }

        void ShowButtons(bool on)
        {
            Retry.Visible = on; Close.Visible = on;
            if (on) { anim.Stop(); LayoutButtons(); } else anim.Start();
        }

        void LayoutButtons()
        {
            float s = UiScale;
            int bw = (int)(120 * s), bh = (int)(36 * s), gap = (int)(14 * s), y = Height / 2 + (int)(150 * s);
            Retry.Font = Close.Font = new Font("Segoe UI Semibold", 14 * s, FontStyle.Regular, GraphicsUnit.Pixel);
            Retry.SetBounds(Width / 2 - bw - gap / 2, y, bw, bh);
            Close.SetBounds(Width / 2 + gap / 2, y, bw, bh);
        }

        protected override void OnResize(EventArgs e)
        {
            base.OnResize(e);
            if (background != null) { background.Dispose(); background = null; }
            if (Retry.Visible) LayoutButtons();
        }

        protected override void OnVisibleChanged(EventArgs e)
        {
            base.OnVisibleChanged(e);
            if (Visible && Error == null) anim.Start(); else anim.Stop();
        }

        void BuildBackground()
        {
            if (Width < 2 || Height < 2) return;
            background = new Bitmap(Width, Height, PixelFormat.Format32bppPArgb);
            using (Graphics g = Graphics.FromImage(background))
            {
                g.Clear(Ink);
                if (wallpaper != null)
                {
                    // "cover" crop, as swaybg does on the desktop: nothing moves when it takes over
                    float k = Math.Max((float)Width / wallpaper.Width, (float)Height / wallpaper.Height);
                    float dw = wallpaper.Width * k, dh = wallpaper.Height * k;
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    g.DrawImage(wallpaper, (Width - dw) / 2f, (Height - dh) / 2f, dw, dh);
                }
                using (var veil = new SolidBrush(Color.FromArgb(24, Ink))) g.FillRectangle(veil, 0, 0, Width, Height);
                // a soft shade behind the logo and the text, whatever the window's size
                float s = UiScale, rx = 520 * s, ry = 330 * s;
                using (var path = new GraphicsPath())
                {
                    path.AddEllipse(Width / 2f - rx, Height / 2f + 20 * s - ry, 2 * rx, 2 * ry);
                    using (var pg = new PathGradientBrush(path))
                    {
                        var fall = new ColorBlend(5);
                        fall.Positions = new[] { 0f, 0.25f, 0.5f, 0.75f, 1f };       // from the edge to the centre
                        fall.Colors = new[] { Color.FromArgb(0, Ink), Color.FromArgb(38, Ink), Color.FromArgb(110, Ink), Color.FromArgb(172, Ink), Color.FromArgb(190, Ink) };
                        pg.InterpolationColors = fall;
                        g.FillPath(pg, path);
                    }
                }
            }
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            if (background == null) BuildBackground();
            Graphics g = e.Graphics;
            if (background != null) g.DrawImageUnscaled(background, 0, 0); else g.Clear(Ink);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            float s = UiScale;
            g.TextRenderingHint = s < 1.25f ? TextRenderingHint.AntiAliasGridFit : TextRenderingHint.AntiAlias;
            int cx = Width / 2, cy = Height / 2;

            int ls = (int)(128 * s);
            var logoRect = new Rectangle(cx - ls / 2, cy - (int)(128 * s), ls, ls);
            // Soft hydro glow behind the logo.
            using (var path = new GraphicsPath())
            {
                var glow = Rectangle.Inflate(logoRect, (int)(70 * s), (int)(70 * s));
                path.AddEllipse(glow);
                using (var pg = new PathGradientBrush(path))
                {
                    pg.CenterColor = Color.FromArgb(60, Hydro);
                    pg.SurroundColors = new[] { Color.FromArgb(0, Hydro) };
                    g.FillEllipse(pg, glow);
                }
            }
            if (logo != null) g.DrawImage(logo, logoRect);

            var center = new StringFormat { Alignment = StringAlignment.Center };
            using (var title = new Font("Segoe UI Semibold", 30 * s, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var brush = new SolidBrush(Pearl))
                g.DrawString(Title, title, brush, new PointF(cx, cy + 20 * s), center);

            using (var font = new Font("Segoe UI", 14.5f * s, FontStyle.Regular, GraphicsUnit.Pixel))
            {
                if (Error != null)
                {
                    using (var brush = new SolidBrush(Silver))
                        g.DrawString(Error, font, brush, new RectangleF(cx - 260 * s, cy + 76 * s, 520 * s, 70 * s), center);
                    return;
                }
                using (var brush = new SolidBrush(Silver))
                    g.DrawString(Status, font, brush, new PointF(cx, cy + 74 * s), center);
            }

            // Indeterminate bar: a gold-to-jade glint sliding along a faint track.
            Rectangle bar = BarRect();
            bar.Height -= 2;
            using (var track = new SolidBrush(Color.FromArgb(40, Silver))) FillRound(g, track, bar);
            double t = (clock.Elapsed.TotalMilliseconds % 1600) / 1600.0;
            double eased = t < 0.5 ? 2 * t * t : 1 - Math.Pow(-2 * t + 2, 2) / 2;
            int segW = bar.Width * 2 / 5;
            int x = bar.Left - segW + (int)((bar.Width + segW) * eased);
            var seg = Rectangle.Intersect(new Rectangle(x, bar.Top, segW, bar.Height), bar);
            if (seg.Width > 1)
                using (var lg = new LinearGradientBrush(new Rectangle(x, bar.Top, segW, bar.Height), Color.FromArgb(0, Gold), Jade, LinearGradientMode.Horizontal))
                {
                    var blend = new ColorBlend(3);
                    blend.Colors = new[] { Color.FromArgb(0, Gold), Gold, Color.FromArgb(0, Jade) };
                    blend.Positions = new[] { 0f, 0.55f, 1f };
                    lg.InterpolationColors = blend;
                    FillRound(g, lg, seg);
                }
        }

        static void FillRound(Graphics g, Brush b, Rectangle r)
        {
            int d = Math.Max(1, r.Height);
            using (var p = new GraphicsPath())
            {
                p.AddArc(r.Left, r.Top, d, d, 90, 180);
                p.AddArc(r.Right - d, r.Top, d, d, 270, 180);
                p.CloseFigure();
                g.FillPath(b, p);
            }
        }
    }

    // Fast channel to the guest (larp-bridge, TCP 47811 on the VM's NAT address): one line each
    // way, milliseconds per round trip instead of half a second for a vmrun call. Connects in the
    // background and reconnects; Lines arrive on a background thread.
    class Bridge
    {
        const int Port = 47811;
        readonly Vmrun vm;
        readonly object gate = new object();
        StreamWriter writer;
        string ip;
        public volatile bool Stop;
        public event Action<string> Line;
        public event Action Connected2;

        public Bridge(Vmrun vm) { this.vm = vm; }
        int attempt;
        static string SavedPath { get { return Path.Combine(Path.GetDirectoryName(Log.Path), "bridge-ip.txt"); } }
        static string Saved() { try { return File.ReadAllText(SavedPath).Trim(); } catch { return null; } }
        static bool IsIp(string s) { System.Net.IPAddress a; return !string.IsNullOrEmpty(s) && System.Net.IPAddress.TryParse(s.Trim(), out a) && s.Contains("."); }
        public bool Connected { get { lock (gate) return writer != null; } }

        public void Start()
        {
            var t = new Thread(Loop);
            t.IsBackground = true; t.Start();
        }

        void Loop()
        {
            int failures = 0;
            while (!Stop)
            {
                try
                {
                    if (ip == null || failures > 3)
                    {
                        // Last address that worked first (the NAT lease rarely changes), then the one
                        // the guest publishes at boot, then VMware Tools' (known late after a boot).
                        string o = null;
                        attempt++;
                        if (attempt == 1) o = Saved();
                        if (!IsIp(o)) o = vm.Run("readVariable " + vm.Q(vm.Vmx) + " guestVar larp.ip", 20000);
                        if (!IsIp(o) && attempt % 3 == 0) o = vm.Run("getGuestIPAddress " + vm.Q(vm.Vmx), 20000);
                        ip = IsIp(o) ? o.Trim() : null;
                        failures = 0;
                        if (ip == null) { Thread.Sleep(700); continue; }
                    }
                    using (var client = new TcpClient())
                    {
                        IAsyncResult ar = client.BeginConnect(ip, Port, null, null);
                        if (!ar.AsyncWaitHandle.WaitOne(1500)) { failures++; Thread.Sleep(500); continue; }
                        client.EndConnect(ar);
                        client.NoDelay = true;
                        try { File.WriteAllText(SavedPath, ip); } catch { }
                        attempt = 0;
                        var stream = client.GetStream();
                        var reader = new StreamReader(stream);
                        lock (gate) writer = new StreamWriter(stream) { AutoFlush = true, NewLine = "\n" };
                        Log.Write("bridge connected to " + ip);
                        failures = 0;
                        var c = Connected2;
                        if (c != null) c();
                        string line;
                        while (!Stop && (line = reader.ReadLine()) != null)
                        {
                            var h = Line;
                            if (h != null) h(line);
                        }
                    }
                }
                catch (Exception) { failures++; }
                lock (gate) writer = null;
                if (!Stop) Thread.Sleep(1000);
            }
        }

        public string Ip { get { return ip; } }

        public bool Send(string line)
        {
            lock (gate)
            {
                if (writer == null) return false;
                try { writer.WriteLine(line); return true; }
                catch { writer = null; return false; }
            }
        }
    }

    // While the window changes size the guest needs a moment to take the new resolution; meanwhile
    // VMware would show the old picture with black bands or scrollbars. This borderless window,
    // owned by the main one and placed over the VM view, shows a snapshot of the desktop stretched
    // to the new size until the guest reports the new size applied.
    class Snapshot : Form
    {
        public Bitmap Picture;
        readonly System.Windows.Forms.Timer fade = new System.Windows.Forms.Timer { Interval = 15 };
        Stopwatch fadeClock;
        const double FadeMs = 60;
        public bool Fading { get { return fadeClock != null; } }
        public Snapshot()
        {
            FormBorderStyle = FormBorderStyle.None;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            BackColor = Color.FromArgb(0x0b, 0x12, 0x30);
            MinimumSize = new Size(1, 1);
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.UserPaint, true);
            Opacity = 0;
            fade.Tick += delegate
            {
                double t = fadeClock.Elapsed.TotalMilliseconds / FadeMs;
                if (t >= 1) { fade.Stop(); fadeClock = null; Opacity = 0; Hide(); return; }
                Opacity = 0.99 * (1 - t * t);
            };
        }
        protected override bool ShowWithoutActivation { get { return true; } }

        // Left out of screen captures, so the window can look at the VM view behind it.
        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            try { N.SetWindowDisplayAffinity(Handle, 0x11 /* WDA_EXCLUDEFROMCAPTURE */); } catch { }
        }

        protected override CreateParams CreateParams
        {
            // Layered (opacity), click-through, never activated, no taskbar button.
            get { var cp = base.CreateParams; cp.ExStyle |= 0x08000000 | 0x80 | 0x20 | 0x80000; return cp; }
        }

        // Appears only once its picture is painted (shown at opacity 0, then made opaque): no flash.
        public void ShowPicture(Bitmap picture, Rectangle bounds)
        {
            fade.Stop(); fadeClock = null;
            if (Picture != null && Picture != picture) Picture.Dispose();
            Picture = picture;
            Opacity = 0;
            Bounds = bounds;
            if (!Visible) Show();
            Invalidate(); Update();
            Opacity = 0.99;
        }

        public void FadeOut()
        {
            if (!Visible || fadeClock != null) return;
            fadeClock = Stopwatch.StartNew();
            fade.Start();
        }

        public void HideNow() { fade.Stop(); fadeClock = null; Opacity = 0; Hide(); }

        // Scaled to cover the area, proportions kept (no stretching), centred.
        protected override void OnPaint(PaintEventArgs e)
        {
            if (Picture == null) { e.Graphics.Clear(BackColor); return; }
            e.Graphics.InterpolationMode = InterpolationMode.HighQualityBilinear;
            e.Graphics.PixelOffsetMode = PixelOffsetMode.Half;
            float k = Math.Max((float)ClientSize.Width / Picture.Width, (float)ClientSize.Height / Picture.Height);
            float w = Picture.Width * k, h = Picture.Height * k;
            e.Graphics.DrawImage(Picture, (ClientSize.Width - w) / 2f, (ClientSize.Height - h) / 2f, w, h);
        }
    }

    class FullWindow : Form
    {
        readonly Vmrun vm;
        readonly string vmName;
        readonly StartScreen start = new StartScreen();
        readonly Panel stage = new Panel();
        readonly Snapshot snap = new Snapshot();
        Bridge bridge;
        Bitmap pendingPicture;          // captured just before a size change, shown once it happened
        DateTime pendingAt;
        DateTime snapSince, snapHideAt = DateTime.MaxValue;
        Process appliedProbe;   // hosts the VM view; never recreated (unlike the form's own frame styles)
        readonly System.Windows.Forms.Timer tick = new System.Windows.Forms.Timer();
        readonly Dictionary<IntPtr, N.RECT> parked = new Dictionary<IntPtr, N.RECT>();
        readonly N.WinEventProc hookProc;
        IntPtr hook = IntPtr.Zero, hook2 = IntPtr.Zero;
        IntPtr frame = IntPtr.Zero, view = IntPtr.Zero, viewParent = IntPtr.Zero;
        Stopwatch since = new Stopwatch();
        Thread startThread;
        bool reopened;
        Process listProbe;
        DateTime lastListCheck = DateTime.MinValue;
        Process readyProbe, sizeWriter, clipReader;
        string wantSize = "", sentSize = "", clipFromGuest = "";
        DateTime sizeSince = DateTime.Now, sizeSentAt = DateTime.MinValue;
        uint clipSeq;
        bool ready, closing, finished, clipPrime = true, fullscreen;
        Rectangle normalBounds;
        FormWindowState normalState;
        readonly string settingsPath;

        readonly List<Process> previous;   // LARP Full instances still closing (suspending the VM)

        public FullWindow(Vmrun vm, List<Process> previous)
        {
            this.vm = vm;
            this.previous = previous;
            vmName = Path.GetFileNameWithoutExtension(vm.Vmx);
            Text = "LARP Full";
            BackColor = Color.FromArgb(0x0b, 0x12, 0x30);
            AutoScaleMode = AutoScaleMode.None;
            KeyPreview = true;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            settingsPath = Path.Combine(Path.GetDirectoryName(Log.Path), "full-window.txt");
            PlaceWindow();
            MinimumSize = new Size(640, 400);

            stage.Dock = DockStyle.Fill;
            stage.BackColor = BackColor;
            start.Dock = DockStyle.Fill;
            start.Retry.Click += delegate { Log.Write("retry"); Begin(); };
            start.Close.Click += delegate { Close(); };
            Controls.Add(stage);
            Controls.Add(start);
            start.BringToFront();

            hookProc = OnWinEvent;
            tick.Interval = 50;
            tick.Tick += delegate
            {
                try { Step(); }
                catch (Exception ex) { Log.Write("step: " + ex); }
            };
        }

        void PlaceWindow()
        {
            Rectangle area = Screen.PrimaryScreen.WorkingArea;
            StartPosition = FormStartPosition.Manual;
            Bounds = new Rectangle(area.Left + area.Width * 15 / 100, area.Top + area.Height * 12 / 100, area.Width * 70 / 100, area.Height * 75 / 100);
            try
            {
                string[] v = File.ReadAllText(settingsPath).Trim().Split(',');
                var r = new Rectangle(int.Parse(v[0]), int.Parse(v[1]), int.Parse(v[2]), int.Parse(v[3]));
                foreach (Screen sc in Screen.AllScreens)
                    if (sc.WorkingArea.IntersectsWith(r) && r.Width >= 640 && r.Height >= 400) { Bounds = r; break; }
                if (v.Length > 4 && v[4] == "max") WindowState = FormWindowState.Maximized;
            }
            catch { }
        }

        void SaveWindow()
        {
            try
            {
                Rectangle r = fullscreen ? normalBounds : (WindowState == FormWindowState.Normal ? Bounds : RestoreBounds);
                bool max = fullscreen ? normalState == FormWindowState.Maximized : WindowState == FormWindowState.Maximized;
                File.WriteAllText(settingsPath, r.X + "," + r.Y + "," + r.Width + "," + r.Height + (max ? ",max" : ""));
            }
            catch { }
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            TitleColours();
            // Hidden by DWM until the start screen has been painted once: Windows would otherwise show
            // the new window's client area white for a frame or two.
            if (!uncloaked) N.Dwm(Handle, 13 /* DWMWA_CLOAK */, 1);
        }

        bool uncloaked;

        void Uncloak()
        {
            if (uncloaked || !IsHandleCreated) return;
            uncloaked = true;
            N.Dwm(Handle, 13, 0);
        }

        // Title bar colours (Windows 11; ignored elsewhere): Jade & Tide until the rice sends its own
        // ([window] bar / text / accent, through larp-bridge). COLORREF = 0x00BBGGRR.
        int titleBar = 0x0030120b, titleText = 0x00e9ded9, titleAccent = 0x006ab4d7;

        void TitleColours()
        {
            N.Dwm(Handle, 20, 1);
            N.Dwm(Handle, 35, titleBar);
            N.Dwm(Handle, 36, titleText);
            N.Dwm(Handle, 34, titleAccent);
        }

        static int ColorRef(string hex)
        {
            int rgb = Convert.ToInt32(hex.TrimStart('#'), 16);
            return ((rgb & 0xff) << 16) | (rgb & 0xff00) | ((rgb >> 16) & 0xff);
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Refresh();
            BeginInvoke(new MethodInvoker(Uncloak));
            // Catch Workstation windows the moment they are created or shown (EVENT_OBJECT_CREATE..SHOW).
            hook = N.SetWinEventHook(0x8000, 0x8002, IntPtr.Zero, hookProc, 0, 0, 0x0002 /* OUTOFCONTEXT | SKIPOWNPROCESS */);
            hook2 = N.SetWinEventHook(EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE, IntPtr.Zero, hookProc, 0, 0, 0x0002);
            if (previous.Count == 0) { Begin(); return; }
            // An earlier LARP Full is still saving the VM: wait for it here, visibly.
            start.SetStatus("Saving the previous session");
            Log.Write("waiting for " + previous.Count + " closing instance(s)");
            var w = new Thread(delegate()
            {
                foreach (Process p in previous) { try { p.WaitForExit(180000); } catch { } }
                BeginInvoke(new MethodInvoker(delegate { if (!closing) Begin(); }));
            });
            w.IsBackground = true; w.Start();
        }

        // Every top-level window of the Workstation UI (vmware.exe) is kept off screen: its main window
        // is parked until taken, the others (start-up windows, notices) are moved away and logged.
        readonly HashSet<uint> vmwarePids = new HashSet<uint>();
        readonly HashSet<IntPtr> movedAway = new HashSet<IntPtr>();

        bool IsWorkstation(uint pid)
        {
            if (vmwarePids.Contains(pid)) return true;
            try
            {
                using (Process p = Process.GetProcessById((int)pid))
                    if (p.ProcessName.Equals("vmware", StringComparison.OrdinalIgnoreCase)) { vmwarePids.Add(pid); return true; }
            }
            catch { }
            return false;
        }

        const uint EVENT_OBJECT_SHOW = 0x8002, EVENT_OBJECT_LOCATIONCHANGE = 0x800B;

        // The texts of a dialog's controls (message and buttons), for the log.
        static string DialogText(IntPtr h)
        {
            var parts = new List<string>();
            N.EnumChildWindows(h, delegate(IntPtr c, IntPtr l)
            {
                string t = N.Txt(c).Replace("\r", " ").Replace("\n", " ").Trim();
                if (t.Length > 0 && parts.Count < 12) parts.Add(t);
                return true;
            }, IntPtr.Zero);
            return parts.Count == 0 ? "" : " [" + string.Join(" | ", parts.ToArray()) + "]";
        }

        void OnWinEvent(IntPtr h, uint ev, IntPtr hwnd, int idObject, int idChild, uint thread, uint time)
        {
            if (idObject != 0 || hwnd == IntPtr.Zero || closing || hwnd == frame) return;
            if (ev == EVENT_OBJECT_LOCATIONCHANGE)
            {
                // Dialogs get centred after they are created: send them away again.
                if (!movedAway.Contains(hwnd)) return;
                N.RECT r; N.GetWindowRect(hwnd, out r);
                if (r.Left > -30000) N.SetWindowPos(hwnd, IntPtr.Zero, -32000, -32000, 0, 0, N.SWP_NOSIZE | N.SWP_NOZORDER | N.SWP_NOACTIVATE);
                return;
            }
            if ((N.Style(hwnd) & N.WS_CHILD) != 0) return;
            string cls = N.Cls(hwnd);
            if (cls == "VMUIFrame") { NoTaskbarButton(hwnd, cls); if (frame == IntPtr.Zero) Park(hwnd); return; }
            if (ev != EVENT_OBJECT_SHOW) return;                                // only windows that appear
            uint pid; N.GetWindowThreadProcessId(hwnd, out pid);
            if (!IsWorkstation(pid)) return;
            if (cls == "tooltips_class32" || cls == "ToolTipWndImpl" || cls.StartsWith("#32768")) return;   // tooltips, menus
            NoTaskbarButton(hwnd, cls);
            N.MakeInvisible(hwnd);
            N.SetWindowPos(hwnd, IntPtr.Zero, -32000, -32000, 0, 0, N.SWP_NOSIZE | N.SWP_NOZORDER | N.SWP_NOACTIVATE);
            if (movedAway.Add(hwnd)) Log.Write("Workstation window kept off screen: " + cls + " '" + N.Txt(hwnd) + "'" + DialogText(hwnd));
        }

        // No taskbar button for Workstation's own windows (they show for a moment while it starts or
        // when the VM is paused). Logged once each, to see which one it was.
        ITaskbarList taskbar;
        readonly HashSet<IntPtr> buttonless = new HashSet<IntPtr>();

        void NoTaskbarButton(IntPtr h, string cls)
        {
            try
            {
                if (taskbar == null) { taskbar = (ITaskbarList)new TaskbarList(); taskbar.HrInit(); }
                taskbar.DeleteTab(h);
            }
            catch (Exception e) { Log.Write("taskbar: " + e.Message); }
            if (buttonless.Add(h)) Log.Write("Workstation window without taskbar button: " + cls + " '" + N.Txt(h) + "'");
        }

        // A Workstation window waiting to be taken: hidden and off screen, nothing appears.
        void Park(IntPtr f)
        {
            if (parked.ContainsKey(f) || f == frame) return;
            N.RECT r; N.GetWindowRect(f, out r);
            parked[f] = r;
            N.ShowWindow(f, 0);
            N.SetWindowPos(f, IntPtr.Zero, -32000, -32000, 0, 0, N.SWP_NOSIZE | N.SWP_NOZORDER | N.SWP_NOACTIVATE);
        }

        // The Workstation windows we did not take go back where they were.
        void Unpark()
        {
            foreach (var kv in parked)
            {
                if (kv.Key == frame || !N.IsWindow(kv.Key)) continue;
                N.SetWindowPos(kv.Key, IntPtr.Zero, kv.Value.Left, kv.Value.Top, 0, 0, N.SWP_NOSIZE | N.SWP_NOZORDER | N.SWP_NOACTIVATE);
                N.ShowWindow(kv.Key, 5);
            }
            parked.Clear();
        }

        void Begin()
        {
            ready = false; readyProbe = null;
            since.Restart();
            start.Visible = true; start.BringToFront();
            start.SetStatus("Starting the virtual machine");
            reopened = false;
            Log.Write("start " + vm.Vmx);
            Vmrun.EndOrphans();
            foreach (IntPtr f in N.Frames()) Park(f);
            startThread = new Thread(delegate()
            {
                string running = vm.Run("list", 20000);
                if (running.IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    // Left running or paused (LARP Full ended while dormant): resume it and open it in
                    // Workstation right away, vmrun start would do nothing.
                    Log.Write("VM already running, opening it");
                    vm.Run("unpause " + vm.Q(vm.Vmx), 30000);
                    OpenInWorkstation();
                    return;
                }
                PrepareVmx();
                // Powered on in the background first (a few seconds), then opened in Workstation, whose
                // interface takes about 6 s to come up: the guest boots meanwhile. "start gui" did
                // both one after the other.
                var clock = Stopwatch.StartNew();
                string output = vm.Run("start " + vm.Q(vm.Vmx) + " nogui", 120000);
                bool on = vm.Run("list", 20000).IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) >= 0;
                Log.Write("VM powered on in " + clock.Elapsed.TotalSeconds.ToString("0.0") + " s" + (output.Length > 0 ? " (" + output + ")" : ""));
                if (on) { OpenInWorkstation(); return; }
                output = vm.Run("start " + vm.Q(vm.Vmx) + " gui", 120000);
                if (output.Length > 0) Log.Write("vmrun start: " + output);
            });
            startThread.IsBackground = true; startThread.Start();
            tick.Start();
        }

        void OpenInWorkstation()
        {
            reopened = true;
            try
            {
                var psi = new ProcessStartInfo(vm.Workstation, vm.Q(vm.Vmx));
                psi.UseShellExecute = false;
                Process.Start(psi).Dispose();
            }
            catch (Exception e) { Log.Write("vmware.exe: " + e.Message); }
        }

        // Settings that keep VMware silent, written only while the VM is not running (Workstation
        // rewrites the file of a running VM): answer its questions with the default, no hints.
        void PrepareVmx()
        {
            try
            {
                string running = vm.Run("list", 20000);
                if (running.IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) >= 0) return;
                var want = new Dictionary<string, string>();
                want["msg.autoAnswer"] = "TRUE";
                want["hints.hideAll"] = "TRUE";
                want["bios.bootDelay"] = "0";
                var lines = new List<string>(File.ReadAllLines(vm.Vmx));
                bool changed = false;
                foreach (var kv in want)
                {
                    string line = kv.Key + " = \"" + kv.Value + "\"";
                    int at = lines.FindIndex(delegate(string l) { return l.Split('=')[0].Trim().Equals(kv.Key, StringComparison.OrdinalIgnoreCase); });
                    if (at < 0) { lines.Add(line); changed = true; }
                    else if (lines[at] != line) { lines[at] = line; changed = true; }
                }
                changed |= AddRicesShare(lines);
                if (changed) { File.WriteAllLines(vm.Vmx, lines.ToArray(), new UTF8Encoding(false)); Log.Write("vmx settings updated"); }
            }
            catch (Exception e) { Log.Write("vmx settings: " + e.Message); }
        }

        // %USERPROFILE%\LARP\rices shared with the VM as /mnt/hgfs/rices: rices edited on Windows
        // (rice dev --from), decision 0013.
        static bool AddRicesShare(List<string> lines)
        {
            Func<string, string> val = delegate(string key)
            {
                foreach (string l in lines)
                {
                    int eq = l.IndexOf('=');
                    if (eq > 0 && l.Substring(0, eq).Trim().Equals(key, StringComparison.OrdinalIgnoreCase))
                        return l.Substring(eq + 1).Trim().Trim('"');
                }
                return null;
            };
            int free = -1;
            for (int i = 0; i < 16; i++)
            {
                string present = val("sharedFolder" + i + ".present");
                if (present == null) { if (free < 0) free = i; continue; }
                if ("rices".Equals(val("sharedFolder" + i + ".guestName"), StringComparison.OrdinalIgnoreCase)) return false;
            }
            if (free < 0) return false;
            string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), @"LARP\rices");
            try { Directory.CreateDirectory(dir); } catch { return false; }
            string k = "sharedFolder" + free + ".";
            lines.RemoveAll(delegate(string l) { return l.TrimStart().StartsWith(k, StringComparison.OrdinalIgnoreCase); });
            lines.Add(k + "present = \"TRUE\"");
            lines.Add(k + "enabled = \"TRUE\"");
            lines.Add(k + "readAccess = \"TRUE\"");
            lines.Add(k + "writeAccess = \"TRUE\"");
            lines.Add(k + "hostPath = \"" + dir + "\"");
            lines.Add(k + "guestName = \"rices\"");
            lines.Add(k + "expiration = \"never\"");
            int max;
            string m = val("sharedFolder.maxNum");
            if (m == null || !int.TryParse(m, out max) || max < free + 1)
            {
                lines.RemoveAll(delegate(string l) { return l.TrimStart().StartsWith("sharedFolder.maxNum", StringComparison.OrdinalIgnoreCase); });
                lines.Add("sharedFolder.maxNum = \"" + (free + 1) + "\"");
            }
            if (val("isolation.tools.hgfs.disable") == null) lines.Add("isolation.tools.hgfs.disable = \"FALSE\"");
            Log.Write("shared folder rices added: " + dir);
            return true;
        }

        void Fail(string message)
        {
            tick.Stop();
            Log.Write("error: " + message);
            Unpark();
            start.Visible = true; start.BringToFront();
            start.SetError(message);
        }

        void Step()
        {
            if (closing || dormant) return;
            double waited = since.Elapsed.TotalSeconds;
            if (frame == IntPtr.Zero)
            {
                foreach (IntPtr f in N.Frames())
                {
                    Park(f);
                    if (N.Txt(f).IndexOf(vmName, StringComparison.OrdinalIgnoreCase) >= 0 && N.ShowsGuest(f)) { Take(f); break; }
                }
                // VM running but no Workstation window for it (vmrun reported it already running):
                // ask Workstation for one, once.
                if (frame == IntPtr.Zero && !reopened && waited > 10 && (startThread == null || !startThread.IsAlive))
                {
                    reopened = true;
                    Log.Write("no Workstation window yet, opening the VM in Workstation");
                    OpenInWorkstation();
                }
                if (frame == IntPtr.Zero && waited > 90) Fail("VMware did not start the LARP Full virtual machine.\nSee the log in %LOCALAPPDATA%\\LARP.");
                return;
            }
            if (!N.IsWindow(frame))
            {
                // Shut down from inside (poweroff, Super+M then poweroff...): LARP Full closes with it.
                // Otherwise Workstation closed the window on its own: an error with Retry.
                Log.Write("Workstation window gone");
                frame = IntPtr.Zero; view = IntPtr.Zero;
                tick.Stop();
                var t = new Thread(delegate()
                {
                    bool running = vm.Run("list", 20000).IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) >= 0;
                    BeginInvoke(new MethodInvoker(delegate
                    {
                        if (closing) return;
                        if (running) { Fail("The virtual machine window closed."); return; }
                        Log.Write("the VM was shut down: closing");
                        SaveWindow();
                        Unpark();
                        finished = true;
                        Close();
                    }));
                });
                t.IsBackground = true; t.Start();
                return;
            }
            // Workstation shows its window again on some actions (opening the VM, state changes).
            if (N.HasVisibleStyle(frame)) N.ShowWindow(frame, 0);
            if (view == IntPtr.Zero) TakeView(); else Fit();
            SendSize();
            StepTransition();

            if (!start.Visible && !resuming)
            {
                // Shut down from inside (Workstation keeps its window, black): close with it.
                if (listProbe != null && Vmrun.Done(listProbe))
                {
                    string list = Vmrun.Output(listProbe);
                    listProbe = null;
                    offCount = list.StartsWith("Total running") && list.IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) < 0 ? offCount + 1 : 0;
                    if (offCount >= 2) { PoweredOff(); return; }
                }
                if (listProbe == null && (DateTime.Now - lastListCheck).TotalSeconds > 3)
                {
                    lastListCheck = DateTime.Now;
                    listProbe = vm.Start("list");
                }
            }
            else if (start.Visible && !resuming)
            {
                // The VM may stop under us (a suspend still finishing from an earlier session):
                // every 5 s check that it runs, and start (resume) it again if not.
                if (listProbe != null && Vmrun.Done(listProbe))
                {
                    string list = Vmrun.Output(listProbe);
                    listProbe = null;
                    if (list.IndexOf(vm.Vmx, StringComparison.OrdinalIgnoreCase) < 0 && (startThread == null || !startThread.IsAlive))
                    {
                        Log.Write("VM not running, starting it again");
                        startThread = new Thread(delegate()
                        {
                            string o = vm.Run("start " + vm.Q(vm.Vmx) + " gui", 120000);
                            if (o.Length > 0) Log.Write("vmrun start: " + o);
                        });
                        startThread.IsBackground = true; startThread.Start();
                    }
                }
                if (listProbe == null && (DateTime.Now - lastListCheck).TotalSeconds > 5)
                {
                    lastListCheck = DateTime.Now;
                    listProbe = vm.Start("list");
                }
                if (readyProbe != null && Vmrun.Done(readyProbe))
                {
                    if (Vmrun.Output(readyProbe) == "1") ready = true;
                    readyProbe = null;
                }
                if (readyProbe == null && !ready) readyProbe = vm.Read("larp.ready");
                bool sized = (appliedSize == wantSize && sentSize == wantSize)
                    || (sentSize == wantSize && sentSize != "" && sizeWriter == null && lastSizeError == "" && (DateTime.Now - sizeSentAt).TotalMilliseconds > 800
                        && (bridge == null || !bridge.Connected || (DateTime.Now - sizeSentAt).TotalSeconds > 2));
                if (view != IntPtr.Zero && ((ready && sized) || waited > 120))
                {
                    if (!ready) Log.Write("desktop not reported ready after 120 s, showing it anyway");
                    Fit();
                    N.ShowWindow(view, 5);
                    N.SetWindowPos(view, IntPtr.Zero, 0, 0, 0, 0, N.SWP_NOMOVE | N.SWP_NOSIZE | N.SWP_NOACTIVATE);   // HWND_TOP
                    start.Visible = false;
                    Log.Write("desktop shown after " + waited.ToString("0.0") + " s");
                }
            }
        }

        int offCount;

        // Gives Workstation its window back and closes it (the VM is off).
        void ReleaseWorkstation()
        {
            EndTransition();
            IntPtr f = frame, v = view, vp = viewParent;
            frame = IntPtr.Zero; view = IntPtr.Zero;
            if (v != IntPtr.Zero && vp != IntPtr.Zero && N.IsWindow(v)) N.SetParent(v, vp);
            if (f != IntPtr.Zero && N.IsWindow(f)) N.PostMessage(f, N.WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
            Unpark();
        }

        void PoweredOff()
        {
            Log.Write("the VM was shut down: closing");
            tick.Stop();
            if (!dormant) SaveWindow();
            ReleaseWorkstation();
            finished = true;
            Close();
        }

        void Take(IntPtr f)
        {
            frame = f;
            parked.Remove(f);
            Unpark();
            long style = N.Style(f);
            N.ShowWindow(f, 0);
            style = (style & ~(N.WS_CAPTION | N.WS_THICKFRAME | N.WS_SYSMENU | N.WS_MINMAX | N.WS_POPUP | N.WS_MAXIMIZE | N.WS_MINIMIZE)) | N.WS_CHILD;
            N.SetWindowLongPtr(f, N.GWL_STYLE, new IntPtr(style));
            N.SetParent(f, stage.Handle);
            N.SetWindowPos(f, IntPtr.Zero, 0, 0, stage.ClientSize.Width, stage.ClientSize.Height, N.SWP_FRAMECHANGED | N.SWP_NOACTIVATE | N.SWP_NOZORDER);
            start.SetStatus("Starting the desktop");
            Log.Write("Workstation window taken");
            if (bridge == null)
            {
                bridge = new Bridge(vm);
                bridge.Line += delegate(string line)
                {
                    try { BeginInvoke(new MethodInvoker(delegate { OnBridgeLine(line); })); } catch { }
                };
                // Connected: send the size again through it (a size sent earlier through vmrun is
                // never confirmed, and the start screen waits for a confirmation).
                bridge.Connected2 += delegate
                {
                    try { BeginInvoke(new MethodInvoker(delegate { sentSize = ""; })); } catch { }
                    UpdateSshConfig(bridge.Ip);
                };
                bridge.Start();
            }
            ReadGuestClipboard();                 // first read only primes (see WatchClipReader)
        }

        void TakeView()
        {
            IntPtr v = N.FindView(frame);
            if (v == IntPtr.Zero) return;
            view = v;
            viewParent = N.GetAncestor(v, 1);
            N.ShowWindow(v, 0);                  // shown when the desktop is ready
            N.SetParent(v, stage.Handle);
            Fit();
        }

        void Fit()
        {
            Size cs = stage.ClientSize;
            if (view == IntPtr.Zero || cs.Width < 50 || cs.Height < 50) return;
            Point origin = stage.PointToScreen(Point.Empty);
            N.RECT r; N.GetWindowRect(view, out r);
            if (r.Left != origin.X || r.Top != origin.Y || r.Right - r.Left != cs.Width || r.Bottom - r.Top != cs.Height)
                N.SetWindowPos(view, IntPtr.Zero, 0, 0, cs.Width, cs.Height, N.SWP_NOZORDER | N.SWP_NOACTIVATE);
        }

        // The guest gets the view size once it has been stable for 150 ms (one vmrun at a time).
        string lastSizeError = "";

        void SendSize()
        {
            // A write made while the VM is not running yet fails: send it again.
            if (sizeWriter != null && Vmrun.Done(sizeWriter))
            {
                string o = Vmrun.Output(sizeWriter);
                sizeWriter = null;
                if (o.Length > 0)
                {
                    if (o != lastSizeError) Log.Write("size not sent yet: " + o);
                    lastSizeError = o;
                    sentSize = "";
                }
                else lastSizeError = "";
            }
            if (WindowState == FormWindowState.Minimized || inSizeMove) return;
            string size = stage.ClientSize.Width + "x" + stage.ClientSize.Height;
            if (size != wantSize) { wantSize = size; sizeSince = DateTime.Now; if (bridge == null || !bridge.Connected) return; }
            if (size == sentSize) return;
            // Through the bridge at once (it is fast); through vmrun once the size is stable.
            if (bridge != null && bridge.Connected && bridge.Send("size " + stage.ClientSize.Width + " " + stage.ClientSize.Height))
            {
                sentSize = size; sizeSentAt = DateTime.Now; lastSizeError = "";
                return;
            }
            if (!Vmrun.Done(sizeWriter)) return;
            if ((DateTime.Now - sizeSince).TotalMilliseconds < 150) return;
            sizeWriter = vm.Write("larp.size", size);
            sentSize = size;
            sizeSentAt = DateTime.Now;
        }

        protected override void OnResize(EventArgs e) { base.OnResize(e); if (!closing) { BeginTransition(); Fit(); } }
        protected override void OnMove(EventArgs e) { base.OnMove(e); if (!closing) { if (snap.Visible) PlaceSnap(); Fit(); } }

        // Windows announces a size change before doing it: capture the desktop then, while the screen
        // still shows it at its old size (after the change it may show other windows instead).
        // While the user drags an edge the size changes continuously and the guest cannot keep up:
        // the snapshot taken at the start covers the whole drag, the guest gets only the final size.
        bool inSizeMove;

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x0231 /* WM_ENTERSIZEMOVE */) inSizeMove = true;
            if (m.Msg == 0x0232 /* WM_EXITSIZEMOVE */)
            {
                inSizeMove = false;
                snapSince = DateTime.Now;      // wait for the guest's answer to the final size
            }
            if (m.Msg == 0x0046 /* WM_WINDOWPOSCHANGING */ && !closing && (!snap.Visible || snap.Fading))
            {
                if (pendingPicture != null && (DateTime.Now - pendingAt).TotalSeconds > 1) { pendingPicture.Dispose(); pendingPicture = null; }
                var wp = (N.WINDOWPOS)Marshal.PtrToStructure(m.LParam, typeof(N.WINDOWPOS));
                if (pendingPicture == null && (wp.flags & N.SWP_NOSIZE) == 0 && (wp.cx != Width || wp.cy != Height) && wp.x > -30000)
                {
                    pendingPicture = CaptureView();
                    pendingAt = DateTime.Now;
                    // Cover the view where it will be before Windows resizes the window, and let the
                    // compositor show the cover first: no frame of the resized, not yet redrawn view.
                    if (pendingPicture != null && WindowState != FormWindowState.Minimized)
                    {
                        Point o = stage.PointToScreen(Point.Empty);
                        Rectangle wr = Bounds;
                        int left = o.X - wr.X, top = o.Y - wr.Y;
                        int right = wr.Right - (o.X + stage.ClientSize.Width), bottom = wr.Bottom - (o.Y + stage.ClientSize.Height);
                        int x = (wp.flags & N.SWP_NOMOVE) == 0 ? wp.x : wr.X, y = (wp.flags & N.SWP_NOMOVE) == 0 ? wp.y : wr.Y;
                        var to = new Rectangle(x + left, y + top, wp.cx - left - right, wp.cy - top - bottom);
                        if (to.Width > 50 && to.Height > 50)
                        {
                            Bitmap bmp = pendingPicture;
                            pendingPicture = null;
                            if (snap.Owner != this) snap.Owner = this;
                            snap.ShowPicture(bmp, to);
                            snapSince = DateTime.Now;
                            snapHideAt = DateTime.MaxValue;
                            readyStreak = 0; recovering = false; vmrunApplied = false;
                            try { N.DwmFlush(); } catch { }
                        }
                    }
                }
            }
            base.WndProc(ref m);
        }

        Bitmap CaptureView()
        {
            if (!IsHandleCreated || start.Visible || dormant || view == IntPtr.Zero || WindowState == FormWindowState.Minimized) return null;
            N.RECT r; N.GetWindowRect(view, out r);
            int w = r.Right - r.Left, h = r.Bottom - r.Top;
            if (w < 16 || h < 16) return null;
            var bmp = new Bitmap(w, h);
            try { using (Graphics g = Graphics.FromImage(bmp)) g.CopyFromScreen(r.Left, r.Top, 0, 0, new Size(w, h)); }
            catch { bmp.Dispose(); return null; }
            return bmp;
        }

        // The snapshot, stretched over the view while the guest takes the new size.
        void BeginTransition()
        {
            if (!snap.Visible || snap.Fading)
            {
                Bitmap bmp = pendingPicture;
                pendingPicture = null;
                if (bmp == null || start.Visible || dormant || WindowState == FormWindowState.Minimized) { if (bmp != null) bmp.Dispose(); return; }
                if (snap.Owner != this) snap.Owner = this;
                snap.ShowPicture(bmp, new Rectangle(stage.PointToScreen(Point.Empty), stage.ClientSize));
            }
            else PlaceSnap();
            snapSince = DateTime.Now;
            snapHideAt = DateTime.MaxValue;
            readyStreak = 0; recovering = false; vmrunApplied = false;
        }

        void PlaceSnap()
        {
            Point o = stage.PointToScreen(Point.Empty);
            snap.Bounds = new Rectangle(o, stage.ClientSize);
            snap.Invalidate();
        }

        void EndTransition()
        {
            if (goodPicture != null) { goodPicture.Dispose(); goodPicture = null; }
            snap.HideNow();
            snapHideAt = DateTime.MaxValue;
        }

        string appliedSize = "";

        DateTime appliedAt = DateTime.MinValue;

        // Claude Desktop reaches the VM over SSH (connect-claude.ps1 wrote this file): keep its address.
        static void UpdateSshConfig(string ip)
        {
            try
            {
                string path = Path.Combine(Path.GetDirectoryName(Log.Path), "ssh_config");
                if (string.IsNullOrEmpty(ip) || !File.Exists(path)) return;
                string[] lines = File.ReadAllLines(path);
                bool changed = false;
                for (int i = 0; i < lines.Length; i++)
                {
                    string t = lines[i].TrimStart();
                    if (t.StartsWith("HostName ", StringComparison.OrdinalIgnoreCase) && t.Substring(9).Trim() != ip)
                    {
                        lines[i] = lines[i].Substring(0, lines[i].Length - t.Length) + "HostName " + ip;
                        changed = true;
                    }
                }
                if (changed) { File.WriteAllLines(path, lines); Log.Write("ssh_config: VM address now " + ip); }
            }
            catch (Exception e) { Log.Write("ssh_config: " + e.Message); }
        }

        void OnBridgeLine(string line)
        {
            if (line == "fullscreen") { if (!closing && !dormant) ToggleFullscreen(); return; }
            if (line.StartsWith("frame "))
            {
                string[] c = line.Substring(6).Split(' ');
                try
                {
                    if (c.Length == 3)
                    {
                        titleBar = ColorRef(c[0]); titleText = ColorRef(c[1]); titleAccent = ColorRef(c[2]);
                        if (IsHandleCreated) TitleColours();
                    }
                }
                catch (FormatException) { }
                return;
            }
            if (line.StartsWith("clip "))
            {
                // rice ask in the VM: a text of any size for the Windows clipboard
                try
                {
                    string text = Encoding.UTF8.GetString(Convert.FromBase64String(line.Substring(5).Trim()));
                    clipFromGuest = text;
                    Clipboard.SetText(text);
                    clipSeq = N.GetClipboardSequenceNumber();
                }
                catch (Exception e) { Log.Write("clip: " + e.Message); }
                return;
            }
            if (line == "clip-get")
            {
                // rice take in the VM: the answer the user copied on Windows
                string data = "-";
                try
                {
                    string text = Clipboard.ContainsText() ? Clipboard.GetText() : null;
                    if (!string.IsNullOrEmpty(text)) data = Convert.ToBase64String(Encoding.UTF8.GetBytes(text));
                }
                catch (Exception e) { Log.Write("clip-get: " + e.Message); }
                if (bridge != null) bridge.Send("clip-data " + data);
                return;
            }
            if (line.StartsWith("applied "))
            {
                appliedSize = line.Substring(8).Trim();
                appliedAt = DateTime.Now;
            }
        }

        // The guest has drawn the new size: none of the view's four edges is mostly black or light grey
        // (VMware shows black while the mode changes, black bands while the guest is smaller than the
        // view and light scrollbars while it is larger).
        bool ViewLooksReady()
        {
            if (view == IntPtr.Zero) return true;
            N.RECT r; N.GetWindowRect(view, out r);
            int w = r.Right - r.Left, h = r.Bottom - r.Top;
            if (w < 64 || h < 64) return true;
            const int t = 4;
            var strips = new[]
            {
                new Rectangle(r.Left, r.Top + 2, w, t), new Rectangle(r.Left, r.Bottom - 2 - t, w, t),
                new Rectangle(r.Left + 2, r.Top, t, h), new Rectangle(r.Right - 2 - t, r.Top, t, h),
            };
            try
            {
                foreach (Rectangle st in strips)
                {
                    using (var bmp = new Bitmap(st.Width, st.Height))
                    {
                        using (Graphics g = Graphics.FromImage(bmp)) g.CopyFromScreen(st.Location, Point.Empty, st.Size);
                        int black = 0, total = 0;
                        bool horizontal = st.Width > st.Height;
                        int len = horizontal ? st.Width : st.Height;
                        for (int i = 0; i < len; i += 6)
                        {
                            Color c = horizontal ? bmp.GetPixel(i, t / 2) : bmp.GetPixel(t / 2, i);
                            total++;
                            if (c.R < 6 && c.G < 6 && c.B < 6) black++;
                            else if (c.R > 150 && c.G > 150 && c.B > 150) black++;   // VMware scrollbars: old, larger size
                        }
                        if (black * 2 > total) return false;
                    }
                }
            }
            catch { return true; }
            return true;
        }


        // Lift the snapshot once the guest reports the size we sent and the view has looked ready on
        // three checks in a row (3 s at most). For a moment after, the view is still watched: if it
        // turns black again (VMware redrawing late), the last good picture covers it once more.
        int readyStreak;
        bool recovering;
        Bitmap goodPicture;
        DateTime liftedAt = DateTime.MinValue;

        void Lift()
        {
            if (goodPicture != null) goodPicture.Dispose();
            goodPicture = CaptureView();
            liftedAt = DateTime.Now;
            snap.FadeOut();
            snapHideAt = DateTime.MaxValue;
            recovering = false;
        }

        void StepTransition()
        {
            if (!snap.Visible)
            {
                if (goodPicture == null || inSizeMove || start.Visible || dormant || WindowState == FormWindowState.Minimized) return;
                if ((DateTime.Now - liftedAt).TotalMilliseconds > 800) { goodPicture.Dispose(); goodPicture = null; return; }
                if (ViewLooksReady()) return;
                Log.Write("view went dark after the transition: covered again");
                if (snap.Owner != this) snap.Owner = this;
                Bitmap bmp = goodPicture; goodPicture = null;
                snap.ShowPicture(bmp, new Rectangle(stage.PointToScreen(Point.Empty), stage.ClientSize));
                snapSince = DateTime.Now; snapHideAt = DateTime.MaxValue;
                readyStreak = 0; recovering = true;
                return;
            }
            if (inSizeMove) { snapSince = DateTime.Now; readyStreak = 0; return; }
            if (snap.Fading) return;
            if ((DateTime.Now - snapSince).TotalSeconds > 3) { Log.Write("transition: lifted after 3 s"); Lift(); return; }
            bool answered;
            if (recovering) answered = true;
            else if (bridge != null && bridge.Connected)
                answered = appliedSize == wantSize && sentSize == wantSize && appliedAt > snapSince;
            else
            {
                if (appliedProbe != null && Vmrun.Done(appliedProbe))
                {
                    string applied = Vmrun.Output(appliedProbe);
                    appliedProbe = null;
                    if (applied == sentSize && sentSize == wantSize) vmrunApplied = true;
                }
                if (!vmrunApplied && appliedProbe == null && sentSize == wantSize && sizeWriter == null && lastSizeError == "")
                    appliedProbe = vm.Read("larp.applied");
                answered = vmrunApplied;
                if (answered && appliedAt < snapSince) appliedAt = DateTime.Now;
            }
            if (!answered) { readyStreak = 0; return; }
            double since = (DateTime.Now - (recovering ? snapSince : appliedAt)).TotalMilliseconds;
            if (since < 50) return;
            readyStreak = ViewLooksReady() ? readyStreak + 1 : 0;
            if (readyStreak >= 3 || since > 1500) { if (readyStreak < 3) Log.Write("transition: lifted without a ready view"); Lift(); }
        }

        bool vmrunApplied;

        // Clipboard: Windows -> guest when this window gets focus, guest -> Windows when it loses it.
        protected override void OnActivated(EventArgs e)
        {
            base.OnActivated(e);
            if (frame == IntPtr.Zero || closing) return;
            uint seq = N.GetClipboardSequenceNumber();
            if (seq == clipSeq) return;
            clipSeq = seq;
            string text;
            try { text = Clipboard.GetText(); } catch { return; }
            if (string.IsNullOrEmpty(text) || text == clipFromGuest || text.Length > 24000) return;
            var p = vm.Write("larp.hostclip", Convert.ToBase64String(Encoding.UTF8.GetBytes(text)));
            if (p != null) p.Dispose();
        }

        protected override void OnDeactivate(EventArgs e)
        {
            base.OnDeactivate(e);
            if (frame == IntPtr.Zero || closing) return;
            ReadGuestClipboard();
        }

        // One read at a time; its result is handled on the UI thread when vmrun is done.
        void ReadGuestClipboard()
        {
            if (!Vmrun.Done(clipReader)) return;
            Process p = vm.Read("larp.clip");
            clipReader = p;
            if (p == null) return;
            var t = new System.Windows.Forms.Timer { Interval = 50 };
            t.Tick += delegate
            {
                if (!Vmrun.Done(p)) return;
                t.Stop(); t.Dispose();
                if (clipReader == p) clipReader = null;
                string b64 = Vmrun.Output(p);
                string text;
                try { text = Encoding.UTF8.GetString(Convert.FromBase64String(b64)); }
                catch { clipPrime = false; return; }
                if (clipPrime) { clipPrime = false; clipFromGuest = text; return; }
                if (string.IsNullOrEmpty(text) || text == clipFromGuest) return;
                clipFromGuest = text;
                try { Clipboard.SetText(text); clipSeq = N.GetClipboardSequenceNumber(); } catch { }
            };
            t.Start();
        }

        // F11: full screen (borderless, whole monitor) and back.
        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.F11) { ToggleFullscreen(); e.Handled = true; }
        }

        // Done with the Win32 window styles: changing FormBorderStyle may recreate the window, which
        // would destroy the VM view parented to it.
        public void ToggleFullscreen()
        {
            if (!fullscreen)
            {
                normalState = WindowState;
                if (WindowState != FormWindowState.Normal) WindowState = FormWindowState.Normal;
                normalBounds = Bounds;
                long st = N.Style(Handle);
                N.SetWindowLongPtr(Handle, N.GWL_STYLE, new IntPtr(st & ~(N.WS_CAPTION | N.WS_THICKFRAME)));
                Rectangle b = Screen.FromControl(this).Bounds;
                N.SetWindowPos(Handle, IntPtr.Zero, b.X, b.Y, b.Width, b.Height, N.SWP_FRAMECHANGED | N.SWP_NOZORDER);
                fullscreen = true;
            }
            else
            {
                long st = N.Style(Handle);
                N.SetWindowLongPtr(Handle, N.GWL_STYLE, new IntPtr(st | N.WS_CAPTION | N.WS_THICKFRAME));
                N.SetWindowPos(Handle, IntPtr.Zero, normalBounds.X, normalBounds.Y, normalBounds.Width, normalBounds.Height, N.SWP_FRAMECHANGED | N.SWP_NOZORDER);
                if (normalState == FormWindowState.Maximized) WindowState = FormWindowState.Maximized;
                fullscreen = false;
                TitleColours();
            }
            Fit();
        }

        // Closing: hide at once; suspend the VM, give Workstation its view back and close it, then exit.
        // Closing the window is like closing a laptop lid: the VM is paused at once (instant) and the
        // app waits, hidden; opening LARP Full again within DormantMinutes brings the desktop back
        // instantly. After that, or when Windows shuts down, the VM is suspended to disk (minutes
        // with 8 GB of guest memory) and the app exits.
        const int DormantMinutes = 15;
        bool dormant, resuming;
        System.Windows.Forms.Timer dormantTimer;

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (finished) { base.OnFormClosing(e); return; }
            e.Cancel = true;
            if (closing) return;
            if (e.CloseReason == CloseReason.UserClosing && frame != IntPtr.Zero && view != IntPtr.Zero && !start.Visible)
            {
                if (!dormant) GoDormant();
                return;
            }
            Shutdown();
        }

        void GoDormant()
        {
            SaveWindow();
            dormant = true;
            EndTransition();
            Hide();
            Log.Write("closed: VM paused, waiting " + DormantMinutes + " min before suspending it");
            RunApart("pause " + vm.Q(vm.Vmx));
            if (dormantTimer == null)
            {
                dormantTimer = new System.Windows.Forms.Timer { Interval = DormantMinutes * 60000 };
                dormantTimer.Tick += delegate { dormantTimer.Stop(); Log.Write("dormant time over"); Shutdown(); };
            }
            dormantTimer.Start();
        }

        // Another launch of LARP Full asked to show this one.
        public void Wake()
        {
            if (closing) return;
            if (dormant)
            {
                // Behind the start screen until the VM really runs again (VMware draws a "paused"
                // overlay on the view until then).
                dormantTimer.Stop();
                dormant = false;
                resuming = true;
                if (view != IntPtr.Zero) N.ShowWindow(view, 0);
                start.Visible = true; start.BringToFront();
                start.SetStatus("Resuming");
                Show();
                if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
                Fit();
                var clock = Stopwatch.StartNew();
                var t = new Thread(delegate()
                {
                    string o = vm.Run("unpause " + vm.Q(vm.Vmx), 60000);
                    Thread.Sleep(300);
                    BeginInvoke(new MethodInvoker(delegate
                    {
                        Log.Write("reopened in " + clock.Elapsed.TotalSeconds.ToString("0.0") + " s" + (o.Length > 0 ? " (" + o + ")" : ""));
                        resuming = false;
                        if (closing || dormant) return;
                        if (o.IndexOf("not powered on", StringComparison.OrdinalIgnoreCase) >= 0)
                        {
                            // Shut down while LARP Full was closed: start it afresh.
                            Log.Write("the VM was off: starting it");
                            ReleaseWorkstation();
                            offCount = 0;
                            Begin();
                            return;
                        }
                        Fit();
                        if (view != IntPtr.Zero)
                        {
                            N.ShowWindow(view, 5);
                            N.SetWindowPos(view, IntPtr.Zero, 0, 0, 0, 0, N.SWP_NOMOVE | N.SWP_NOSIZE | N.SWP_NOACTIVATE);
                        }
                        start.Visible = false;
                    }));
                });
                t.IsBackground = true; t.Start();
            }
            else if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal;
            Activate();
            N.SetForegroundWindow(Handle);
        }

        void RunApart(string args)
        {
            var t = new Thread(delegate() { string o = vm.Run(args, 60000); if (o.Length > 0) Log.Write("vmrun " + args.Split(' ')[0] + ": " + o); });
            t.IsBackground = true; t.Start();
        }

        void Shutdown()
        {
            if (closing) return;
            closing = true;
            if (dormantTimer != null) dormantTimer.Stop();
            if (!dormant) SaveWindow();
            bool wasPaused = dormant;
            tick.Stop();
            EndTransition();
            Hide();
            Log.Write("closing");
            IntPtr f = frame, v = view, vp = viewParent;
            Thread starting = frame == IntPtr.Zero ? startThread : null;
            // Whatever happens below, this process ends within 3 minutes.
            var watchdog = new Thread(delegate() { Thread.Sleep(180000); Log.Write("closing took too long, exiting"); Environment.Exit(1); });
            watchdog.IsBackground = true; watchdog.Start();
            var t = new Thread(delegate()
            {
                var clock = Stopwatch.StartNew();
                // Closed while starting: let the start finish, then the VM's Workstation window is
                // the parked one that shows it (still hidden).
                if (starting != null) starting.Join(60000);
                if (f == IntPtr.Zero)
                {
                    foreach (IntPtr c in N.Frames())
                        if (N.Txt(c).IndexOf(vmName, StringComparison.OrdinalIgnoreCase) >= 0) { f = c; break; }
                }
                if (f != IntPtr.Zero)
                {
                    if (wasPaused) vm.Run("unpause " + vm.Q(vm.Vmx), 30000);
                    vm.Run("writeVariable " + vm.Q(vm.Vmx) + " guestVar larp.size none", 20000);
                    string output = vm.Run("suspend " + vm.Q(vm.Vmx), 150000);
                    Log.Write("suspend " + (output.Length > 0 ? "(" + output + ") " : "") + "after " + clock.Elapsed.TotalSeconds.ToString("0.0") + " s");
                    if (v != IntPtr.Zero && vp != IntPtr.Zero && N.IsWindow(v)) N.SetParent(v, vp);
                    if (N.IsWindow(f))
                    {
                        N.PostMessage(f, N.WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
                        for (int i = 0; i < 100 && N.IsWindow(f); i++) Thread.Sleep(100);
                        if (N.IsWindow(f)) Log.Write("Workstation did not close");
                    }
                }
                BeginInvoke(new MethodInvoker(delegate { Unpark(); finished = true; Close(); }));
            });
            t.IsBackground = false; t.Start();
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            if (hook != IntPtr.Zero) N.UnhookWinEvent(hook);
            if (hook2 != IntPtr.Zero) N.UnhookWinEvent(hook2);
            if (bridge != null) bridge.Stop = true;
            Log.Write("closed");
            base.OnFormClosed(e);
        }
    }

    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            try { N.SetProcessDpiAwarenessContext(new IntPtr(-4)); } catch { }   // same pixels as VMware
            string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LARP");
            Directory.CreateDirectory(dir);
            Log.Path = Path.Combine(dir, "full.log");
            try { if (File.Exists(Log.Path) && new FileInfo(Log.Path).Length > 1000000) File.Delete(Log.Path); } catch { }

            // Never the .NET crash dialog: log unexpected errors and keep going.
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
            Application.ThreadException += delegate(object sender, ThreadExceptionEventArgs e) { Log.Write("unexpected: " + e.Exception); };
            AppDomain.CurrentDomain.UnhandledException += delegate(object sender, UnhandledExceptionEventArgs e) { Log.Write("fatal: " + e.ExceptionObject); };
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            // One LARP Full: a second launch asks the running one to show itself (open, or dormant
            // after its window was closed) and exits. If it does not show within 3 s it is shutting
            // down (suspending the VM): this one opens and waits for it visibly.
            bool createdEvent;
            var showEvent = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\LarpFull.Show", out createdEvent);
            var previous = new List<Process>();
            int me = Process.GetCurrentProcess().Id;
            foreach (Process p in Process.GetProcessesByName(Process.GetCurrentProcess().ProcessName))
                if (p.Id != me) previous.Add(p);
            if (previous.Count > 0)
            {
                foreach (Process p in previous) N.AllowSetForegroundWindow((uint)p.Id);
                showEvent.Set();
                for (int i = 0; i < 30; i++)
                {
                    foreach (Process p in previous)
                    {
                        try { p.Refresh(); if (!p.HasExited && p.MainWindowHandle != IntPtr.Zero) return; } catch { }
                    }
                    Thread.Sleep(100);
                }
                showEvent.Reset();
            }

            string vmx = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), @"Virtual Machines\LARP Full Arch\LARP Full Arch.vmx");
            for (int i = 0; i + 1 < args.Length; i++) if (args[i] == "--vmx") vmx = args[i + 1];

            string vmrun = Vmrun.Find();
            if (vmrun == null) { MessageBox.Show("VMware Workstation is not installed.", "LARP Full", MessageBoxButtons.OK, MessageBoxIcon.Error); return; }
            if (!File.Exists(vmx)) { MessageBox.Show("The LARP Full virtual machine was not found:\n" + vmx, "LARP Full", MessageBoxButtons.OK, MessageBoxIcon.Error); return; }

            var window = new FullWindow(new Vmrun(vmrun, vmx), previous);
            var listener = new Thread(delegate()
            {
                while (true)
                {
                    showEvent.WaitOne();
                    try { window.BeginInvoke(new MethodInvoker(window.Wake)); } catch { }
                }
            });
            listener.IsBackground = true;
            window.HandleCreated += delegate { if (!listener.IsAlive) listener.Start(); };
            Application.Run(window);
            GC.KeepAlive(showEvent);
        }
    }
}
