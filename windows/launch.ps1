<#
  WSL Desktop — launcher (used by the WSL Desktop icon)
  - starts the WSL instance and keeps it running while the desktop is open;
  - opens the desktop in a window (or full screen with -Fullscreen / "Fullscreen": true);
  - shows it as "WSL Desktop" with its own icon instead of "localhost:3390 - Remote Desktop Connection";
  - reopens the desktop automatically after a rice is applied from inside it.
  Window <-> full screen: Ctrl + Alt + F (or Ctrl + Alt + Break, the Remote Desktop default).
#>
param([switch]$Fullscreen, [switch]$Windowed)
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
  [DllImport("user32.dll")] public static extern short GetAsyncKeyState(int vk);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
}
"@
$ico       = Join-Path $PSScriptRoot "wsl-desktop.ico"
$iconBig   = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 256, 256, 0x10)
$iconSmall = [WsldWin]::LoadImage([IntPtr]::Zero, $ico, 1, 32, 32, 0x10)
$title     = "WSL Desktop"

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
  # + Ctrl+Alt+F shortcut: sends Remote Desktop's own toggle (Ctrl+Alt+Break), handy on laptops without a Break key
  $tick = 0; $fWasDown = $false
  while (-not $mstsc.HasExited) {
    $ctrl = ([WsldWin]::GetAsyncKeyState(0x11) -band 0x8000) -ne 0
    $alt  = ([WsldWin]::GetAsyncKeyState(0x12) -band 0x8000) -ne 0
    $fDown = ([WsldWin]::GetAsyncKeyState(0x46) -band 0x8000) -ne 0
    if ($ctrl -and $alt -and $fDown -and -not $fWasDown -and [WsldWin]::GetForegroundWindow() -eq $mstsc.MainWindowHandle) {
      [WsldWin]::keybd_event(0x03, 0x46, 0, [UIntPtr]::Zero)   # VK_CANCEL (Break) down
      [WsldWin]::keybd_event(0x03, 0x46, 2, [UIntPtr]::Zero)   # up
    }
    $fWasDown = $fDown
    Start-Sleep -Milliseconds 80
    if (($tick++ % 6) -ne 0) { continue }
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

  # A rice applied from inside the desktop asks to reopen it
  $reopen = ((& wsl.exe -d $cfg.Distro -e /bin/sh -c 'f=$HOME/.config/wsl-desktop/reopen; test -f $f && rm -f $f && echo yes') -join "").Trim()
  if ($reopen -eq "yes") { Start-Sleep -Seconds 3 }
} while ($reopen -eq "yes")

if (-not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -Force -ErrorAction SilentlyContinue }
