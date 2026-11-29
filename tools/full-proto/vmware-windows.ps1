# LARP Full prototype: list the window tree of VMware Workstation, to see whether the VM display
# can be hosted in a LARP Full window of our own (decision 0009). Read-only: changes nothing.
# Run with the VM powered on in VMware Workstation (windowed):
#   powershell -ExecutionPolicy Bypass -File tools\full-proto\vmware-windows.ps1 > backups\vmware-windows.txt
Add-Type @"
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class LarpWin {
    public delegate bool Cb(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(Cb f, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, Cb f, IntPtr l);
    [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    public struct RECT { public int Left, Top, Right, Bottom; }
    public static List<IntPtr> Tops() { var l = new List<IntPtr>(); EnumWindows((h, x) => { l.Add(h); return true; }, IntPtr.Zero); return l; }
    public static List<IntPtr> Kids(IntPtr p) { var l = new List<IntPtr>(); EnumChildWindows(p, (h, x) => { if (GetAncestor(h, 1) == p) l.Add(h); return true; }, IntPtr.Zero); return l; }
    public static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
    public static string Txt(IntPtr h) { var s = new StringBuilder(256); GetWindowText(h, s, 256); return s.ToString(); }
}
"@
$names = @{}
Get-Process | ForEach-Object { $names[[uint32]$_.Id] = $_.ProcessName }
function Show([IntPtr]$h, [int]$depth) {
    $r = New-Object LarpWin+RECT; [void][LarpWin]::GetWindowRect($h, [ref]$r)
    $pid2 = [uint32]0; [void][LarpWin]::GetWindowThreadProcessId($h, [ref]$pid2)
    $vis = if ([LarpWin]::IsWindowVisible($h)) { "visible" } else { "hidden" }
    $style = '{0:X8}' -f [LarpWin]::GetWindowLong($h, -16)
    "{0}{1} class={2} text='{3}' proc={4} {5} rect={6},{7} {8}x{9} style={10}" -f ('  ' * $depth), $h, [LarpWin]::Cls($h), [LarpWin]::Txt($h), $names[$pid2], $vis, $r.Left, $r.Top, ($r.Right - $r.Left), ($r.Bottom - $r.Top), $style
    if ($depth -lt 8) { foreach ($k in [LarpWin]::Kids($h)) { Show $k ($depth + 1) } }
}
"VMware windows, $(Get-Date -Format s)"
Get-Process | Where-Object { $_.ProcessName -match 'vmware|vmx|mks' } | ForEach-Object { "process {0} pid={1} path={2}" -f $_.ProcessName, $_.Id, $_.Path }
foreach ($t in [LarpWin]::Tops()) {
    $p = [uint32]0; [void][LarpWin]::GetWindowThreadProcessId($t, [ref]$p)
    if ($names[$p] -match 'vmware|vmx|mks' -and [LarpWin]::IsWindowVisible($t)) { ""; Show $t 0 }
}
