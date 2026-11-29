# LARP Full prototype: the LARP Full window (decision 0009).
#
# One click does everything: it starts VMware Workstation with the VM (or resumes it), keeps the
# Workstation window out of sight, and moves only its VM view into the LARP Full window. VMware
# draws the VM in a child window owned by vmware-vmx inside that view, so the display stays native
# and GPU-accelerated. The window writes its view size to guestinfo.larp.size and larp-autofit (in
# the guest) gives Hyprland exactly that size (Workstation's own autofit follows its hidden window,
# not this one). The text clipboard is shared through guest variables too (larp-clipboard in the
# guest): read from the guest when this window loses focus, sent to it when it gets focus back.
# A start screen stays up until
# the guest reports the desktop ready (guestinfo.larp.ready, set by larp-autofit). Closing the
# window suspends the VM and closes Workstation.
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
    [DllImport("user32.dll")] public static extern IntPtr GetAncestor(IntPtr h, uint flags);
    [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int hh, uint flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int size);
    public struct RECT { public int Left, Top, Right, Bottom; }
    public static string Cls(IntPtr h) { var s = new StringBuilder(256); GetClassName(h, s, 256); return s.ToString(); }
    static string Txt(IntPtr h) { var s = new StringBuilder(512); GetWindowText(h, s, 512); return s.ToString(); }
    // Visible Workstation windows (several may exist: one left over from an earlier session).
    public static System.Collections.Generic.List<IntPtr> Frames() {
        var l = new System.Collections.Generic.List<IntPtr>();
        EnumWindows((h, x) => { if (Cls(h) == "VMUIFrame" && IsWindowVisible(h)) l.Add(h); return true; }, IntPtr.Zero);
        return l;
    }
    public static bool TitleHas(IntPtr h, string title) {
        return Txt(h).IndexOf(title, StringComparison.OrdinalIgnoreCase) >= 0;
    }
    // True when the window shows a running VM: a visible guest window holding vmware-vmx's display.
    public static bool ShowsGuest(IntPtr frame) {
        bool found = false;
        EnumChildWindows(frame, (h, l) => {
            if (Cls(h) == "MKSEmbedded" && IsWindowVisible(h) && Cls(GetAncestor(h, 1)) == "VMware.GuestWindow") { found = true; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    // The VM view: the ActiveX host (AtlAxWin*) that contains VMware.GuestWindow. Resizing it is
    // what Workstation's layout does, so the view, the guest window and autofit follow.
    public static IntPtr FindView(IntPtr frame) {
        IntPtr guest = IntPtr.Zero;
        EnumChildWindows(frame, (h, l) => {
            if (Cls(h) != "VMware.GuestWindow") return true;
            guest = h; return !IsWindowVisible(h);
        }, IntPtr.Zero);
        for (IntPtr h = guest; h != IntPtr.Zero && h != frame; h = GetAncestor(h, 1))
            if (Cls(h).StartsWith("AtlAxWin")) return h;
        return IntPtr.Zero;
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

$WS_CHILD = 0x40000000L; $WS_POPUP = 0x80000000L; $WS_MAXIMIZE = 0x01000000L; $WS_MINIMIZE = 0x20000000L
$WS_CAPTION = 0x00C00000L; $WS_THICKFRAME = 0x00040000L; $WS_SYSMENU = 0x00080000L; $WS_MINMAX = 0x00030000L
$GWL_STYLE = -16
$HWND_BOTTOM = [IntPtr]1
$SWP_NOSIZE = 0x0001; $SWP_NOMOVE = 0x0002; $SWP_NOZORDER = 0x0004; $SWP_NOACTIVATE = 0x0010
$SWP_FRAMECHANGED = 0x0020; $SWP_SHOWWINDOW = 0x0040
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

# Start screen: LARP logo and one line of text, double-buffered and redrawn only when it changes.
$splash = New-Object System.Windows.Forms.Panel
$splash.Dock = "Fill"; $splash.BackColor = $bg
$splash.GetType().GetProperty("DoubleBuffered", [Reflection.BindingFlags]"NonPublic,Instance").SetValue($splash, $true, $null)
$logoPath = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\assets\larp.png"))
$script:logo = if (Test-Path $logoPath) { [System.Drawing.Image]::FromFile($logoPath) } else { $null }
$script:status = "Starting LARP Full"
$script:shown = ""
$splashFont = New-Object System.Drawing.Font "Segoe UI", 13
$splashBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(0xd9, 0xde, 0xe9))
$splash.Add_Paint({
    param($sender, $e)
    $gfx = $e.Graphics
    $gfx.InterpolationMode = "HighQualityBicubic"; $gfx.TextRenderingHint = "AntiAliasGridFit"
    $size = [int]([Math]::Min($splash.Width, $splash.Height) * 0.18)
    $cx = [int]($splash.Width / 2); $cy = [int]($splash.Height / 2)
    if ($script:logo) { $gfx.DrawImage($script:logo, $cx - [int]($size / 2), $cy - $size, $size, $size) }
    $fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = "Center"
    $gfx.DrawString($script:shown, $splashFont, $splashBrush, [System.Drawing.PointF]::new($cx, $cy + 24), $fmt)
})
$form.Controls.Add($splash)

$script:frame = [IntPtr]::Zero
$script:parked = @{}     # Workstation windows moved off screen while we wait: handle -> original rect
$script:view = [IntPtr]::Zero
$script:viewParent = [IntPtr]::Zero
$script:closing = $false
$script:ready = $false
$script:probe = $null
$script:startedAt = Get-Date
$script:sentSize = ""
$script:writer = $null
$script:sizeSince = Get-Date
$script:wantSize = ""

# Workstation's window becomes a hidden child of the LARP Full window: no taskbar entry, nothing on
# screen. Only its VM view is moved out into the LARP Full window (Take-View).
function Hide-Frame {
    $f = $script:frame
    $style = [LarpHost]::GetWindowLongPtr($f, $GWL_STYLE).ToInt64()
    [void][LarpHost]::ShowWindow($f, 0)
    $style = ($style -band -bnot ($WS_CAPTION -bor $WS_THICKFRAME -bor $WS_SYSMENU -bor $WS_MINMAX -bor $WS_POPUP -bor $WS_MAXIMIZE -bor $WS_MINIMIZE)) -bor $WS_CHILD
    [void][LarpHost]::SetWindowLongPtr($f, $GWL_STYLE, [IntPtr]$style)
    [void][LarpHost]::SetParent($f, $form.Handle)
    [void][LarpHost]::SetWindowPos($f, $HWND_BOTTOM, 0, 0, $form.ClientSize.Width, $form.ClientSize.Height, ($SWP_FRAMECHANGED -bor $SWP_NOACTIVATE))
}

# Put the parked Workstation windows we did not take back where they were.
function Restore-Parked {
    foreach ($o in @($script:parked.Keys)) {
        if ($o -ne $script:frame -and [LarpHost]::IsWindow($o)) {
            $r = $script:parked[$o]
            [void][LarpHost]::SetWindowPos($o, [IntPtr]::Zero, $r.Left, $r.Top, 0, 0, ($SWP_NOSIZE -bor $SWP_NOZORDER -bor $SWP_NOACTIVATE))
        }
    }
    $script:parked = @{}
}

function Take-View {
    $v = [LarpHost]::FindView($script:frame)
    if ($v -eq [IntPtr]::Zero) { return $false }
    $script:view = $v
    $script:viewParent = [LarpHost]::GetAncestor($v, 1)
    [void][LarpHost]::ShowWindow($v, 0)                 # hidden until the desktop is ready
    [void][LarpHost]::SetParent($v, $form.Handle)
    Fit
    return $true
}

# Run vmrun apart (no console window, no wait); returns the process.
function Start-Vmrun([string]$arguments) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo $vmrun, $arguments
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.RedirectStandardOutput = $true
    return [System.Diagnostics.Process]::Start($psi)
}

# Tell the guest the view size once it has been stable for 150 ms (one vmrun at a time).
function Send-Size {
    $size = "{0}x{1}" -f $form.ClientSize.Width, $form.ClientSize.Height
    if ($size -ne $script:wantSize) { $script:wantSize = $size; $script:sizeSince = Get-Date; return }
    if ($size -eq $script:sentSize -or $form.WindowState -eq "Minimized") { return }
    if ($script:writer -and -not $script:writer.HasExited) { return }
    if (((Get-Date) - $script:sizeSince).TotalMilliseconds -lt 150) { return }
    if ($script:writer) { $script:writer.Dispose() }
    $script:writer = Start-Vmrun "-T ws writeVariable `"$Vmx`" guestVar larp.size $size"
    $script:sentSize = $size
}

# The view fills the client area (Workstation may re-lay it out: put it back if it moved).
function Fit {
    $v = $script:view
    if ($v -eq [IntPtr]::Zero) { return }
    $cw = $form.ClientSize.Width; $ch = $form.ClientSize.Height
    if ($cw -lt 50 -or $ch -lt 50) { return }
    $origin = $form.PointToScreen((New-Object System.Drawing.Point 0, 0))
    $r = New-Object LarpHost+RECT; [void][LarpHost]::GetWindowRect($v, [ref]$r)
    if ($r.Left -ne $origin.X -or $r.Top -ne $origin.Y -or ($r.Right - $r.Left) -ne $cw -or ($r.Bottom - $r.Top) -ne $ch) {
        [void][LarpHost]::SetWindowPos($v, [IntPtr]::Zero, 0, 0, $cw, $ch, ($SWP_NOZORDER -bor $SWP_NOACTIVATE))
    }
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

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 50
$timer.Add_Tick({
    if ($script:closing) { return }
    $waited = ((Get-Date) - $script:startedAt).TotalSeconds
    if ($script:frame -eq [IntPtr]::Zero) {
        # Park every Workstation window off screen as soon as it appears (nothing flashes), then
        # take the one that actually shows the VM; the others go back where they were.
        foreach ($f in [LarpHost]::Frames()) {
            if (-not $script:parked.ContainsKey($f)) {
                $r = New-Object LarpHost+RECT; [void][LarpHost]::GetWindowRect($f, [ref]$r)
                $script:parked[$f] = $r
                [void][LarpHost]::SetWindowPos($f, [IntPtr]::Zero, -32000, -32000, 0, 0, ($SWP_NOSIZE -bor $SWP_NOZORDER -bor $SWP_NOACTIVATE))
            }
            if ([LarpHost]::TitleHas($f, $VmName) -and [LarpHost]::ShowsGuest($f)) {
                $script:frame = $f
                Restore-Parked
                Hide-Frame
                $script:status = "Starting the desktop"
                $script:clipReader = Start-Vmrun "-T ws readVariable `"$Vmx`" guestVar larp.clip"
                break
            }
        }
        if ($script:frame -eq [IntPtr]::Zero -and $waited -gt 90) { $timer.Stop(); Restore-Parked; Fail "VMware Workstation did not show the VM." }
    } elseif (-not [LarpHost]::IsWindow($script:frame)) {
        $timer.Stop(); $script:closing = $true; $form.Close(); return
    } elseif ($script:view -eq [IntPtr]::Zero) {
        [void](Take-View)
    } else {
        Fit
    }
    if ($script:frame -ne [IntPtr]::Zero) { Send-Size }
    if ($splash.Visible) {
        $text = $script:status + ("." * (1 + ([int]($waited / 0.5) % 3)))
        if ($text -ne $script:shown) { $script:shown = $text; $splash.Invalidate() }
        # Ask the guest whether the desktop is ready (vmrun runs apart, read once it is done).
        if ($script:probe -and $script:probe.HasExited) {
            if ($script:probe.StandardOutput.ReadToEnd().Trim() -eq "1") { $script:ready = $true }
            $script:probe.Dispose(); $script:probe = $null
        }
        if (-not $script:probe -and -not $script:ready -and $script:frame -ne [IntPtr]::Zero) {
            $script:probe = Start-Vmrun "-T ws readVariable `"$Vmx`" guestVar larp.ready"
        }
        if ($script:view -ne [IntPtr]::Zero -and ($script:ready -or $waited -gt 120)) {
            Fit
            [void][LarpHost]::ShowWindow($script:view, 5)
            $splash.Visible = $false
        }
    }
})
$timer.Start()
$form.Add_Resize({ if (-not $script:closing) { Fit } })

# Clipboard. Windows -> guest when LARP Full gets focus (if the Windows clipboard changed);
# guest -> Windows when it loses focus (you are about to paste elsewhere).
Add-Type -Namespace LarpClip -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern uint GetClipboardSequenceNumber();'
$script:clipSeq = 0
$script:clipFromGuest = ""
$script:clipReader = $null
$script:clipPrime = $true   # first read only notes what the guest already had (no stale paste)
$form.Add_Activated({
    if ($script:frame -eq [IntPtr]::Zero -or $script:closing) { return }
    $seq = [LarpClip.Native]::GetClipboardSequenceNumber()
    if ($seq -eq $script:clipSeq) { return }
    $script:clipSeq = $seq
    try { $text = [System.Windows.Forms.Clipboard]::GetText() } catch { return }
    if (-not $text -or $text -eq $script:clipFromGuest -or $text.Length -gt 24000) { return }
    $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($text))
    [void](Start-Vmrun "-T ws writeVariable `"$Vmx`" guestVar larp.hostclip $b64")
})
$form.Add_Deactivate({
    if ($script:frame -eq [IntPtr]::Zero -or $script:closing) { return }
    if ($script:clipReader -and -not $script:clipReader.HasExited) { return }
    $script:clipReader = Start-Vmrun "-T ws readVariable `"$Vmx`" guestVar larp.clip"
})
$clipTimer = New-Object System.Windows.Forms.Timer
$clipTimer.Interval = 50
$clipTimer.Add_Tick({
    $p = $script:clipReader
    if (-not $p -or -not $p.HasExited) { return }
    $script:clipReader = $null
    $b64 = $p.StandardOutput.ReadToEnd().Trim(); $p.Dispose()
    if (-not $b64) { $script:clipPrime = $false; return }
    try { $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64)) } catch { $script:clipPrime = $false; return }
    if ($script:clipPrime) { $script:clipPrime = $false; $script:clipFromGuest = $text; return }
    if (-not $text -or $text -eq $script:clipFromGuest) { return }
    $script:clipFromGuest = $text
    try { [System.Windows.Forms.Clipboard]::SetText($text) } catch { return }
    $script:clipSeq = [LarpClip.Native]::GetClipboardSequenceNumber()
})
$clipTimer.Start()

# Closing LARP Full: suspend the VM, give the view back, close Workstation, then close.
$form.Add_FormClosing({
    if ($script:closing) { return }
    $script:closing = $true
    $timer.Stop()
    Restore-Parked
    $form.Hide()
    # Hand the size back to Workstation's autofit (if the VM is later opened there), then suspend.
    & $vmrun -T ws writeVariable "$Vmx" guestVar larp.size "none" 2>$null | Out-Null
    & $vmrun -T ws suspend "$Vmx" 2>$null | Out-Null
    if ($script:view -ne [IntPtr]::Zero -and [LarpHost]::IsWindow($script:view) -and $script:viewParent -ne [IntPtr]::Zero) {
        [void][LarpHost]::SetParent($script:view, $script:viewParent)
    }
    $f = $script:frame
    if ($f -ne [IntPtr]::Zero -and [LarpHost]::IsWindow($f)) {
        [void][LarpHost]::PostMessage($f, $WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero)
        for ($i = 0; $i -lt 100 -and [LarpHost]::IsWindow($f); $i++) { Start-Sleep -Milliseconds 100 }
        if ([LarpHost]::IsWindow($f)) {
            # Workstation stayed open (a question?): give it back as a normal window.
            [void][LarpHost]::SetParent($f, [IntPtr]::Zero)
            $style = [LarpHost]::GetWindowLongPtr($f, $GWL_STYLE).ToInt64()
            $style = ($style -band -bnot $WS_CHILD) -bor $WS_CAPTION -bor $WS_THICKFRAME -bor $WS_SYSMENU -bor $WS_MINMAX
            [void][LarpHost]::SetWindowLongPtr($f, $GWL_STYLE, [IntPtr]$style)
            [void][LarpHost]::SetWindowPos($f, [IntPtr]::Zero, $form.Left, $form.Top, $form.Width, $form.Height, ($SWP_NOZORDER -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW))
        }
    }
})

[System.Windows.Forms.Application]::Run($form)
