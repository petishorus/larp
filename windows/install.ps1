<#
=============================================================================
  WSL Desktop — windows/install.ps1
  Installe WSL + Ubuntu 24.04 si besoin, le bureau Linux, puis crée l'icône
  « WSL Desktop » (Bureau + menu Démarrer) avec connexion automatique.

  Usage (PowerShell, depuis le dossier du projet) :
     powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
  Options :
     -Distro Ubuntu-24.04   distribution WSL à utiliser (installée si absente)
     -Rice   base           apparence de départ : base, hacker, …
     -Width / -Height       taille de la fenêtre (auto : ~85 % de l'écran)
=============================================================================
#>
param(
  [string]$Distro = "Ubuntu-24.04",
  [string]$Rice   = "base",
  [int]$Width  = 0,
  [int]$Height = 0
)
$ErrorActionPreference = "Continue"
$Root   = Split-Path -Parent $PSScriptRoot
$AppDir = Join-Path $env:LOCALAPPDATA "WSLDesktop"
$Port   = 3390
function Say($m)  { Write-Host "`n[+] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[!] $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "[x] $m" -ForegroundColor Red; exit 1 }
function Get-Distros { (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ } }

# --- 1. WSL ------------------------------------------------------------------
Say "Vérification de WSL"
& wsl.exe --status *> $null
if ($LASTEXITCODE -ne 0) {
  Warn "WSL n'est pas installé : installation (droits administrateur demandés)."
  Start-Process wsl.exe -ArgumentList "--install --no-distribution" -Verb RunAs -Wait
  Warn "Redémarre Windows, puis relance ce script."
  exit 0
}
& wsl.exe --update *> $null

# --- 2. Ubuntu -----------------------------------------------------------------
if ((Get-Distros) -notcontains $Distro) {
  Say "Installation de $Distro"
  Warn "Choisis un nom d'utilisateur et un mot de passe Linux. Si un terminal Ubuntu reste ouvert ensuite, tape 'exit'."
  & wsl.exe --install -d $Distro
  if ((Get-Distros) -notcontains $Distro) { Fail "$Distro n'a pas été installée." }
}

# --- 3. systemd (nécessaire au serveur Bureau à distance) ----------------------
Say "Activation de systemd"
& wsl.exe -d $Distro -u root -- bash -c "grep -q '^systemd=true' /etc/wsl.conf 2>/dev/null || printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf"
& wsl.exe --terminate $Distro *> $null
Start-Sleep -Seconds 2

# --- 4. Affichage : échelle et taille de fenêtre ---------------------------------
$dpi = (Get-ItemProperty "HKCU:\Control Panel\Desktop\WindowMetrics" -Name AppliedDPI -ErrorAction SilentlyContinue).AppliedDPI
if (-not $dpi) { $dpi = 96 }
if ($dpi -ge 168) { $scale = 2; $xdpi = 96 } else { $scale = 1; $xdpi = $dpi }
if ($Width -le 0 -or $Height -le 0) {
  Add-Type -AssemblyName System.Windows.Forms
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $f = $dpi / 96
  $Width  = [int]([math]::Round($b.Width  * $f * 0.85 / 2) * 2)
  $Height = [int]([math]::Round($b.Height * $f * 0.82 / 2) * 2)
}
Write-Host "    échelle Linux x$scale (Windows $([int]($dpi/96*100)) %), fenêtre ${Width}x${Height}"

# --- 5. Installation Linux -----------------------------------------------------------
Say "Installation du bureau Linux (10 à 20 min, ton mot de passe Linux sera demandé)"
$installSh = (& wsl.exe -d $Distro -- wslpath -a ($Root + "\linux\install.sh")).Trim()
& wsl.exe -d $Distro -- bash $installSh --scale $scale --dpi $xdpi --rice $Rice
if ($LASTEXITCODE -ne 0) { Fail "L'installation Linux a échoué (voir les messages ci-dessus)." }
$LinuxUser = (& wsl.exe -d $Distro -- whoami).Trim()

# --- 6. Mode sombre des applis Linux ouvertes hors bureau ----------------------------
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", "prefer-dark", "User")
$wslenv = [Environment]::GetEnvironmentVariable("WSLENV", "User")
if (-not $wslenv) { $wslenv = "ADW_DEBUG_COLOR_SCHEME" }
elseif ($wslenv -notmatch "ADW_DEBUG_COLOR_SCHEME") { $wslenv = "${wslenv}:ADW_DEBUG_COLOR_SCHEME" }
[Environment]::SetEnvironmentVariable("WSLENV", $wslenv, "User")

# --- 7. Lanceur + icône ----------------------------------------------------------------
Say "Création de l'icône WSL Desktop"
New-Item $AppDir -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $Root "assets\wsl-desktop.ico") $AppDir -Force
Copy-Item (Join-Path $Root "windows\launch.ps1")     $AppDir -Force
@{ Distro = $Distro; Port = $Port; Width = $Width; Height = $Height } | ConvertTo-Json |
  Set-Content (Join-Path $AppDir "config.json") -Encoding UTF8

$wsh = New-Object -ComObject WScript.Shell
foreach ($d in @([Environment]::GetFolderPath("Desktop"), (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"))) {
  $lnk = $wsh.CreateShortcut((Join-Path $d "WSL Desktop.lnk"))
  $lnk.TargetPath       = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments        = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$AppDir\launch.ps1`""
  $lnk.IconLocation     = "$AppDir\wsl-desktop.ico"
  $lnk.WorkingDirectory = $AppDir
  $lnk.Description      = "Bureau Linux (WSL)"
  $lnk.Save()
}

# --- 8. Connexion automatique -------------------------------------------------------------
Say "Connexion automatique"
Warn "Entre ton mot de passe Linux ($LinuxUser) : il est gardé dans le Gestionnaire d'identification Windows."
& cmdkey.exe /generic:TERMSRV/localhost /user:$LinuxUser /pass

Say "Terminé ! Ouvre « WSL Desktop » depuis ton Bureau ou le menu Démarrer."
Write-Host "    1re ouverture : si Windows signale un certificat inconnu, coche « Ne plus me demander » puis Oui."
Write-Host "    Changer d'apparence (dans le terminal Linux) : rice list / rice apply <nom> / rice reset"
