# LARP Full prototype: a LARP Full window that hosts the VM display (decision 0009).
#
# VMware draws the VM screen in a child window owned by vmware-vmx and embeds it in the Workstation
# window. This prototype goes one level up: it takes the Workstation window of the VM, makes it a
# child of a LARP Full window, and shifts it so that only the VM screen shows (menus, tabs and status
# bar sit outside the visible area). Resizing the LARP Full window resizes Workstation's view, so
# Autofit guest + larp-autofit keep working. Closing it gives the window back to Workstation.
#
# Use: power the VM on in VMware Workstation (windowed, Autofit guest on), then
#   powershell -ExecutionPolicy Bypass -File tools\full-proto\larp-full-window.ps1
# Options: -VmName "LARP Full Arch" (part of the Workstation window title).
param([string]$VmName = "LARP Full Arch")

Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing @"
using System; using System.Text; using System.Runtime.InteropServices;
public static class LarpHost {
    public delegate bool Cb(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
    [DllImport("user32.dll")] public static extern bool EnumWindows(Cb f, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, Cb f, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
    public struct RECT { public int Left, Top, Right, Bottom; }
    static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
    static string Txt(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
    // The Workstation window showing the VM: title containing its name, else the only one open.
    public static IntPtr FindFrame(string title) {
        IntPtr found = IntPtr.Zero, any = IntPtr.Zero; int count = 0;
        EnumWindows((h, l) => {
            if (Cls(h) != "VMUIFrame") return true;
            count++; any = h;
            if (Txt(h).IndexOf(title, StringComparison.OrdinalIgnoreCase) >= 0) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found != IntPtr.Zero ? found : (count == 1 ? any : IntPtr.Zero);
    }
    public static string Frames() {
        var sb = new StringBuilder();
        EnumWindows((h, l) => {
            if (Cls(h) == "VMUIFrame") sb.AppendLine("- " + Txt(h) + (IsWindowVisible(h) ? "" : " (hidden)"));
            return true;
        }, IntPtr.Zero);
        return sb.Length > 0 ? sb.ToString() : "(no VMware Workstation window)";
    }
    // The visible VMware.GuestWindow (the area that shows the VM screen).
    public static IntPtr FindGuest(IntPtr frame) {
        IntPtr found = IntPtr.Zero;
        EnumChildWindows(frame, (h, l) => {
            if (Cls(h) == "VMware.GuestWindow" && IsWindowVisible(h)) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static void Dwm(IntPtr h, int attr, int value) { DwmSetWindowAttribute(h, attr, ref value, 4); }
}
"@
Add-Type -AssemblyName System.Windows.Forms, System.Drawing

# Same pixels as VMware (per-monitor DPI aware), before any window exists.
[void][LarpHost]::SetProcessDpiAwarenessContext([IntPtr]-4)

$frame = [LarpHost]::FindFrame($VmName)
if ($frame -eq [IntPtr]::Zero) {
    $msg = "Open the VM '$VmName' in VMware Workstation (powered on, its tab selected) first.`n`nWorkstation windows found:`n" + [LarpHost]::Frames()
    [System.Windows.Forms.MessageBox]::Show($msg, "LARP Full") | Out-Null
    exit 1
}

$WS_CHILD = 0x40000000L; $WS_POPUP = 0x80000000L
$WS_CAPTION = 0x00C00000L; $WS_THICKFRAME = 0x00040000L; $WS_SYSMENU = 0x00080000L
$WS_MINMAX = 0x00030000L
$GWL_STYLE = -16
$SWP_NOZORDER = 0x0004; $SWP_FRAMECHANGED = 0x0020; $SWP_SHOWWINDOW = 0x0040
$origStyle = [LarpHost]::GetWindowLongPtr($frame, $GWL_STYLE).ToInt64()

$form = New-Object System.Windows.Forms.Form
$form.Text = "LARP Full"
$form.BackColor = [System.Drawing.Color]::FromArgb(0x0b, 0x12, 0x30)
$icon = Join-Path $PSScriptRoot "..\..\assets\wsl-desktop.ico"
if (Test-Path $icon) { $form.Icon = New-Object System.Drawing.Icon $icon }
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.StartPosition = "Manual"
$form.Size = New-Object System.Drawing.Size ([int]($area.Width * 0.7)), ([int]($area.Height * 0.75))
$form.Location = New-Object System.Drawing.Point ($area.Left + [int]($area.Width * 0.15)), ($area.Top + [int]($area.Height * 0.12))

$script:attached = $false
function Fit {
    if (-not $script:attached) { return }
    $cw = $form.ClientSize.Width; $ch = $form.ClientSize.Height
    if ($cw -lt 50 -or $ch -lt 50) { return }
    # Two passes: place, measure where the VM screen landed, shift and grow to cover the client area.
    $x = 0; $y = 0; $w = $cw; $h = $ch
    for ($i = 0; $i -lt 3; $i++) {
        [void][LarpHost]::SetWindowPos($frame, [IntPtr]::Zero, $x, $y, $w, $h, $SWP_NOZORDER)
        $guest = [LarpHost]::FindGuest($frame)
        if ($guest -eq [IntPtr]::Zero) { return }
        $f = New-Object LarpHost+RECT; $g = New-Object LarpHost+RECT
        [void][LarpHost]::GetWindowRect($frame, [ref]$f); [void][LarpHost]::GetWindowRect($guest, [ref]$g)
        $dx = $g.Left - $f.Left; $dy = $g.Top - $f.Top
        $extraW = ($f.Right - $f.Left) - ($g.Right - $g.Left); $extraH = ($f.Bottom - $f.Top) - ($g.Bottom - $g.Top)
        $nx = -$dx; $ny = -$dy; $nw = $cw + $extraW; $nh = $ch + $extraH
        if ($nx -eq $x -and $ny -eq $y -and $nw -eq $w -and $nh -eq $h) { break }
        $x = $nx; $y = $ny; $w = $nw; $h = $nh
    }
}

$form.Add_Shown({
    # Title bar in the Jade & Tide colors (Windows 11; ignored elsewhere). COLORREF = 0x00BBGGRR.
    [LarpHost]::Dwm($form.Handle, 20, 1)            # dark mode
    [LarpHost]::Dwm($form.Handle, 35, 0x0030120b)   # caption #0b1230
    [LarpHost]::Dwm($form.Handle, 36, 0x00e9ded9)   # title text #d9dee9
    [LarpHost]::Dwm($form.Handle, 34, 0x006ab4d7)   # border #d7b46a
    [void][LarpHost]::ShowWindow($frame, 9)         # restore if maximized
    $style = ($origStyle -band -bnot ($WS_CAPTION -bor $WS_THICKFRAME -bor $WS_SYSMENU -bor $WS_MINMAX -bor $WS_POPUP)) -bor $WS_CHILD
    [void][LarpHost]::SetWindowLongPtr($frame, $GWL_STYLE, [IntPtr]$style)
    [void][LarpHost]::SetParent($frame, $form.Handle)
    [void][LarpHost]::SetWindowPos($frame, [IntPtr]::Zero, 0, 0, $form.ClientSize.Width, $form.ClientSize.Height, ($SWP_NOZORDER -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW))
    $script:attached = $true
    Fit
})
$form.Add_Resize({ Fit })
$form.Add_ResizeEnd({ Fit })

# If Workstation goes away, close; give the window back when LARP Full closes.
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.Add_Tick({ if (-not [LarpHost]::IsWindow($frame)) { $timer.Stop(); $form.Close() } })
$timer.Start()
$form.Add_FormClosing({
    if ([LarpHost]::IsWindow($frame)) {
        [void][LarpHost]::SetParent($frame, [IntPtr]::Zero)
        [void][LarpHost]::SetWindowLongPtr($frame, $GWL_STYLE, [IntPtr]$origStyle)
        [void][LarpHost]::SetWindowPos($frame, [IntPtr]::Zero, $form.Left, $form.Top, $form.Width, $form.Height, ($SWP_NOZORDER -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW))
        [void][LarpHost]::SetForegroundWindow($frame)
    }
})

[System.Windows.Forms.Application]::Run($form)
