// LARP.exe: what its window shows and says before the desktop is there - the start screen (also the
// error screen), LARP's words in French or English, and the few Windows calls the window needs.
// Compiled with LarpView.cs by build-viewer.ps1 (C# 5: no SDK needed).

using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Windows.Forms;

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

    static class N
    {
        [DllImport("user32.dll")] static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
        [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
        [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
        [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h);

        public const int GWL_STYLE = -16;
        public const long WS_CAPTION = 0x00C00000L, WS_THICKFRAME = 0x00040000L;
        public const uint SWP_NOZORDER = 0x4, SWP_FRAMECHANGED = 0x20;

        public static long Style(IntPtr h) { return GetWindowLongPtr(h, GWL_STYLE).ToInt64(); }
        public static void Dwm(IntPtr h, int attr, int value) { try { DwmSetWindowAttribute(h, attr, ref value, 4); } catch { } }
        public static float ScaleOf(IntPtr h)
        {
            try { uint d = GetDpiForWindow(h); return d == 0 ? 1f : d / 96f; } catch { return 1f; }
        }
    }

    // The start screen: blurred Jade & Tide wallpaper, logo, name, current step and an animated bar.
    // In error mode it shows the problem and two buttons instead of the bar.
    class StartScreen : Control
    {
        Image wallpaper, logo;
        Bitmap background;            // wallpaper scaled, softened and darkened for the current size
        public string Status = "Starting";
        public string Title = "LARP";   // the name drawn under the logo
        public string Error;          // null: normal mode
        readonly Stopwatch clock = Stopwatch.StartNew();
        readonly System.Windows.Forms.Timer anim = new System.Windows.Forms.Timer();
        public readonly Button Retry = new Button(), Close = new Button();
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
                b.FlatStyle = FlatStyle.Flat;
                b.FlatAppearance.BorderColor = Gold;
                b.FlatAppearance.MouseOverBackColor = Color.FromArgb(0x1f, 0x2a, 0x5a);
                b.BackColor = Color.FromArgb(0x12, 0x1d, 0x47);
                b.ForeColor = Pearl;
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
            Retry.Font = Close.Font = new Font("Segoe UI", 14 * s, FontStyle.Regular, GraphicsUnit.Pixel);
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
                    // "cover" crop, drawn tiny then scaled up: a cheap, smooth blur.
                    float k = Math.Max((float)Width / wallpaper.Width, (float)Height / wallpaper.Height);
                    int sw = Math.Max(1, Width / 12), sh = Math.Max(1, Height / 12);
                    using (var small = new Bitmap(sw, sh))
                    {
                        using (Graphics gs = Graphics.FromImage(small))
                        {
                            gs.InterpolationMode = InterpolationMode.HighQualityBilinear;
                            float dw = wallpaper.Width * k / 12f, dh = wallpaper.Height * k / 12f;
                            gs.DrawImage(wallpaper, (sw - dw) / 2f, (sh - dh) / 2f, dw, dh);
                        }
                        g.InterpolationMode = InterpolationMode.HighQualityBilinear;
                        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                        g.DrawImage(small, new Rectangle(-Width / 20, -Height / 20, Width + Width / 10, Height + Height / 10));
                    }
                }
                // Darken, more at the edges than at the centre.
                using (var veil = new SolidBrush(Color.FromArgb(150, Ink))) g.FillRectangle(veil, 0, 0, Width, Height);
                using (var path = new GraphicsPath())
                {
                    path.AddEllipse(-Width / 4, -Height / 4, Width * 3 / 2, Height * 3 / 2);
                    using (var pg = new PathGradientBrush(path))
                    {
                        pg.CenterColor = Color.FromArgb(0, Ink);
                        pg.SurroundColors = new[] { Color.FromArgb(170, Ink) };
                        g.FillRectangle(pg, 0, 0, Width, Height);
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
            g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
            float s = UiScale;
            int cx = Width / 2, cy = Height / 2;

            int ls = (int)(132 * s);
            var logoRect = new Rectangle(cx - ls / 2, cy - (int)(120 * s), ls, ls);
            // Soft hydro glow behind the logo.
            using (var path = new GraphicsPath())
            {
                var glow = Rectangle.Inflate(logoRect, (int)(70 * s), (int)(70 * s));
                path.AddEllipse(glow);
                using (var pg = new PathGradientBrush(path))
                {
                    pg.CenterColor = Color.FromArgb(70, Hydro);
                    pg.SurroundColors = new[] { Color.FromArgb(0, Hydro) };
                    g.FillEllipse(pg, glow);
                }
            }
            if (logo != null) g.DrawImage(logo, logoRect);

            var center = new StringFormat { Alignment = StringAlignment.Center };
            using (var title = new Font("Segoe UI Semibold", 26 * s, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var brush = new SolidBrush(Pearl))
                g.DrawString(Title, title, brush, new PointF(cx, cy + 26 * s), center);

            using (var font = new Font("Segoe UI", 14.5f * s, FontStyle.Regular, GraphicsUnit.Pixel))
            {
                if (Error != null)
                {
                    using (var brush = new SolidBrush(Silver))
                        g.DrawString(Error, font, brush, new RectangleF(cx - 260 * s, cy + 76 * s, 520 * s, 70 * s), center);
                    return;
                }
                using (var brush = new SolidBrush(Mist))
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
}
