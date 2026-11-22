// WSL Desktop — window frame for the WSLg transport.
// WSLg shows the desktop as a borderless window. This frame (a normal Windows window owned by
// the launcher) draws a slim dark title bar with the icon, the title and three buttons, gives
// native moving, snapping and resizing, and keeps the desktop window glued inside it.
// The desktop window is "owned" by the frame, so it stays on top of it and has no taskbar button.
using System;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

public class WsldFrame : Form
{
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtr")] static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll")] static extern bool ReleaseCapture();
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int s);

    readonly string title; readonly int sc; readonly Process session; readonly string distro;
    IntPtr desk = IntPtr.Zero;
    int bar, border;
    bool full, keysWere;
    Rectangle restore;
    readonly Panel top; readonly Label caption; readonly Label bMin, bFull, bClose;
    readonly Timer timer;
    public bool Ended;

    static readonly Color Bg = Color.FromArgb(13, 17, 23), Fg = Color.FromArgb(201, 209, 217),
                          Hover = Color.FromArgb(38, 44, 54), CloseHover = Color.FromArgb(196, 43, 28),
                          Edge = Color.FromArgb(48, 54, 61);

    public WsldFrame(string title, string iconPath, int scale, int width, int height, bool startFull, int sessionPid, string distro)
    {
        this.title = title; sc = Math.Max(1, scale); this.distro = distro;
        session = Process.GetProcessById(sessionPid);
        bar = 34 * sc; border = 4 * sc;
        Text = title; FormBorderStyle = FormBorderStyle.None; BackColor = Bg;
        StartPosition = FormStartPosition.Manual; DoubleBuffered = true;
        try { Icon = new Icon(iconPath); } catch { }
        Padding = new Padding(border);
        var wa = Screen.PrimaryScreen.WorkingArea;
        width = Math.Min(width, wa.Width); height = Math.Min(height + bar, wa.Height);
        Bounds = new Rectangle(wa.X + (wa.Width - width) / 2, wa.Y + (wa.Height - height) / 2, width, height);
        restore = Bounds; full = startFull;

        top = new Panel { Dock = DockStyle.Top, Height = bar, BackColor = Bg };
        Controls.Add(top);
        var fnt = new Font("Segoe UI", 9f);
        var ico = new PictureBox { Image = Icon != null ? new Icon(Icon, 16 * sc, 16 * sc).ToBitmap() : null,
            SizeMode = PictureBoxSizeMode.Zoom, Size = new Size(16 * sc, 16 * sc), Location = new Point(10 * sc, (bar - 16 * sc) / 2) };
        caption = new Label { Text = title, ForeColor = Fg, Font = fnt, AutoSize = true, BackColor = Color.Transparent,
            Location = new Point(34 * sc, (bar - 18 * sc) / 2) };
        bClose = Btn("", true); bFull = Btn("", false); bMin = Btn("", false);
        top.Controls.Add(bMin); top.Controls.Add(bFull); top.Controls.Add(bClose);
        top.Controls.Add(ico); top.Controls.Add(caption);
        bMin.Click += (s, e) => WindowState = FormWindowState.Minimized;
        bFull.Click += (s, e) => ToggleFull();
        bClose.Click += (s, e) => CloseSession();
        foreach (Control c in new Control[] { top, ico, caption }) {
            c.MouseDown += (s, e) => { if (e.Button == MouseButtons.Left && e.Clicks == 1) DragMove(); };
            c.DoubleClick += (s, e) => ToggleFull();
        }

        LocationChanged += (s, e) => Glue(); SizeChanged += (s, e) => { Glue(); if (WindowState == FormWindowState.Minimized && desk != IntPtr.Zero) ShowWindow(desk, 0); };
        Activated += (s, e) => { if (desk != IntPtr.Zero) { ShowWindow(desk, 8); Glue(); SetForegroundWindow(desk); } };

        timer = new Timer { Interval = 30 };
        timer.Tick += Tick; timer.Start();
    }

    Label Btn(string glyph, bool isClose)
    {
        var b = new Label { Text = glyph, Font = new Font("Segoe Fluent Icons", 8f), ForeColor = Fg, BackColor = Bg,
            TextAlign = ContentAlignment.MiddleCenter, Dock = DockStyle.Right, Width = 46 * sc, Cursor = Cursors.Default };
        if (b.Font.Name != "Segoe Fluent Icons") b.Font = new Font("Segoe MDL2 Assets", 8f);
        b.MouseEnter += (s, e) => b.BackColor = isClose ? CloseHover : Hover;
        b.MouseLeave += (s, e) => b.BackColor = Bg;
        return b;
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        int dark = 1; DwmSetWindowAttribute(Handle, 20, ref dark, 4);        // dark mode
        int round = 2; DwmSetWindowAttribute(Handle, 33, ref round, 4);     // Windows 11 rounded corners
    }

    // Native resizing on the edges, native move on the title bar
    protected override void WndProc(ref Message m)
    {
        const int WM_NCHITTEST = 0x84;
        if (m.Msg == WM_NCHITTEST && !full) {
            var p = PointToClient(new Point((short)(m.LParam.ToInt64() & 0xFFFF), (short)((m.LParam.ToInt64() >> 16) & 0xFFFF)));
            int g = border + 2 * sc; bool l = p.X < g, r = p.X >= Width - g, t = p.Y < g, b = p.Y >= Height - g;
            int hit = t && l ? 13 : t && r ? 14 : b && l ? 16 : b && r ? 17 : l ? 10 : r ? 11 : t ? 12 : b ? 15 : 0;
            if (hit != 0) { m.Result = (IntPtr)hit; return; }
        }
        base.WndProc(ref m);
    }

    void DragMove()
    {
        if (full) return;
        ReleaseCapture(); SendMessage(Handle, 0xA1, (IntPtr)2, IntPtr.Zero);   // WM_NCLBUTTONDOWN, HTCAPTION
    }

    // Keeps the desktop window exactly inside the frame
    void Glue()
    {
        if (desk == IntPtr.Zero || WindowState == FormWindowState.Minimized) return;
        int t = full ? 0 : bar + border, b = full ? 0 : border;
        SetWindowPos(desk, IntPtr.Zero, Left + b, Top + t, Width - 2 * b, Height - t - b, 0x0010 | 0x0004 | 0x0200);
    }

    public void ToggleFull()
    {
        full = !full;
        if (full) {
            restore = Bounds; top.Visible = false; Padding = new Padding(0);
            Bounds = Screen.FromHandle(Handle).Bounds;
        } else {
            top.Visible = true; Padding = new Padding(border); Bounds = restore;
        }
        bFull.Text = full ? "" : "";
        Glue();
        // WSLg sometimes lags behind the first resize: settle it again shortly after
        var t2 = new Timer { Interval = 250 }; int n = 0;
        t2.Tick += (s, e) => { Glue(); if (++n >= 3) { t2.Stop(); t2.Dispose(); } }; t2.Start();
        if (desk != IntPtr.Zero) SetForegroundWindow(desk);
    }

    void CloseSession()
    {
        try {
            Process.Start(new ProcessStartInfo("wsl.exe", "-d " + distro + " -e /usr/bin/pkill -x Xephyr")
                { CreateNoWindow = true, UseShellExecute = false }).WaitForExit(3000);
        } catch { }
        try { if (!session.HasExited) session.Kill(); } catch { }
    }

    IntPtr FindDesktop()
    {
        IntPtr found = IntPtr.Zero; uint me = (uint)Process.GetCurrentProcess().Id;
        EnumWindows((h, l) => {
            if (!IsWindowVisible(h)) return true;
            uint pid; GetWindowThreadProcessId(h, out pid); if (pid == me) return true;
            var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
            if (sb.ToString().StartsWith(title)) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    void Tick(object s, EventArgs e)
    {
        if (session.HasExited || (desk != IntPtr.Zero && !IsWindow(desk))) { Ended = true; timer.Stop(); Close(); return; }
        if (desk == IntPtr.Zero) {
            desk = FindDesktop();
            if (desk != IntPtr.Zero) {
                SetWindowLongPtr(desk, -8, Handle);        // owned by the frame: above it, no own taskbar button
                if (full) { full = false; ToggleFull(); } else Glue();
                SetForegroundWindow(desk);
            }
            return;
        }
        // Ctrl+Alt+F (when the desktop or the frame is in front)
        var fg = GetForegroundWindow();
        bool keys = (fg == desk || fg == Handle) && (GetAsyncKeyState(0x11) & 0x8000) != 0
                    && (GetAsyncKeyState(0x12) & 0x8000) != 0 && (GetAsyncKeyState(0x46) & 0x8000) != 0;
        if (keys && !keysWere) ToggleFull();
        keysWere = keys;
    }
}
