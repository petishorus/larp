// Nakaniwa Setup: the graphical installer of Nakaniwa (decision 0020). One window in the "Jade & Tide"
// look that installs Nakaniwa or updates it, and shows every step, the progress and the errors in
// plain words (French when Windows is in French, else English).
//
// It does not do the work itself: box/windows/install.ps1 does, exactly as in the console, run
// hidden with NAKA_SETUP_GUI=1 so that it prints lines this window reads:
//   @@probe <key> <value> / @@disk <C:>|<label>|<free bytes>|<SSD|HDD|>|<1 = Windows disk>
//                          install.ps1 -Probe: what the first page shows, nothing changed
//   @@step <check|copy|instance|window|path>   the step that starts
//   @@need restart / @@fail <reason>           why it stopped (virtualization, wsl-old, update…)
//   @@done                                     Nakaniwa is ready
// Every other line goes to the log (%LOCALAPPDATA%\Nakaniwa\install.log) and to "Details".
// Each "==> …" line among them is a detailed step (class Steps): shown under its main step with
// its time, a milestone for the percentage, and listed with its time at the end of install.log.
//
// Two ways to get it, both built by build-setup.ps1 with the C# compiler of the .NET Framework
// (C# 5, nothing to install):
//   Nakaniwa-Setup.exe   attached to each release: Nakaniwa is inside it (resource Nakaniwa.payload.zip),
//                    unpacked to %LOCALAPPDATA%\Nakaniwa\setup\payload before install.ps1 runs;
//   Install Nakaniwa.cmd in a clone or a release zip: builds it without the payload and starts it
//                    with --source <that folder>.

using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.Globalization;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;

namespace NakaniwaSetup
{
    // ---- Words, in French or English ----------------------------------------------------------------
    static class T
    {
        // The language chosen with the EN/FR buttons (%LOCALAPPDATA%\Nakaniwa\language: "fr" or "en", also
        // read by Nakaniwa.exe and written by Settings › Region & Language), else French when Windows'
        // display language or its formats (region) are French, as rice chat does
        static readonly string File_ = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Nakaniwa\language");
        // LARP's, its name until 2.6.0 (declared before Before, which reads it: C# fills these from top to bottom)
        static readonly string Old = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"LARP\language");
        // Nakaniwa's language when the installer opened ("" when unknown)
        public static readonly string Before = Read();
        static string Read()
        {
            foreach (string f in new[] { File_, Old })
                try { if (File.Exists(f)) return File.ReadAllText(f).Trim(); } catch { }
            return "";
        }
        public static bool Fr = Initial();
        static bool Initial()
        {
            if (Before != "") return Before.StartsWith("fr");
            return CultureInfo.CurrentUICulture.TwoLetterISOLanguageName == "fr"
                || CultureInfo.CurrentCulture.TwoLetterISOLanguageName == "fr";
        }
        public static void Set(bool fr)
        {
            Fr = fr;
            // Nakaniwa has a language already: it keeps it, unless "Nakaniwa in English" is on (naka update -Language)
            if (Before != "") return;
            try { Directory.CreateDirectory(Path.GetDirectoryName(File_)); File.WriteAllText(File_, fr ? "fr" : "en"); } catch { }
        }
        public static string S(string fr, string en) { return Fr ? fr : en; }
        public static string Gb(long bytes)
        {
            return string.Format(Fr ? "{0:N0} Go" : "{0:N0} GB", bytes / 1073741824.0);
        }
    }

    // ---- The log: %LOCALAPPDATA%\Nakaniwa\install.log (the one before: install.prev.log) -----------------
    static class Log
    {
        static readonly object gate = new object();
        public static readonly string Dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Nakaniwa");
        public static readonly string File_ = Path.Combine(Dir, "install.log");
        public static void Start()
        {
            try
            {
                Directory.CreateDirectory(Dir);
                string prev = Path.Combine(Dir, "install.prev.log");
                if (File.Exists(File_)) { if (File.Exists(prev)) File.Delete(prev); File.Move(File_, prev); }
            }
            catch { }
            Write("Nakaniwa Setup started, Windows " + Environment.OSVersion.Version + ", display " + CultureInfo.CurrentUICulture.Name + ", formats " + CultureInfo.CurrentCulture.Name);
        }
        public static void Write(string line)
        {
            lock (gate)
            {
                try { File.AppendAllText(File_, DateTime.Now.ToString("HH:mm:ss") + "  " + line + "\r\n", new UTF8Encoding(false)); }
                catch { }
            }
        }
    }

    static class N
    {
        [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
        [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
    }

    // ---- A hidden PowerShell running install.ps1 (or naka.ps1), line by line --------------------------
    class Runner
    {
        Process p;
        public event Action<string> Line;
        public event Action<int> Exited;
        public static string PowerShell
        {
            get { return Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe"); }
        }
        public void Start(string script, string args)
        {
            var psi = new ProcessStartInfo(PowerShell,
                "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" " + args);
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.RedirectStandardInput = true;      // a question nobody answers gets an empty line, not a hang
            psi.StandardOutputEncoding = Encoding.UTF8;
            psi.StandardErrorEncoding = Encoding.UTF8;
            psi.EnvironmentVariables["NAKA_SETUP_GUI"] = "1";
            // Not the script's folder: wslhost.exe keeps the one it was started in for as long as the
            // instance runs, and the next Nakaniwa Setup could not replace it
            psi.WorkingDirectory = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            Log.Write("run: " + script + " " + args);
            p = new Process();
            p.StartInfo = psi;
            p.EnableRaisingEvents = true;
            p.OutputDataReceived += delegate(object s, DataReceivedEventArgs e) { Feed(e.Data, false); };
            p.ErrorDataReceived += delegate(object s, DataReceivedEventArgs e) { Feed(e.Data, true); };
            p.Exited += delegate
            {
                p.WaitForExit();                   // the last lines are read before Exited is told
                int code = p.ExitCode;
                Log.Write("exit code " + code);
                if (Exited != null) Exited(code);
            };
            p.Start();
            p.StandardInput.Close();
            p.BeginOutputReadLine();
            p.BeginErrorReadLine();
        }
        void Feed(string data, bool err)
        {
            if (data == null) return;
            // wsl.exe writes UTF-16: its letters come with a NUL each
            string l = Clean(data);
            if (l.Length == 0) return;
            if (err) l = "!! " + l;
            Log.Write(l);
            if (Line != null) Line(l);
        }
        // The scripts inside the instance color their lines (say: "\e[1;36m==> …\e[0m") and some tools
        // redraw a line with \r: keep the text alone, as it reads in the end
        static readonly Regex Ansi = new Regex(@"\x1B(\[[0-9;?]*[ -/]*[@-~]|\][^\x07\x1B]*(\x07|\x1B\\)|[()][0-9A-B]|[=>])");
        public static string Clean(string data)
        {
            string l = Ansi.Replace(data.Replace("\0", ""), "");
            int cr = l.TrimEnd('\r').LastIndexOf('\r');
            if (cr >= 0) l = l.Substring(cr + 1);
            return l.TrimEnd();
        }
        public bool Running { get { try { return p != null && !p.HasExited; } catch { return false; } } }
        public void Kill()
        {
            // the whole tree: powershell, wsl.exe and what they started
            try
            {
                var k = new ProcessStartInfo("taskkill.exe", "/PID " + p.Id + " /T /F");
                k.CreateNoWindow = true; k.UseShellExecute = false;
                Process.Start(k).WaitForExit(10000);
                Log.Write("stopped by the user");
            }
            catch { }
        }
    }

    // ---- The detailed steps: one for each "==> …" line the scripts print -----------------------------
    class Sub
    {
        public int Main;                       // index in stepIds
        public string Raw, Label;              // the script's words, the words shown
        public float At = -1;                  // where it starts in its main step, 0 → 1 (-1: not a milestone)
        public DateTime Start, End = DateTime.MinValue;
        public int Count, Total;               // pacman's "(12/345) installing …"
        public bool Warn;                      // a "! …" or "[!] …" line came during it
        public bool Bad;                       // the run stopped during it
        public bool Running { get { return End == DateTime.MinValue; } }
        public TimeSpan Took { get { return (Running ? DateTime.Now : End) - Start; } }
    }

    static class Steps
    {
        // The scripts' "==> " lines, by their start, with what the window shows (French, English) and
        // where they sit in the long step (the instance: 0 → 1) when Nakaniwa is installed, then updated.
        // Rough guesses (the packages and the aquamarine build are the long ones): tune them with the
        // step times install.log ends with.
        // -1: not a milestone in that kind of run.
        static readonly object[][] Known = {
            new object[] { "Windows and WSL", "Windows et WSL", "Windows and WSL", -1f, -1f },
            new object[] { "Copying Nakaniwa", "Copie des fichiers de Nakaniwa", "Copying Nakaniwa's files", -1f, -1f },
            new object[] { "Nakaniwa runs from", "Nakaniwa tourne depuis ce dossier", "Nakaniwa runs from this folder", -1f, -1f },
            new object[] { "Instances of the Box", "Instances de la Box", "The Box's instances", 0f, 0f },
            new object[] { "WSL's swap file", "Fichier d'échange de WSL", "WSL's swap file", 0f, -1f },
            new object[] { "Installing ", "Installation de l'instance", "Installing the instance", 0f, -1f },
            new object[] { "Nakaniwa-", "Instance déjà là : mise à jour", "Instance found: updating it", -1f, 0.03f },
            new object[] { "LARP-", "Instance déjà là : mise à jour", "Instance found: updating it", -1f, 0.03f },   // made before 3.0.0
            new object[] { "Creating the WSL instance", "Création de l'instance (téléchargement d'Arch)", "Creating the instance (Arch download)", 0.01f, -1f },
            new object[] { "System and user", "Système et utilisateur", "System and user", 0.07f, -1f },
            new object[] { "pacman keyring", "Clés de pacman", "pacman keys", 0.08f, -1f },
            new object[] { "packages pinned", "Mise à jour d'Arch (paquets épinglés)", "Updating Arch (pinned packages)", 0.09f, -1f },
            new object[] { "user ", "Ton utilisateur Linux", "Your Linux user", 0.19f, -1f },
            new object[] { "Desktop (setup-wsl.sh", "Bureau (setup-wsl.sh)", "Desktop (setup-wsl.sh)", 0.20f, -1f },
            new object[] { "Backup of", "Sauvegarde avant la mise à jour", "Backup before the update", -1f, 0.04f },
            new object[] { "Update of", "Mise à jour (setup-wsl.sh)", "Update (setup-wsl.sh)", -1f, 0.35f },
            new object[] { "Guest:", "Contrôle de l'instance", "Checking the instance", 0.21f, 0.36f },
            new object[] { "Moving the packages", "Paquets avancés à la date testée", "Moving the packages to the tested date", 0.22f, 0.37f },
            new object[] { "Packages", "Paquets du bureau", "Desktop packages", 0.22f, 0.40f },
            new object[] { "Patched aquamarine", "aquamarine patché (compilation)", "Patched aquamarine (build)", 0.60f, 0.55f },
            new object[] { "naka-stream", "naka-stream et dxg-dmabuf-shim (compilation)", "naka-stream and dxg-dmabuf-shim (build)", 0.70f, 0.62f },
            new object[] { "Nakaniwa tools and rices", "Outils Nakaniwa et rices", "Nakaniwa tools and rices", 0.76f, 0.68f },
            new object[] { "Extensions", "Extensions (Ricing)", "Extensions (Ricing)", 0.84f, 0.78f },
            new object[] { "The look", "Apparence « Jade & Tide »", "The \"Jade & Tide\" look", 0.90f, 0.85f },
            new object[] { "Graphics", "Graphisme (GPU)", "Graphics (GPU)", 0.93f, 0.88f },
            new object[] { "Done", "Bureau prêt", "Desktop ready", 0.95f, 0.90f },
            new object[] { "Health of", "Vérification de l'instance", "Checking the instance", 0.95f, 0.01f },
            new object[] { "Window", "Fenêtre Nakaniwa et raccourcis", "Nakaniwa window and shortcuts", 0.99f, -1f },
            new object[] { "The naka command", "Commande naka", "The naka command", -1f, -1f },
        };

        public static Sub Make(string raw, int main, bool update)
        {
            var sub = new Sub { Main = main, Raw = raw, Label = raw, Start = DateTime.Now };
            foreach (var k in Known)
            {
                if (!raw.StartsWith((string)k[0], StringComparison.Ordinal)) continue;
                sub.Label = T.S((string)k[1], (string)k[2]);
                sub.At = (float)k[update ? 4 : 3];
                if (raw.StartsWith("Health of") && raw.EndsWith("after the update"))
                { sub.Label = T.S("Vérification après la mise à jour", "Checking after the update"); sub.At = 0.92f; }
                else if (raw.StartsWith("Health of") && raw.EndsWith("before the backup")) sub.At = 0.02f;
                break;
            }
            return sub;
        }

        // The milestone after this one in that kind of run (1: the end of the step)
        public static float Next(float at, bool update)
        {
            float n = 1f;
            foreach (var k in Known)
            {
                float v = (float)k[update ? 4 : 3];
                if (v > at && v < n) n = v;
            }
            return n;
        }

        // pacman, without a terminal: "(12/345) installing foo" / upgrading / reinstalling
        static readonly Regex Counter = new Regex(@"^\s*\(\s*(\d+)/(\d+)\)\s+(installing|upgrading|reinstalling|downgrading)\s");
        public static bool Count(string line, Sub sub)
        {
            var m = Counter.Match(line);
            if (!m.Success || sub == null) return false;
            sub.Count = int.Parse(m.Groups[1].Value); sub.Total = int.Parse(m.Groups[2].Value);
            return true;
        }

        public static string Took(TimeSpan t)
        {
            return t.TotalSeconds < 60 ? string.Format("{0} s", (int)t.TotalSeconds)
                                       : string.Format("{0} min {1:00}", (int)t.TotalMinutes, t.Seconds);
        }
    }

    class Disk
    {
        public string Letter, Label, Kind;
        public long Free;
        public bool System;
    }

    // ---- The window -------------------------------------------------------------------------------------
    class SetupForm : Form
    {
        // Jade & Tide (docs/BRAND.md)
        static readonly Color Ink = Color.FromArgb(0x0b, 0x12, 0x30), Night = Color.FromArgb(0x12, 0x1d, 0x47);
        static readonly Color NightHover = Color.FromArgb(0x1f, 0x2a, 0x5a), Royal = Color.FromArgb(0x1f, 0x3f, 0x94);
        static readonly Color Pearl = Color.FromArgb(0xee, 0xf3, 0xf8), Silver = Color.FromArgb(0xd9, 0xde, 0xe9);
        static readonly Color Mist = Color.FromArgb(0x8a, 0x97, 0xb3), Gold = Color.FromArgb(0xd7, 0xb4, 0x6a);
        static readonly Color GoldLight = Color.FromArgb(0xf2, 0xdc, 0xa0), Jade = Color.FromArgb(0x5d, 0xbb, 0xa6);
        static readonly Color Hydro = Color.FromArgb(0x4c, 0xc6, 0xee), Spray = Color.FromArgb(0xa9, 0xf0, 0xf4), Rose = Color.FromArgb(0xe8, 0x78, 0x8a);
        static readonly Color Console_ = Color.FromArgb(0x07, 0x0c, 0x22);

        enum Page { Checking, Ready, Options, Running, Done, Failed, Restart }
        Page page = Page.Checking;

        readonly float s;                      // DPI scale
        readonly Image logo, wall;            // the emblem, the panorama of the header
        readonly Dictionary<string, Image> icons = new Dictionary<string, Image>();   // the tiles of the last page
        string source;                         // the Nakaniwa folder install.ps1 runs from
        readonly string payloadDir = Path.Combine(Log.Dir, @"setup\payload");
        string version = "";

        // what install.ps1 -Probe said
        readonly Dictionary<string, string> probe = new Dictionary<string, string>();
        readonly List<Disk> disks = new List<Disk>();
        int chosen = -1;
        bool update;
        string blocker;                        // a reason Nakaniwa cannot be installed on this PC

        // the run
        Runner runner;
        readonly string[] stepIds = { "check", "copy", "instance", "window", "path" };
        int step = -1;
        DateTime started, stepStarted;
        string status = "", lastError = "", failReason = "", needs = "";
        readonly List<string> lines = new List<string>();
        readonly List<Sub> subs = new List<Sub>();   // the detailed steps, in order
        float shown;                           // the progress shown: it never goes back
        DateTime copied = DateTime.MinValue;   // "Copy the log" was clicked
        // the log, painted in the window (always on while it runs): its lines, their colors, the scroll
        readonly List<KeyValuePair<string, Color>> logLines = new List<KeyValuePair<string, Color>>();
        int logScroll;                         // lines up from the end
        RectangleF logRect = RectangleF.Empty;
        readonly TextBox userBox;              // Options: the Linux user name
        bool ricing = true, openAtEnd = true;  // Options
        bool backup = true;                    // Options of an update: the backup before it
        bool setLanguage;                      // Options of an update: Nakaniwa in the installer's language too
        bool showDetails, cancelled;
        string reportState = "";               // "", "running", "done", "failed"

        // painted buttons and links: rebuilt at each paint
        class Hot { public RectangleF R; public Action Do; public bool Primary; }
        readonly List<Hot> hots = new List<Hot>();
        PointF mouse = new PointF(-1, -1);
        Action primary, escape;
        readonly System.Windows.Forms.Timer tick = new System.Windows.Forms.Timer();
        int frame;

        public SetupForm(string sourceArg)
        {
            source = sourceArg;
            using (var g = CreateGraphics()) s = g.DpiX / 96f;
            // A small screen (1366×768 at 125 %…): the whole page smaller, never its buttons cut off
            var room = Screen.PrimaryScreen.WorkingArea;
            s = Math.Min(s, Math.Min((room.Width - 24) / 860f, (room.Height - 24 - SystemInformation.CaptionHeight) / 660f));
            Text = T.S("Installer Nakaniwa", "Install Nakaniwa");
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.CenterScreen;
            ClientSize = new Size(Px(860), Px(676));
            BackColor = Ink;
            DoubleBuffered = true;
            KeyPreview = true;
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { }
            logo = Res("Nakaniwa.logo.png");
            wall = Res("Nakaniwa.panorama.jpg");
            foreach (var n in new[] { "make", "desktop", "restart" }) icons[n] = Res("Nakaniwa.icon." + n + ".png");

            MouseWheel += delegate(object o, MouseEventArgs e)
            {
                if (!logRect.Contains(e.Location)) return;
                logScroll = Math.Max(0, Math.Min(logLines.Count, logScroll + e.Delta / 120 * 3));
                Invalidate();
            };

            userBox = new TextBox();
            userBox.BorderStyle = BorderStyle.None; userBox.BackColor = Night; userBox.ForeColor = Pearl;
            userBox.Font = new Font("Segoe UI", 16 * s, FontStyle.Regular, GraphicsUnit.Pixel);
            userBox.MaxLength = 32; userBox.Visible = false;
            userBox.Text = LinuxName(Environment.UserName);
            userBox.TextChanged += delegate { Invalidate(); };
            Controls.Add(userBox);

            tick.Interval = 50;
            tick.Tick += delegate
            {
                frame++;
                if (page == Page.Checking || page == Page.Running || (DateTime.Now - copied).TotalSeconds < 4) Invalidate();
            };
            tick.Start();

            MouseMove += delegate(object o, MouseEventArgs e) { mouse = e.Location; Cursor = HotAt(mouse) != null ? Cursors.Hand : Cursors.Default; Invalidate(); };
            MouseLeave += delegate { mouse = new PointF(-1, -1); Invalidate(); };
            MouseClick += delegate(object o, MouseEventArgs e)
            {
                if (e.Button != MouseButtons.Left) return;
                var h = HotAt(e.Location);
                if (h != null) h.Do();
            };
            KeyDown += delegate(object o, KeyEventArgs e)
            {
                if (e.KeyCode == Keys.Enter && primary != null ) { e.Handled = true; primary(); }
                else if (e.KeyCode == Keys.Escape && escape != null) { e.Handled = true; escape(); }
            };
            FormClosing += OnClosing;
            Shown += delegate { DarkTitle(); BeginProbe(); };
        }

        int Px(float v) { return (int)Math.Round(v * s); }
        static Image Res(string name)
        {
            try { return Image.FromStream(Assembly.GetExecutingAssembly().GetManifestResourceStream(name)); }
            catch { return null; }
        }
        void DarkTitle()
        {
            int on = 1;
            try { if (N.DwmSetWindowAttribute(Handle, 20, ref on, 4) != 0) N.DwmSetWindowAttribute(Handle, 19, ref on, 4); } catch { }
        }
        Hot HotAt(PointF p)
        {
            foreach (var h in hots) if (h.R.Contains(p)) return h;
            return null;
        }
        void Ui(Action a)
        {
            if (IsDisposed) return;
            try { BeginInvoke(a); } catch { }
        }

        // ---- 1. Checking: unpack Nakaniwa if it is inside this exe, then install.ps1 -Probe --------------------
        void BeginProbe()
        {
            page = Page.Checking;
            status = T.S("Vérification de ton PC…", "Checking your PC…");
            Invalidate();
            new Thread(delegate()
            {
                try { if (source == null) Unpack(); }
                catch (Exception ex)
                {
                    Log.Write("unpack failed: " + ex);
                    Ui(delegate { Fail("", T.S("Nakaniwa n'a pas pu être décompressé : ", "Nakaniwa could not be unpacked: ") + ex.Message); });
                    return;
                }
                try { version = File.ReadAllText(Path.Combine(source, "VERSION")).Trim(); } catch { }
                Log.Write("Nakaniwa " + version + " from " + source);
                var r = new Runner();
                var said = new List<string>();
                r.Line += delegate(string l) { lock (said) said.Add(l); };
                r.Exited += delegate(int code) { Ui(delegate { EndProbe(said, code); }); };
                try { r.Start(Script("install.ps1"), "-Probe"); }
                catch (Exception ex)
                {
                    Log.Write("probe failed: " + ex);
                    Ui(delegate { Fail("", T.S("PowerShell n'a pas pu démarrer : ", "PowerShell could not start: ") + ex.Message); });
                }
            }) { IsBackground = true }.Start();
        }

        string Script(string name) { return Path.Combine(source, @"box\windows\" + name); }

        void Unpack()
        {
            var zip = Assembly.GetExecutingAssembly().GetManifestResourceStream("Nakaniwa.payload.zip");
            if (zip == null) throw new Exception(T.S("cet installeur ne contient pas Nakaniwa (construis-le avec build-setup.ps1 -Payload)",
                                                     "this installer holds no Nakaniwa (build it with build-setup.ps1 -Payload)"));
            // the copy of an earlier run goes away; one still in use (see Runner.Start) stays, and this
            // one goes next to it
            string dir = payloadDir, setup = Path.GetDirectoryName(payloadDir);
            if (Directory.Exists(setup))
                foreach (string old in Directory.GetDirectories(setup, "payload-*")) try { Directory.Delete(old, true); } catch { }
            for (int i = 2; Directory.Exists(dir); i++)
            {
                try { Directory.Delete(dir, true); }
                catch (Exception ex)
                {
                    if (i > 9) throw;
                    Log.Write(dir + " is in use: " + ex.Message);
                    dir = payloadDir + "-" + i;
                }
            }
            Directory.CreateDirectory(dir);
            using (var a = new ZipArchive(zip, ZipArchiveMode.Read))
            {
                string root = Path.GetFullPath(dir) + Path.DirectorySeparatorChar;
                foreach (var e in a.Entries)
                {
                    string dest = Path.GetFullPath(Path.Combine(dir, e.FullName.Replace('/', '\\')));
                    if (!dest.StartsWith(root, StringComparison.OrdinalIgnoreCase)) continue;
                    if (e.FullName.EndsWith("/") || e.FullName.EndsWith("\\")) { Directory.CreateDirectory(dest); continue; }
                    Directory.CreateDirectory(Path.GetDirectoryName(dest));
                    e.ExtractToFile(dest, true);
                }
            }
            source = dir;
        }

        void EndProbe(List<string> said, int code)
        {
            foreach (var l in said)
            {
                if (l.StartsWith("@@probe "))
                {
                    string rest = l.Substring(8);
                    int sp = rest.IndexOf(' ');
                    if (sp > 0) probe[rest.Substring(0, sp)] = rest.Substring(sp + 1).Trim();
                }
                else if (l.StartsWith("@@disk "))
                {
                    var f = l.Substring(7).Split('|');
                    if (f.Length < 5) continue;
                    long free; long.TryParse(f[2], out free);
                    disks.Add(new Disk { Letter = f[0], Label = f[1], Free = free, Kind = f[3], System = f[4] == "1" });
                }
                else if (l.StartsWith("!! ")) lastError = l.Substring(3);
            }
            if (!probe.ContainsKey("mode"))
            {
                Fail("", T.S("La vérification du PC a échoué : ", "Checking the PC failed: ") + (lastError != "" ? lastError : "exit code " + code));
                return;
            }
            update = Get("mode") == "update";
            if (Get("blocker") != "") blocker = Get("blocker");
            // the disk: Windows' one, unless it is short of room and another SSD has more
            for (int i = 0; i < disks.Count; i++) if (disks[i].System) chosen = i;
            if (chosen >= 0 && disks[chosen].Free < 15L << 30)
            {
                int best = chosen;
                for (int i = 0; i < disks.Count; i++)
                    if (disks[i].Kind != "HDD" && disks[i].Free > disks[best].Free) best = i;
                chosen = best;
            }
            if (chosen < 0 && disks.Count > 0) chosen = 0;
            page = Page.Ready;
            Invalidate();
        }

        string Get(string k) { string v; return probe.TryGetValue(k, out v) ? v : ""; }

        // ---- 2. Run install.ps1 -----------------------------------------------------------------------------
        void BeginRun()
        {
            if (blocker != null) return;
            // Nakaniwa's window must be closed: the update rebuilds it
            foreach (var p in Process.GetProcesses())
            {
                try
                {
                    string f = p.MainModule.FileName;
                    string programs = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs");
                    if (f.StartsWith(Path.Combine(programs, @"Nakaniwa\"), StringComparison.OrdinalIgnoreCase)
                        || f.StartsWith(Path.Combine(programs, @"LARP\"), StringComparison.OrdinalIgnoreCase))
                    { Log.Write("closing " + f); p.Kill(); p.WaitForExit(5000); }
                }
                catch { }
            }
            string args = "-Yes";
            // Nakaniwa's language: a new Nakaniwa gets the installer's; an installed one only when asked
            if (!update || setLanguage) args += T.Fr ? " -Language fr" : " -Language en";
            if (update && !backup) args += " -NoBackup";
            if (!update)
            {
                if (chosen >= 0 && !disks[chosen].System) args += " -Location \"" + disks[chosen].Letter + "\\Nakaniwa\"";
                if (ValidUser(userBox.Text)) args += " -User " + userBox.Text;
                if (!ricing) args += " -Extensions none";
            }
            page = Page.Running;
            userBox.Visible = false;
            step = -1; status = ""; lastError = ""; failReason = ""; needs = ""; cancelled = false;
            lock (lines) lines.Clear();
            logLines.Clear(); logScroll = 0;
            subs.Clear(); shown = 0;
            started = stepStarted = DateTime.Now;
            runner = new Runner();
            runner.Line += OnLine;
            runner.Exited += delegate(int code) { Ui(delegate { EndRun(code); }); };
            try { runner.Start(Script("install.ps1"), args); }
            catch (Exception ex) { Fail("", ex.Message); return; }
            Invalidate();
        }

        void OnLine(string l)
        {
            Ui(delegate
            {
                if (l.StartsWith("@@step "))
                {
                    int i = Array.IndexOf(stepIds, l.Substring(7).Trim());
                    if (i > step) { EndSub(); step = i; stepStarted = DateTime.Now; }
                }
                else if (l.StartsWith("@@need ")) needs = l.Substring(7).Trim();
                else if (l.StartsWith("@@fail ")) failReason = l.Substring(7).Trim();
                else if (l.StartsWith("@@done")) { EndSub(); step = stepIds.Length; }
                else if (l.StartsWith("@@")) { }
                else
                {
                    Sub cur = subs.Count > 0 && subs[subs.Count - 1].Running ? subs[subs.Count - 1] : null;
                    if (l.StartsWith("==> "))
                    {
                        status = l.Substring(4);
                        EndSub();
                        subs.Add(Steps.Make(status, Math.Max(0, step), update));
                    }
                    else if (!Steps.Count(l, cur) && cur != null && (l.TrimStart().StartsWith("! ") || l.StartsWith("[!] ")))
                        cur.Warn = true;
                    if (l.StartsWith("!! ") && lastError == "")
                    {
                        // PowerShell's error: its first line is the message, after "<script> : "
                        string m = l.Substring(3);
                        int c = m.IndexOf(".ps1 : ");
                        if (c >= 0) m = m.Substring(c + 7);
                        // not the reason of anything: WSL's own remarks (wsl: Unknown key…), a program's warnings
                        bool remark = m.StartsWith("wsl: ") || m.TrimStart().StartsWith("warning:", StringComparison.OrdinalIgnoreCase);
                        if (!remark && !m.StartsWith("At ") && !m.StartsWith("+ ")) lastError = m;
                    }
                    AddDetail(l);
                }
                Invalidate();
            });
        }

        void EndSub()
        {
            if (subs.Count > 0 && subs[subs.Count - 1].Running) subs[subs.Count - 1].End = DateTime.Now;
        }

        // The steps and their times, at the end of install.log: where it stopped, what was slow
        void WriteSteps()
        {
            if (subs.Count == 0) return;
            Log.Write("steps (main step / step / time):");
            foreach (var u in subs)
                Log.Write(string.Format("  {0,-8} {1,-52} {2,9}{3}{4}", stepIds[Math.Min(u.Main, stepIds.Length - 1)], u.Raw.Length > 52 ? u.Raw.Substring(0, 52) : u.Raw,
                                        Steps.Took(u.Took), u.Warn ? "  warnings" : "", u.Bad ? "  <- stopped here" : ""));
            Log.Write("total " + Steps.Took(DateTime.Now - started));
        }

        void AddDetail(string l)
        {
            if (logLines.Count > 6000) logLines.RemoveRange(0, 1000);
            Color c = l.StartsWith("==> ") ? Hydro : l.StartsWith("!! ") ? Rose : l.TrimStart().StartsWith("! ") || l.StartsWith("[!] ") ? Gold
                    : l.StartsWith("Nakaniwa ") ? Pearl : Color.FromArgb(0xa8, 0xb2, 0xc9);
            if (l.StartsWith("==> ") && logLines.Count > 0) logLines.Add(new KeyValuePair<string, Color>("", c));
            logLines.Add(new KeyValuePair<string, Color>(l, c));
            if (logScroll > 0) logScroll++;     // reading higher up: stay on the same lines
        }

        // Names a fresh Arch Linux already uses (users and groups): not for a person (the same list in naka.ps1)
        static readonly string[] systemUsers = "root bin daemon mail ftp http nobody dbus sys adm log wheel users audio video render input disk storage games network power lp kvm tty git".Split(' ');
        static bool ValidUser(string u) { return Regex.IsMatch(u ?? "", "^[a-z_][a-z0-9_-]{0,31}$") && Array.IndexOf(systemUsers, u) < 0; }
        // A Linux name from the Windows one: "Jérôme Dupont" -> jeromedupont; nothing usable (Анна) -> nakaniwa
        static string LinuxName(string windows)
        {
            string u = Regex.Replace(windows.Normalize(NormalizationForm.FormD).ToLowerInvariant(), "[^a-z0-9_-]", "").TrimStart("-0123456789".ToCharArray());
            if (u.Length > 32) u = u.Substring(0, 32);
            return ValidUser(u) ? u : "nakaniwa";
        }

        void EndRun(int code)
        {
            Log.Write("finished: code " + code + ", step " + step + ", need '" + needs + "', fail '" + failReason + "'");
            if (subs.Count > 0 && subs[subs.Count - 1].Running)
            {
                EndSub();
                subs[subs.Count - 1].Bad = code != 0 && needs == "";   // where it stopped
            }
            WriteSteps();
            if (cancelled) { Fail("cancelled", ""); return; }
            if (failReason == "" && (needs == "restart" || code == 3010)) { page = Page.Restart; Invalidate(); return; }
            if (code == 0)
            {
                page = Page.Done;
                if (openAtEnd) Open(NakaniwaExe, "");
                Invalidate();
                return;
            }
            Fail(failReason, lastError);
        }

        void Fail(string reason, string error)
        {
            failReason = reason; lastError = error ?? "";
            page = Page.Failed;
            Invalidate();
        }

        void OnClosing(object o, FormClosingEventArgs e)
        {
            if (runner == null || !runner.Running) return;
            var a = MessageBox.Show(this,
                T.S("L'installation est en cours. L'arrêter maintenant ?\n\nRien n'est perdu : relance l'installeur plus tard, il reprend.",
                    "Nakaniwa is being installed. Stop now?\n\nNothing is lost: run the installer again later, it goes on."),
                "Nakaniwa", MessageBoxButtons.YesNo, MessageBoxIcon.Warning, MessageBoxDefaultButton.Button2);
            if (a != DialogResult.Yes) { e.Cancel = true; return; }
            cancelled = true;
            runner.Kill();
        }

        void Report()
        {
            if (reportState == "running") return;
            reportState = "running";
            Invalidate();
            string app = Path.Combine(Log.Dir, @"app\box\windows\naka.ps1");
            string nakaniwa = File.Exists(app) ? app : Script("naka.ps1");
            var r = new Runner();
            r.Exited += delegate(int code)
            {
                Ui(delegate
                {
                    string f = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Desktop), "Nakaniwa-report.txt");
                    reportState = File.Exists(f) ? "done" : "failed";
                    if (File.Exists(f)) Open("explorer.exe", "/select,\"" + f + "\"");
                    Invalidate();
                });
            };
            try { r.Start(nakaniwa, "report"); } catch { reportState = "failed"; }
        }

        static string NakaniwaExe
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), @"Programs\Nakaniwa\Nakaniwa.exe"); }
        }

        static void Open(string what, string args)
        {
            try { Process.Start(new ProcessStartInfo(what, args) { UseShellExecute = true }); } catch { }
        }

        // ---- Painting ---------------------------------------------------------------------------------------
        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.TextRenderingHint = Hint;
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            hots.Clear(); primary = null; escape = null;
            float W = ClientSize.Width, H = ClientSize.Height;

            // body: ink, a soft tide glow at the bottom
            g.Clear(Ink);
            using (var path = new GraphicsPath())
            {
                path.AddEllipse(-W * 0.2f, H * 0.55f, W * 1.4f, H * 0.9f);
                using (var pg = new PathGradientBrush(path))
                {
                    pg.CenterColor = Color.FromArgb(46, Royal);
                    pg.SurroundColors = new[] { Color.FromArgb(0, Royal) };
                    g.FillPath(pg, path);
                }
            }
            Banner(g, W);
            Stepper(g, W);
            // the bottom bar: a thin line above the buttons
            using (var p = new Pen(Color.FromArgb(36, Mist), Math.Max(1, s))) g.DrawLine(p, Px(44), H - Px(84), W - Px(44), H - Px(84));

            float x = Px(44), y = Px(HeadH + 66), w = W - Px(88);
            switch (page)
            {
                case Page.Checking: PaintChecking(g, x, y, w); break;
                case Page.Ready: PaintReady(g, x, y, w, H); break;
                case Page.Options: PaintOptions(g, x, y, w, H); break;
                case Page.Running: PaintRunning(g, x, y, w, H); break;
                case Page.Done: PaintDone(g, x, y, w, H); break;
                case Page.Failed: PaintFailed(g, x, y, w, H); break;
                case Page.Restart: PaintRestart(g, x, y, w, H); break;
            }

            // the log: the right column while it runs, under the text after, when asked
            bool want = page == Page.Running || (showDetails && (page == Page.Done || page == Page.Failed || page == Page.Restart));
            if (want)
            {
                Rectangle r;
                if (page == Page.Running) r = new Rectangle(Px(404), Px(260), (int)(W - Px(404) - Px(56)), (int)(H - Px(260) - Px(108)));
                else r = new Rectangle(Px(56), Px(296), (int)(W - Px(112)), (int)(H - Px(296) - Px(108)));
                // its frame, painted around the box
                var frame_ = new RectangleF(r.X - Px(12), r.Y - Px(10), r.Width + Px(24), r.Height + Px(20));
                using (var path = Round(frame_, Px(10)))
                {
                    using (var b = new SolidBrush(Console_)) g.FillPath(b, path);
                    using (var p = new Pen(Color.FromArgb(50, Gold), Math.Max(1, s))) g.DrawPath(p, path);
                }
                using (var f = F(12, true)) using (var b = new SolidBrush(Mist))
                    g.DrawString(T.S("JOURNAL", "LOG"), f, b, frame_.X + Px(2), frame_.Y - Px(22), Tight);
                if (page != Page.Running)                // there, the links are under the steps
                {
                    string c = (DateTime.Now - copied).TotalSeconds < 3 ? T.S("Journal copié ✓", "Log copied ✓") : T.S("Copier le journal", "Copy the log");
                    using (var f = F(14)) Link(g, c, frame_.Right - g.MeasureString(c, f, PointF.Empty, Tight).Width, frame_.Y - Px(26), CopyLog);
                }
                DrawLog(g, r);
            }
            else logRect = RectangleF.Empty;
            if (page != Page.Options && userBox.Visible) userBox.Visible = false;
        }

        void DrawLog(Graphics g, RectangleF r)
        {
            logRect = r;
            using (var f = new Font("Consolas", 12 * s, FontStyle.Regular, GraphicsUnit.Pixel))
            {
                float lh = Px(17);
                int fit = Math.Max(1, (int)(r.Height / lh));
                int end = Math.Max(0, logLines.Count - logScroll);
                int first = Math.Max(0, end - fit);
                var fmt = Fmt(StringAlignment.Near, StringAlignment.Near, true);
                g.TextRenderingHint = Hint;
                for (int i = first; i < end; i++)
                    using (var b = new SolidBrush(logLines[i].Value))
                        g.DrawString(logLines[i].Key, f, b, new RectangleF(r.X, r.Y + (i - first) * lh, r.Width - Px(8), lh), fmt);
                if (logLines.Count == 0)
                    using (var b = new SolidBrush(Mist)) g.DrawString(T.S("En attente des premières lignes…", "Waiting for the first lines…"), f, b, r.X, r.Y, Tight);
                // a thin scroll thumb when there is more than fits
                if (logLines.Count > fit)
                {
                    float th = Math.Max(Px(20), r.Height * fit / logLines.Count);
                    float ty = r.Y + (r.Height - th) * (first / (float)Math.Max(1, logLines.Count - fit));
                    using (var path = Round(new RectangleF(r.Right - Px(3), ty, Px(3), th), Px(1.5f)))
                    using (var b = new SolidBrush(Color.FromArgb(90, Mist))) g.FillPath(b, path);
                }
            }
        }

        const int HeadH = 140;                 // the header

        void Banner(Graphics g, float W)
        {
            float bh = Px(HeadH);
            if (wall != null)
            {
                // cover: the band with the moon, the peaks and the water
                float srcW = wall.Width * 0.74f, srcH = bh * srcW / W;
                g.DrawImage(wall, new RectangleF(0, 0, W, bh), new RectangleF(wall.Width - srcW, wall.Height * 0.15f, srcW, srcH), GraphicsUnit.Pixel);
            }
            using (var lg = new LinearGradientBrush(new RectangleF(-1, 0, W * 0.62f + 1, bh), Color.FromArgb(150, Ink), Color.FromArgb(0, Ink), LinearGradientMode.Horizontal) { WrapMode = WrapMode.TileFlipXY })
                g.FillRectangle(lg, -1, 0, W * 0.62f + 1, bh);
            using (var lg = new LinearGradientBrush(new RectangleF(0, bh - Px(26) - 1, W, Px(26) + 2), Color.FromArgb(0, Ink), Color.FromArgb(190, Ink), LinearGradientMode.Vertical) { WrapMode = WrapMode.TileFlipXY })
                g.FillRectangle(lg, -1, bh - Px(26), W + 2, Px(26));
            float lx = Px(44), ly = Px(34), ls = Px(72);
            if (logo != null) g.DrawImage(logo, lx, ly, ls, ls);
            using (var f = new Font("Segoe UI Semibold", 30 * s, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var b = new SolidBrush(Pearl)) g.DrawString("Nakaniwa", f, b, lx + ls + Px(18), ly + Px(3), Tight);
            using (var f = new Font("Segoe UI", 14 * s, FontStyle.Regular, GraphicsUnit.Pixel))
            using (var b = new SolidBrush(Silver))
                g.DrawString(T.S("Un jardin Linux dans Windows", "A Linux garden inside Windows") + (version != "" ? "   ·   " + version : ""), f, b, lx + ls + Px(19), ly + Px(45), Tight);
            // the language: EN | FR, top right (Nakaniwa's own language follows it, see Options)
            float px = W - Px(44) - Px(2 * 46 + 6), py = Px(30);
            for (int i = 0; i < 2; i++)
            {
                bool fr = i == 1, sel = fr == T.Fr;
                var r = new RectangleF(px + i * Px(52), py, Px(46), Px(30));
                bool hover = r.Contains(mouse);
                using (var path = Round(r, Px(15)))
                {
                    using (var b = new SolidBrush(sel ? Color.FromArgb(70, Gold) : hover ? Color.FromArgb(150, NightHover) : Color.FromArgb(110, Ink))) g.FillPath(b, path);
                    using (var p = new Pen(sel ? Gold : Color.FromArgb(90, Mist), Math.Max(1, s))) g.DrawPath(p, path);
                }
                using (var f = F(13, true)) using (var b = new SolidBrush(sel ? Pearl : Silver))
                    g.DrawString(fr ? "FR" : "EN", f, b, r, Middle);
                hots.Add(new Hot { R = r, Do = delegate { T.Set(fr); Text = T.S("Installer Nakaniwa", "Install Nakaniwa"); Invalidate(); } });
            }
            // the gold thread
            using (var lg = new LinearGradientBrush(new RectangleF(0, bh, W, 2), Color.FromArgb(0, Gold), Gold, LinearGradientMode.Horizontal))
            {
                var bl = new ColorBlend();
                bl.Colors = new[] { Color.FromArgb(0, Gold), Gold, Color.FromArgb(0, Gold) };
                bl.Positions = new[] { 0f, 0.5f, 1f };
                lg.InterpolationColors = bl;
                g.FillRectangle(lg, 0, bh, W, Math.Max(1, Px(1)));
            }
        }

        // where we are: Welcome · Options · Installation · Done
        void Stepper(Graphics g, float W)
        {
            string[] names = { T.S("Bienvenue", "Welcome"), T.S("Options", "Options"),
                               update ? T.S("Mise à jour", "Update") : T.S("Installation", "Installation"), T.S("Terminé", "Done") };
            int at = page == Page.Checking || page == Page.Ready ? 0 : page == Page.Options ? 1 : page == Page.Running ? 2 : 3;
            bool bad = page == Page.Failed;
            float x = Px(44), y = Px(HeadH + 20);
            using (var f = F(13, true))
                for (int i = 0; i < names.Length; i++)
                {
                    bool done = i < at, now = i == at;
                    Color c = now ? (bad ? Rose : Gold) : done ? Jade : Color.FromArgb(120, Mist);
                    float r = Px(11);
                    using (var b = new SolidBrush(now || done ? c : Color.FromArgb(0, 0, 0, 0)))
                        g.FillEllipse(b, x, y, 2 * r, 2 * r);
                    using (var p = new Pen(c, Math.Max(1, 1.5f * s))) g.DrawEllipse(p, x, y, 2 * r, 2 * r);
                    var fmt = Middle;
                    if (done) Mark(g, "ok", x + r, y + r, r);
                    else using (var b = new SolidBrush(now ? Ink : c))
                        g.DrawString((i + 1).ToString(), f, b, new RectangleF(x, y, 2 * r, 2 * r), fmt);
                    using (var b = new SolidBrush(now ? Pearl : done ? Silver : Mist))
                        g.DrawString(names[i], f, b, x + 2 * r + Px(9), y + Px(2), Tight);
                    float tw = g.MeasureString(names[i], f, PointF.Empty, Tight).Width;
                    x += 2 * r + Px(9) + tw + Px(14);
                    if (i < names.Length - 1)
                    {
                        using (var p = new Pen(Color.FromArgb(done ? 160 : 60, done ? Jade : Mist), Math.Max(1, s))) g.DrawLine(p, x, y + r, x + Px(36), y + r);
                        x += Px(50);
                    }
                }
        }

        // GDI+ pads text by a sixth of its size on each side, so titles and paragraphs of different
        // sizes never lined up: everything is drawn and measured without it.
        static readonly StringFormat Tight = Fmt(StringAlignment.Near);
        static StringFormat Fmt(StringAlignment h, StringAlignment v = StringAlignment.Near, bool oneLine = false)
        {
            var f = new StringFormat(StringFormat.GenericTypographic) { Alignment = h, LineAlignment = v };
            f.FormatFlags = StringFormatFlags.NoClip | StringFormatFlags.MeasureTrailingSpaces | (oneLine ? StringFormatFlags.NoWrap : 0);
            f.Trimming = oneLine ? StringTrimming.EllipsisCharacter : StringTrimming.None;
            return f;
        }
        static readonly StringFormat Middle = Fmt(StringAlignment.Center, StringAlignment.Center, true);

        // Grid-fitted letters are the crispest at 100 %, but GDI+ spaces them unevenly at other sizes
        // (and at 15 px): from 125 % up the letters are smoothed only, and spaced as designed.
        TextRenderingHint Hint { get { return s < 1.25f ? TextRenderingHint.ClearTypeGridFit : TextRenderingHint.AntiAlias; } }

        Font F(float px, bool semi = false) {
            if (px == 15 && !semi && s < 1.25f) px = 14; return new Font(semi ? "Segoe UI Semibold" : "Segoe UI", px * s, FontStyle.Regular, GraphicsUnit.Pixel); }

        float Title(Graphics g, string t, float x, float y)
        {
            using (var f = F(26, true)) using (var b = new SolidBrush(Pearl)) g.DrawString(t, f, b, x, y, Tight);
            return y + Px(46);
        }

        float Para(Graphics g, string t, float x, float y, float w, Color c, float size = 15)
        {
            using (var f = F(size)) using (var b = new SolidBrush(c))
            {
                var sz = g.MeasureString(t, f, (int)w, Tight);
                g.DrawString(t, f, b, new RectangleF(x, y, w, sz.Height + 2), Tight);
                return y + sz.Height;
            }
        }

        // a round mark: ok (jade check), warn (gold !), bad (rose ✗), todo (mist ring), now (pulsing gold)
        void Mark(Graphics g, string kind, float cx, float cy, float r)
        {
            Color c = kind == "ok" ? Jade : kind == "warn" ? Gold : kind == "bad" ? Rose : kind == "now" ? Gold : Mist;
            if (kind == "todo")
            {
                using (var p = new Pen(Color.FromArgb(150, Mist), Math.Max(1, 1.5f * s))) g.DrawEllipse(p, cx - r, cy - r, 2 * r, 2 * r);
                return;
            }
            if (kind == "now")
            {
                float k = (float)(0.5 + 0.5 * Math.Sin(frame / 4.0));
                using (var b = new SolidBrush(Color.FromArgb((int)(60 + 60 * k), Gold))) g.FillEllipse(b, cx - r - 3 * s * k, cy - r - 3 * s * k, 2 * (r + 3 * s * k), 2 * (r + 3 * s * k));
                using (var b = new SolidBrush(Gold)) g.FillEllipse(b, cx - r * 0.55f, cy - r * 0.55f, r * 1.1f, r * 1.1f);
                return;
            }
            using (var b = new SolidBrush(c)) g.FillEllipse(b, cx - r, cy - r, 2 * r, 2 * r);
            using (var p = new Pen(Ink, Math.Max(1.5f, 2.2f * s * r / Px(10))))
            {
                p.StartCap = p.EndCap = LineCap.Round;
                if (kind == "ok") g.DrawLines(p, new[] { new PointF(cx - r * 0.45f, cy + r * 0.02f), new PointF(cx - r * 0.1f, cy + r * 0.38f), new PointF(cx + r * 0.48f, cy - r * 0.35f) });
                else if (kind == "warn") { g.DrawLine(p, cx, cy - r * 0.5f, cx, cy + r * 0.12f); g.DrawLine(p, cx, cy + r * 0.45f, cx, cy + r * 0.47f); }
                else { g.DrawLine(p, cx - r * 0.38f, cy - r * 0.38f, cx + r * 0.38f, cy + r * 0.38f); g.DrawLine(p, cx + r * 0.38f, cy - r * 0.38f, cx - r * 0.38f, cy + r * 0.38f); }
            }
        }

        float Row(Graphics g, string kind, string label, string value, float x, float y, float w)
        {
            Mark(g, kind, x + Px(9), y + Px(11), Px(9));
            using (var f = F(15, true)) using (var b = new SolidBrush(Silver)) g.DrawString(label, f, b, x + Px(28), y, Tight);
            using (var f = F(15)) using (var b = new SolidBrush(kind == "bad" ? Rose : kind == "warn" ? GoldLight : Mist))
            {
                float lw = Px(150);
                var sz = g.MeasureString(value, f, (int)(w - Px(28) - lw), Tight);
                g.DrawString(value, f, b, new RectangleF(x + Px(28) + lw, y, w - Px(28) - lw, sz.Height + 2), Tight);
                return y + Math.Max(Px(28), sz.Height + Px(6));
            }
        }

        void Button(Graphics g, string text, RectangleF r, Action a, bool isPrimary, bool enabled = true)
        {
            bool hover = enabled && r.Contains(mouse);
            Color fill = isPrimary ? (hover ? GoldLight : Gold) : (hover ? NightHover : Night);
            if (!enabled) fill = Color.FromArgb(70, isPrimary ? Gold : Night);
            using (var path = Round(r, Px(8)))
            {
                using (var b = new SolidBrush(fill)) g.FillPath(b, path);
                if (!isPrimary) using (var p = new Pen(Color.FromArgb(90, Gold), Math.Max(1, s))) g.DrawPath(p, path);
            }
            using (var f = F(15, true)) using (var b = new SolidBrush(isPrimary ? (enabled ? Ink : Color.FromArgb(140, Ink)) : (enabled ? Silver : Mist)))
            {
                var fmt = Middle;
                g.DrawString(text, f, b, r, fmt);
            }
            if (enabled && a != null)
            {
                hots.Add(new Hot { R = r, Do = a, Primary = isPrimary });
                if (isPrimary && primary == null) primary = a;
            }
        }

        // buttons at the bottom right, the first one rightmost; returns where the left one starts
        float Buttons(Graphics g, float H, params object[] spec)   // spec: text, action, primary, …
        {
            float right = ClientSize.Width - Px(44), y = H - Px(66), bh = Px(40);
            using (var f = F(15, true))
                for (int i = 0; i + 2 < spec.Length; i += 3)
                {
                    string t = (string)spec[i];
                    float bw = Math.Max(Px(120), g.MeasureString(t, f, PointF.Empty, Tight).Width + Px(36));
                    Button(g, t, new RectangleF(right - bw, y, bw, bh), (Action)spec[i + 1], (bool)spec[i + 2], spec[i + 1] != null);
                    right -= bw + Px(12);
                }
            return right;
        }

        float Link(Graphics g, string text, float x, float y, Action a)
        {
            using (var f = F(14))
            {
                var sz = g.MeasureString(text, f, PointF.Empty, Tight);
                var r = new RectangleF(x, y, sz.Width, sz.Height);
                bool hover = r.Contains(mouse);
                using (var b = new SolidBrush(hover ? Spray : Hydro)) g.DrawString(text, f, b, x, y, Tight);
                if (hover) using (var p = new Pen(Spray, Math.Max(1, s))) g.DrawLine(p, x, y + sz.Height - Px(1), x + sz.Width, y + sz.Height - Px(1));
                hots.Add(new Hot { R = r, Do = a });
                return x + sz.Width;
            }
        }

        // "Open the log" and "Copy the log", side by side from x
        void LogLinks(Graphics g, float x, float y)
        {
            x = Link(g, T.S("Ouvrir le journal", "Open the log"), x, y, delegate { Open("notepad.exe", "\"" + Log.File_ + "\""); });
            bool done = (DateTime.Now - copied).TotalSeconds < 3;
            Link(g, done ? T.S("Journal copié ✓", "Log copied ✓") : T.S("Copier le journal", "Copy the log"), x + Px(22), y, CopyLog);
        }

        // The whole install.log to the clipboard: to paste it to whoever helps (or to an AI)
        void CopyLog()
        {
            try
            {
                string text;
                using (var fs = new FileStream(Log.File_, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                using (var rd = new StreamReader(fs, Encoding.UTF8)) text = rd.ReadToEnd();
                Clipboard.SetText(text.Length > 0 ? text : " ");
                copied = DateTime.Now;
            }
            catch (Exception ex) { Log.Write("copy failed: " + ex.Message); }
            Invalidate();
        }

        static GraphicsPath Round(RectangleF r, float rad)
        {
            var p = new GraphicsPath();
            float d = rad * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90);
            p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
            p.CloseFigure();
            return p;
        }

        // the bar: a track, its fill from gold to jade; with no fraction, a sweep that comes and goes
        void Bar(Graphics g, float x, float y, float w, float frac)
        {
            float h = Px(8);
            using (var path = Round(new RectangleF(x, y, w, h), h / 2))
            using (var b = new SolidBrush(Color.FromArgb(40, Silver))) g.FillPath(b, path);
            if (frac >= 0)
            {
                float fw = Math.Max(h, w * Math.Min(1, frac));
                using (var path = Round(new RectangleF(x, y, fw, h), h / 2))
                using (var lg = new LinearGradientBrush(new RectangleF(x - 1, y, fw + 2, h), Gold, Jade, LinearGradientMode.Horizontal))
                    g.FillPath(lg, path);
                // a glint running along the fill
                float gx = x + (frame * Px(6)) % (fw + Px(80)) - Px(40);
                var glint = new RectangleF(gx, y, Px(40), h);
                g.SetClip(new RectangleF(x, y, fw, h));
                using (var lg = new LinearGradientBrush(new RectangleF(glint.X - 1, y, glint.Width + 2, h), Color.FromArgb(0, Pearl), Color.FromArgb(0, Pearl), LinearGradientMode.Horizontal))
                {
                    var bl = new ColorBlend();
                    bl.Colors = new[] { Color.FromArgb(0, Pearl), Color.FromArgb(120, Pearl), Color.FromArgb(0, Pearl) };
                    bl.Positions = new[] { 0f, 0.5f, 1f };
                    lg.InterpolationColors = bl;
                    g.FillRectangle(lg, glint);
                }
                g.ResetClip();
            }
            else
            {
                float seg = w * 0.28f, t = (frame % 60) / 60f;
                float sx = x - seg + (w + seg) * t;
                g.SetClip(new RectangleF(x, y, w, h));
                using (var lg = new LinearGradientBrush(new RectangleF(sx - 1, y, seg + 2, h), Gold, Jade, LinearGradientMode.Horizontal))
                {
                    var bl = new ColorBlend();
                    bl.Colors = new[] { Color.FromArgb(0, Gold), Gold, Color.FromArgb(0, Jade) };
                    bl.Positions = new[] { 0f, 0.5f, 1f };
                    lg.InterpolationColors = bl;
                    g.FillRectangle(lg, sx, y, seg, h);
                }
                g.ResetClip();
            }
        }

        void PaintChecking(Graphics g, float x, float y, float w)
        {
            y = Title(g, T.S("Un instant", "One moment"), x, y);
            y = Para(g, status, x, y, w, Mist);
            Bar(g, x, y + Px(24), w, -1);
        }

        void PaintReady(Graphics g, float x, float y, float w, float H)
        {
            bool larp = update && Get("larp") == "1";   // its name until 2.6.0: this update changes it
            string was = larp ? "LARP" : "Nakaniwa";
            y = Title(g, blocker != null ? T.S("Nakaniwa ne peut pas s'installer ici", "Nakaniwa cannot be installed here")
                       : larp ? T.S("LARP devient Nakaniwa", "LARP becomes Nakaniwa")
                       : update ? T.S("Mettre à jour Nakaniwa", "Update Nakaniwa") : T.S("Bienvenue dans Nakaniwa", "Welcome to Nakaniwa"), x, y);
            string intro = blocker != null ? blocker
                : larp ? T.S("LARP est installé sur ce PC. Il s'appelle maintenant Nakaniwa : cet installeur le met à jour et change son nom, sans toucher à tes fichiers, tes réglages ni tes rices.",
                             "LARP is installed on this PC. Its name is now Nakaniwa: this installer updates it and changes its name, without touching your files, your settings or your rices.")
                : update ? string.Format(T.S("Nakaniwa est déjà installé sur ce PC : cet installeur le passe à la version {0}, sans toucher à tes fichiers ni à tes rices.",
                                             "Nakaniwa is installed on this PC: this installer moves it to version {0}, without touching your files or your rices."), version)
                : T.S("Un bureau Linux à un clic de Windows, fait pour être personnalisé : Arch Linux et Hyprland dans WSL, sur ta carte graphique. Voici ce que l'installeur a trouvé sur ton PC.",
                      "A Linux desktop one click away from Windows, made to be riced: Arch Linux and Hyprland in WSL, on your graphics card. Here is what the installer found on your PC.");
            y = Para(g, intro, x, y, w, blocker != null ? Rose : Silver) + Px(16);

            // the checks, in a card
            string wsl = Get("wsl");
            int rows = 4 + (Get("running") == "1" ? 1 : 0) + (update && Get("instdisk") != "" ? 1 : 0);
            var card = new RectangleF(x, y, w, Px(20) + Px(28) * rows);
            using (var path = Round(card, Px(12)))
            {
                using (var b = new SolidBrush(Color.FromArgb(150, Night))) g.FillPath(b, path);
                using (var p = new Pen(Color.FromArgb(40, Mist), Math.Max(1, s))) g.DrawPath(p, path);
            }
            float cx = x + Px(18), cy = y + Px(14), cw = w - Px(36);
            cy = Row(g, "ok", "Windows", T.S("build ", "build ") + Get("build") + (Get("win10") == "1" ? " (Windows 10)" : " (Windows 11)"), cx, cy, cw);
            if (wsl == "none") cy = Row(g, "warn", "WSL", T.S("absent : il sera installé (Windows demande les droits d'administrateur), puis il faudra redémarrer.",
                                                              "missing: it is installed (Windows asks for administrator rights), then Windows must restart."), cx, cy, cw);
            else if (Get("wslold") == "1") cy = Row(g, "warn", "WSL", wsl + T.S(" : trop ancien, il sera mis à jour (3.0.5 minimum).", ": too old, it is updated (3.0.5 or later)."), cx, cy, cw);
            else cy = Row(g, "ok", "WSL", wsl, cx, cy, cw);
            if (Get("virt") == "off")
                cy = Row(g, "bad", T.S("Virtualisation", "Virtualization"), T.S("semble désactivée : WSL ne pourra pas démarrer. Active-la dans le BIOS/UEFI (SVM sur AMD, VT-x sur Intel).",
                                                                                 "looks off: WSL cannot start. Turn it on in the BIOS/UEFI (SVM on AMD, VT-x on Intel)."), cx, cy, cw);
            else cy = Row(g, "ok", T.S("Virtualisation", "Virtualization"), T.S("active", "on"), cx, cy, cw);
            long free = chosen >= 0 ? disks[chosen].Free : 0;
            if (update)
            {
                cy = Row(g, "ok", was, T.S("installé : mise à jour, une sauvegarde d'abord (environ 3 Go)", "installed: update, a backup first (about 3 GB)"), cx, cy, cw);
                Disk d = null;
                foreach (var k in disks) if (k.Letter == Get("instdisk")) d = k;
                if (d != null)
                    cy = Row(g, d.Free < 8L << 30 ? "warn" : "ok", T.S("Disque", "Disk"),
                             string.Format(T.S("{0} libres sur {1}{2}", "{0} free on {1}{2}"), T.Gb(d.Free), d.Letter, d.Kind != "" ? " (" + d.Kind + ")" : "")
                             + (d.Free < 8L << 30 ? T.S(" : juste pour la sauvegarde", ": tight for the backup") : ""), cx, cy, cw);
            }
            else if (chosen >= 0) cy = Row(g, free < 15L << 30 && disks.Count <= 1 ? "warn" : "ok", T.S("Espace", "Space"),
                                           string.Format(T.S("{0} libres sur {1}{2}", "{0} free on {1}{2}"), T.Gb(free), disks[chosen].Letter,
                                                         disks.Count > 1 ? T.S(" (le disque se choisit à l'étape suivante)", " (the disk is chosen next)") : ""), cx, cy, cw);
            if (Get("running") == "1")
                Row(g, "warn", T.S("Fenêtre " + was, was + " window"), string.Format(T.S("ouverte : elle sera fermée (enregistre ton travail dans {0} d'abord).",
                                                                        "open: it is closed (save your work in {0} first)."), was), cx, cy, cw);
            if (blocker == null)
                Para(g, update ? T.S("Rien ne change avant que tu cliques sur « Mettre à jour » à l'étape suivante. Ensuite, compte quelques minutes : le journal montre tout ce qui se passe.",
                                     "Nothing changes until you click 'Update' on the next step. Then allow a few minutes: the log shows everything that happens.")
                               : T.S("Rien n'est installé avant que tu cliques sur « Installer » à l'étape suivante. Compte ensuite une dizaine de minutes et quelques Go téléchargés ; le journal montre tout ce qui se passe.",
                                     "Nothing is installed until you click 'Install' on the next step. Then allow about ten minutes and a few GB downloaded; the log shows everything that happens."),
                     x, card.Bottom + Px(18), w, Mist, 14);

            Link(g, T.S("Ouvrir le journal", "Open the log"), x, H - Px(58), delegate { Open("notepad.exe", "\"" + Log.File_ + "\""); });
            escape = Close;
            if (blocker != null) { Buttons(g, H, T.S("Fermer", "Close"), (Action)Close, true); return; }
            Buttons(g, H, T.S("Suivant", "Next"), (Action)delegate { page = Page.Options; Invalidate(); }, true,
                          T.S("Annuler", "Cancel"), (Action)Close, false);
        }

        // a switch: a pill with a knob, gold when on
        float Toggle(Graphics g, string label, string help, bool on, Action flip, float x, float y, float w)
        {
            var pill = new RectangleF(x, y + Px(2), Px(40), Px(22));
            using (var path = Round(pill, Px(11)))
            using (var b = new SolidBrush(on ? Gold : Color.FromArgb(70, Mist))) g.FillPath(b, path);
            float kx = on ? pill.Right - Px(20) : pill.X + Px(2);
            using (var b = new SolidBrush(on ? Ink : Silver)) g.FillEllipse(b, kx, pill.Y + Px(2), Px(18), Px(18));
            using (var f = F(15, true)) using (var b = new SolidBrush(Silver)) g.DrawString(label, f, b, x + Px(54), y, Tight);
            float h = Px(24);
            if (help != "")
                using (var f = F(13)) using (var b = new SolidBrush(Mist))
                {
                    var sz = g.MeasureString(help, f, (int)(w - Px(54)), Tight);
                    g.DrawString(help, f, b, new RectangleF(x + Px(54), y + Px(22), w - Px(54), sz.Height + 2), Tight);
                    h = Px(22) + sz.Height;
                }
            hots.Add(new Hot { R = new RectangleF(x, y, w, h), Do = delegate { flip(); Invalidate(); } });
            return y + h + Px(12);
        }

        void PaintOptions(Graphics g, float x, float y, float w, float H)
        {
            y = Title(g, update ? T.S("Avant la mise à jour", "Before the update") : T.S("Tes choix", "Your choices"), x, y);
            if (update)
            {
                string was = Get("larp") == "1" ? "LARP" : "Nakaniwa";   // what it is until this update
                y = Para(g, string.Format(T.S("{1} est arrêté, puis Nakaniwa {0} est appliqué (paquets, bureau, extensions) et vérifié. Tes fichiers et tes rices restent.",
                                              "{1} is stopped, then Nakaniwa {0} is applied (packages, desktop, extensions) and checked. Your files and rices stay."), version, was),
                         x, y, w, Silver) + Px(18);
                userBox.Visible = false;
                y = Toggle(g, T.S("Sauvegarde avant la mise à jour (conseillé)", "Backup before the update (advised)"),
                           backup ? string.Format(T.S("Une copie de ton {0} (environ 3 Go, sans les paquets téléchargés) pour revenir en arrière si la mise à jour casse quelque chose : naka restore. Seule la dernière est gardée.",
                                        "A copy of your {0} (about 3 GB, without the downloaded packages) to go back if the update breaks something: naka restore. Only the last one is kept."), was)
                                  : T.S("Sans sauvegarde, la mise à jour est plus rapide, mais une panne ne pourra être réparée qu'avec une sauvegarde plus ancienne, s'il y en a une.",
                                        "Without a backup the update is faster, but a failure can only be undone with an older backup, if there is one."),
                           backup, delegate { backup = !backup; }, x, y, w);
                // (only when Nakaniwa speaks another language than the installer)
                if (T.Before != (T.Fr ? "fr" : "en")) y = Toggle(g, T.S("Nakaniwa en français", "Nakaniwa in English"),
                           T.S("Le bureau, Paramètres et les applis passent en français (Paramètres › Région et langue le change ensuite).",
                               "The desktop, Settings and the apps switch to English (Settings › Region & Language changes it later)."),
                           setLanguage, delegate { setLanguage = !setLanguage; }, x, y, w);
            }
            else
            {
                // the disk
                if (disks.Count > 1)
                {
                    using (var f = F(15, true)) using (var b = new SolidBrush(Silver))
                        g.DrawString(T.S("Où installer Nakaniwa ?", "Where should Nakaniwa go?"), f, b, x, y, Tight);
                    using (var f = F(13)) using (var b = new SolidBrush(Mist))
                        g.DrawString(T.S("Environ 10 Go, et 3 Go par sauvegarde. Un SSD est bien plus rapide.", "About 10 GB, and 3 GB per backup. An SSD is much faster."), f, b, x + g.MeasureString(T.S("Où installer Nakaniwa ?", "Where should Nakaniwa go?"), F(15, true), PointF.Empty, Tight).Width + Px(14), y + Px(2), Tight);
                    y += Px(28);
                    int n = Math.Min(disks.Count, 4);
                    float gap = Px(12), cw = (w - gap * (n - 1)) / n, ch = Px(76);
                    for (int i = 0; i < n; i++)
                    {
                        var d = disks[i];
                        var r = new RectangleF(x + i * (cw + gap), y, cw, ch);
                        bool sel = i == chosen, hover = r.Contains(mouse);
                        using (var path = Round(r, Px(10)))
                        {
                            using (var b = new SolidBrush(sel ? Color.FromArgb(0x18, 0x26, 0x5c) : hover ? NightHover : Night)) g.FillPath(b, path);
                            using (var p = new Pen(sel ? Gold : Color.FromArgb(60, Mist), sel ? 2 * s : s)) g.DrawPath(p, path);
                        }
                        if (sel) Mark(g, "ok", r.Right - Px(18), r.Y + Px(18), Px(8));
                        using (var f = F(17, true)) using (var b = new SolidBrush(Pearl))
                            g.DrawString(d.Letter + (d.Label != "" ? "  " + d.Label : ""), f, b, new RectangleF(r.X + Px(12), r.Y + Px(8), r.Width - Px(40), Px(24)), Fmt(StringAlignment.Near, StringAlignment.Near, true));
                        bool low = d.Free < 15L << 30;
                        using (var f = F(14)) using (var b = new SolidBrush(low ? Rose : Silver))
                            g.DrawString(T.Gb(d.Free) + T.S(" libres", " free") + (low ? T.S(" : juste", ": tight") : ""), f, b, r.X + Px(12), r.Y + Px(33), Tight);
                        string tag = d.Kind + (d.System ? (d.Kind != "" ? " · " : "") + T.S("disque de Windows", "Windows disk") : "");
                        using (var f = F(13)) using (var b = new SolidBrush(d.Kind == "HDD" ? GoldLight : Mist))
                            g.DrawString(tag + (d.Kind == "HDD" ? T.S(" : plus lent", ": slower") : ""), f, b, r.X + Px(12), r.Y + Px(52), Tight);
                        int idx = i;
                        hots.Add(new Hot { R = r, Do = delegate { chosen = idx; Invalidate(); } });
                    }
                    y += ch + Px(20);
                }
                // the Linux user name
                using (var f = F(15, true)) using (var b = new SolidBrush(Silver))
                    g.DrawString(T.S("Ton nom dans Linux", "Your name in Linux"), f, b, x, y + Px(6), Tight);
                var field = new RectangleF(x + Px(190), y, Px(240), Px(34));
                bool ok = ValidUser(userBox.Text);
                using (var path = Round(field, Px(8)))
                {
                    using (var b = new SolidBrush(Night)) g.FillPath(b, path);
                    using (var p = new Pen(ok ? (userBox.Focused ? Gold : Color.FromArgb(90, Mist)) : Rose, Math.Max(1, (userBox.Focused ? 2 : 1) * s))) g.DrawPath(p, path);
                }
                var tb = new Rectangle((int)field.X + Px(10), (int)field.Y + Px(6), (int)field.Width - Px(20), Px(22));
                if (userBox.Bounds != tb) userBox.Bounds = tb;
                if (!userBox.Visible) userBox.Visible = true;
                using (var f = F(13)) using (var b = new SolidBrush(ok ? Mist : Rose))
                    g.DrawString(ok ? T.S("minuscules, chiffres, - et _", "lowercase, digits, - and _") : T.S("minuscules, chiffres, - et _ seulement", "lowercase, digits, - and _ only"),
                                 f, b, field.Right + Px(12), y + Px(8), Tight);
                y += Px(52);
                y = Toggle(g, T.S("Extension Ricing", "Ricing extension"), T.S("« Make a rice », la commande rice et les rices de Nakaniwa. Sans elle, la Box seule (ajoutable plus tard : naka ext install ricing).",
                                                                               "'Make a rice', the rice command and Nakaniwa's rices. Without it, the Box alone (add it later: naka ext install ricing)."),
                           ricing, delegate { ricing = !ricing; }, x, y, w);
            }
            y = Toggle(g, T.S("Ouvrir Nakaniwa à la fin", "Open Nakaniwa at the end"), "", openAtEnd, delegate { openAtEnd = !openAtEnd; }, x, y, w);
            if (!update)
                Para(g, T.S("Nakaniwa sera en français, comme cet installeur (bouton EN en haut à droite pour l'anglais ; Paramètres › Région et langue le change ensuite).",
                            "Nakaniwa will be in English, as this installer (FR button at the top right for French; Settings › Region & Language changes it later)."),
                     x, y + Px(4), w, Mist, 13);

            escape = delegate { userBox.Visible = false; page = Page.Ready; Invalidate(); };
            bool can = update || ValidUser(userBox.Text);
            Buttons(g, H, update ? T.S("Mettre à jour", "Update") : T.S("Installer", "Install"), can ? (Action)BeginRun : null, true,
                          T.S("Retour", "Back"), escape, false);
        }

        void PaintRunning(Graphics g, float x, float y, float w, float H)
        {
            y = Title(g, update ? T.S("Mise à jour de Nakaniwa…", "Updating Nakaniwa…") : T.S("Installation de Nakaniwa…", "Installing Nakaniwa…"), x, y);
            float cw = Px(330);                              // the left column; the log is on the right
            float bottom = H - Px(84) - Px(66);              // the progress, at the foot of the column
            float ly = y + Px(4);
            MainSteps(g, x, ly, cw, bottom - Px(10));
            // the progress: percent, time, bar
            float frac = Progress();
            using (var f = F(22, true)) using (var b = new SolidBrush(Pearl))
                g.DrawString(step < 0 ? "…" : string.Format("{0:0} %", Math.Min(99, frac * 100)), f, b, x, bottom, Tight);
            var el = DateTime.Now - started;
            using (var f = F(13)) using (var b = new SolidBrush(Mist))
                g.DrawString(Steps.Took(el) + (update ? "" : T.S("  ·  environ 10 min", "  ·  about 10 min")), f, b,
                             new RectangleF(x, bottom + Px(7), cw, Px(20)), Fmt(StringAlignment.Far));
            Bar(g, x, bottom + Px(38), cw, step < 0 ? -1 : frac);
            LogLinks(g, x, H - Px(58));
            Buttons(g, H, T.S("Arrêter", "Stop"), (Action)Close, false);
        }

        // The five steps of install.ps1; under the one that runs, its detailed steps with
        // their times, as many of the last ones as fit above maxY. Returns the y below them.
        float MainSteps(Graphics g, float x, float y, float cw, float maxY)
        {
            string[] names = {
                T.S("Windows et WSL", "Windows and WSL"),
                T.S("Copie de Nakaniwa sur ton PC", "Copying Nakaniwa to your PC"),
                update ? (backup ? T.S("Sauvegarde et mise à jour", "Backup and update") : T.S("Mise à jour", "Update")) : T.S("Arch Linux, Hyprland, le bureau", "Arch Linux, Hyprland, the desktop"),
                T.S("Fenêtre Nakaniwa et raccourcis", "Nakaniwa window and shortcuts"),
                T.S("Commande naka, applis Windows", "naka command, Windows' apps")
            };
            float rowH = Px(28), subH = Px(20);
            var nowrap = Fmt(StringAlignment.Near, StringAlignment.Near, true);
            var right = Fmt(StringAlignment.Far, StringAlignment.Near, true);
            int open = Math.Min(step, names.Length - 1);    // the step whose details show
            var mine = subs.FindAll(u => u.Main == open);
            int fit = Math.Max(1, (int)((maxY - y - names.Length * rowH) / subH));
            for (int i = 0; i < names.Length; i++)
            {
                string k = i < step ? "ok" : i == step ? "now" : "todo";
                Mark(g, k, x + Px(9), y + Px(11), Px(8));
                using (var f = F(15, i == step)) using (var b = new SolidBrush(i == step ? Pearl : i < step ? Silver : Mist))
                    g.DrawString(names[i], f, b, new RectangleF(x + Px(28), y, cw - Px(28), Px(24)), nowrap);
                if (i == step && step >= 0)
                    using (var f = F(12)) using (var b = new SolidBrush(Mist))
                        g.DrawString(Steps.Took(DateTime.Now - stepStarted), f, b,
                                     new RectangleF(x, y + Px(3), cw, Px(20)), right);
                y += rowH;
                if (i != open || mine.Count == 0) continue;
                // its details: a thin rail on the left, the last ones that fit
                int from = Math.Max(0, mine.Count - fit);
                if (from > 0) from++;                       // one row says how many are hidden
                float top = y;
                using (var f = F(13))
                {
                    if (from > 0)
                    {
                        using (var b = new SolidBrush(Mist))
                            g.DrawString(T.S(string.Format("+ {0} étapes plus tôt", from), string.Format("+ {0} earlier steps", from)), f, b, x + Px(40), y, Tight);
                        y += subH;
                    }
                    for (int j = from; j < mine.Count; j++)
                    {
                        var u = mine[j];
                        string mk = u.Running ? "now" : u.Warn ? "warn" : "ok";
                        Mark(g, mk, x + Px(32), y + Px(10), Px(5));
                        string t = Steps.Took(u.Took);
                        if (u.Running && u.Total > 0) t = u.Count + "/" + u.Total + "  ·  " + t;
                        float tw = g.MeasureString(t, f, PointF.Empty, Tight).Width;
                        using (var b = new SolidBrush(u.Running ? Pearl : Silver))
                            g.DrawString(u.Label, f, b, new RectangleF(x + Px(42), y, cw - Px(42) - tw - Px(6), subH), nowrap);
                        using (var b = new SolidBrush(u.Running ? Hydro : Mist))
                            g.DrawString(t, f, b, new RectangleF(x, y, cw, subH), right);
                        y += subH;
                    }
                }
                using (var p = new Pen(Color.FromArgb(70, Mist), Math.Max(1, s))) g.DrawLine(p, x + Px(9), top - Px(4), x + Px(9), y - Px(2));
                y += Px(4);
            }
            return y;
        }

        // 0 → 1: the five steps by weight (the instance is the long one); inside the instance, the
        // milestones of Steps.Known and pacman's counter; between them, time. It never goes back.
        float Progress()
        {
            if (step < 0) return -1;
            if (step >= stepIds.Length) return shown = 1;
            float[] start = { 0f, 0.03f, 0.08f, 0.90f, 0.96f, 1f };
            float[] tau = { 20, 20, 360, 30, 20 };
            double t = (DateTime.Now - stepStarted).TotalSeconds;
            float within = (float)(1 - Math.Exp(-t / tau[step]));
            if (step == 2)
            {
                var m = subs.FindLast(u => u.Main == 2 && u.At >= 0);
                if (m != null)
                {
                    var cur = subs[subs.Count - 1];
                    float next = Steps.Next(m.At, update);
                    double since = (DateTime.Now - m.Start).TotalSeconds;
                    // about 9 minutes for the whole step: the time a milestone takes is its share of it
                    float local = 0.85f * (float)(1 - Math.Exp(-since / Math.Max(10, (next - m.At) * 540)));
                    if (cur.Total > 0) local = Math.Max(local, 0.5f + 0.45f * cur.Count / cur.Total);
                    within = m.At + (next - m.At) * local;
                }
            }
            float frac = start[step] + (start[step + 1] - start[step]) * Math.Min(1, within);
            if (frac > shown) shown = frac;
            return shown;
        }

        float Hero(Graphics g, string kind, string title, float x, float y)
        {
            Mark(g, kind, x + Px(22), y + Px(20), Px(20));
            using (var f = F(26, true)) using (var b = new SolidBrush(Pearl)) g.DrawString(title, f, b, x + Px(56), y + Px(2), Tight);
            return y + Px(56);
        }

        void PaintDone(Graphics g, float x, float y, float w, float H)
        {
            bool larp = update && Get("larp") == "1";
            y = Hero(g, "ok", larp ? T.S("LARP est devenu Nakaniwa", "LARP is now Nakaniwa") : update ? T.S("Nakaniwa est à jour", "Nakaniwa is up to date") : T.S("Nakaniwa est prêt", "Nakaniwa is ready"), x, y);
            if (!showDetails)
            {
                y = Para(g, openAtEnd ? T.S("Nakaniwa s'ouvre dans sa fenêtre. Ensuite, l'icône Nakaniwa est sur le Bureau et dans le menu Démarrer.",
                                            "Nakaniwa opens in its window. Later, the Nakaniwa icon is on the Desktop and in the Start menu.")
                                      : T.S("L'icône Nakaniwa est sur le Bureau et dans le menu Démarrer.", "The Nakaniwa icon is on the Desktop and in the Start menu."),
                         x, y, w, Silver) + Px(larp ? 6 : 22);
                if (larp) y = Para(g, T.S("Si tu avais épinglé LARP à la barre des tâches, épingle Nakaniwa à sa place.",
                                          "If LARP was pinned to your taskbar, pin Nakaniwa in its place."), x, y, w, Mist, 13) + Px(16);
                // three tiles: what to do next
                string[,] tiles = {
                    { T.S("Faire un rice", "Make a rice"), T.S("Le bouton « Make a rice » du dock : change le look avec ton IA, même gratuite.", "The dock's 'Make a rice' button: change the look with your AI, even a free one.") },
                    { T.S("Revenir à Windows", "Back to Windows"), T.S("Ctrl+Alt+Tab, à tout moment. F11 : Nakaniwa en plein écran, ou dans sa fenêtre.", "Ctrl+Alt+Tab, any time. F11: Nakaniwa in full screen, or in its window.") },
                    { T.S("Garder Nakaniwa à jour", "Keep Nakaniwa up to date"), T.S("Relance un nouveau Nakaniwa-Setup.exe, ou tape naka update dans un terminal Windows.", "Run a newer Nakaniwa-Setup.exe, or type naka update in a Windows terminal.") }
                };
                float gap = Px(14), tw = (w - 2 * gap) / 3, th = Px(180);
                string[] pic = { "make", "desktop", "restart" };
                for (int i = 0; i < 3; i++)
                {
                    var r = new RectangleF(x + i * (tw + gap), y, tw, th);
                    using (var path = Round(r, Px(12)))
                    {
                        using (var b = new SolidBrush(Color.FromArgb(160, Night))) g.FillPath(b, path);
                        using (var p = new Pen(Color.FromArgb(50, Gold), Math.Max(1, s))) g.DrawPath(p, path);
                    }
                    if (icons[pic[i]] != null) g.DrawImage(icons[pic[i]], r.X + Px(18), r.Y + Px(18), Px(44), Px(44));
                    using (var f = F(15, true)) using (var b = new SolidBrush(Pearl)) g.DrawString(tiles[i, 0], f, b, r.X + Px(18), r.Y + Px(76), Tight);
                    using (var f = F(13)) using (var b = new SolidBrush(Silver))
                        g.DrawString(tiles[i, 1], f, b, new RectangleF(r.X + Px(18), r.Y + Px(102), r.Width - Px(36), r.Height - Px(106)), Tight);
                }
                y += th + Px(20);
                if (update && !backup) Para(g, T.S("Aucune sauvegarde n'a été faite cette fois.", "No backup was made this time."), x, y, w, Mist, 13);
                else if (update) Para(g, T.S("La sauvegarde d'avant la mise à jour reste le chemin du retour : naka restore.",
                                        "The backup from before the update stays as the way back: naka restore."), x, y, w, Mist, 13);
                else Para(g, T.S("Pour désinstaller : Paramètres Windows > Applications > Nakaniwa.", "To uninstall: Windows Settings > Apps > Nakaniwa."), x, y, w, Mist, 13);
            }
            DetailsLink(g, x, H);
            if (openAtEnd)
                Buttons(g, H, T.S("Terminer", "Finish"), (Action)Close, true);
            else
                Buttons(g, H, T.S("Ouvrir Nakaniwa", "Open Nakaniwa"), (Action)delegate { Open(NakaniwaExe, ""); Close(); }, true,
                              T.S("Terminer", "Finish"), (Action)Close, false);
            escape = Close;
        }

        float DetailsLink(Graphics g, float x, float H)
        {
            return Link(g, showDetails ? T.S("Masquer les détails", "Hide the details") : T.S("Afficher les détails", "Show the details"), x, H - Px(58),
                 delegate { showDetails = !showDetails; Invalidate(); });
        }

        void PaintFailed(Graphics g, float x, float y, float w, float H)
        {
            string title, text;
            switch (failReason)
            {
                case "cancelled":
                    title = T.S("Installation arrêtée", "Installation stopped");
                    text = T.S("Relance l'installeur quand tu veux : il reprend là où il en était.",
                               "Run the installer again whenever you want: it goes on from there.");
                    break;
                case "virtualization":
                    title = T.S("La virtualisation est désactivée", "Virtualization is off");
                    text = T.S("WSL ne peut pas démarrer de machine virtuelle sur ce PC.\n1. Gestionnaire des tâches > Performance > Processeur doit dire « Virtualisation : Activé ».\n2. Sinon, active-la dans le BIOS/UEFI (redémarre, puis F2, Suppr ou F10) : « SVM Mode » sur AMD, « Intel VT-x » ou « Virtualization Technology » sur Intel.\n3. Relance l'installeur : il reprend là où il en était.",
                               "WSL cannot start a virtual machine on this PC.\n1. Task Manager > Performance > CPU must say 'Virtualization: Enabled'.\n2. If not, turn it on in the BIOS/UEFI (restart, then F2, Del or F10): 'SVM Mode' on AMD, 'Intel VT-x' or 'Virtualization Technology' on Intel.\n3. Run the installer again: it goes on from there.");
                    break;
                case "wsl-old":
                    title = T.S("WSL est trop ancien", "WSL is too old");
                    text = T.S("Nakaniwa a besoin de WSL 3.0.5 ou plus récent. Dans un terminal : wsl --update, puis redémarre Windows et relance l'installeur.",
                               "Nakaniwa needs WSL 3.0.5 or later. In a terminal: wsl --update, then restart Windows and run the installer again.");
                    break;
                case "update":
                    title = T.S("La mise à jour a échoué", "The update failed");
                    text = backup
                         ? T.S("Ton Nakaniwa d'avant est sauvegardé. Pour le remettre, dans un terminal : naka restore. Crée un rapport et envoie-le à qui t'aide.",
                               "Your Nakaniwa from before is saved. To put it back, in a terminal: naka restore. Make a report and send it to whoever helps you.")
                         : T.S("Aucune sauvegarde n'a été faite avant cette mise à jour. Relancer l'installeur suffit souvent. Sinon, crée un rapport et envoie-le à qui t'aide.",
                               "No backup was made before this update. Running the installer again is often enough. Otherwise make a report and send it to whoever helps you.");
                    break;
                case "space":
                    title = T.S("Pas assez d'espace disque", "Not enough disk space");
                    text = lastError + T.S("\nLibère de la place ou choisis un autre disque, puis relance l'installeur.", "\nFree some room or choose another disk, then run the installer again.");
                    break;
                default:
                    title = T.S("L'installation n'a pas abouti", "The installation did not finish");
                    text = (lastError != "" ? lastError + "\n\n" : "")
                         + T.S("Relancer suffit souvent : l'installeur reprend là où il en était. Sinon, crée un rapport et envoie-le à qui t'aide.",
                               "Running it again is often enough: the installer goes on from there. Otherwise make a report and send it to whoever helps you.");
                    break;
            }
            y = Hero(g, failReason == "cancelled" ? "warn" : "bad", title, x, y);
            if (!showDetails)
            {
                y = Para(g, text, x, y, w, Silver) + Px(10);
                var at = subs.FindLast(u => u.Bad);
                if (at != null && failReason != "cancelled")
                    y = Para(g, T.S("Arrêté pendant : ", "Stopped during: ") + at.Label + "  (" + Steps.Took(at.Took) + ")", x, y, w, Rose, 14) + Px(2);
                y = Para(g, T.S("Le journal dit tout, avec le temps de chaque étape à la fin : copie-le pour qui t'aide (ou ton IA).",
                                "The log says it all, with each step's time at the end: copy it for whoever helps you (or your AI)."), x, y, w, Mist, 13) + Px(4);
                LogLinks(g, x, y);
                y += Px(30);
                if (reportState == "running") Para(g, T.S("Rapport en cours (une minute environ)…", "Making the report (about a minute)…"), x, y, w, Hydro, 14);
                else if (reportState == "done") Para(g, T.S("Nakaniwa-report.txt est sur ton Bureau : envoie-le. Il contient ton nom d'utilisateur Windows, le nom du PC et des chemins de dossiers : relis-le avant de le publier.",
                                                            "Nakaniwa-report.txt is on your Desktop: send it. It holds your Windows user name, PC name and folder paths: read it before posting it in public."), x, y, w, Jade, 14);
                else if (reportState == "failed") Para(g, T.S("Le rapport n'a pas pu être créé : envoie plutôt le journal.", "The report could not be made: send the log instead."), x, y, w, Rose, 14);
            }
            DetailsLink(g, x, H);
            if (failReason == "cancelled" || failReason == "")
                Buttons(g, H, T.S("Réessayer", "Try again"), (Action)Retry, true,
                              T.S("Créer un rapport", "Make a report"), reportState == "running" ? null : (Action)Report, false,
                              T.S("Fermer", "Close"), (Action)Close, false);
            else
                Buttons(g, H, T.S("Fermer", "Close"), (Action)Close, true,
                              T.S("Créer un rapport", "Make a report"), reportState == "running" ? null : (Action)Report, false);
            escape = Close;
        }

        void Retry()
        {
            // the probe again: WSL may have been installed or updated meanwhile
            reportState = "";
            disks.Clear(); probe.Clear(); blocker = null; chosen = -1;
            BeginProbe();
        }

        void PaintRestart(Graphics g, float x, float y, float w, float H)
        {
            y = Hero(g, "warn", T.S("Windows doit redémarrer", "Windows must restart"), x, y);
            if (!showDetails)
                Para(g, T.S("WSL vient d'être activé : Windows doit redémarrer pour finir. Après le redémarrage, relance l'installeur : il reprend là où il en était.",
                            "WSL was just turned on: Windows must restart to finish. After the restart, run the installer again: it goes on from there."), x, y, w, Silver);
            DetailsLink(g, x, H);
            Buttons(g, H, T.S("Redémarrer maintenant", "Restart now"), (Action)delegate
                {
                    var a = MessageBox.Show(this, T.S("Redémarrer Windows maintenant ? Enregistre ton travail d'abord.", "Restart Windows now? Save your work first."),
                                            "Nakaniwa", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
                    if (a == DialogResult.Yes) { Open("shutdown.exe", "/r /t 0"); Close(); }
                }, true,
                T.S("Plus tard", "Later"), (Action)Close, false);
            escape = Close;
        }
    }

    static class Program
    {
        [STAThread]
        static void Main(string[] args)
        {
            try { N.SetProcessDPIAware(); } catch { }
            bool first;
            using (var one = new Mutex(true, "Local\\Nakaniwa-Setup", out first))
            {
                if (!first) return;                // already open
                string source = null;
                for (int i = 0; i + 1 < args.Length; i++)
                    if (args[i] == "--source") source = Path.GetFullPath(args[i + 1].TrimEnd('"'));
                Log.Start();
                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);
                Application.ThreadException += delegate(object s, ThreadExceptionEventArgs e) { Log.Write("error: " + e.Exception); };
                Application.Run(new SetupForm(source));
            }
        }
    }
}
