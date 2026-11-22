<#
  WSL Desktop — launcher (used by the WSL Desktop icon)
  - starts the WSL instance and keeps it running while the desktop is open;
  - opens the desktop in a window (or full screen with -Fullscreen / "Fullscreen": true);
  - shows it as "WSL Desktop" with its own icon instead of "localhost:3390 - Remote Desktop Connection";
  - reopens the desktop automatically after a rice is applied from inside it.
  Window <-> full screen: Ctrl + Alt + F inside the desktop. Linux drops a "toggle" file here; the launcher
  reconnects in the other mode at the right size (the session and its windows stay open).
#>
param([switch]$Fullscreen, [switch]$Windowed, [string]$Transport = "")
$cfg = Get-Content (Join-Path $PSScriptRoot "config.json") -Raw | ConvertFrom-Json
$full = ($cfg.Fullscreen -eq $true)
if ($Fullscreen) { $full = $true }
if ($Windowed)   { $full = $false }

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class WsldWin {
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SetWindowText(IntPtr h, string t);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr LoadImage(IntPtr hi, string name, uint type, int cx, int cy, uint flags);
}
"@
$ico       = Join-Path $PSScriptRoot "wsl-desktop.ico"
$iconBig   = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 256, 256, 0x10)
$iconSmall = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 32, 32, 0x10)
$title     = "WSL Desktop"
$toggleFile = Join-Path $PSScriptRoot "toggle"
Remove-Item $toggleFile -Force -ErrorAction SilentlyContinue

# Experimental transport: desktop inside a Xephyr window shown by WSLg (no Remote Desktop)
if (-not $Transport) { $Transport = $cfg.Transport }
if ($Transport -eq "wslg") {
  $xargs = @("/bin/bash", "-lc", "~/.local/bin/wsld-xephyr-session $(if ($full) { '--fullscreen' }) $($cfg.Width)x$($cfg.Height)")
  & wsl.exe -d $cfg.Distro -e @xargs
  exit 0
}

# WSL stops when idle: a hidden process keeps the instance running while the desktop is open
$keepAlive = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -e /bin/sleep infinity" -WindowStyle Hidden -PassThru

do {
  # Wait for the Remote Desktop server (20 s max), restart it if needed
  & wsl.exe -d $cfg.Distro -e /bin/bash -c "for i in `$(seq 40); do ss -ltn | grep -q ':$($cfg.Port) ' && exit 0; sleep 0.5; done; exit 1"
  if ($LASTEXITCODE -ne 0) {
    & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl reset-failed xrdp
    & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl restart xrdp
    Start-Sleep -Seconds 2
  }

  $size  = if ($full) { "/f" } else { "/w:$($cfg.Width) /h:$($cfg.Height)" }
  $mstsc = Start-Process mstsc.exe -ArgumentList "/v:localhost:$($cfg.Port) $size" -PassThru

  # Native look: own title and icon (re-applied while the window lives, mstsc may reset them)
  $toggled = $false
  while (-not $mstsc.HasExited) {
    Start-Sleep -Milliseconds 300
    # Ctrl+Alt+F in the desktop -> reconnect in the other mode (session kept)
    if (Test-Path $toggleFile) {
      Remove-Item $toggleFile -Force -ErrorAction SilentlyContinue
      $full = -not $full; $toggled = $true
      Stop-Process -Id $mstsc.Id -Force -ErrorAction SilentlyContinue
      break
    }
    $mstsc.Refresh()
    $h = $mstsc.MainWindowHandle
    if ($h -ne [IntPtr]::Zero) {
      $sb = New-Object System.Text.StringBuilder 256
      [void][WsldWin]::GetWindowText($h, $sb, 256)
      if ($sb.ToString() -ne $title) {
        [void][WsldWin]::SetWindowText($h, $title)
        if ($iconBig   -ne [IntPtr]::Zero) { [void][WsldWin]::SendMessage($h, 0x80, [IntPtr]1, $iconBig) }
        if ($iconSmall -ne [IntPtr]::Zero) { [void][WsldWin]::SendMessage($h, 0x80, [IntPtr]0, $iconSmall) }
      }
    }
  }

  if ($toggled) { Start-Sleep -Milliseconds 800; $reopen = "yes"; continue }

  # A rice applied from inside the desktop asks to reopen it
  $reopen = ((& wsl.exe -d $cfg.Distro -e /bin/sh -c 'f=$HOME/.config/wsl-desktop/reopen; test -f $f && rm -f $f && echo yes') -join "").Trim()
  if ($reopen -eq "yes") { Start-Sleep -Seconds 3 }
} while ($reopen -eq "yes")

if (-not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -Force -ErrorAction SilentlyContinue }
