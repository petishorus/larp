// grab <process id> <folder> <seconds> <frames a second>: pictures of that program's window (PrintWindow), named by
// their time in ms; nothing else of the screen. Built and run by film.ps1.
using System; using System.Diagnostics; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Linq;
using System.Runtime.InteropServices; using System.Threading;
class G {
  [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr dc, uint f);
  [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
  [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out R r, int n);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
  delegate bool EW(IntPtr h, IntPtr l); [DllImport("user32.dll")] static extern bool EnumWindows(EW e, IntPtr l); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  struct R { public int l, t, r, b; }
  static void Main(string[] a) {
    SetProcessDpiAwarenessContext((IntPtr)(-4));
    Directory.CreateDirectory(a[1]); double secs = double.Parse(a[2]), fps = double.Parse(a[3]);
    IntPtr h = IntPtr.Zero; var w = Stopwatch.StartNew();
    while (h == IntPtr.Zero && w.Elapsed.TotalSeconds < 20) { { uint id = uint.Parse(a[0]); EnumWindows((w0, l0) => { uint o; GetWindowThreadProcessId(w0, out o); R z; if (o == id && IsWindowVisible(w0) && GetWindowRect(w0, out z) && z.r - z.l > 600) h = w0; return true; }, IntPtr.Zero); } Thread.Sleep(20); }
    R q, e; GetWindowRect(h, out q); DwmGetWindowAttribute(h, 9, out e, 16);
    Console.WriteLine("window " + (q.r-q.l) + "x" + (q.b-q.t) + " frame " + (e.l-q.l) + "," + (e.t-q.t) + "," + (e.r-e.l) + "x" + (e.b-e.t));
    File.WriteAllText(Path.Combine(Path.GetDirectoryName(a[1]), "crop.json"), "[" + (e.l-q.l+1) + ", " + (e.t-q.t+1) + ", " + (e.r-e.l-2) + ", " + (e.b-e.t-2) + "]");   // the visible frame without its border, for compose.py
    var enc = ImageCodecInfo.GetImageEncoders().First(c => c.MimeType == "image/jpeg");
    int pending = 0; w.Restart(); int n = 0;
    while (w.Elapsed.TotalSeconds < secs) {
      double due = n++ / fps - w.Elapsed.TotalSeconds; if (due > 0) Thread.Sleep((int)(due * 1000));
      var b = new Bitmap(q.r-q.l, q.b-q.t, PixelFormat.Format32bppRgb); long ms = DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
      using (var g = Graphics.FromImage(b)) { IntPtr dc = g.GetHdc(); PrintWindow(h, dc, 2); g.ReleaseHdc(dc); }
      Interlocked.Increment(ref pending);
      ThreadPool.QueueUserWorkItem(_ => { var ps = new EncoderParameters(1); ps.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 96L);
        b.Save(Path.Combine(a[1], ms + ".jpg"), enc, ps); b.Dispose(); Interlocked.Decrement(ref pending); });
      while (pending > 12) Thread.Sleep(5);
    }
    while (pending > 0) Thread.Sleep(20); Console.WriteLine(n + " frames");
  }
}
