# LARP (Hyprland in WSL, decisions 0014 and 0015): install everything, from Windows.
#   powershell -ExecutionPolicy Bypass -File box\windows\install-wsl.ps1
# 1. creates the WSL instance LARP-Full-WSL from the official Arch Linux image (your other WSL
#    instances are not touched, nor WSL's own settings);
# 2. bootstrap-root.sh: pacman keyring, packages pinned to one day of the Arch Linux Archive, your
#    Linux user (sudo without a password, like the VM's dev setup);
# 3. setup-wsl.sh: Hyprland 0.57, patched aquamarine, larp-stream, the LARP tools and the rice
#    "Jade & Tide" (about 10 minutes the first time; re-run this script to apply the repository again);
# 4. builds "LARP.exe" and puts a "LARP" shortcut on the Desktop and in the Start menu;
# 5. the `larp` command (box\windows\larp.ps1: list, check, backup, update, restore) on your PATH.
# Options: -Distro <name> (default LARP-Full-WSL), -User <linux user> (default: your Windows name),
#          -ArchiveDate YYYY/MM/DD (packages of that day; default the tested one, in bootstrap-root.sh).
param([string]$Distro = "LARP-Full-WSL", [string]$User = "", [string]$ArchiveDate = "")
$ErrorActionPreference = "Stop"
function Say([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Get-Distros { (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ } }

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$wslRepo = "/mnt/" + $repo.Substring(0, 1).ToLower() + $repo.Substring(2).Replace([char]92, [char]47)
if (-not $User) { $User = ($env:USERNAME.ToLower() -replace '[^a-z0-9_-]', '') }
if ($User -notmatch '^[a-z_][a-z0-9_-]*$') { throw "Invalid Linux user name '$User': pass -User <name>." }

if ((Get-Distros) -notcontains $Distro) {
    Say "Creating the WSL instance $Distro (Arch Linux)"
    & wsl.exe --install archlinux --name $Distro --no-launch
    if ((Get-Distros) -notcontains $Distro) { throw "Could not create $Distro (WSL 2.4 or later is needed for --name: wsl --update)." }
}

Say "System and user ($User)"
$bootArgs = @("-d", $Distro, "-u", "root", "--", "bash", "$wslRepo/distros/arch/bootstrap-root.sh", $User)
if ($ArchiveDate) { $bootArgs += $ArchiveDate }
& wsl.exe @bootArgs
if ($LASTEXITCODE -ne 0) { throw "bootstrap-root.sh failed (see above)." }
& wsl.exe --terminate $Distro *> $null   # the default user and groups apply from the next start

Say "Desktop (setup-wsl.sh)"
& wsl.exe -d $Distro -- bash "$wslRepo/distros/arch/setup-wsl.sh"
if ($LASTEXITCODE -ne 0) { throw "setup-wsl.sh failed (see above)." }

Say "Window"
$open = Get-Process -Name "LARP", "LARP Full WSL" -ErrorAction SilentlyContinue
if ($open) { $open | Stop-Process -Force; $open | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }   # the build needs the file free
& (Join-Path $PSScriptRoot "build-viewer.ps1") -Full -Distro $Distro

Say "Box manager (larp)"
& (Join-Path $PSScriptRoot "larp.ps1") path
& (Join-Path $PSScriptRoot "larp.ps1") list
Write-Host "`nLARP is ready: the LARP icon on the Desktop or in the Start menu. Log: $env:LOCALAPPDATA\LARP\wslview.log"
