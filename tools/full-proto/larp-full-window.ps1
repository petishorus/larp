# LARP Full prototype: the LARP Full window (decision 0009).
#
# One click does everything: it starts VMware Workstation with the VM (or resumes it), takes the
# Workstation window into a LARP Full window and shifts it so that only the VM screen shows (menus,
# tabs and status bar sit outside the visible area; VMware draws the VM in a child window owned by
# vmware-vmx, so it keeps its native, GPU-accelerated display). Resizing keeps autofit working.
# Closing the window suspends the VM (fast resume next time) and closes Workstation.
#
# Use:  powershell -ExecutionPolicy Bypass -File tools\full-proto\larp-full-window.ps1
#       ... -InstallShortcut    adds "LARP Full" to the Start menu and the desktop
# Options: -Vmx <path to the .vmx>, -VmName <part of the Workstation window title>.
param(
    [string]$Vmx = "$env:USERPROFILE\Documents\Virtual Machines\LARP Full Arch\LARP Full Arch.vmx",
    [string]$VmName = "",
    [switch]$InstallShortcut
)
if (-not $VmName) { $VmName = [IO.Path]::GetFileNameWithoutExtension($Vmx) }
$icon = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\assets\wsl-desktop.ico"))

if ($InstallShortcut) {
    $shell = New-Object -ComObject WScript.Shell
    $targets = @([Environment]::GetFolderPath("Programs"), [Environment]::GetFolderPath("Desktop"))
    foreach ($dir in $targets) {
        $lnk = $shell.CreateShortcut((Join-Path $dir "LARP Full.lnk"))
        $lnk.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
        $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" -Vmx `"$Vmx`""
        $lnk.WorkingDirectory = $PSScriptRoot
        if (Test-Path $icon) { $lnk.IconLocation = "$icon,0" }
        $lnk.Description = "LARP Full"
        $lnk.Save()
    }
    "LARP Full shortcut added to the Start menu and the desktop."
    exit 0
}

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
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
    public struct RECT { public int Left, Top, Right, Bottom; }
    static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
    static string Txt(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
    // The Workstation window of the VM: title containing its name, else the only one open.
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
    // The visible VMware.GuestWindow: the area that shows the VM screen.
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
[void][LarpHost]::SetProcessDpiAwarenessContext([IntPtr]-4)   # same pixels as VMware

function Fail([string]$msg) { [System.Windows.Forms.MessageBox]::Show($msg, "LARP Full") | Out-Null; exit 1 }
if (-not (Test-Path $Vmx)) { Fail "VM not found:`n$Vmx`n`nPass its path with -Vmx." }
$ws = Get-ChildItem "C:\Program Files*\VMware\VMware Workstation\vmrun.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $ws) { Fail "VMware Workstation is not installed." }
$vmrun = $ws.FullName

$WS_CHILD = 0x40000000L; $WS_POPUP = 0x80000000L
$WS_CAPTION = 0x00C00000L; $WS_THICKFRAME = 0x00040000L; $WS_SYSMENU = 0x00080000L; $WS_MINMAX = 0x00030000L
$GWL_STYLE = -16
$SWP_NOZORDER = 0x0004; $SWP_FRAMECHANGED = 0x0020; $SWP_SHOWWINDOW = 0x0040
$WM_CLOSE = 0x0010

$bg = [System.Drawing.Color]::FromArgb(0x0b, 0x12, 0x30)
$form = New-Object System.Windows.Forms.Form
$form.Text = "LARP Full"
$form.BackColor = $bg
if (Test-Path $icon) { $form.Icon = New-Object System.Drawing.Icon $icon }
$area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.StartPosition = "Manual"
$form.Size = New-Object System.Drawing.Size ([int]($area.Width * 0.7)), ([int]($area.Height * 0.75))
$form.Location = New-Object System.Drawing.Point ($area.Left + [int]($area.Width * 0.15)), ($area.Top + [int]($area.Height * 0.12))
$splash = New-Object System.Windows.Forms.Label
$splash.Dock = "Fill"; $splash.TextAlign = "MiddleCenter"
$splash.ForeColor = [System.Drawing.Color]::FromArgb(0xd9, 0xde, 0xe9); $splash.BackColor = $bg
$splash.Font = New-Object System.Drawing.Font "Segoe UI", 14
$splash.Text = "LARP Full is starting…"
$form.Controls.Add($splash)

$script:frame = [IntPtr]::Zero
$script:origStyle = 0L
$script:closing = $false
$script:startedAt = Get-Date

function Attach {
    $f = $script:frame
    $script:origStyle = [LarpHost]::GetWindowLongPtr($f, $GWL_STYLE).ToInt64()
    [void][LarpHost]::ShowWindow($f, 9)   # restore if maximized
    $style = ($script:origStyle -band -bnot ($WS_CAPTION -bor $WS_THICKFRAME -bor $WS_SYSMENU -bor $WS_MINMAX -bor $WS_POPUP)) -bor $WS_CHILD
    [void][LarpHost]::SetWindowLongPtr($f, $GWL_STYLE, [IntPtr]$style)
    [void][LarpHost]::SetParent($f, $form.Handle)
    [void][LarpHost]::SetWindowPos($f, [IntPtr]::Zero, 0, 0, $form.ClientSize.Width, $form.ClientSize.Height, ($SWP_NOZORDER -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW))
}

# Shift and grow the Workstation window so that its VM screen covers the whole client area.
function Fit {
    $f = $script:frame
    if ($f -eq [IntPtr]::Zero) { return $false }
    $cw = $form.ClientSize.Width; $ch = $form.ClientSize.Height
    if ($cw -lt 50 -or $ch -lt 50) { return $false }
    $origin = $form.PointToScreen((New-Object System.Drawing.Point 0, 0))
    for ($i = 0; $i -lt 3; $i++) {
        $guest = [LarpHost]::FindGuest($f)
        if ($guest -eq [IntPtr]::Zero) { return $false }
        $fr = New-Object LarpHost+RECT; $g = New-Object LarpHost+RECT
        [void][LarpHost]::GetWindowRect($f, [ref]$fr); [void][LarpHost]::GetWindowRect($guest, [ref]$g)
        if ($g.Left -eq $origin.X -and $g.Top -eq $origin.Y -and ($g.Right - $g.Left) -eq $cw -and ($g.Bottom - $g.Top) -eq $ch) { return $true }
        $x = $fr.Left - $g.Left; $y = $fr.Top - $g.Top
        $w = $cw + ($fr.Right - $fr.Left) - ($g.Right - $g.Left); $h = $ch + ($fr.Bottom - $fr.Top) - ($g.Bottom - $g.Top)
        [void][LarpHost]::SetWindowPos($f, [IntPtr]::Zero, $x, $y, $w, $h, $SWP_NOZORDER)
    }
    return $true
}

$form.Add_Shown({
    # Title bar in the Jade & Tide colors (Windows 11; ignored elsewhere). COLORREF = 0x00BBGGRR.
    [LarpHost]::Dwm($form.Handle, 20, 1)            # dark mode
    [LarpHost]::Dwm($form.Handle, 35, 0x0030120b)   # caption #0b1230
    [LarpHost]::Dwm($form.Handle, 36, 0x00e9ded9)   # title text #d9dee9
    [LarpHost]::Dwm($form.Handle, 34, 0x006ab4d7)   # border #d7b46a
    # Start, resume or attach to the VM; Workstation opens it in its window (taken in below).
    Start-Process -FilePath $vmrun -ArgumentList @("-T", "ws", "start", "`"$Vmx`"", "gui") -WindowStyle Hidden
})

# Watch: take the Workstation window as soon as it exists, keep the VM screen fitted.
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 50
$timer.Add_Tick({
    if ($script:closing) { return }
    if ($script:frame -eq [IntPtr]::Zero) {
        $f = [LarpHost]::FindFrame($VmName)
        if ($f -ne [IntPtr]::Zero) { $script:frame = $f; Attach }
        elseif (((Get-Date) - $script:startedAt).TotalSeconds -gt 60) { $timer.Stop(); Fail "VMware Workstation did not open the VM." }
        return
    }
    if (-not [LarpHost]::IsWindow($script:frame)) { $timer.Stop(); $script:closing = $true; $form.Close(); return }
    if (Fit) {
        if ($splash.Visible) { $splash.Visible = $false }
        $timer.Interval = 250
    }
})
$timer.Start()
$form.Add_Resize({ if (-not $script:closing) { [void](Fit) } })

# Closing LARP Full: suspend the VM, close Workstation, then close.
$form.Add_FormClosing({
    param($s, $e)
    if ($script:closing) { return }
    $script:closing = $true
    $timer.Stop()
    $form.Hide()
    & $vmrun -T ws suspend "$Vmx" 2>$null | Out-Null
    $f = $script:frame
    if ($f -ne [IntPtr]::Zero -and [LarpHost]::IsWindow($f)) {
        [void][LarpHost]::PostMessage($f, $WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero)
        for ($i = 0; $i -lt 100 -and [LarpHost]::IsWindow($f); $i++) { Start-Sleep -Milliseconds 100 }
        if ([LarpHost]::IsWindow($f)) {
            # Workstation stayed open (a question?): give it back as a normal window.
            [void][LarpHost]::SetParent($f, [IntPtr]::Zero)
            [void][LarpHost]::SetWindowLongPtr($f, $GWL_STYLE, [IntPtr]$script:origStyle)
            [void][LarpHost]::SetWindowPos($f, [IntPtr]::Zero, $form.Left, $form.Top, $form.Width, $form.Height, ($SWP_NOZORDER -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW))
        }
    }
})

[System.Windows.Forms.Application]::Run($form)
