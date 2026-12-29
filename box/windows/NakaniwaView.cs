// NakaniwaView: the Windows half of the Nakaniwa WSL viewer prototype (docs/wsl-gpu/viewer.md).
//
// Shows a Hyprland output that runs headless on the GPU inside WSL, and sends the keyboard and
// mouse back. The Linux half is naka-stream (box/linux/naka-stream.c), started through
// wsl.exe by this program (session.sh).
//
//   transport  Hyper-V sockets (AF_HYPERV): this program listens on the WSL VM, naka-stream
//              connects to the host over vsock (the other direction needs administrator rights).
//              One control connection (input, size) and N data connections (frame stripes).
//   display    Direct3D 11, flip-model swap chain, maximum frame latency 1. Stripes (LZ4 or raw
//              BGRA) are decoded by one thread per connection and uploaded into a persistent
//              texture that is copied to the back buffer and presented at once (sync interval 0).
//   keyboard   low-level hook while the window is in front: Windows scan codes become Linux key
//              codes, so the layout is applied on the Linux side: the window tells naka-stream
//              which one Windows uses (AZERTY, QWERTY…, as xkb names), at start, when it comes back
//              in front and when Windows changes it; the Windows key goes to Hyprland, not to the
//              Start menu; AltGr's fake Left Ctrl is dropped.
//   mouse      absolute position in window pixels, buttons, both wheels.
//   --bench    measures key -> screen latency and images/s, writes a report, exits.
//
// Built by build-viewer.ps1 with the C# compiler of the .NET Framework (C# 5): no SDK needed.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace NakaniwaView
{
    // ---- Hyper-V socket endpoint ------------------------------------------------------------------
    class HvEndPoint : EndPoint
    {
        public const AddressFamily HV = (AddressFamily)34;
        readonly Guid vm, service;
        public HvEndPoint(Guid vm, Guid service) { this.vm = vm; this.service = service; }
        public static Guid ServiceForPort(int port)
        {
            return new Guid(port.ToString("x8") + "-facb-11e6-bd58-64006a7986d3");
        }
        public override AddressFamily AddressFamily { get { return HV; } }
        public override SocketAddress Serialize()
        {
            var a = new SocketAddress(HV, 36);
            byte[] v = vm.ToByteArray(), s = service.ToByteArray();
            for (int i = 0; i < 16; i++) { a[4 + i] = v[i]; a[20 + i] = s[i]; }
            return a;
        }
        public override EndPoint Create(SocketAddress sa) { return new HvEndPoint(vm, service); }
    }

    // ---- Direct3D 11 through raw COM vtables ------------------------------------------------------
    static class D3D
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct SwapChainDesc
        {
            public uint Width, Height, RefreshNum, RefreshDen, Format, ScanlineOrdering, Scaling;
            public uint SampleCount, SampleQuality, BufferUsage, BufferCount;
            public IntPtr OutputWindow;
            public int Windowed;
            public uint SwapEffect, Flags;
        }
        [StructLayout(LayoutKind.Sequential)]
        public struct Texture2DDesc
        {
            public uint Width, Height, MipLevels, ArraySize, Format, SampleCount, SampleQuality;
            public uint Usage, BindFlags, CPUAccessFlags, MiscFlags;
        }
        [StructLayout(LayoutKind.Sequential)]
        public struct Box { public uint Left, Top, Front, Right, Bottom, Back; }

        [DllImport("d3d11.dll")]
        public static extern int D3D11CreateDeviceAndSwapChain(IntPtr adapter, int driverType, IntPtr software,
            uint flags, IntPtr featureLevels, uint numLevels, uint sdk, ref SwapChainDesc desc,
            out IntPtr swapChain, out IntPtr device, out int level, out IntPtr context);

        public const uint FORMAT_B8G8R8A8 = 87;
        public static readonly Guid IID_Texture2D = new Guid("6f15aaf2-d208-4e89-9ab4-489535d34f9c");
        public static readonly Guid IID_DXGIDevice1 = new Guid("77db970f-6276-48ba-ba28-070143b4392c");

        static IntPtr Fn(IntPtr obj, int index)
        {
            return Marshal.ReadIntPtr(Marshal.ReadIntPtr(obj), index * IntPtr.Size);
        }
        static T F<T>(IntPtr obj, int index) where T : class
        {
            return (T)(object)Marshal.GetDelegateForFunctionPointer(Fn(obj, index), typeof(T));
        }

        delegate int QIFn(IntPtr self, ref Guid iid, out IntPtr obj);
        delegate uint ReleaseFn(IntPtr self);
        delegate int CreateTexture2DFn(IntPtr self, ref Texture2DDesc d, IntPtr init, out IntPtr tex);
        delegate int CreateRTVFn(IntPtr self, IntPtr res, IntPtr desc, out IntPtr rtv);
        delegate int SetMaxLatencyFn(IntPtr self, uint n);
        delegate void UpdateSubresourceFn(IntPtr self, IntPtr dst, uint sub, ref Box box, IntPtr src, uint pitch, uint depthPitch);
        delegate void CopySubresourceRegionFn(IntPtr self, IntPtr dst, uint dstSub, uint x, uint y, uint z, IntPtr src, uint srcSub, ref Box box);
        delegate void ClearRTVFn(IntPtr self, IntPtr rtv, float[] color);
        delegate int PresentFn(IntPtr self, uint sync, uint flags);
        delegate int GetBufferFn(IntPtr self, uint index, ref Guid iid, out IntPtr surface);
        delegate int ResizeBuffersFn(IntPtr self, uint count, uint w, uint h, uint format, uint flags);

        public static void Release(IntPtr o) { if (o != IntPtr.Zero) F<ReleaseFn>(o, 2)(o); }
        public static IntPtr QI(IntPtr o, Guid iid)
        {
            IntPtr r; return F<QIFn>(o, 0)(o, ref iid, out r) == 0 ? r : IntPtr.Zero;
        }
        public static IntPtr CreateTexture2D(IntPtr dev, ref Texture2DDesc d)
        {
            IntPtr t; Check(F<CreateTexture2DFn>(dev, 5)(dev, ref d, IntPtr.Zero, out t), "CreateTexture2D"); return t;
        }
        public static IntPtr CreateRTV(IntPtr dev, IntPtr res)
        {
            IntPtr r; Check(F<CreateRTVFn>(dev, 9)(dev, res, IntPtr.Zero, out r), "CreateRenderTargetView"); return r;
        }
        public static void SetMaximumFrameLatency(IntPtr dev, uint n)
        {
            IntPtr d1 = QI(dev, IID_DXGIDevice1);
            if (d1 == IntPtr.Zero) return;
            F<SetMaxLatencyFn>(d1, 12)(d1, n); Release(d1);
        }
        // Delegates of the immediate context and swap chain, looked up once.
        public class Ctx
        {
            public IntPtr ctx, swap;
            UpdateSubresourceFn update; CopySubresourceRegionFn copy; ClearRTVFn clear;
            PresentFn present; GetBufferFn getBuffer; ResizeBuffersFn resize;
            public Ctx(IntPtr ctx, IntPtr swap)
            {
                this.ctx = ctx; this.swap = swap;
                update = F<UpdateSubresourceFn>(ctx, 48); copy = F<CopySubresourceRegionFn>(ctx, 46);
                clear = F<ClearRTVFn>(ctx, 50);
                present = F<PresentFn>(swap, 8); getBuffer = F<GetBufferFn>(swap, 9); resize = F<ResizeBuffersFn>(swap, 13);
            }
            public void Update(IntPtr dst, Box b, IntPtr src, uint pitch) { update(ctx, dst, 0, ref b, src, pitch, 0); }
            public void Copy(IntPtr dst, uint x, uint y, IntPtr src, Box b) { copy(ctx, dst, 0, x, y, 0, src, 0, ref b); }
            public void Clear(IntPtr rtv, float r, float g, float b) { clear(ctx, rtv, new float[] { r, g, b, 1 }); }
            public int Present(uint sync) { return present(swap, sync, 0); }
            public IntPtr BackBuffer()
            {
                Guid iid = IID_Texture2D; IntPtr t; Check(getBuffer(swap, 0, ref iid, out t), "GetBuffer"); return t;
            }
            public void Resize(uint w, uint h) { Check(resize(swap, 0, w, h, 0, 0), "ResizeBuffers"); }
        }
        public static void Check(int hr, string what)
        {
            if (hr < 0) throw new Exception(what + " failed: 0x" + hr.ToString("x8"));
        }
    }

    // ---- LZ4 block decoder -------------------------------------------------------------------------
    static unsafe class Lz4
    {
        // dst must have at least 8 spare bytes after dstLen (wild copies).
        public static int Decode(byte* src, int srcLen, byte* dst, int dstLen)
        {
            byte* ip = src, iend = src + srcLen, op = dst, oend = dst + dstLen;
            while (ip < iend)
            {
                int token = *ip++;
                int lit = token >> 4;
                if (lit == 15) { int b; do { b = *ip++; lit += b; } while (b == 255); }
                if (op + lit > oend || ip + lit > iend) throw new Exception("lz4: bad literal run");
                Buffer.MemoryCopy(ip, op, lit, lit);
                ip += lit; op += lit;
                if (ip >= iend) break;
                int offset = ip[0] | (ip[1] << 8); ip += 2;
                int ml = token & 15;
                if (ml == 15) { int b; do { b = *ip++; ml += b; } while (b == 255); }
                ml += 4;
                byte* m = op - offset;
                if (m < dst || op + ml > oend) throw new Exception("lz4: bad match");
                if (offset >= 8)
                {
                    byte* e = op + ml;
                    while (op < e) { *(ulong*)op = *(ulong*)m; op += 8; m += 8; }
                    op = e;
                }
                else
                {
                    for (int i = 0; i < ml; i++) op[i] = m[i];
                    op += ml;
                }
            }
            return (int)(op - dst);
        }
    }

    // ---- one data connection: receives and decodes stripes ----------------------------------------
    class Stripe
    {
        public uint Frame, Parts, FW, FH, X, Y, W, H;
        public byte[] Pixels = new byte[0];
        public long ReceivedTicks;
    }

    class DataStream
    {
        public readonly int Index, Gen;
        public readonly Socket Sock;
        public readonly AutoResetEvent Ready = new AutoResetEvent(false);
        public readonly AutoResetEvent Consumed = new AutoResetEvent(false);
        public Stripe Current;
        public long Bytes;
        public long DecodeTicks, BlockedTicks, Stripes;   // statistics (Viewer.RenderTimes)
        readonly Viewer viewer;

        public DataStream(int index, Socket s, Viewer v, int gen) { Index = index; Sock = s; viewer = v; Gen = gen; }

        public void Run()
        {
            var hdr = new byte[56];
            var comp = new byte[0];
            var stripes = new Stripe[] { new Stripe(), new Stripe() };
            int which = 0;
            try
            {
                while (true)
                {
                    Net.RecvAll(Sock, hdr, 56);
                    if (BitConverter.ToUInt32(hdr, 0) != 0x3146564C) throw new Exception("bad stripe magic");
                    var st = stripes[which]; which ^= 1;
                    st.Frame = BitConverter.ToUInt32(hdr, 4); st.Parts = BitConverter.ToUInt32(hdr, 8);
                    st.FW = BitConverter.ToUInt32(hdr, 12); st.FH = BitConverter.ToUInt32(hdr, 16);
                    st.X = BitConverter.ToUInt32(hdr, 20); st.Y = BitConverter.ToUInt32(hdr, 24);
                    st.W = BitConverter.ToUInt32(hdr, 28); st.H = BitConverter.ToUInt32(hdr, 32);
                    int raw = (int)BitConverter.ToUInt32(hdr, 36), cl = (int)BitConverter.ToUInt32(hdr, 40);
                    if (st.Pixels.Length < raw + 16) st.Pixels = new byte[raw + raw / 4 + 16];
                    if (cl == 0)
                    {
                        Net.RecvAll(Sock, st.Pixels, raw);
                        Bytes += raw;
                    }
                    else
                    {
                        if (comp.Length < cl) comp = new byte[cl + cl / 4];
                        Net.RecvAll(Sock, comp, cl);
                        Bytes += cl;
                        long d0 = Stopwatch.GetTimestamp();
                        unsafe
                        {
                            fixed (byte* s = comp) fixed (byte* d = st.Pixels)
                            {
                                if (Lz4.Decode(s, cl, d, raw) != raw) throw new Exception("lz4: short stripe");
                            }
                        }
                        Interlocked.Add(ref DecodeTicks, Stopwatch.GetTimestamp() - d0);
                    }
                    Bytes += 56;
                    st.ReceivedTicks = Stopwatch.GetTimestamp();
                    // Hand it to the renderer; decode the next one into the other buffer meanwhile,
                    // but never get two stripes ahead.
                    long b0 = Stopwatch.GetTimestamp();
                    if (Current != null) Consumed.WaitOne();
                    Interlocked.Add(ref BlockedTicks, Stopwatch.GetTimestamp() - b0);
                    Interlocked.Increment(ref Stripes);
                    Current = st;
                    Ready.Set();
                }
            }
            catch (Exception e) { viewer.Lost(Gen, "data connection " + Index + ": " + e.Message); }
        }
    }

    static class Net
    {
        public static void RecvAll(Socket s, byte[] b, int n)
        {
            int o = 0;
            while (o < n)
            {
                int r = s.Receive(b, o, n - o, SocketFlags.None);
                if (r <= 0) throw new Exception("connection closed");
                o += r;
            }
        }
    }

    // ---- the window ------------------------------------------------------------------------------
    class Viewer : Form
    {
        // options
        public string Distro = BuildInfo.Distro, Script = BuildInfo.Script, BenchOut = null, ExtraArgs = "";
        public bool BenchVncOnly, BenchKeys, BenchFull; public int VncFps;   // bench: only section 5 / only the key test; wayvnc's --max-fps
        public int Port = BuildInfo.Port, Streams = 4, ReqW = 0, ReqH = 0;
        public int DesktopW, DesktopH;              // size asked of Hyprland (the window's client area)
        public bool Launch = true;

        // state
        Process wsl;
        Socket ctrl;
        readonly object ctrlLock = new object();
        DataStream[] streams;
        int connectedStreams;
        Thread renderThread;
        volatile bool closing;
        uint refreshMhz;
        public uint RefreshMhzValue { get { return refreshMhz; } }
        volatile int pendingW, pendingH;           // back buffer size wanted by the UI
        readonly AutoResetEvent wake = new AutoResetEvent(false);
        // Reconnection: each connection of naka-stream is a generation; losing it (WSL restarted,
        // Hyprland or naka-stream gone, the PC woke up without the VM) starts everything again.
        volatile int gen;
        int reconnecting;
        readonly ManualResetEvent stopRender = new ManualResetEvent(false);
        readonly List<Socket> listeners = new List<Socket>();
        static StreamWriter log;

        // statistics, written by the render thread
        public readonly FrameStats St = new FrameStats();
        public readonly AutoResetEvent FrameEvent = new AutoResetEvent(false);
        public readonly List<string> LinuxLines = new List<string>();
        long statFrames, statBytes, statTicks;
        System.Windows.Forms.Timer titleTimer;

        public static void Log(string s)
        {
            string line = DateTime.Now.ToString("HH:mm:ss.fff") + " " + s;
            lock (typeof(Viewer)) { if (log != null) { log.WriteLine(line); log.Flush(); } }
        }

        // Nakaniwa (build-viewer.ps1 -Full, decisions 0014 and 0015): the app's own window (title, icon,
        // start screen, title bar colors of the rice, size kept, F11 full screen) around this
        // viewer. The start screen and the window helpers are in StartScreen.cs.
        public bool Full = BuildInfo.Full, Stats;
        Nakaniwa.StartScreen start;
        bool fullscreen;
        Rectangle normalBounds;
        FormWindowState normalState;
        volatile bool firstFrame;
        int titleBar = 0x0030120b, titleText = 0x00e9ded9, titleAccent = 0x006ab4d7;   // Jade & Tide, COLORREF

        public Viewer()
        {
            Text = "Nakaniwa - WSL GPU viewer (prototype)";
            BackColor = Color.Black;
            SetStyle(ControlStyles.Opaque | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);
            KeyPreview = false;
        }

        // ---------- startup ----------
        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            if (Full) FullWindow();
            else
            {
                var wa = Screen.FromControl(this).WorkingArea;
                int w = ReqW, h = ReqH;
                if (w == 0) { if (wa.Width >= 1960 && wa.Height >= 1140) { w = 1920; h = 1080; } else { w = 1280; h = 720; } }
                ClientSize = new Size(w, h);
                Location = new Point(wa.X + Math.Max(0, (wa.Width - Width) / 2), wa.Y + Math.Max(0, (wa.Height - Height) / 2));
            }
            dpi = WindowDpi();
            DesktopW = Align(ClientSize.Width); DesktopH = Align(ClientSize.Height);
            if (DesktopW < 64 || DesktopH < 64)
            {
                // Started minimized: the client area is 0x0; take the size it will have when restored.
                Size frame = SizeFromClientSize(Size.Empty);
                DesktopW = Align(Math.Max(640, RestoreBounds.Width - frame.Width));
                DesktopH = Align(Math.Max(400, RestoreBounds.Height - frame.Height));
            }
            refreshMhz = RefreshMhz();
            Log("window " + ClientSize.Width + "x" + ClientSize.Height + ", screen " + (refreshMhz / 1000.0) + " Hz");
            if (!Full || Stats)
            {
                titleTimer = new System.Windows.Forms.Timer { Interval = 1000 };
                titleTimer.Tick += delegate { UpdateTitle(); };
                titleTimer.Start();
            }
            var t = new Thread(Start) { IsBackground = true, Name = "start" };
            t.Start();
        }

        static string FullSettings { get { return Path.Combine(Path.GetDirectoryName(LogPath()), "full-wsl-window.txt"); } }

        void FullWindow()
        {
            Text = BuildInfo.Title;
            BackColor = Color.FromArgb(0x0b, 0x12, 0x30);
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            MinimumSize = new Size(640, 400);
            // Where "LARP Full.exe" opens: 70 % x 75 % of the screen, or the last place (its own file,
            // else the VM window's, so both open at the same place and size).
            Rectangle area = Screen.PrimaryScreen.WorkingArea;
            StartPosition = FormStartPosition.Manual;
            Bounds = new Rectangle(area.Left + area.Width * 15 / 100, area.Top + area.Height * 12 / 100, area.Width * 70 / 100, area.Height * 75 / 100);
            foreach (string file in new[] { FullSettings, Path.Combine(Path.GetDirectoryName(LogPath()), "full-window.txt") })
            {
                try
                {
                    string[] v = File.ReadAllText(file).Trim().Split(',');
                    var r = new Rectangle(int.Parse(v[0]), int.Parse(v[1]), int.Parse(v[2]), int.Parse(v[3]));
                    bool found = false;
                    foreach (Screen sc in Screen.AllScreens)
                        if (sc.WorkingArea.IntersectsWith(r) && r.Width >= 640 && r.Height >= 400) { Bounds = r; found = true; break; }
                    if (found && v.Length > 4 && v[4] == "max") WindowState = FormWindowState.Maximized;
                    if (found) break;
                }
                catch { }
            }
            start = new Nakaniwa.StartScreen { Dock = DockStyle.Fill, Title = BuildInfo.Title };
            start.Close.Click += delegate { Close(); };
            start.Retry.Click += delegate { Application.Restart(); };
            Controls.Add(start);
            start.BringToFront();
            start.SetStatus(Nakaniwa.Words.S("Starting Linux", "Démarrage de Linux"));
        }

        void SaveWindow()
        {
            if (!Full) return;
            try
            {
                Rectangle r = fullscreen ? normalBounds : (WindowState == FormWindowState.Normal ? Bounds : RestoreBounds);
                bool max = fullscreen ? normalState == FormWindowState.Maximized : WindowState == FormWindowState.Maximized;
                File.WriteAllText(FullSettings, r.X + "," + r.Y + "," + r.Width + "," + r.Height + (max ? ",max" : ""));
            }
            catch { }
        }

        void TitleColours()
        {
            if (!Full || !IsHandleCreated) return;
            Nakaniwa.N.Dwm(Handle, 20, 1);            // dark mode
            Nakaniwa.N.Dwm(Handle, 35, titleBar);     // caption
            Nakaniwa.N.Dwm(Handle, 36, titleText);    // text
            Nakaniwa.N.Dwm(Handle, 34, titleAccent);  // border
        }

        static int ColorRef(string hex)
        {
            int rgb = Convert.ToInt32(hex.TrimStart('#'), 16);
            return ((rgb & 0xff) << 16) | (rgb & 0xff00) | ((rgb >> 16) & 0xff);
        }

        void Status(string s)
        {
            if (start == null) return;
            try { BeginInvoke((Action)(() => { if (start.Visible) start.SetStatus(s); })); } catch { }
        }

        // A notice from Linux (naka-bridge through naka-stream), on the UI thread.
        void OnNote(string line)
        {
            Log("notice: " + line);
            if (line == "fullscreen") { if (Full) ToggleFullscreen(); return; }
            if (line == "quit") { Close(); return; }   // the power menu of the desktop (naka-menu power)
            if (line.StartsWith("frame "))
            {
                string[] c = line.Substring(6).Split(' ');
                if (c.Length != 3) return;
                foreach (string x in c) if (!System.Text.RegularExpressions.Regex.IsMatch(x, "^#[0-9a-fA-F]{6}$")) return;
                titleBar = ColorRef(c[0]); titleText = ColorRef(c[1]); titleAccent = ColorRef(c[2]);
                TitleColours();
            }
        }

        // Full screen (borderless, whole monitor) and back, as in "LARP Full.exe".
        void ToggleFullscreen()
        {
            if (!fullscreen)
            {
                normalState = WindowState;
                if (WindowState != FormWindowState.Normal) WindowState = FormWindowState.Normal;
                normalBounds = Bounds;
                long st = Nakaniwa.N.Style(Handle);
                Nakaniwa.N.SetWindowLongPtr(Handle, Nakaniwa.N.GWL_STYLE, new IntPtr(st & ~(Nakaniwa.N.WS_CAPTION | Nakaniwa.N.WS_THICKFRAME)));
                Rectangle b = Screen.FromControl(this).Bounds;
                Nakaniwa.N.SetWindowPos(Handle, IntPtr.Zero, b.X, b.Y, b.Width, b.Height, Nakaniwa.N.SWP_FRAMECHANGED | Nakaniwa.N.SWP_NOZORDER);
                fullscreen = true;
            }
            else
            {
                long st = Nakaniwa.N.Style(Handle);
                Nakaniwa.N.SetWindowLongPtr(Handle, Nakaniwa.N.GWL_STYLE, new IntPtr(st | Nakaniwa.N.WS_CAPTION | Nakaniwa.N.WS_THICKFRAME));
                Nakaniwa.N.SetWindowPos(Handle, IntPtr.Zero, normalBounds.X, normalBounds.Y, normalBounds.Width, normalBounds.Height, Nakaniwa.N.SWP_FRAMECHANGED | Nakaniwa.N.SWP_NOZORDER);
                if (normalState == FormWindowState.Maximized) WindowState = FormWindowState.Maximized;
                fullscreen = false;
                TitleColours();
            }
        }

        void Start()
        {
            try
            {
                if (Launch)
                {
                    Log("starting WSL distro " + Distro);
                    RunWait("wsl.exe", "-d " + Distro + " -- true");
                }
                Listen();
                if (Launch)
                {
                    // -e and quotes: no shell on the way, so a Windows account named "Ana O'Neil" works too
                    string args = "-d " + Distro + " -e bash \"" + Script + "\"" + (Full ? " --full" : "") + " --port " + Port + " " + ExtraArgs;
                    var psi = new ProcessStartInfo("wsl.exe", args)
                    {
                        UseShellExecute = false, CreateNoWindow = true,
                        RedirectStandardError = true, RedirectStandardOutput = true,
                        StandardErrorEncoding = Encoding.UTF8, StandardOutputEncoding = Encoding.UTF8,
                        // (WSL holds this folder while the instance runs: not the one Nakaniwa.exe was started in)
                        WorkingDirectory = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
                    };
                    psi.EnvironmentVariables["WSL_UTF8"] = "1";   // wsl.exe's own errors, else in UTF-16
                    wsl = Process.Start(psi);
                    wsl.ErrorDataReceived += (s, a) => LinuxLine(a.Data);
                    wsl.OutputDataReceived += (s, a) => LinuxLine(a.Data);
                    wsl.BeginErrorReadLine(); wsl.BeginOutputReadLine();
                    Log("started: wsl.exe " + args);
                    WatchEarlyExit(wsl, gen);
                }
            }
            catch (Exception ex) { Fail(ex.Message); }
        }

        // session.sh ends with exec naka-stream: if wsl.exe ends before the first frame, Linux gave up
        // (e.g. Hyprland did not start). Say so with Linux's last lines, instead of loading forever.
        void WatchEarlyExit(Process p, int g)
        {
            new Thread(() =>
            {
                try { p.WaitForExit(); } catch { return; }
                Thread.Sleep(700);   // the last lines of output arrive after the exit
                if (closing || firstFrame || gen != g) return;
                var last = new List<string>();
                lock (LinuxLines)
                    foreach (string line in LinuxLines)
                    {
                        string l = line.Substring(9);           // without the time
                        if (l.Trim() == "" || l.StartsWith("If this error was unexpected")) continue;     // wsl.exe's ending
                        last.Add(l.Length > 160 ? l.Substring(0, 160) + "..." : l);
                    }
                string sb = string.Join("\n", last.GetRange(Math.Max(0, last.Count - 4), Math.Min(4, last.Count))) + "\n";
                Fail(Nakaniwa.Words.S("Linux stopped before the desktop appeared.", "Linux s'est arrêté avant l'apparition du bureau.") + "\n\n" + sb +
                     Nakaniwa.Words.S("In a terminal, naka check and naka report tell more.", "Dans un terminal, naka check et naka report en disent plus."));
            }) { IsBackground = true, Name = "wsl-exit" }.Start();
        }

        // naka-stream's figures come every second: all of them in the first minute, with --stats and in
        // a bench; then one a minute, so that Nakaniwa can stay open for days without its log (and this
        // list) growing all along.
        readonly Stopwatch linuxClock = Stopwatch.StartNew();
        long lastFigures;
        void LinuxLine(string l)
        {
            if (l == null) return;
            l = l.Replace("\0", "").TrimEnd();
            if (l == "") return;
            if (!Stats && BenchOut == null && l.Contains(" frames/s sent "))
            {
                long ms = linuxClock.ElapsedMilliseconds;
                if (ms > 60000 && ms - lastFigures < 60000) return;
                lastFigures = ms;
            }
            Log("[linux] " + l);
            lock (LinuxLines)
            {
                LinuxLines.Add(DateTime.Now.ToString("HH:mm:ss") + " " + l);
                if (LinuxLines.Count > 20000) LinuxLines.RemoveRange(0, 10000);
            }
        }

        static void RunWait(string exe, string args)
        {
            var p = Process.Start(new ProcessStartInfo(exe, args) { UseShellExecute = false, CreateNoWindow = true });
            p.WaitForExit(60000);
        }

        // The WSL VM's id changes at every boot: listen on every running compute system we may bind.
        void Listen()
        {
            var svc = HvEndPoint.ServiceForPort(Port);
            using (var k = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Windows NT\CurrentVersion\HostComputeService\VolatileStore\ComputeSystem"))
            {
                if (k == null) throw new Exception("no Hyper-V compute system is running (is WSL 2 up?)");
                foreach (string name in k.GetSubKeyNames())
                {
                    Guid vm;
                    if (!Guid.TryParse(name, out vm)) continue;
                    try
                    {
                        var s = new Socket(HvEndPoint.HV, SocketType.Stream, (ProtocolType)1);
                        s.Bind(new HvEndPoint(vm, svc));
                        s.Listen(16);
                        listeners.Add(s);
                        Log("listening on VM " + vm + " port " + Port);
                        var t = new Thread(() => AcceptLoop(s)) { IsBackground = true, Name = "accept" };
                        t.Start();
                    }
                    catch (Exception ex) { Log("cannot listen on VM " + vm + ": " + ex.Message); }
                }
            }
            if (listeners.Count == 0) throw new Exception("cannot listen on the WSL VM (Hyper-V socket)");
        }

        void AcceptLoop(Socket l)
        {
            try
            {
                while (!closing)
                {
                    var s = l.Accept();
                    s.NoDelay = true;
                    try { s.ReceiveBufferSize = 8 << 20; } catch { }
                    var h = new byte[8];
                    Net.RecvAll(s, h, 8);
                    uint magic = BitConverter.ToUInt32(h, 0), arg = BitConverter.ToUInt32(h, 4);
                    if (magic == 0x3143564C) OnControl(s);
                    else if (magic == 0x3144564C) OnData(s, (int)arg);
                    else { Log("unknown connection, magic " + magic.ToString("x8")); s.Close(); }
                }
            }
            catch (Exception ex) { if (!closing) Log("accept: " + ex.Message); }
        }

        void OnControl(Socket s)
        {
            Log("control connection");
            streams = new DataStream[Streams];
            connectedStreams = 0;
            ctrl = s;
            int w = 0, h = 0;
            // The window may still be hidden or minimized (0x0): fall back to the size it was given.
            Invoke((Action)(() => { w = ClientSize.Width; h = ClientSize.Height; dpi = WindowDpi(); }));
            if (w < 64 || h < 64) { w = DesktopW; h = DesktopH; }
            w = Align(w); h = Align(h);
            pendingW = w; pendingH = h;
            var hello = new byte[24];
            Put(hello, 0, 0x3157564C); Put(hello, 4, (uint)w); Put(hello, 8, (uint)h);
            Put(hello, 12, refreshMhz); Put(hello, 16, (uint)Streams); Put(hello, 20, (uint)dpi);   // flags: DPI
            lock (ctrlLock) ctrl.Send(hello);
            sentW = w; sentH = h; sentMhz = refreshMhz; sentDpi = dpi;
            sentLayout = null;
            BeginInvoke((Action)(() => { SendLocks(); SendLayout(); ClipToLinux(true); }));   // UI thread: keyboard state, layout, clipboard
            Status(Nakaniwa.Words.S("Starting the desktop", "Démarrage du bureau"));
            int g = gen;
            var t = new Thread(() => ReadControl(g)) { IsBackground = true, Name = "control" };
            t.Start();
        }

        // Linux -> here on the control connection: notices ("LVN1", length, text) until it closes.
        void ReadControl(int g)
        {
            try
            {
                var h = new byte[8]; var sock = ctrl;
                while (!closing)
                {
                    Net.RecvAll(sock, h, 8);
                    uint magic = BitConverter.ToUInt32(h, 0), len = BitConverter.ToUInt32(h, 4);
                    if (magic == 0x3150564C && len <= (16u << 20))   // "LVP1": Linux's clipboard, base64
                    {
                        var c = new byte[len];
                        Net.RecvAll(sock, c, (int)len);
                        string text = Encoding.UTF8.GetString(Convert.FromBase64String(Encoding.ASCII.GetString(c)));
                        BeginInvoke((Action)(() => ClipFromLinux(text)));
                        continue;
                    }
                    if (magic != 0x314E564C || len > 4096) throw new Exception("bad notice " + magic.ToString("x8"));
                    var b = new byte[len];
                    Net.RecvAll(sock, b, (int)len);
                    string line = Encoding.UTF8.GetString(b).Trim();
                    BeginInvoke((Action)(() => OnNote(line)));
                }
            }
            catch (Exception ex) { if (!closing) Log("control: " + ex.Message); }
            if (!closing) Lost(g, "the Linux side closed the connection");
        }

        void OnData(Socket s, int index)
        {
            if (streams == null || index < 0 || index >= streams.Length) { s.Close(); return; }
            var d = new DataStream(index, s, this, gen);
            streams[index] = d;
            new Thread(d.Run) { IsBackground = true, Name = "data" + index, Priority = ThreadPriority.AboveNormal }.Start();
            if (Interlocked.Increment(ref connectedStreams) == streams.Length)
            {
                Log(streams.Length + " data connections");
                stopRender.Reset();
                renderThread = new Thread(Render) { IsBackground = true, Name = "render", Priority = ThreadPriority.Highest };
                renderThread.Start();
                if (BenchOut != null) new Thread(() => { if (BenchFull) Bench.RunFull(this); else Bench.Run(this); }) { IsBackground = true, Name = "bench" }.Start();
            }
        }

        static void Put(byte[] b, int o, uint v) { BitConverter.GetBytes(v).CopyTo(b, o); }

        // The connection to Linux is gone. A bench stops; the window shows its start screen and starts
        // the Linux side again (the WSL instance and Hyprland too if they are gone), for up to 60 s.
        public void Lost(int g, string msg)
        {
            if (closing || g != gen) return;
            if (BenchOut != null) { Fail(msg); return; }
            if (Interlocked.Exchange(ref reconnecting, 1) == 1) return;
            Log("connection lost (" + msg + "), reconnecting");
            gen++;
            try
            {
                BeginInvoke((Action)(() =>
                {
                    Array.Clear(keysDown, 0, keysDown.Length);
                    if (start != null) { start.Visible = true; start.BringToFront(); start.SetStatus(Nakaniwa.Words.S("Reconnecting to Linux", "Reconnexion à Linux")); }
                }));
            }
            catch { }
            new Thread(Reconnect) { IsBackground = true, Name = "reconnect" }.Start();
        }

        void Reconnect()
        {
            var old = streams;
            try { if (ctrl != null) ctrl.Close(); } catch { }
            ctrl = null;
            if (old != null) foreach (var d in old) if (d != null) { try { d.Sock.Close(); } catch { } d.Consumed.Set(); }
            foreach (var l in listeners) try { l.Close(); } catch { }
            listeners.Clear();
            try { if (wsl != null && !wsl.HasExited) wsl.Kill(); } catch { }
            stopRender.Set(); wake.Set();
            if (renderThread != null) renderThread.Join(5000);
            renderThread = null; streams = null; connectedStreams = 0; firstFrame = false;
            Interlocked.Exchange(ref reconnecting, 0);
            int myGen = gen;
            Thread.Sleep(1000);
            if (closing) return;
            Start();
            for (int i = 0; i < 600 && !closing; i++)
            {
                if (firstFrame || gen != myGen) return;
                Thread.Sleep(100);
            }
            if (!closing && !firstFrame) Fail(Nakaniwa.Words.S("could not reconnect to Linux", "impossible de se reconnecter à Linux"));
        }

        public void Fail(string msg)
        {
            if (closing) return;
            Log("error: " + msg);
            if (BenchOut != null) { try { File.AppendAllText(BenchOut, "\r\nERROR: " + msg + "\r\n"); } catch { } }
            try
            {
                BeginInvoke((Action)(() =>
                {
                    string where = Nakaniwa.Words.S("Log: ", "Journal : ") + LogPath();
                    if (start != null && BenchOut == null)
                    {
                        // the start screen says it, with Retry and Close
                        int cut = msg.IndexOf("\n\n");
                        start.SetError(cut < 0 ? msg : msg.Substring(0, cut), (cut < 0 ? "" : msg.Substring(cut + 2).TrimEnd() + "\n") + where);
                        start.Visible = true; start.BringToFront();
                        return;
                    }
                    if (BenchOut == null) MessageBox.Show(this, msg + "\n\n" + where, "Nakaniwa", MessageBoxButtons.OK, MessageBoxIcon.Error);
                    Close();
                }));
            }
            catch { }
        }

        // ---------- rendering ----------
        void Render()
        {
            IntPtr swap = IntPtr.Zero, dev = IntPtr.Zero, ctxp = IntPtr.Zero, back = IntPtr.Zero, rtv = IntPtr.Zero, frameTex = IntPtr.Zero;
            try
            {
                IntPtr hwnd = IntPtr.Zero;
                Invoke((Action)(() => hwnd = Handle));
                uint bw = (uint)pendingW, bh = (uint)pendingH;
                var sd = new D3D.SwapChainDesc
                {
                    Width = bw, Height = bh, Format = D3D.FORMAT_B8G8R8A8, SampleCount = 1,
                    BufferUsage = 0x20, BufferCount = 2, OutputWindow = hwnd, Windowed = 1,
                    SwapEffect = 4 /* FLIP_DISCARD */, Flags = 0,
                };
                int level;
                D3D.Check(D3D.D3D11CreateDeviceAndSwapChain(IntPtr.Zero, 1, IntPtr.Zero, 0x20, IntPtr.Zero, 0, 7,
                    ref sd, out swap, out dev, out level, out ctxp), "D3D11CreateDeviceAndSwapChain");
                D3D.SetMaximumFrameLatency(dev, 1);
                var ctx = new D3D.Ctx(ctxp, swap);
                back = ctx.BackBuffer(); rtv = D3D.CreateRTV(dev, back);
                Log("Direct3D 11 ready (feature level 0x" + level.ToString("x") + "), back buffer " + bw + "x" + bh);
                uint fw = 0, fh = 0;
                var parts = new Stripe[streams.Length];
                var waits = new WaitHandle[] { streams[0].Ready, wake, stopRender };
                var mine = streams;
                while (!closing)
                {
                    int which = WaitHandle.WaitAny(waits);
                    if (closing || which == 2) break;
                    bool newFrame = which == 0;
                    long startTicks = Stopwatch.GetTimestamp();
                    int n = 0;
                    if (newFrame)
                    {
                        parts[0] = mine[0].Current; n = (int)parts[0].Parts;
                        for (int k = 1; k < n; k++)
                        {
                            if (WaitHandle.WaitAny(new WaitHandle[] { mine[k].Ready, stopRender }) == 1) { n = -1; break; }
                            parts[k] = mine[k].Current;
                            if (parts[k].Frame != parts[0].Frame) throw new Exception("stripes out of step");
                        }
                    }
                    if (n < 0) break;
                    long completeTicks = Stopwatch.GetTimestamp();
                    // Back buffer follows the window.
                    if ((uint)pendingW != bw || (uint)pendingH != bh)
                    {
                        bw = (uint)Math.Max(1, pendingW); bh = (uint)Math.Max(1, pendingH);
                        D3D.Release(rtv); D3D.Release(back);
                        ctx.Resize(bw, bh);
                        back = ctx.BackBuffer(); rtv = D3D.CreateRTV(dev, back);
                    }
                    if (newFrame && (parts[0].FW != fw || parts[0].FH != fh))
                    {
                        D3D.Release(frameTex);
                        fw = parts[0].FW; fh = parts[0].FH;
                        var td = new D3D.Texture2DDesc { Width = fw, Height = fh, MipLevels = 1, ArraySize = 1, Format = D3D.FORMAT_B8G8R8A8, SampleCount = 1, BindFlags = 8 };
                        frameTex = D3D.CreateTexture2D(dev, ref td);
                    }
                    for (int k = 0; k < n; k++)
                    {
                        var p = parts[k];
                        if (p.W == 0 || p.H == 0) continue;
                        var h = GCHandle.Alloc(p.Pixels, GCHandleType.Pinned);
                        try { ctx.Update(frameTex, new D3D.Box { Left = p.X, Top = p.Y, Right = p.X + p.W, Bottom = p.Y + p.H, Back = 1 }, h.AddrOfPinnedObject(), p.W * 4); }
                        finally { h.Free(); }
                    }
                    long updatedTicks = Stopwatch.GetTimestamp();
                    long rx = newFrame ? parts[0].ReceivedTicks : 0;
                    for (int k = 0; k < n; k++) { if (parts[k].ReceivedTicks > rx) rx = parts[k].ReceivedTicks; mine[k].Consumed.Set(); }
                    if (frameTex == IntPtr.Zero) continue;
                    if (!firstFrame && newFrame)
                    {
                        firstFrame = true;
                        if (start != null) try { Invoke((Action)(() => { start.Visible = false; Focus(); })); } catch { }
                    }
                    if (fw < bw || fh < bh) ctx.Clear(rtv, 0.06f, 0.12f, 0.16f);
                    ctx.Copy(back, 0, 0, frameTex, new D3D.Box { Right = Math.Min(fw, bw), Bottom = Math.Min(fh, bh), Back = 1 });
                    ctx.Present(0);
                    long presented = Stopwatch.GetTimestamp();
                    if (newFrame) RenderTimes(completeTicks - startTicks, updatedTicks - completeTicks, presented - updatedTicks, presented);
                    if (newFrame)
                    {
                        Interlocked.Exchange(ref St.LastFrameStartTicks, rx);
                        Interlocked.Exchange(ref St.LastCompleteTicks, completeTicks);
                        Interlocked.Exchange(ref St.LastPresentTicks, presented);
                        bool hit = false;
                        for (int k = 0; k < n; k++)
                        {
                            var p = parts[k];
                            if (p.H > 0 && p.X < St.WatchX + St.WatchW && p.X + p.W > St.WatchX && p.Y < St.WatchY + St.WatchH && p.Y + p.H > St.WatchY) hit = true;
                        }
                        if (hit) { Interlocked.Exchange(ref St.LastWatchPresentTicks, presented); Interlocked.Increment(ref St.WatchFrames); }
                        St.PresentRing[(int)(St.FramesDone & (FrameStats.Ring - 1))] = presented;
                        Interlocked.Increment(ref St.FramesDone);
                        FrameEvent.Set();
                    }
                    Interlocked.Increment(ref St.FramesPresented);
                }
            }
            catch (Exception ex) { Fail("render: " + ex.Message); }
            finally { D3D.Release(frameTex); D3D.Release(rtv); D3D.Release(back); D3D.Release(ctxp); D3D.Release(swap); D3D.Release(dev); }
        }

        // Where the render thread's time goes, logged once a second with --stats or a bench.
        long rtFrames, rtWait, rtUpdate, rtPresent, rtT0;
        void RenderTimes(long wait, long update, long present, long now)
        {
            if (!Stats && BenchOut == null) return;
            rtFrames++; rtWait += wait; rtUpdate += update; rtPresent += present;
            if (rtT0 == 0) rtT0 = now;
            if (now - rtT0 < Stopwatch.Frequency) return;
            double ms = 1000.0 / Stopwatch.Frequency / rtFrames;
            long dec = 0, block = 0, n = 0;
            var ss = streams; if (ss == null) return;
            foreach (var s in ss) { dec += Interlocked.Exchange(ref s.DecodeTicks, 0); block += Interlocked.Exchange(ref s.BlockedTicks, 0); n += Interlocked.Exchange(ref s.Stripes, 0); }
            double sms = n > 0 ? 1000.0 / Stopwatch.Frequency / n : 0;
            Log(string.Format("render: {0} frames/s, per frame: wait for the other stripes {1:F2} ms, upload {2:F2} ms, copy+present {3:F2} ms; per stripe: decode {4:F2} ms, waiting for the renderer {5:F2} ms",
                rtFrames, rtWait * ms, rtUpdate * ms, rtPresent * ms, dec * sms, block * sms));
            rtFrames = rtWait = rtUpdate = rtPresent = 0; rtT0 = now;
        }

        public long BytesReceived()
        {
            long b = 0;
            if (streams != null) foreach (var s in streams) if (s != null) b += s.Bytes;
            return b;
        }

        void UpdateTitle()
        {
            long t = Stopwatch.GetTimestamp(), f = Interlocked.Read(ref St.FramesDone), b = BytesReceived();
            if (statTicks != 0)
            {
                double sec = (t - statTicks) / (double)Stopwatch.Frequency;
                Text = string.Format((Full ? BuildInfo.Title : "Nakaniwa - WSL GPU viewer (prototype)") + "  -  {0:F0} images/s, {1:F1} MB/s",
                    (f - statFrames) / sec, (b - statBytes) / sec / 1e6);
            }
            statTicks = t; statFrames = f; statBytes = b;
        }

        // ---------- input ----------
        public void SendInput(int type, int a, int b = 0, int c = 0, int d = 0, byte[] extra = null)
        {
            var s = ctrl;
            if (s == null) return;
            var m = new byte[20 + (extra != null ? extra.Length : 0)];
            Put(m, 0, (uint)type); Put(m, 4, (uint)a); Put(m, 8, (uint)b); Put(m, 12, (uint)c); Put(m, 16, (uint)d);
            if (extra != null) extra.CopyTo(m, 20);
            try { lock (ctrlLock) s.Send(m); } catch { }
        }
        public void RunInWsl(string cmd)
        {
            var b = Encoding.UTF8.GetBytes(cmd);
            SendInput(6, b.Length, 0, 0, 0, b);
        }

        // Linux key codes from set-1 scan codes. Codes 1..88 are the same; extended keys need a table.
        static int LinuxKey(int scan, bool extended)
        {
            if (!extended)
            {
                if (scan >= 1 && scan <= 88) return scan;      // ESC .. F12, including 86 = the <> key
                switch (scan)
                {
                    case 0x64: return 183; case 0x65: return 184; case 0x66: return 185; case 0x67: return 186; // F13..F16
                    case 0x70: return 93;  // KATAKANAHIRAGANA
                    case 0x73: return 89;  // RO
                    case 0x79: return 92;  // HENKAN
                    case 0x7B: return 94;  // MUHENKAN
                    case 0x7D: return 124; // YEN
                }
                return 0;
            }
            switch (scan)
            {
                case 0x1C: return 96;  // KP Enter
                case 0x1D: return 97;  // Right Ctrl
                case 0x35: return 98;  // KP /
                case 0x37: return 99;  // Print Screen
                case 0x38: return 100; // Right Alt (AltGr)
                case 0x45: return 69;  // Num Lock (extended in the hook)
                case 0x46: return 119; // Pause (Ctrl+Break)
                case 0x47: return 102; case 0x48: return 103; case 0x49: return 104;
                case 0x4B: return 105; case 0x4D: return 106;
                case 0x4F: return 107; case 0x50: return 108; case 0x51: return 109;
                case 0x52: return 110; case 0x53: return 111;
                case 0x5B: return 125; case 0x5C: return 126; case 0x5D: return 127;
            }
            return 0;
        }

        // Low-level keyboard hook: only acts while this window is in front.
        delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);
        [StructLayout(LayoutKind.Sequential)] struct KBDLLHOOKSTRUCT { public uint vkCode, scanCode, flags, time; public IntPtr extra; }
        [DllImport("user32.dll")] static extern IntPtr SetWindowsHookEx(int id, HookProc fn, IntPtr mod, uint thread);
        [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
        [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int code, IntPtr w, IntPtr l);
        [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string name);
        HookProc hookProc; IntPtr hook;
        IntPtr hwndCache;

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            hwndCache = Handle;
            TitleColours();
            hookProc = KeyboardHook;
            hook = SetWindowsHookEx(13 /* WH_KEYBOARD_LL */, hookProc, GetModuleHandle(null), 0);
            AddClipboardFormatListener(Handle);
        }

        IntPtr KeyboardHook(int code, IntPtr wParam, IntPtr lParam)
        {
            if (code == 0 && GetForegroundWindow() == hwndCache && ctrl != null)
            {
                var k = (KBDLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(KBDLLHOOKSTRUCT));
                bool up = (k.flags & 0x80) != 0, ext = (k.flags & 0x01) != 0, alt = (k.flags & 0x20) != 0;
                if (Full && k.scanCode == 0x57 && !ext)    // F11: full screen, as in "LARP Full.exe"
                {
                    if (!up) BeginInvoke((Action)ToggleFullscreen);
                    return (IntPtr)1;
                }
                if ((k.flags & 0x10) == 0 || k.scanCode != 0)      // not a synthetic key without scan code
                {
                    if ((k.scanCode & 0x200) != 0) return (IntPtr)1;  // AltGr's fake Left Ctrl
                    // Alt+Tab goes to Nakaniwa's window switcher (owner, 2026-12-06); Ctrl+Alt+Tab stays
                    // Windows', to leave the window with the keyboard
                    if (k.vkCode == 0x09 && alt && (keysDown[29] || keysDown[97])) return CallNextHookEx(hook, code, wParam, lParam);
                    if (k.vkCode == 0x14 || k.vkCode == 0x90)         // Caps Lock, Num Lock: see SendLocks
                    {
                        if (up) BeginInvoke((Action)ScheduleLocks);
                        return CallNextHookEx(hook, code, wParam, lParam);
                    }
                    int key = LinuxKey((int)(k.scanCode & 0xFF), ext);
                    if (key != 0)
                    {
                        // A held key: Windows repeats "down"; Linux repeats it itself (Hyprland's rate).
                        if (up || !keysDown[key]) SendInput(1, key, up ? 0 : 1);
                        keysDown[key] = !up;
                        return (IntPtr)1;
                    }
                }
            }
            return CallNextHookEx(hook, code, wParam, lParam);
        }

        readonly bool[] keysDown = new bool[256];
        protected override void OnDeactivate(EventArgs e) { base.OnDeactivate(e); Array.Clear(keysDown, 0, keysDown.Length); SendInput(7, 0); }

        protected override void OnMouseMove(MouseEventArgs e)
        {
            base.OnMouseMove(e);
            SendInput(2, Clamp(e.X, ClientSize.Width), Clamp(e.Y, ClientSize.Height), ClientSize.Width, ClientSize.Height);
        }
        static int Clamp(int v, int max) { return v < 0 ? 0 : v >= max ? max - 1 : v; }
        static int Btn(MouseButtons b)
        {
            switch (b)
            {
                case MouseButtons.Left: return 0x110; case MouseButtons.Right: return 0x111;
                case MouseButtons.Middle: return 0x112; case MouseButtons.XButton1: return 0x113;
                case MouseButtons.XButton2: return 0x114;
            }
            return 0;
        }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); SendInput(3, Btn(e.Button), 1); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); SendInput(3, Btn(e.Button), 0); }
        protected override void OnMouseWheel(MouseEventArgs e) { base.OnMouseWheel(e); SendInput(4, 0, e.Delta); }
        bool cursorHidden;
        protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); if (!cursorHidden) { Cursor.Hide(); cursorHidden = true; } }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); if (cursorHidden) { Cursor.Show(); cursorHidden = false; } }

        protected override void WndProc(ref Message m)
        {
            if (m.Msg == 0x020E) // WM_MOUSEHWHEEL
            {
                SendInput(4, 1, (short)((long)m.WParam >> 16));
                m.Result = IntPtr.Zero; return;
            }
            // WM_EXITSIZEMOVE (moved, maybe to another screen), WM_DPICHANGED, WM_DISPLAYCHANGE
            if (m.Msg == 0x0232 || m.Msg == 0x02E0 || m.Msg == 0x007E) ScheduleSizeCheck();
            if (m.Msg == 0x031D) ClipToLinux(false);   // WM_CLIPBOARDUPDATE
            if (m.Msg == 0x0051) BeginInvoke((Action)SendLayout);   // WM_INPUTLANGCHANGE: after the change
            base.WndProc(ref m);
        }

        // ---------- resize, screen changes ----------
        // Like a native session, the desktop follows the screen the window is on: its size, its
        // refresh rate and its Windows scaling (DPI). Checked after a resize, a move (the window may
        // be on another screen now), a DPI change and a display settings change.
        System.Windows.Forms.Timer resizeTimer;
        int dpi = 96, sentW, sentH, sentDpi; uint sentMhz;
        [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr hwnd);
        int WindowDpi()
        {
            try { uint d = GetDpiForWindow(Handle); if (d >= 48) return (int)d; } catch { }
            return 96;
        }
        // Hyprland needs a whole logical size (pixels / scale): with the scale rounded to 0.25 as
        // naka-stream does, round the size down to a multiple that makes it so (and even).
        int Align(int v)
        {
            int q = Math.Max(4, (int)Math.Round(dpi / 24.0)), g = q, b = 4;
            while (b != 0) { int t = g % b; g = b; b = t; }
            int m = q / g; if (m % 2 != 0) m *= 2;
            return v - v % m;
        }
        void ScheduleSizeCheck()
        {
            if (WindowState == FormWindowState.Minimized || ctrl == null) return;
            if (resizeTimer == null)
            {
                resizeTimer = new System.Windows.Forms.Timer { Interval = 150 };
                resizeTimer.Tick += delegate { resizeTimer.Stop(); CheckSize(); };
            }
            resizeTimer.Stop(); resizeTimer.Start();
        }
        void CheckSize()
        {
            if (WindowState == FormWindowState.Minimized || ctrl == null) return;
            dpi = WindowDpi(); refreshMhz = RefreshMhz();
            int w = Align(ClientSize.Width), h = Align(ClientSize.Height);
            if (w < 64 || h < 64) return;
            pendingW = ClientSize.Width; pendingH = ClientSize.Height; DesktopW = w; DesktopH = h;
            wake.Set();
            if (w == sentW && h == sentH && refreshMhz == sentMhz && dpi == sentDpi) return;
            Log("desktop " + w + "x" + h + " at " + (refreshMhz / 1000.0) + " Hz, " + dpi + " dpi");
            sentW = w; sentH = h; sentMhz = refreshMhz; sentDpi = dpi;
            SendInput(5, w, h, (int)refreshMhz, dpi);
        }
        protected override void OnResize(EventArgs e) { base.OnResize(e); ScheduleSizeCheck(); }

        // Caps Lock and Num Lock: the keys go to Windows (its lights and state stay right), and
        // Linux gets the state, at start, when the window comes back in front and after each press.
        [DllImport("user32.dll")] static extern short GetKeyState(int vk);
        System.Windows.Forms.Timer lockTimer;
        void SendLocks() { SendInput(9, GetKeyState(0x14) & 1, GetKeyState(0x90) & 1); }
        void ScheduleLocks()
        {
            if (lockTimer == null)
            {
                lockTimer = new System.Windows.Forms.Timer { Interval = 60 };
                lockTimer.Tick += delegate { lockTimer.Stop(); SendLocks(); };
            }
            lockTimer.Stop(); lockTimer.Start();
        }
        protected override void OnActivated(EventArgs e) { base.OnActivated(e); SendLocks(); SendLayout(); }
        public void RestoreLocks() { try { BeginInvoke((Action)SendLocks); } catch { } }

        // The keyboard layout: Windows' active one (this thread's: Windows switches it with the
        // window in front), as xkb "layout\tvariant" for naka-stream. The Settings app of Nakaniwa can
        // choose another one, which wins on the Linux side.
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetKeyboardLayoutName(StringBuilder klid);
        string sentLayout;
        void SendLayout()
        {
            var sb = new StringBuilder(9);
            if (!GetKeyboardLayoutName(sb)) return;
            string x = XkbLayout(sb.ToString());
            if (x == sentLayout || ctrl == null) return;
            sentLayout = x;
            Log("keyboard " + sb + " -> xkb " + x.Replace('\t', ' '));
            // the text in the message's four numbers (16 bytes, no payload: an older naka-stream
            // only logs an unknown message)
            var b = new byte[16];
            Encoding.ASCII.GetBytes(x, 0, Math.Min(x.Length, 16), b, 0);
            SendInput(11, BitConverter.ToInt32(b, 0), BitConverter.ToInt32(b, 4), BitConverter.ToInt32(b, 8), BitConverter.ToInt32(b, 12));
        }

        // Windows keyboard layout ids (KLID) -> xkb layout and variant. Layouts without Latin
        // letters come after "us": Hyprland's shortcuts (Super+E…) read the first group, typing uses
        // the last. Unknown ids: by their language (the low 16 bits), else US.
        static readonly Dictionary<string, string> Klid = new Dictionary<string, string>
        {
            { "0000040C", "fr" }, { "0001040C", "fr\tafnor" }, { "0002040C", "fr\tbepo_afnor" },
            { "0000080C", "be" }, { "00000813", "be" }, { "0001080C", "be" },
            { "0000100C", "ch\tfr" }, { "0000046E", "ch\tfr" }, { "00000807", "ch" },
            { "00000C0C", "ca\tfr-legacy" }, { "00001009", "ca" }, { "00011009", "ca\tmultix" },
            { "00000409", "us" }, { "00020409", "us\tintl" }, { "00010409", "us\tdvorak" },
            { "00030409", "us\tdvorak-l" }, { "00040409", "us\tdvorak-r" },
            { "00000809", "gb" }, { "00000452", "gb\textd" }, { "00001809", "ie" }, { "00004009", "in\teng" },
            { "00000407", "de" }, { "00010407", "de" }, { "00000C07", "at" },
            { "0000040A", "es" }, { "0001040A", "es" }, { "0000080A", "latam" },
            { "00000816", "pt" }, { "00000416", "br" }, { "00010416", "br" },
            { "00000410", "it" }, { "00010410", "it" }, { "00000413", "nl" },
            { "00000406", "dk" }, { "00000414", "no" }, { "0000041D", "se" }, { "0000083B", "fi" },
            { "0000040B", "fi" }, { "0000040F", "is" }, { "00000425", "ee" }, { "00000426", "lv" },
            { "00010426", "lv" }, { "00000427", "lt" }, { "00010427", "lt" },
            { "00000415", "pl" }, { "00010415", "pl\tqwertz" }, { "00000405", "cz" }, { "00010405", "cz\tqwerty" },
            { "0000041B", "sk" }, { "0000040E", "hu" }, { "00000418", "ro" }, { "00010418", "ro\tstd" },
            { "0000041A", "hr" }, { "00000424", "si" }, { "0000081A", "rs\tlatin" },
            { "0000041F", "tr" }, { "0001041F", "tr\tf" }, { "0000042A", "vn" },
            { "00000411", "jp" }, { "00000412", "kr" }, { "00000804", "us" }, { "00000404", "us" },
            { "00000408", "us,gr\t," }, { "00000419", "us,ru\t," }, { "00000422", "us,ua\t," },
            { "00000423", "us,by\t," }, { "00000402", "us,bg\t," }, { "00000C1A", "us,rs\t," },
            { "0000040D", "us,il\t," }, { "00000401", "us,ara\t," }, { "00000429", "us,ir\t," },
            { "0000041E", "us,th\t," }, { "00000439", "us,in\t," },
        };
        static string XkbLayout(string klid)
        {
            klid = klid.ToUpperInvariant();
            string x;
            if (Klid.TryGetValue(klid, out x)) return x;
            if (klid.Length == 8 && Klid.TryGetValue("0000" + klid.Substring(4), out x)) return x;
            return "us";
        }

        // Clipboard shared with Windows (text): Windows -> Linux at connection and on each change,
        // Linux -> Windows from naka-stream's wl-paste --watch. A text equal to the last one, either
        // way, is dropped, so nothing loops.
        [DllImport("user32.dll")] static extern bool AddClipboardFormatListener(IntPtr hwnd);
        string lastClip;
        void ClipToLinux(bool atConnect)
        {
            if (ctrl == null) return;
            string text = null;
            for (int i = 0; i < 5 && text == null; i++)
            {
                try { text = Clipboard.ContainsText() ? Clipboard.GetText() : ""; }
                catch { Thread.Sleep(20); }   // another program holds the clipboard
            }
            if (text == null) return;
            if (!atConnect && text == lastClip) return;
            lastClip = text;
            var b = Encoding.UTF8.GetBytes(text);
            if (b.Length > (16 << 20)) b = new byte[0];
            SendInput(10, b.Length, 0, 0, 0, b);
        }
        void ClipFromLinux(string text)
        {
            if (string.IsNullOrEmpty(text) || text == lastClip) return;
            lastClip = text;
            for (int i = 0; i < 5; i++)
            {
                try { Clipboard.SetText(text); return; }
                catch { Thread.Sleep(20); }
            }
            Log("could not set the Windows clipboard");
        }

        // ---------- shutdown ----------
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            closing = true;
            SaveWindow();
            if (hook != IntPtr.Zero) UnhookWindowsHookEx(hook);
            if (cursorHidden) Cursor.Show();
            wake.Set();
            try { if (ctrl != null) ctrl.Close(); } catch { }
            if (streams != null) foreach (var s in streams) if (s != null) try { s.Sock.Close(); } catch { }
            foreach (var l in listeners) try { l.Close(); } catch { }
            try { if (wsl != null && !wsl.HasExited) wsl.Kill(); } catch { }
            Log("closed");
            base.OnFormClosing(e);
        }

        // ---------- screen refresh rate ----------
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct DEVMODE
        {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
            public int dmFields, dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
            public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public short dmLogPixels;
            public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
            public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
        }
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string dev, int mode, ref DEVMODE dm);
        uint RefreshMhz()
        {
            var dm = new DEVMODE(); dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
            int hz = EnumDisplaySettings(Screen.FromControl(this).DeviceName, -1, ref dm) ? dm.dmDisplayFrequency : 60;
            if (hz <= 1) hz = 60;
            // Windows rounds 59.94 down to 59 (and 119.88 to 119): those are the NTSC-style rates.
            if (hz == 59 || hz == 119 || hz == 143) return (uint)Math.Round((hz + 1) * 1000 / 1.001);
            return (uint)hz * 1000;
        }

        // ---------- entry ----------
        [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr v);
        public static string LogPath() { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Nakaniwa", BuildInfo.Log); }

        [STAThread]
        static int Main(string[] args)
        {
            try { SetProcessDpiAwarenessContext((IntPtr)(-4)); } catch { }
            Directory.CreateDirectory(Path.GetDirectoryName(LogPath()));
            log = new StreamWriter(LogPath(), false, new UTF8Encoding(false));
            Application.EnableVisualStyles();
            var v = new Viewer();
            for (int i = 0; i < args.Length; i++)
            {
                string a = args[i];
                Func<string> next = () => { if (i + 1 >= args.Length) throw new ArgumentException(a + " needs a value"); return args[++i]; };
                if (a == "--distro") v.Distro = next();
                else if (a == "--script") v.Script = next();
                else if (a == "--port") v.Port = int.Parse(next());
                else if (a == "--streams") v.Streams = Math.Max(1, Math.Min(8, int.Parse(next())));
                else if (a == "--size") { var p = next().Split('x'); v.ReqW = int.Parse(p[0]); v.ReqH = int.Parse(p[1]); }
                else if (a == "--bench") v.BenchOut = Path.GetFullPath(next());
                else if (a == "--no-launch") v.Launch = false;
                else if (a == "--args") v.ExtraArgs = next();
                else if (a == "--bench-vnc-only") v.BenchVncOnly = true;
                else if (a == "--bench-keys") v.BenchKeys = true;
                else if (a == "--bench-full") { v.BenchOut = Path.GetFullPath(next()); v.BenchFull = true; }
                else if (a == "--vnc-fps") v.VncFps = int.Parse(next());
                else if (a == "--full") v.Full = true;
                else if (a == "--prototype") v.Full = false;
                else if (a == "--stats") v.Stats = true;
                else { MessageBox.Show("usage: NakaniwaView [--distro D] [--script S] [--port P] [--streams N] [--size WxH] [--bench FILE] [--no-launch] [--full|--prototype] [--stats]", "Nakaniwa viewer"); return 2; }
            }
            Log("NakaniwaView " + string.Join(" ", args));
            Application.Run(v);
            return 0;
        }
    }


    // ---- a minimal RFB (VNC) client, to measure wayvnc on the same Hyprland (--bench) ----------
    // Raw encoding, like the measurements of docs/wsl-gpu/feasibility.md. It keeps one incremental
    // update request outstanding, as a viewer does, and times complete FramebufferUpdate messages.
    class VncProbe
    {
        Socket s;
        int bpp, width, height;
        public long Updates, Bytes, LastUpdateTicks;
        public readonly AutoResetEvent UpdateEvent = new AutoResetEvent(false);
        volatile bool stop;

        public VncProbe(int port)
        {
            s = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp);
            s.NoDelay = true;
            s.ReceiveBufferSize = 16 << 20;
            s.Connect(new IPEndPoint(IPAddress.Loopback, port));
            var b = new byte[12];
            Net.RecvAll(s, b, 12);                                      // "RFB 003.008\n"
            s.Send(Encoding.ASCII.GetBytes("RFB 003.008\n"));
            Net.RecvAll(s, b, 1);
            var types = new byte[b[0]];
            Net.RecvAll(s, types, types.Length);
            if (Array.IndexOf(types, (byte)1) < 0) throw new Exception("VNC server wants authentication");
            s.Send(new byte[] { 1 });                                   // security: None
            Net.RecvAll(s, b, 4);
            if (b[0] + b[1] + b[2] + b[3] != 0) throw new Exception("VNC security failed");
            s.Send(new byte[] { 1 });                                   // ClientInit: shared
            var init = new byte[24];
            Net.RecvAll(s, init, 24);
            width = init[0] << 8 | init[1]; height = init[2] << 8 | init[3]; bpp = init[4] / 8;
            int nameLen = init[20] << 24 | init[21] << 16 | init[22] << 8 | init[23];
            Net.RecvAll(s, new byte[nameLen], nameLen);
            s.Send(new byte[] { 2, 0, 0, 1, 0, 0, 0, 0 });              // SetEncodings: raw only
            Request(false);
            new Thread(Read) { IsBackground = true, Name = "vnc" }.Start();
        }

        public string Size { get { return width + "x" + height; } }

        void Request(bool incremental)
        {
            s.Send(new byte[] { 3, (byte)(incremental ? 1 : 0), 0, 0, 0, 0, (byte)(width >> 8), (byte)width, (byte)(height >> 8), (byte)height });
        }

        public void Key(uint keysym, bool down)
        {
            s.Send(new byte[] { 4, (byte)(down ? 1 : 0), 0, 0, (byte)(keysym >> 24), (byte)(keysym >> 16), (byte)(keysym >> 8), (byte)keysym });
        }

        void Read()
        {
            var h = new byte[12];
            var px = new byte[1 << 20];
            try
            {
                while (!stop)
                {
                    Net.RecvAll(s, h, 1);
                    if (h[0] == 0)
                    {
                        Net.RecvAll(s, h, 3);
                        int n = h[1] << 8 | h[2];
                        long bytes = 4;
                        for (int i = 0; i < n; i++)
                        {
                            Net.RecvAll(s, h, 12);
                            int w = h[4] << 8 | h[5], hh = h[6] << 8 | h[7];
                            int enc = h[8] << 24 | h[9] << 16 | h[10] << 8 | h[11];
                            bytes += 12;
                            if (enc != 0) continue;                     // pseudo-encodings carry nothing here
                            long left = (long)w * hh * bpp;
                            bytes += left;
                            while (left > 0) { int c = (int)Math.Min(left, px.Length); Net.RecvAll(s, px, c); left -= c; }
                        }
                        Interlocked.Exchange(ref LastUpdateTicks, Stopwatch.GetTimestamp());
                        Interlocked.Add(ref Bytes, bytes);
                        Interlocked.Increment(ref Updates);
                        UpdateEvent.Set();
                        Request(true);
                    }
                    else if (h[0] == 2) { }                             // bell
                    else if (h[0] == 3) { Net.RecvAll(s, h, 7); int len = h[3] << 24 | h[4] << 16 | h[5] << 8 | h[6]; Net.RecvAll(s, new byte[len], len); }
                    else throw new Exception("VNC message " + h[0] + " not handled");
                }
            }
            catch (Exception e) { if (!stop) Viewer.Log("vnc: " + e.Message); }
        }

        public void Close() { stop = true; try { s.Close(); } catch { } }
    }

    public class FrameStats
    {
        public long FramesDone, FramesPresented, LastCompleteTicks, LastPresentTicks, LastFrameStartTicks;
        public long WatchFrames, LastWatchPresentTicks;  // frames that changed WatchRect (bench)
        public volatile int WatchX, WatchY, WatchW, WatchH;
        public const int Ring = 8192;                     // present times of the last frames (bench)
        public readonly long[] PresentRing = new long[Ring];
    }

    // ---- --bench: latency and images/s --------------------------------------------------------------
    static class Bench
    {
        static double Ms(long ticks) { return ticks * 1000.0 / Stopwatch.Frequency; }

        static bool WaitQuiet(Viewer v, int quietMs, int maxMs)
        {
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < maxMs)
            {
                long last = Interlocked.Read(ref v.St.LastCompleteTicks);
                if (last == 0 || Ms(Stopwatch.GetTimestamp() - last) >= quietMs) return true;
                Thread.Sleep(5);
            }
            return false;
        }

        static string Stats(List<double> xs)
        {
            if (xs.Count == 0) return "no sample";
            xs.Sort();
            double sum = 0; foreach (var x in xs) sum += x;
            Func<double, double> q = p => xs[Math.Min(xs.Count - 1, (int)Math.Round(p * (xs.Count - 1)))];
            return string.Format("median {0:F1} ms, mean {1:F1}, min {2:F1}, p95 {3:F1}, max {4:F1} ({5} samples)",
                q(0.5), sum / xs.Count, xs[0], q(0.95), xs[xs.Count - 1], xs.Count);
        }

        // Keys typed into the terminal: time from sending the key to the frame that shows it.
        static string Latency(Viewer v, int samples)
        {
            var toComplete = new List<double>(); var toPresent = new List<double>(); var toFirstByte = new List<double>();
            int keyA = 16; // the key right of Tab: "a" on AZERTY
            int misses = 0;
            for (int i = 0; i < samples; i++)
            {
                WaitQuiet(v, 250, 3000);
                long c0 = Interlocked.Read(ref v.St.FramesDone);
                v.FrameEvent.Reset();
                long t0 = Stopwatch.GetTimestamp();
                v.SendInput(1, keyA, 1);
                bool got = false;
                while (Ms(Stopwatch.GetTimestamp() - t0) < 1000)
                {
                    v.FrameEvent.WaitOne(50);
                    if (Interlocked.Read(ref v.St.FramesDone) > c0) { got = true; break; }
                }
                v.SendInput(1, keyA, 0);
                if (got)
                {
                    toFirstByte.Add(Ms(Interlocked.Read(ref v.St.LastFrameStartTicks) - t0));
                    toComplete.Add(Ms(Interlocked.Read(ref v.St.LastCompleteTicks) - t0));
                    toPresent.Add(Ms(Interlocked.Read(ref v.St.LastPresentTicks) - t0));
                }
                else misses++;
                Thread.Sleep(120);
                WaitQuiet(v, 150, 2000);
                v.SendInput(1, 14, 1); v.SendInput(1, 14, 0); // Backspace
                Thread.Sleep(120);
            }
            return "  key -> stripes received:   " + Stats(toFirstByte) + "\r\n" +
                   "  key -> frame decoded:      " + Stats(toComplete) + "\r\n" +
                   "  key -> frame presented:    " + Stats(toPresent) + (misses > 0 ? "\r\n  no frame after the key: " + misses : "") + "\r\n";
        }

        static string Rate(Viewer v, int seconds)
        {
            var me = Process.GetCurrentProcess();
            TimeSpan cpu0 = me.TotalProcessorTime;
            long f0 = Interlocked.Read(ref v.St.FramesDone), b0 = v.BytesReceived(), t0 = Stopwatch.GetTimestamp();
            var perSec = new List<double>();
            long fl = f0, tl = t0;
            for (int s = 0; s < seconds; s++)
            {
                Thread.Sleep(1000);
                long f = Interlocked.Read(ref v.St.FramesDone), t = Stopwatch.GetTimestamp();
                perSec.Add((f - fl) / ((t - tl) / (double)Stopwatch.Frequency)); fl = f; tl = t;
            }
            double sec = (Stopwatch.GetTimestamp() - t0) / (double)Stopwatch.Frequency;
            me.Refresh();
            double cpu = (me.TotalProcessorTime - cpu0).TotalSeconds / sec * 100;
            perSec.Sort();
            return string.Format("{0:F1} images/s (worst second {1:F0}, best {2:F0}), {3:F1} MB/s received, viewer CPU {4:F0}% of one core",
                (Interlocked.Read(ref v.St.FramesDone) - f0) / sec, perSec[0], perSec[perSec.Count - 1], (v.BytesReceived() - b0) / sec / 1e6, cpu);
        }

        // CPU of Hyprland, naka-stream and wayvnc over 5 s (top), printed by the Linux side as "CPU" lines.
        const string TopCmd = "sleep 1; top -b -d 5 -n 2 -p $(pgrep -d, -x 'Hyprland|naka-stream|wayvnc') | awk '/^top -/{n++} n==2 && $1 ~ /^[0-9]+$/ {print \"CPU \" $12 \" \" $9 \"%\"}'";
        static string LinuxCpu(Viewer v, int fromLine)
        {
            var sb = new StringBuilder();
            lock (v.LinuxLines)
                for (int i = fromLine; i < v.LinuxLines.Count; i++)
                {
                    int k = v.LinuxLines[i].IndexOf(" CPU ");
                    if (k >= 0) sb.Append((sb.Length > 0 ? ", " : "") + v.LinuxLines[i].Substring(k + 5));
                }
            return sb.Length > 0 ? "    Linux CPU (of one core): " + sb + "\r\n" : "";
        }
        static int LinuxMark(Viewer v) { lock (v.LinuxLines) return v.LinuxLines.Count; }

        // The terminal's rectangle on the output, from hyprctl (printed by the Linux side).
        static bool WatchTerminal(Viewer v)
        {
            int from = LinuxMark(v);
            v.RunInWsl("hyprctl clients -j | python3 -c 'import json,sys\nfor c in json.load(sys.stdin):\n  if c[\"class\"]==\"foot\": print(\"FOOT\", *c[\"at\"], *c[\"size\"]); break'");
            for (int t = 0; t < 40; t++)
            {
                Thread.Sleep(50);
                lock (v.LinuxLines)
                    for (int i = from; i < v.LinuxLines.Count; i++)
                    {
                        int k = v.LinuxLines[i].IndexOf(" FOOT ");
                        if (k < 0) continue;
                        var f = v.LinuxLines[i].Substring(k + 6).Split(' ');
                        v.St.WatchX = int.Parse(f[0]); v.St.WatchY = int.Parse(f[1]);
                        v.St.WatchW = int.Parse(f[2]); v.St.WatchH = int.Parse(f[3]);
                        return true;
                    }
            }
            return false;
        }

        public static void Run(Viewer v)
        {
            var r = new StringBuilder();
            try
            {
                r.AppendLine("Nakaniwa WSL GPU viewer - bench " + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
                r.AppendLine("viewer: " + v.DesktopW + "x" + v.DesktopH + " at " + (v.RefreshMhzValue / 1000.0) + " Hz, " + v.Streams + " data connections");
                Thread.Sleep(3000);
                v.RunInWsl("pkill -x weston-simple-e; hyprctl dispatch workspace 1; hyprctl dispatch focuswindow class:foot");
                Thread.Sleep(1000);
                if (v.BenchVncOnly) { r.AppendLine(); r.Append(VncSection(v)); throw new OperationCanceledException(); }
                if (v.BenchKeys) { KeyTest(v); r.AppendLine("keys sent"); throw new OperationCanceledException(); }

                r.AppendLine();
                r.AppendLine("1. Key typed in a terminal (foot) -> first screen update, idle desktop");
                r.Append(Latency(v, 40));

                r.AppendLine();
                r.AppendLine("2. Images/s");
                int mark = LinuxMark(v);
                v.RunInWsl(TopCmd);
                r.AppendLine("  idle desktop:               " + Rate(v, 7));
                r.Append(LinuxCpu(v, mark));
                v.RunInWsl("weston-simple-egl -f");
                Thread.Sleep(2500);
                mark = LinuxMark(v);
                v.RunInWsl(TopCmd);
                r.AppendLine("  fullscreen GL animation:    " + Rate(v, 8));
                r.Append(LinuxCpu(v, mark));
                v.RunInWsl("pkill -x weston-simple-e");
                Thread.Sleep(800);
                v.RunInWsl("weston-simple-egl");
                Thread.Sleep(2500);
                mark = LinuxMark(v);
                v.RunInWsl(TopCmd);
                r.AppendLine("  windowed GL animation:      " + Rate(v, 8));
                r.Append(LinuxCpu(v, mark));

                r.AppendLine();
                r.AppendLine("3. Key typed in the terminal while the GL animation runs in the next window");
                v.RunInWsl("hyprctl dispatch focuswindow class:foot");
                Thread.Sleep(500);
                if (WatchTerminal(v)) r.Append(LatencyBusy(v, 30));
                else r.AppendLine("  (terminal not found)");
                v.RunInWsl("pkill -x weston-simple-e");
                Thread.Sleep(1000);

                r.AppendLine();
                v.RunInWsl("for i in $(seq 12); do hyprctl dispatch workspace 2 >/dev/null; sleep 0.35; hyprctl dispatch workspace 1 >/dev/null; sleep 0.35; done");
                Thread.Sleep(300);
                r.AppendLine("4. Workspace slide loop:      " + Rate(v, 7));
                Thread.Sleep(1500);
                v.RunInWsl("hyprctl dispatch workspace 1");
                Thread.Sleep(500);

                r.AppendLine();
                r.Append(VncSection(v));

                r.AppendLine();
                r.AppendLine("Linux side (naka-stream, last lines):");
                lock (v.LinuxLines)
                {
                    int from = Math.Max(0, v.LinuxLines.Count - 30);
                    for (int i = from; i < v.LinuxLines.Count; i++) r.AppendLine("  " + v.LinuxLines[i]);
                }
            }
            catch (OperationCanceledException) { }
            catch (Exception e) { r.AppendLine("bench error: " + e); }
            File.WriteAllText(v.BenchOut, r.ToString());
            Viewer.Log("bench written to " + v.BenchOut);
            v.BeginInvoke((Action)(() => v.Close()));
        }

        // --bench-full FILE: the Nakaniwa desktop (decision 0015, rice and scale as the owner sees them):
        // key -> screen in the terminal, images/s and frame pacing for the usual cases, and
        // key -> screen with a GL animation next to the terminal.
        const string Term = "com.mitchellh.ghostty";
        static string Focus(string cls) { return "hyprctl dispatch 'hl.dsp.focus({ window = \"class:" + cls + "\" })' >/dev/null"; }
        public static void RunFull(Viewer v)
        {
            var r = new StringBuilder();
            try
            {
                r.AppendLine("Nakaniwa - bench of the desktop " + DateTime.Now.ToString("yyyy-MM-dd HH:mm"));
                r.AppendLine("window: " + v.DesktopW + "x" + v.DesktopH + " at " + (v.RefreshMhzValue / 1000.0) + " Hz, " + v.Streams + " data connections");
                Thread.Sleep(4000);
                v.RunInWsl("pkill -f [g]lmark2-es2-wayland; pkill -f \"[c]lass=nakaniwa.bench.term\"; hyprctl dispatch \"hl.dsp.focus({ workspace = 1 })\" >/dev/null; " +
                           "hyprctl clients -j | grep -q '\"class\": \"" + Term + "\"' || { ghostty >/dev/null 2>&1 & sleep 1.5; }; " +
                           Focus(Term));
                Thread.Sleep(3000);

                r.AppendLine();
                r.AppendLine("1. Key typed in the terminal (Ghostty) -> first screen update, idle desktop");
                r.Append(Latency(v, 40));
                r.AppendLine("   the same in foot (a terminal drawn by the CPU), for reference:");
                v.RunInWsl("foot --app-id naka-bench-foot >/dev/null 2>&1 & sleep 1.5; " + Focus("naka-bench-foot"));
                Thread.Sleep(3000);
                r.Append(Latency(v, 25));
                v.RunInWsl("pkill -f '[a]pp-id naka-bench-foot'; sleep 0.5; " + Focus(Term));
                Thread.Sleep(1500);

                r.AppendLine();
                r.AppendLine("1b. Mouse moved -> cursor moved on screen (Hyprland draws the cursor), idle desktop");
                r.Append(PointerLatency(v, 40));
                r.AppendLine();
                r.AppendLine("1c. Keyboard: a held key, Num Lock and Caps Lock (typed into foot running cat)");
                r.Append(KeysCheck(v));

                r.AppendLine();
                r.AppendLine("2. Images/s and pacing (intervals between presented frames; stutter = more than 1.5 refresh periods, gaps over 50 ms not counted)");
                Section(v, r, "idle desktop", null, null, 5);
                Section(v, r, "glmark2 window", "glmark2-es2-wayland -s 800x600 --run-forever -b build >/dev/null 2>&1", "pkill -f [g]lmark2-es2-wayland", 8);
                Section(v, r, "Ghostty, ~400 lines/s", "ghostty --class=nakaniwa.bench.term -e sh -c 'i=0; while :; do i=$((i+1)); echo line $i; sleep 0.002; done'", "pkill -f \"[c]lass=nakaniwa.bench.term\"", 8);
                Section(v, r, "workspace slide loop", "for i in $(seq 14); do hyprctl dispatch \"hl.dsp.focus({ workspace = 2 })\" >/dev/null; sleep 0.35; hyprctl dispatch \"hl.dsp.focus({ workspace = 1 })\" >/dev/null; sleep 0.35; done", "hyprctl dispatch \"hl.dsp.focus({ workspace = 1 })\" >/dev/null", 8);
                Thread.Sleep(1500);

                r.AppendLine();
                r.AppendLine("3. Key typed in the terminal while glmark2 runs in the next window");
                v.RunInWsl("glmark2-es2-wayland -s 800x600 --run-forever -b build >/dev/null 2>&1");
                Thread.Sleep(2500);
                v.RunInWsl(Focus(Term));
                Thread.Sleep(500);
                if (WatchWindow(v, Term)) r.Append(LatencyBusy(v, 30));
                else r.AppendLine("  (terminal not found)");
                v.RunInWsl("pkill -f [g]lmark2-es2-wayland");
                Thread.Sleep(1000);

                r.AppendLine();
                r.AppendLine("Linux side (last lines):");
                lock (v.LinuxLines)
                {
                    int from = Math.Max(0, v.LinuxLines.Count - 25);
                    for (int i = from; i < v.LinuxLines.Count; i++) r.AppendLine("  " + v.LinuxLines[i]);
                }
            }
            catch (Exception e) { r.AppendLine("bench error: " + e); }
            File.WriteAllText(v.BenchOut, r.ToString());
            Viewer.Log("bench written to " + v.BenchOut);
            v.BeginInvoke((Action)(() => v.Close()));
        }

        // The pointer jumps between two points; time to the first presented frame after each move.
        static string PointerLatency(Viewer v, int samples)
        {
            var xs = new List<double>(); int misses = 0;
            int w = v.DesktopW, h = v.DesktopH;
            for (int i = 0; i < samples; i++)
            {
                WaitQuiet(v, 200, 3000);
                long c0 = Interlocked.Read(ref v.St.FramesDone);
                long t0 = Stopwatch.GetTimestamp();
                v.SendInput(2, w * (i % 2 == 0 ? 55 : 60) / 100, h * 60 / 100, w, h);
                bool got = false;
                while (Ms(Stopwatch.GetTimestamp() - t0) < 1000)
                {
                    v.FrameEvent.WaitOne(50);
                    if (Interlocked.Read(ref v.St.FramesDone) > c0) { got = true; break; }
                }
                if (got) xs.Add(Ms(Interlocked.Read(ref v.St.LastPresentTicks) - t0)); else misses++;
                Thread.Sleep(80);
            }
            return "  move -> frame presented:  " + Stats(xs) + (misses > 0 ? "\r\n  no frame after the move: " + misses : "") + "\r\n";
        }

        // A key held 1.5 s while the viewer repeats "down" every 33 ms, as Windows does: Linux must
        // repeat it at Hyprland's rate (about 23 characters with the defaults 600 ms / 25 per s), not
        // at Windows' (about 45). Then the keypad with Num Lock on, and "a" with Caps Lock on and off.
        static string KeysCheck(Viewer v)
        {
            v.RunInWsl("rm -f /tmp/naka-keys.txt; foot --app-id naka-bench-keys sh -c 'cat > /tmp/naka-keys.txt' >/dev/null 2>&1 & sleep 1.5; " + Focus("naka-bench-keys"));
            Thread.Sleep(3000);
            Action<int> tap = k => { v.SendInput(1, k, 1); v.SendInput(1, k, 0); Thread.Sleep(40); };
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < 1500) { v.SendInput(1, 16, 1); Thread.Sleep(33); }
            v.SendInput(1, 16, 0);
            Thread.Sleep(100);
            tap(28);                                        // Enter
            v.SendInput(9, 0, 1); Thread.Sleep(50);         // Num Lock on
            tap(79); tap(80);                               // keypad 1, 2
            v.SendInput(9, 1, 0); Thread.Sleep(50);         // Caps Lock on, Num Lock off
            tap(16);                                        // A
            v.SendInput(9, 0, 0); Thread.Sleep(50);
            tap(16);                                        // a
            tap(28);
            Thread.Sleep(300);
            v.RestoreLocks();
            int from = LinuxMark(v);
            v.RunInWsl("python3 -c 'l=open(\"/tmp/naka-keys.txt\").read().split(\"\\n\")\nprint(\"KEYS\", len(l[0]), repr(l[1]) if len(l) > 1 else \"-\")'; pkill -f '[a]pp-id naka-bench-keys'");
            for (int t = 0; t < 60; t++)
            {
                Thread.Sleep(50);
                lock (v.LinuxLines)
                    for (int i = from; i < v.LinuxLines.Count; i++)
                    {
                        int k = v.LinuxLines[i].IndexOf(" KEYS ");
                        if (k < 0) continue;
                        var f = v.LinuxLines[i].Substring(k + 6).Split(new[] { ' ' }, 2);
                        return "  held 1.5 s: " + f[0] + " characters (Hyprland's repeat: about 23; Windows' repeats: about 45)\r\n" +
                               "  Num Lock keypad 1 2, Caps Lock a, a: " + f[1] + " (expected '12Aa')\r\n";
                    }
            }
            return "  (no result)\r\n";
        }

        static void Section(Viewer v, StringBuilder r, string name, string start, string stop, int seconds)
        {
            if (start != null) { v.RunInWsl(start); Thread.Sleep(2500); }
            int mark = LinuxMark(v);
            v.RunInWsl(TopCmd);
            long f0 = Interlocked.Read(ref v.St.FramesDone);
            string rate = Rate(v, seconds);
            long f1 = Interlocked.Read(ref v.St.FramesDone);
            r.AppendLine(string.Format("  {0,-24} {1}", name + ":", rate));
            if (start != null) r.AppendLine("    " + Pacing(v, f0, f1));
            r.Append(LinuxCpu(v, mark));
            lock (v.LinuxLines)
                for (int i = v.LinuxLines.Count - 1; i >= mark; i--)
                    if (v.LinuxLines[i].Contains("naka-stream:") && v.LinuxLines[i].Contains("frames/s"))
                    {
                        r.AppendLine("    last Linux stats: " + v.LinuxLines[i].Substring(v.LinuxLines[i].IndexOf("naka-stream:") + 13));
                        break;
                    }
            if (stop != null) { v.RunInWsl(stop); Thread.Sleep(1200); }
        }

        static string Pacing(Viewer v, long f0, long f1)
        {
            if (f1 - f0 > FrameStats.Ring - 1) f0 = f1 - (FrameStats.Ring - 1);
            double period = 1e6 / Math.Max(1, v.RefreshMhzValue);
            var xs = new List<double>();
            int stutters = 0;
            for (long f = f0 + 1; f < f1; f++)
            {
                double d = Ms(v.St.PresentRing[(int)(f & (FrameStats.Ring - 1))] - v.St.PresentRing[(int)((f - 1) & (FrameStats.Ring - 1))]);
                if (d > 50) continue;
                if (d > 1.5 * period) stutters++;
                xs.Add(d);
            }
            if (xs.Count == 0) return "pacing: no frame";
            xs.Sort();
            Func<double, double> q = p => xs[Math.Min(xs.Count - 1, (int)Math.Round(p * (xs.Count - 1)))];
            return string.Format("pacing: interval median {0:F1} ms, p95 {1:F1}, p99 {2:F1}, max {3:F1}; stutters {4} of {5} ({6:F1} %)",
                q(0.5), q(0.95), q(0.99), xs[xs.Count - 1], stutters, xs.Count, 100.0 * stutters / xs.Count);
        }

        // A window's rectangle on the output, in output pixels (logical size x the monitor's scale).
        static bool WatchWindow(Viewer v, string cls)
        {
            int from = LinuxMark(v);
            v.RunInWsl("hyprctl -j clients > /tmp/naka-c.json; hyprctl -j monitors > /tmp/naka-m.json; python3 -c 'import json\ns=json.load(open(\"/tmp/naka-m.json\"))[0][\"scale\"]\nfor c in json.load(open(\"/tmp/naka-c.json\")):\n  if c[\"class\"]==\"" + cls + "\" and c[\"focusHistoryID\"]==0: print(\"WATCH\", *[round(x*s) for x in c[\"at\"]+c[\"size\"]]); break'");
            for (int t = 0; t < 40; t++)
            {
                Thread.Sleep(50);
                lock (v.LinuxLines)
                    for (int i = from; i < v.LinuxLines.Count; i++)
                    {
                        int k = v.LinuxLines[i].IndexOf(" WATCH ");
                        if (k < 0) continue;
                        var f = v.LinuxLines[i].Substring(k + 7).Split(' ');
                        v.St.WatchX = int.Parse(f[0]); v.St.WatchY = int.Parse(f[1]);
                        v.St.WatchW = int.Parse(f[2]); v.St.WatchH = int.Parse(f[3]);
                        return true;
                    }
            }
            return false;
        }

        // --bench-keys: types, by key position, the AZERTY row "a z e r t y", the digit row without
        // and with Shift, the <> key, and AltGr combinations, into the terminal. Look at the result.
        static void KeyTest(Viewer v)
        {
            v.RunInWsl("hyprctl dispatch focuswindow class:foot");
            Thread.Sleep(500);
            Action<int> tap = k => { v.SendInput(1, k, 1); v.SendInput(1, k, 0); Thread.Sleep(30); };
            Action<int, int> chord = (m, k) => { v.SendInput(1, m, 1); tap(k); v.SendInput(1, m, 0); Thread.Sleep(30); };
            tap(57);                                                   // space
            foreach (int k in new[] { 16, 17, 18, 19, 20, 21 }) tap(k);  // a z e r t y
            tap(57);
            foreach (int k in new[] { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }) tap(k);  // & é " ' ( - è _ ç à
            tap(57);
            foreach (int k in new[] { 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }) chord(42, k);  // 1..0 with Shift
            tap(57);
            tap(86); chord(42, 86);                                    // < >
            tap(57);
            chord(100, 3); chord(100, 4); chord(100, 18); chord(100, 11); // AltGr: ~ # euro @
            tap(57);
            foreach (int k in new[] { 39, 50, 51, 52, 53 }) tap(k);   // m , ; : !
        }

        // 5. The same through wayvnc on the same Hyprland, naka-stream paused meanwhile.
        static string VncSection(Viewer v)
        {
            var r = new StringBuilder();
            int fps = v.VncFps > 0 ? v.VncFps : (int)Math.Round(v.RefreshMhzValue / 1000.0);
            r.AppendLine("5. VNC on the same Hyprland: wayvnc --max-fps=" + fps + ", raw encoding, TCP to WSL's localhost; naka-stream paused");
            VncProbe vnc = null;
            v.SendInput(8, 1);
            try
            {
                // As in the feasibility study: wayvnc without GALLIUM_DRIVER (it would pick d3d12 GBM buffers).
                v.RunInWsl("pkill -x wayvnc; sleep 0.3; env -u GALLIUM_DRIVER wayvnc --max-fps=" + fps + " -o NAKA-1 0.0.0.0 5900");
                for (int t = 0; t < 20 && vnc == null; t++)
                {
                    Thread.Sleep(500);
                    try { vnc = new VncProbe(5900); } catch { }
                }
                if (vnc == null) { r.AppendLine("  wayvnc did not answer on localhost:5900"); return r.ToString(); }
                Thread.Sleep(1500);
                v.RunInWsl("hyprctl dispatch focuswindow class:foot");
                Thread.Sleep(500);
                var lat = new List<double>();
                for (int i = 0; i < 40; i++)
                {
                    VncQuiet(vnc, 250, 3000);
                    long u0 = Interlocked.Read(ref vnc.Updates);
                    long t0 = Stopwatch.GetTimestamp();
                    vnc.Key(0x61, true);                                // "a"
                    while (Ms(Stopwatch.GetTimestamp() - t0) < 1000 && Interlocked.Read(ref vnc.Updates) == u0) vnc.UpdateEvent.WaitOne(20);
                    if (Interlocked.Read(ref vnc.Updates) > u0) lat.Add(Ms(Interlocked.Read(ref vnc.LastUpdateTicks) - t0));
                    vnc.Key(0x61, false);
                    Thread.Sleep(120);
                    VncQuiet(vnc, 150, 2000);
                    vnc.Key(0xff08, true); vnc.Key(0xff08, false);      // BackSpace
                    Thread.Sleep(120);
                }
                r.AppendLine("  key -> update received:     " + Stats(lat) + " (" + vnc.Size + ")");
                foreach (var test in new[] { "weston-simple-egl -f", "weston-simple-egl" })
                {
                    v.RunInWsl(test);
                    Thread.Sleep(2500);
                    int mark = LinuxMark(v);
                    v.RunInWsl(TopCmd);
                    long n0 = Interlocked.Read(ref vnc.Updates), b0 = Interlocked.Read(ref vnc.Bytes), t0 = Stopwatch.GetTimestamp();
                    Thread.Sleep(8000);
                    double sec = Ms(Stopwatch.GetTimestamp() - t0) / 1000;
                    r.AppendLine(string.Format("  {0,-27} {1:F1} updates/s, {2:F1} MB/s received", (test.EndsWith("-f") ? "fullscreen" : "windowed") + " GL animation:",
                        (Interlocked.Read(ref vnc.Updates) - n0) / sec, (Interlocked.Read(ref vnc.Bytes) - b0) / sec / 1e6));
                    r.Append(LinuxCpu(v, mark));
                    v.RunInWsl("pkill -x weston-simple-e");
                    Thread.Sleep(1000);
                }
            }
            catch (Exception e) { r.AppendLine("  VNC error: " + e.Message); }
            finally
            {
                if (vnc != null) vnc.Close();
                v.RunInWsl("pkill -x wayvnc");
                v.SendInput(8, 0);
            }
            return r.ToString();
        }

        static void VncQuiet(VncProbe vnc, int quietMs, int maxMs)
        {
            var sw = Stopwatch.StartNew();
            while (sw.ElapsedMilliseconds < maxMs)
            {
                long last = Interlocked.Read(ref vnc.LastUpdateTicks);
                if (last == 0 || Ms(Stopwatch.GetTimestamp() - last) >= quietMs) return;
                Thread.Sleep(5);
            }
        }

        // With an animation on screen every frame changes: wait for the first frame that changes
        // the terminal's rectangle (the animation's own window is next to it, not over it).
        static string LatencyBusy(Viewer v, int samples)
        {
            var toPresent = new List<double>();
            int misses = 0;
            for (int i = 0; i < samples; i++)
            {
                Thread.Sleep(150);
                long t0 = Stopwatch.GetTimestamp();
                long seen = Interlocked.Read(ref v.St.WatchFrames);
                v.SendInput(1, 16, 1);
                bool got = false;
                while (Ms(Stopwatch.GetTimestamp() - t0) < 1000)
                {
                    v.FrameEvent.WaitOne(20);
                    if (Interlocked.Read(ref v.St.WatchFrames) > seen) { got = true; break; }
                }
                v.SendInput(1, 16, 0);
                if (got) toPresent.Add(Ms(Interlocked.Read(ref v.St.LastWatchPresentTicks) - t0)); else misses++;
                Thread.Sleep(150);
                v.SendInput(1, 14, 1); v.SendInput(1, 14, 0);
            }
            return "  key -> frame presented:    " + Stats(toPresent) + (misses > 0 ? "\r\n  no frame after the key: " + misses : "") + "\r\n";
        }
    }
}
