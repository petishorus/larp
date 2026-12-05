<#
=============================================================================
  LARP Lite — windows/install.ps1
  Installs OR updates LARP Lite. Safe to re-run: what already exists
  is detected and kept (distro, active rice, window size, saved login);
  only the project files and settings are re-applied.

  Usage (PowerShell, from the project folder):
     powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
  Options :
     -Quick                 fast: skip packages (to test a change)
     -Distro <name>         WSL distro to use (default: dedicated "WSL-Desktop" instance)
     -Rice <name>           apply this rice (default: keep the active rice)
     -Width / -Height       window size (default: kept, or ~85% of the screen)
     -Fullscreen / -Windowed  open full screen or in a window by default (remembered)
     -Transport wslg|rdp    how the desktop is shown: WSLg (default, smooth) or Remote Desktop
     -Firefox               also install Firefox inside the desktop (optional)
     -Sharp / -NoSharp      WSLg on a scaled screen (150 %, 200 %...): sharp text (asked once)
=============================================================================
#>
param(
  [string]$Distro = "",
  [string]$Rice   = "",
  [int]$Width  = 0,
  [int]$Height = 0,
  [switch]$Quick,
  [switch]$Fullscreen,
  [switch]$Windowed,
  [ValidateSet("", "wslg", "rdp")][string]$Transport = "",
  [switch]$Firefox,
  [switch]$Sharp,
  [switch]$NoSharp
)
$ErrorActionPreference = "Continue"
$Root    = Split-Path -Parent $PSScriptRoot
$AppDir  = Join-Path $env:LOCALAPPDATA "WSLDesktop"
$CfgFile = Join-Path $AppDir "config.json"
$Port    = 3390
$Version = (Get-Content (Join-Path $Root "VERSION") -ErrorAction SilentlyContinue | Select-Object -First 1)
function Say($m)  { Write-Host "`n[+] $m" -ForegroundColor Green }
function Info($m) { Write-Host "    $m" -ForegroundColor DarkGray }
function Warn($m) { Write-Host "[!] $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "[x] $m" -ForegroundColor Red; exit 1 }
function Get-Distros { (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ } }
# -e: run directly (no intermediate shell, which would break quotes and backslashes)
function WslRun([string]$D, [string[]]$Cmd, [string]$User = "") {
  if ($User) { & wsl.exe -d $D -u $User -e @Cmd } else { & wsl.exe -d $D -e @Cmd }
}
function To-WslPath([string]$p) {
  if ($p -match '^([A-Za-z]):\\(.*)$') { return "/mnt/" + $matches[1].ToLower() + "/" + ($matches[2] -replace '\\', '/') }
  return (WslRun $Distro @("/usr/bin/wslpath", "-a", ($p -replace '\\', '/'))).Trim()
}

Write-Host "LARP Lite $Version" -ForegroundColor Cyan
$prev = $null
if (Test-Path $CfgFile) { $prev = Get-Content $CfgFile -Raw | ConvertFrom-Json; Info "Existing installation found: updating." }

# --- 1. WSL ------------------------------------------------------------------
Say "WSL"
& wsl.exe --status *> $null
if ($LASTEXITCODE -ne 0) {
  Warn "WSL is not installed: installing it (administrator rights requested)."
  Start-Process wsl.exe -ArgumentList "--install --no-distribution" -Verb RunAs -Wait
  Warn "Restart Windows, then run this script again."
  exit 0
}
if (-not $Quick) { & wsl.exe --update *> $null }
Info "WSL found."

# --- 2. Distro: parameter > previous install > dedicated "WSL-Desktop" instance
#        An existing (personal) distro is NEVER reused without an explicit -Distro.
$all = Get-Distros
if (-not $Distro -and $prev) { $Distro = $prev.Distro }
if (-not $Distro) { $Distro = "WSL-Desktop" }
if ($all -notcontains $Distro) {
  if ($Quick) { Fail "Distro $Distro does not exist: run the full install first (without -Quick)." }
  Say "Creating the dedicated instance $Distro (Ubuntu 24.04)"
  Info "Your other WSL distros are not modified."
  & wsl.exe --install Ubuntu-24.04 --name $Distro --no-launch
  if ((Get-Distros) -notcontains $Distro) {
    # Older WSL without --name: install under the standard name
    if ($Distro -eq "WSL-Desktop" -and $all -notcontains "Ubuntu-24.04") {
      Warn "Your WSL version cannot name the instance: installing as Ubuntu-24.04."
      $Distro = "Ubuntu-24.04"
      & wsl.exe --install -d $Distro --no-launch
    }
    if ((Get-Distros) -notcontains $Distro) { Fail "Could not create $Distro. Update WSL (wsl --update) or pick a distro with -Distro." }
  }
} else { Info "Using distro: $Distro" }

# Linux user: some installs end without a user (root by default)
$LinuxUser = ((WslRun $Distro @("/usr/bin/whoami")) -join "").Trim()
if ($LinuxUser -eq "root" -or -not $LinuxUser) {
  Say "Creating your Linux user"
  do { $name = (Read-Host "Linux username (lowercase, no spaces)").Trim().ToLower() } until ($name -match '^[a-z_][a-z0-9_-]*$')
  WslRun $Distro @("/usr/bin/id", "-u", $name) "root" *> $null
  if ($LASTEXITCODE -ne 0) {
    WslRun $Distro @("/usr/sbin/useradd", "-m", "-s", "/bin/bash", "-G", "sudo", $name) "root"
    if ($LASTEXITCODE -ne 0) { Fail "Could not create user $name." }
  }
  Warn "Choose the Linux password for $name (used for sudo and to sign in)."
  $ok = $false
  for ($i = 0; $i -lt 3 -and -not $ok; $i++) { WslRun $Distro @("/usr/bin/passwd", $name) "root"; $ok = ($LASTEXITCODE -eq 0) }
  if (-not $ok) { Fail "Password not set. Run the script again." }
  WslRun $Distro @("/bin/sh", "-c", "grep -q '^\[user\]' /etc/wsl.conf 2>/dev/null || printf '\n[user]\ndefault=$name\n' >> /etc/wsl.conf") "root"
  & wsl.exe --terminate $Distro *> $null
  Start-Sleep -Seconds 2
  $LinuxUser = ((WslRun $Distro @("/usr/bin/whoami")) -join "").Trim()
  if ($LinuxUser -eq "root") { Fail "Default user is still root: check /etc/wsl.conf ([user] default=$name)." }
}
Info "Linux user: $LinuxUser"

# --- 3. systemd ------------------------------------------------------------------
$hasSystemd = ((WslRun $Distro @("/bin/sh", "-c", "grep -q '^systemd=true' /etc/wsl.conf 2>/dev/null && echo yes") "root") -join "").Trim()
if ($hasSystemd -ne "yes") {
  Say "Enabling systemd"
  WslRun $Distro @("/bin/sh", "-c", "printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf") "root"
  & wsl.exe --terminate $Distro *> $null
  Start-Sleep -Seconds 2
}

# --- 3b. One Remote Desktop server at a time: all WSL distros share
#          the network (port 3390) and WSLg's X display. Nothing is changed without consent.
$running = (& wsl.exe -l --running -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne $Distro }
foreach ($other in $running) {
  $enabled = ((WslRun $other @("/bin/sh", "-c", "systemctl is-enabled xrdp 2>/dev/null") "root") -join "").Trim()
  if ($enabled -eq "enabled") {
    Warn "Distro '$other' also runs a Remote Desktop server (xrdp): it will block LARP Lite."
    $ans = Read-Host "Disable xrdp in '$other' and stop that distro now? Nothing else is changed (y/N)"
    if ($ans -match '^(o|oui|y|yes)$') {
      WslRun $other @("/usr/bin/systemctl", "disable", "--now", "xrdp") "root" *> $null
      & wsl.exe --terminate $other *> $null
      Info "xrdp disabled in '$other'."
    } else {
      Warn "Kept. If the desktop does not open: wsl -d $other -u root -e /usr/bin/systemctl disable --now xrdp"
    }
  }
}

# --- 4. Display ------------------------------------------------------------------
$dpi = (Get-ItemProperty "HKCU:\Control Panel\Desktop\WindowMetrics" -Name AppliedDPI -ErrorAction SilentlyContinue).AppliedDPI
if (-not $dpi) { $dpi = 96 }
if ($dpi -ge 168) { $scale = 2; $xdpi = 96 } else { $scale = 1; $xdpi = $dpi }
if (($Width -le 0 -or $Height -le 0) -and $prev -and $prev.Width -gt 0) { $Width = $prev.Width; $Height = $prev.Height }
if ($Width -le 0 -or $Height -le 0) {
  Add-Type -AssemblyName System.Windows.Forms
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $f = $dpi / 96
  $Width  = [int]([math]::Round($b.Width  * $f * 0.85 / 2) * 2)
  $Height = [int]([math]::Round($b.Height * $f * 0.82 / 2) * 2)
}
Info "Linux scale x$scale (Windows $([int]($dpi/96*100)) %), window ${Width}x${Height}"

# --- 5. Linux side (project copy, packages, session, rice) ------------------------------
if ($Quick) { Say "Quick update on the Linux side (files + settings)" }
else        { Say "Installing / updating the Linux side (your Linux password will be asked)" }
$installSh = To-WslPath (Join-Path $Root "linux\install.sh")
$shArgs = @("--scale", "$scale", "--dpi", "$xdpi")
if ($Rice)  { $shArgs += @("--rice", $Rice) }
if ($Quick) { $shArgs += "--quick" }
if ($Firefox) { $shArgs += "--firefox" }
WslRun $Distro (@("/bin/bash", $installSh) + $shArgs)
if ($LASTEXITCODE -ne 0) { Fail "The Linux part failed (see the messages above)." }

# --- 6. Dark mode for Linux apps opened outside the desktop -------------------------------------
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", "prefer-dark", "User")
$wslenv = [Environment]::GetEnvironmentVariable("WSLENV", "User")
if (-not $wslenv) { $wslenv = "ADW_DEBUG_COLOR_SCHEME" }
elseif ($wslenv -notmatch "ADW_DEBUG_COLOR_SCHEME") { $wslenv = "${wslenv}:ADW_DEBUG_COLOR_SCHEME" }
[Environment]::SetEnvironmentVariable("WSLENV", $wslenv, "User")

# --- 7. Launcher + icons (old versions cleaned up) ------------------------------------------
Say "Launcher and icons"
$desk  = [Environment]::GetFolderPath("Desktop")
$start = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
foreach ($dir in @($desk, (Join-Path $env:USERPROFILE "Desktop"), $start)) {
  foreach ($old in @("Ubuntu Desktop.lnk", "Cyber Desktop.lnk", "Ubuntu-Desktop.rdp", "Ubuntu-Omarchy.rdp")) {
    Remove-Item -LiteralPath (Join-Path $dir $old) -ErrorAction SilentlyContinue
  }
}
Remove-Item (Join-Path $env:LOCALAPPDATA "UbuntuDesktop"), (Join-Path $env:LOCALAPPDATA "CyberDesktop") -Recurse -Force -ErrorAction SilentlyContinue

New-Item $AppDir -ItemType Directory -Force | Out-Null
Remove-Item (Join-Path $AppDir "frame.cs"), (Join-Path $AppDir "toggle") -ErrorAction SilentlyContinue   # leftovers
Copy-Item (Join-Path $Root "assets\wsl-desktop.ico") $AppDir -Force
# Shortcut icon under a name that changes with its content: Windows caches shortcut icons by
# path, so a new icon under the same name would keep showing the old one.
$icoHash = (Get-FileHash (Join-Path $AppDir "wsl-desktop.ico") -Algorithm SHA256).Hash.Substring(0, 8).ToLower()
$LnkIcon = Join-Path $AppDir "larp-$icoHash.ico"
Get-ChildItem $AppDir -Filter "larp-*.ico" -ErrorAction SilentlyContinue | Where-Object { $_.FullName -ne $LnkIcon } | Remove-Item -Force -ErrorAction SilentlyContinue
Copy-Item (Join-Path $AppDir "wsl-desktop.ico") $LnkIcon -Force
Copy-Item (Join-Path $Root "windows\launch.ps1")     $AppDir -Force
# --- 6b. Transport: WSLg (default) or Remote Desktop ------------------------------------------
if (-not $Transport) { $Transport = if ($prev -and $prev.Transport) { $prev.Transport } else { "wslg" } }

# --- 6c. Sharp text with WSLg on a scaled screen ---------------------------------------------
# WSLg enlarges Linux windows itself on a 150 %/200 % screen, which blurs the desktop.
# Turning that off (in %USERPROFILE%\.wslgconfig) makes it sharp, but it applies to ALL
# Linux GUI apps of all distros (those opened outside the desktop look small). Asked once.
$wslgCfg = Join-Path $env:USERPROFILE ".wslgconfig"
$sharpOn = (Test-Path $wslgCfg) -and ((Get-Content $wslgCfg -Raw) -match '(?mi)^\s*WESTON_RDP_HI_DPI_SCALING\s*=\s*false')
$wantSharp = $null
if ($Sharp) { $wantSharp = $true } elseif ($NoSharp) { $wantSharp = $false }
elseif ($Transport -eq "wslg" -and $scale -gt 1 -and -not $sharpOn -and -not ($prev -and $prev.PSObject.Properties["SharpAsked"])) {
  Write-Host ""
  Write-Host "    Your screen is scaled ($([int]($dpi/96*100)) %): with WSLg the desktop is slightly blurry." -ForegroundColor Cyan
  Write-Host "    It can be made sharp. Side effect: Linux apps opened OUTSIDE the desktop (any distro)" -ForegroundColor Cyan
  Write-Host "    will look small. Undo any time: .\windows\install.ps1 -NoSharp" -ForegroundColor Cyan
  $wantSharp = ((Read-Host "    Make the desktop sharp? (Y/n)").Trim().ToLower() -ne "n")
}
if ($wantSharp -ne $null -and $wantSharp -ne $sharpOn) {
  $c = if (Test-Path $wslgCfg) { Get-Content $wslgCfg -Raw } else { "" }
  # remove our block and any loose copy of the same settings
  $c = [regex]::Replace($c, '(?s)# (WSL Desktop|LARP) \(begin\).*?# (WSL Desktop|LARP) \(end\)\r?\n?', '')
  $c = [regex]::Replace($c, '(?mi)^\s*WESTON_RDP_(HI_DPI_SCALING|FRACTIONAL_HI_DPI_SCALING|DEBUG_DESKTOP_SCALING_FACTOR)\s*=.*\r?\n?', '')
  if ($wantSharp) {
    $block = "# LARP (begin)`r`nWESTON_RDP_HI_DPI_SCALING=false`r`nWESTON_RDP_FRACTIONAL_HI_DPI_SCALING=false`r`nWESTON_RDP_DEBUG_DESKTOP_SCALING_FACTOR=100`r`n# LARP (end)`r`n"
    if ($c -match '(?m)^\[system-distro-env\]') { $c = $c -replace '(?m)^\[system-distro-env\]\r?\n', "[system-distro-env]`r`n$block" }
    else { $c = $c.TrimEnd() + "`r`n[system-distro-env]`r`n$block" }
  }
  $c = $c.Trim()
  if (-not $c -or $c -eq "[system-distro-env]") { Remove-Item $wslgCfg -ErrorAction SilentlyContinue }
  else { Set-Content $wslgCfg ($c + "`r`n") -Encoding ASCII }
  Warn "WSLg setting changed. It applies after a full WSL restart, which stops ALL running distros."
  if ((Read-Host "    Restart WSL now? (y/N)").Trim().ToLower() -eq "y") { & wsl.exe --shutdown; Info "WSL restarted." }
  else { Info "Later: run 'wsl --shutdown' (or reboot)." }
}

$full = ($prev -and $prev.Fullscreen -eq $true)
if ($Fullscreen) { $full = $true }
if ($Windowed)   { $full = $false }
[ordered]@{ Distro = $Distro; Port = $Port; Width = $Width; Height = $Height; Fullscreen = $full; Transport = $Transport; Scale = $scale; SharpAsked = $true; Version = $Version; Source = $Root } |
  ConvertTo-Json | Set-Content $CfgFile -Encoding UTF8

# Linux needs the launcher folder for Ctrl+Alt+F with Remote Desktop (reconnects in the other mode)
$appWsl = To-WslPath $AppDir
WslRun $Distro @("/bin/sh", "-c", "mkdir -p `$HOME/.config/wsl-desktop && printf '%s\n' '$appWsl' > `$HOME/.config/wsl-desktop/winapp")

$wsh = New-Object -ComObject WScript.Shell
function New-Shortcut([string]$path, [string]$extra, [string]$desc) {
  $lnk = $wsh.CreateShortcut($path)
  $lnk.TargetPath       = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments        = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$AppDir\launch.ps1`" $extra"
  $lnk.IconLocation     = "$LnkIcon,0"
  $lnk.WorkingDirectory = $AppDir
  $lnk.Description      = $desc
  $lnk.Save()
}
foreach ($d in @($desk, $start)) { New-Shortcut (Join-Path $d "LARP Lite.lnk") "" "LARP Lite — Linux rice playground (WSL)" }
New-Shortcut (Join-Path $start "LARP Lite (Full screen).lnk") "-Fullscreen" "Linux desktop (WSL), full screen"
New-Shortcut (Join-Path $start "LARP Lite (Window).lnk")      "-Windowed"   "Linux desktop (WSL), in a window"
New-Shortcut (Join-Path $start "LARP Lite (Remote Desktop).lnk") "-Transport rdp" "Linux desktop (WSL) through Remote Desktop (fallback)"
# Shortcuts of the former name (WSL Desktop, before 1.5)
foreach ($n in @("WSL Desktop.lnk", "WSL Desktop (Full screen).lnk", "WSL Desktop (Window).lnk", "WSL Desktop (Remote Desktop).lnk", "WSL Desktop (WSLg, experimental).lnk")) {
  foreach ($d in @($desk, $start)) { Remove-Item (Join-Path $d $n) -ErrorAction SilentlyContinue }
}
& "$env:windir\System32\ie4uinit.exe" -show 2>$null   # refresh Windows' icon cache

# --- 8. Saved login for the Remote Desktop fallback (only if missing) -----------------------------------------------
$cred = (& cmdkey.exe /list:TERMSRV/localhost) -join "`n"
if ($cred -match [regex]::Escape($LinuxUser)) {
  Info "Sign-in credentials already saved."
} else {
  Say "Saved login (for the Remote Desktop fallback)"
  Warn "Enter your Linux password ($LinuxUser): it is kept in the Windows Credential Manager."
  & cmdkey.exe /delete:TERMSRV/localhost *> $null
  & cmdkey.exe /generic:TERMSRV/localhost /user:$LinuxUser /pass
}

Say "Done! LARP Lite $Version is ready: open 'LARP Lite' (desktop or Start menu)."
Write-Host "    Look: rice list / rice apply <name> / rice reset (in a Linux terminal)"
Write-Host "    Update: .\windows\update.ps1"
