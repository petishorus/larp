// Nakaniwa.exe: what its window shows and says before the desktop is there - the start screen (also the
// error screen), Nakaniwa's words in French or English, and the few Windows calls the window needs.
// Compiled with NakaniwaView.cs by build-viewer.ps1 (C# 5: no SDK needed).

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

namespace Nakaniwa
{
    // Nakaniwa's words in French or English: the language chosen in Nakaniwa Setup (%LOCALAPPDATA%\Nakaniwa\language,
    // "fr" or "en"), else Windows' display language or formats (as Nakaniwa Setup does)
    static class Words
    {
        public static readonly bool Fr = Pick();
        static bool Pick()
        {
            try
            {
                string f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Nakaniwa\language");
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
        public string Title = "Nakaniwa";   // the name drawn under the logo
        public string Error;          // null: normal mode
        public string Detail = "";    // under the buttons of an error: what Linux said, where the log is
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
            wallpaper = LoadImage("Nakaniwa.wallpaper.jpg");
            logo = LoadImage("Nakaniwa.logo.png");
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
        public void SetError(string error, string detail) { Error = error; Detail = detail; ShowButtons(true); Invalidate(); }

        void ShowButtons(bool on)
        {
            Retry.Visible = on; Close.Visible = on;
            if (on) { anim.Stop(); LayoutButtons(); } else anim.Start();
        }

        const int ErrorUp = 84;       // an error has more to say: everything moves up to leave room under the buttons

        void LayoutButtons()
        {
            float s = UiScale;
            int bw = (int)(120 * s), bh = (int)(36 * s), gap = (int)(14 * s), y = Height / 2 + (int)((130 - ErrorUp) * s);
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
            int cx = Width / 2, cy = Height / 2 - (Error != null ? (int)(ErrorUp * s) : 0);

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
                    using (var small = new Font("Segoe UI", 12 * s, FontStyle.Regular, GraphicsUnit.Pixel))
                    using (var brush = new SolidBrush(Color.FromArgb(205, Silver)))
                    using (var fit = new StringFormat { Alignment = StringAlignment.Center, Trimming = StringTrimming.EllipsisWord })
                    using (var panel = new SolidBrush(Color.FromArgb(150, Ink)))
                    {
                        float w = Math.Min(660 * s, Width - 60 * s), top = cy + 190 * s;
                        float h = Math.Min(g.MeasureString(Detail, small, new SizeF(w, 4000), fit).Height, Height - top - 34 * s);
                        if (h > 0)
                        {
                            FillRound(g, panel, Rectangle.Round(new RectangleF(cx - w / 2 - 16 * s, top - 11 * s, w + 32 * s, h + 22 * s)), (int)(20 * s));
                            g.DrawString(Detail, small, brush, new RectangleF(cx - w / 2, top, w, h), fit);
                        }
                    }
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

        static void FillRound(Graphics g, Brush b, Rectangle r) { FillRound(g, b, r, r.Height); }
        static void FillRound(Graphics g, Brush b, Rectangle r, int d)
        {
            d = Math.Max(1, Math.Min(d, r.Height));
            using (var p = new GraphicsPath())
            {
                p.AddArc(r.Left, r.Top, d, d, 180, 90);
                p.AddArc(r.Right - d, r.Top, d, d, 270, 90);
                p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
                p.AddArc(r.Left, r.Bottom - d, d, d, 90, 90);
                p.CloseFigure();
                g.FillPath(b, p);
            }
        }
    }
}
