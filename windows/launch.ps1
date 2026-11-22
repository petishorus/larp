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
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
  [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int k);
  [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern uint GetDoubleClickTime();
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
    $mode = if ($full) { "full" } else { "" }
    $proc = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -e /bin/bash -lc `"~/.local/bin/wsld-xephyr-session ${lw}x${lh} $mode`"" -WindowStyle Hidden -PassThru
    $h = [IntPtr]::Zero
    $bar = 40 * $sc          # top band (physical px, the rice's top bar): drag it to move the window
    $wasDown = $false; $keysWere = $false; $saved = $null; $lastClick = [datetime]::MinValue
    function Get-Mon($h) {
      $mi = New-Object WsldWin+MONITORINFO; $mi.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf($mi)
      [void][WsldWin]::GetMonitorInfo([WsldWin]::MonitorFromWindow($h, 2), [ref]$mi); return $mi.rcMonitor
    }
    function Switch-Full($h) {
      $r = New-Object WsldWin+RECT; [void][WsldWin]::GetWindowRect($h, [ref]$r); $m = Get-Mon $h
      $isFull = ($r.L -le $m.L -and $r.T -le $m.T -and $r.R -ge $m.R -and $r.B -ge $m.B)
      if (-not $isFull) {
        $script:saved = $r
        foreach ($i in 1..3) {
          [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $m.L, $m.T, $m.R - $m.L, $m.B - $m.T, 0x0004 -bor 0x0040)
          Start-Sleep -Milliseconds 200
        }
      } else {
        $o = $script:saved
        if (-not $o) { $w = [int](($m.R - $m.L) * 0.85); $hh = [int](($m.B - $m.T) * 0.85)
          $o = New-Object WsldWin+RECT; $o.L = $m.L + [int](($m.R - $m.L - $w) / 2); $o.T = $m.T + [int](($m.B - $m.T - $hh) / 2); $o.R = $o.L + $w; $o.B = $o.T + $hh }
        [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $o.L, $o.T, $o.R - $o.L, $o.B - $o.T, 0x0004 -bor 0x0040)
      }
    }
    while (-not $proc.HasExited) {
      if ($h -eq [IntPtr]::Zero) {
        Start-Sleep -Milliseconds 300
        $h = [WsldWin]::FindByTitle($title)
        if ($h -ne [IntPtr]::Zero) { Set-Branding $h; if ($full) { Start-Sleep -Milliseconds 500; Switch-Full $h } }
        continue
      }
      Start-Sleep -Milliseconds 15
      $fg = ([WsldWin]::GetForegroundWindow() -eq $h)
      # Ctrl+Alt+F: window <-> full screen
      $keys = $fg -and (([WsldWin]::GetAsyncKeyState(0x11) -band 0x8000) -ne 0) -and (([WsldWin]::GetAsyncKeyState(0x12) -band 0x8000) -ne 0) -and (([WsldWin]::GetAsyncKeyState(0x46) -band 0x8000) -ne 0)
      if ($keys -and -not $keysWere) { Switch-Full $h }
      $keysWere = $keys
      # Moving: drag the top bar (starts after a few pixels, so clicks still work), or Alt + drag anywhere.
      # Double-click the top bar: full screen.
      $down = ([WsldWin]::GetAsyncKeyState(0x01) -band 0x8000) -ne 0
      if ($down -and -not $wasDown -and $fg) {
        $p = New-Object WsldWin+POINT; [void][WsldWin]::GetCursorPos([ref]$p)
        $r = New-Object WsldWin+RECT;  [void][WsldWin]::GetWindowRect($h, [ref]$r); $m = Get-Mon $h
        $isFull = ($r.L -le $m.L -and $r.T -le $m.T -and $r.R -ge $m.R -and $r.B -ge $m.B)
        $inside = ($p.X -ge $r.L -and $p.X -lt $r.R -and $p.Y -ge $r.T -and $p.Y -lt $r.B)
        $alt = ([WsldWin]::GetAsyncKeyState(0x12) -band 0x8000) -ne 0
        $onBar = $inside -and ($p.Y - $r.T) -lt $bar
        if ($onBar) {
          $now = [datetime]::Now
          if (($now - $lastClick).TotalMilliseconds -lt [WsldWin]::GetDoubleClickTime()) { $lastClick = [datetime]::MinValue; Switch-Full $h; $wasDown = $true; continue }
          $lastClick = $now
        }
        # Resizing: drag a side or bottom corner (like any Windows window)
        $e = 8 * $sc
        $eL = $inside -and ($p.X - $r.L) -lt $e; $eR = $inside -and ($r.R - $p.X) -le $e; $eB = $inside -and ($r.B - $p.Y) -le $e
        if (-not $isFull -and -not $alt -and ($eL -or $eR -or $eB)) {
          $x0 = $p.X; $y0 = $p.Y; $minW = 640 * $sc; $minH = 400 * $sc
          while (([WsldWin]::GetAsyncKeyState(0x01) -band 0x8000) -ne 0) {
            [void][WsldWin]::GetCursorPos([ref]$p)
            $L = $r.L; $R = $r.R; $B = $r.B
            if ($eL) { $L = [math]::Min($r.L + $p.X - $x0, $r.R - $minW) }
            if ($eR) { $R = [math]::Max($r.R + $p.X - $x0, $r.L + $minW) }
            if ($eB) { $B = [math]::Max($r.B + $p.Y - $y0, $r.T + $minH) }
            [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $L, $r.T, $R - $L, $B - $r.T, 0x0004 -bor 0x0010)
            Start-Sleep -Milliseconds 30
          }
          $script:saved = $null; $down = $false; $wasDown = $false; continue
        }
        if ($inside -and -not $isFull -and ($alt -or $onBar)) {
          $x0 = $p.X; $y0 = $p.Y; $moving = $alt
          while (([WsldWin]::GetAsyncKeyState(0x01) -band 0x8000) -ne 0) {
            [void][WsldWin]::GetCursorPos([ref]$p)
            if (-not $moving -and ([math]::Abs($p.X - $x0) + [math]::Abs($p.Y - $y0)) -gt 6 * $sc) { $moving = $true }
            if ($moving) { [void][WsldWin]::SetWindowPos($h, [IntPtr]::Zero, $r.L + $p.X - $x0, $r.T + $p.Y - $y0, 0, 0, 0x0001 -bor 0x0004 -bor 0x0010) }
            Start-Sleep -Milliseconds 8
          }
          $down = $false
        }
      }
      $wasDown = $down
    }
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
