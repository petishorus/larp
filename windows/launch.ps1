<#
  WSL Desktop — launcher (used by the WSL Desktop icon)
  Transports:
    wslg (default)  the desktop runs in a window shown by WSLg (smooth)
    rdp             the desktop runs through Remote Desktop (fallback)
  - window or full screen: -Fullscreen / -Windowed, or "Fullscreen" in config.json;
    Ctrl + Alt + F inside the desktop switches at any time (the session stays open);
  - own title and icon; keeps WSL running while the desktop is open;
  - reopens the desktop automatically after a rice is applied from inside it.
#>
param([switch]$Fullscreen, [switch]$Windowed, [string]$Transport = "")
$cfg = Get-Content (Join-Path $PSScriptRoot "config.json") -Raw | ConvertFrom-Json
$full = ($cfg.Fullscreen -eq $true)
if ($Fullscreen) { $full = $true }
if ($Windowed)   { $full = $false }
if (-not $Transport) { $Transport = $cfg.Transport }
if (-not $Transport) { $Transport = "rdp" }

Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class WsldWin {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential)] public struct MONITORINFO { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags; }
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string t);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr LoadImage(IntPtr hi, string name, uint type, int cx, int cy, uint flags);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern IntPtr MonitorFromWindow(IntPtr h, uint f);
  [DllImport("user32.dll")] public static extern bool GetMonitorInfo(IntPtr m, ref MONITORINFO mi);
  public static IntPtr FindByTitle(string prefix) {
    IntPtr found = IntPtr.Zero;
    EnumWindows(delegate (IntPtr h, IntPtr l) {
      if (!IsWindowVisible(h)) return true;
      var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
      if (sb.ToString().StartsWith(prefix)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
"@
$ico        = Join-Path $PSScriptRoot "wsl-desktop.ico"
$iconBig    = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 256, 256, 0x10)
$iconSmall  = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 32, 32, 0x10)
$title      = "WSL Desktop"
$toggleFile = Join-Path $PSScriptRoot "toggle"
Remove-Item $toggleFile -Force -ErrorAction SilentlyContinue

function Set-Branding($h) {
  if ($h -eq [IntPtr]::Zero) { return }
  if ($iconBig   -ne [IntPtr]::Zero) { [void][WsldWin]::SendMessage($h, 0x80, [IntPtr]1, $iconBig) }
  if ($iconSmall -ne [IntPtr]::Zero) { [void][WsldWin]::SendMessage($h, 0x80, [IntPtr]0, $iconSmall) }
}

# Borderless full screen for the WSLg window (Xephyr follows the new size)
$script:saved = $null
function Set-WslgFullscreen($h, [bool]$on) {
  $GWL_STYLE = -16; $CAPTION = 0x00C00000; $FRAME = 0x00040000
  if ($on) {
    $r = New-Object WsldWin+RECT; [void][WsldWin]::GetWindowRect($h, [ref]$r)
    $script:saved = @{ Style = [WsldWin]::GetWindowLong($h, $GWL_STYLE); Rect = $r }
    [void][WsldWin]::SetWindowLong($h, $GWL_STYLE, ($script:saved.Style -band (-bnot ($CAPTION -bor $FRAME))))
    $mi = New-Object WsldWin+MONITORINFO; $mi.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf($mi)
    [void][WsldWin]::GetMonitorInfo([WsldWin]::MonitorFromWindow($h, 2), [ref]$mi)
    $m = $mi.rcMonitor
    [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $m.L, $m.T, $m.R - $m.L, $m.B - $m.T, 0x0020 -bor 0x0040)
  } elseif ($script:saved) {
    [void][WsldWin]::SetWindowLong($h, $GWL_STYLE, $script:saved.Style)
    $r = $script:saved.Rect
    [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $r.L, $r.T, $r.R - $r.L, $r.B - $r.T, 0x0020 -bor 0x0040)
  }
}

function Test-Reopen {
  $r = ((& wsl.exe -d $cfg.Distro -e /bin/sh -c 'f=$HOME/.config/wsl-desktop/reopen; test -f $f && rm -f $f && echo yes') -join "").Trim()
  return ($r -eq "yes")
}

# WSL stops when idle: a hidden process keeps the instance running while the desktop is open
$keepAlive = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -e /bin/sleep infinity" -WindowStyle Hidden -PassThru

do {
  $reopen = $false

  if ($Transport -eq "wslg") {
    # ---------------- WSLg ----------------
    # WSLg scales the window by the Windows scale: give Xephyr the logical size
    $sc = if ($cfg.Scale -gt 1) { [int]$cfg.Scale } else { 1 }
    $lw = [int]($cfg.Width / $sc); $lh = [int]($cfg.Height / $sc)
    $proc = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -e /bin/bash -lc `"~/.local/bin/wsld-xephyr-session ${lw}x${lh}`"" -WindowStyle Hidden -PassThru
    $h = [IntPtr]::Zero; $isFull = $false
    while (-not $proc.HasExited) {
      Start-Sleep -Milliseconds 300
      if ($h -eq [IntPtr]::Zero) {
        $h = [WsldWin]::FindByTitle($title)
        if ($h -ne [IntPtr]::Zero) {
          Set-Branding $h
          if ($full) { Set-WslgFullscreen $h $true; $isFull = $true }
        }
        continue
      }
      if (Test-Path $toggleFile) {
        Remove-Item $toggleFile -Force -ErrorAction SilentlyContinue
        $isFull = -not $isFull
        Set-WslgFullscreen $h $isFull
      }
    }
    $script:saved = $null
    if (Test-Reopen) { $reopen = $true; Start-Sleep -Seconds 2 }

  } else {
    # ---------------- Remote Desktop (fallback) ----------------
    & wsl.exe -d $cfg.Distro -e /bin/bash -c "for i in `$(seq 40); do ss -ltn | grep -q ':$($cfg.Port) ' && exit 0; sleep 0.5; done; exit 1"
    if ($LASTEXITCODE -ne 0) {
      & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl reset-failed xrdp
      & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl restart xrdp
      Start-Sleep -Seconds 2
    }
    $size  = if ($full) { "/f" } else { "/w:$($cfg.Width) /h:$($cfg.Height)" }
    $mstsc = Start-Process mstsc.exe -ArgumentList "/v:localhost:$($cfg.Port) $size" -PassThru
    $toggled = $false
    while (-not $mstsc.HasExited) {
      Start-Sleep -Milliseconds 300
      # Ctrl+Alt+F: reconnect in the other mode at the right size (session kept)
      if (Test-Path $toggleFile) {
        Remove-Item $toggleFile -Force -ErrorAction SilentlyContinue
        $full = -not $full; $toggled = $true
        Stop-Process -Id $mstsc.Id -Force -ErrorAction SilentlyContinue
        break
      }
      $mstsc.Refresh(); $h = $mstsc.MainWindowHandle
      if ($h -ne [IntPtr]::Zero) {
        $sb = New-Object System.Text.StringBuilder 256
        [void][WsldWin]::GetWindowText($h, $sb, 256)
        if ($sb.ToString() -ne $title) { [void][WsldWin]::SetWindowText($h, $title); Set-Branding $h }
      }
    }
    if ($toggled) { Start-Sleep -Milliseconds 800; $reopen = $true }
    elseif (Test-Reopen) { $reopen = $true; Start-Sleep -Seconds 3 }
  }
} while ($reopen)

if (-not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -Force -ErrorAction SilentlyContinue }
