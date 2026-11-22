<#
=============================================================================
  WSL Cyber Desktop — windows/install.ps1
  Installe WSL + Ubuntu 24.04, lance la configuration Linux, puis crée
  l'icône "Cyber Desktop" (Bureau + menu Démarrer) avec connexion automatique.

  Usage (PowerShell, depuis le dossier du projet) :
     powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
  Options :
     -Distro "Ubuntu-24.04"   nom de la distribution WSL à utiliser/installer
     -Width 2400 -Height 1440 taille de la fenêtre du bureau (pixels)
=============================================================================
#>
param(
  [string]$Distro = "Ubuntu-24.04",
  [int]$Width  = 2400,
  [int]$Height = 1440
)
$ErrorActionPreference = "Continue"
$Root    = Split-Path -Parent $PSScriptRoot
$AppDir  = Join-Path $env:LOCALAPPDATA "CyberDesktop"
$Port    = 3390
function Say($m)  { Write-Host "`n[+] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[!] $m" -ForegroundColor Yellow }

# --- 1. WSL ------------------------------------------------------------------
Say "Vérification de WSL"
& wsl.exe --status *> $null
if ($LASTEXITCODE -ne 0) {
  Warn "WSL n'est pas installé. Installation (droits administrateur requis)…"
  Start-Process wsl.exe -ArgumentList "--install --no-distribution" -Verb RunAs -Wait
  Warn "Redémarre Windows, puis relance ce script."
  exit 0
}
& wsl.exe --update | Out-Null

# --- 2. Distribution Ubuntu ---------------------------------------------------
$installed = (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
if ($installed -notcontains $Distro) {
  Say "Installation de $Distro"
  Warn "Choisis un nom d'utilisateur et un mot de passe Linux, puis tape 'exit' pour revenir ici."
  & wsl.exe --install -d $Distro
  $installed = (& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ }
  if ($installed -notcontains $Distro) { throw "La distribution $Distro n'a pas été installée." }
}

# --- 3. systemd (nécessaire au serveur Bureau à distance) ----------------------
Say "Activation de systemd"
& wsl.exe -d $Distro -u root -- bash -c "grep -q '^systemd=true' /etc/wsl.conf 2>/dev/null || printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf"
& wsl.exe --terminate $Distro | Out-Null
Start-Sleep -Seconds 2

# --- 4. Configuration Linux ----------------------------------------------------
Say "Configuration du bureau Linux (10 à 20 min, ton mot de passe Linux sera demandé)"
$setup = (& wsl.exe -d $Distro -- wslpath -a ($Root + "\linux\setup.sh")).Trim()
& wsl.exe -d $Distro -- bash $setup
if ($LASTEXITCODE -ne 0) { throw "La configuration Linux a échoué (voir les messages ci-dessus)." }
$LinuxUser = (& wsl.exe -d $Distro -- whoami).Trim()

# --- 5. Variables Windows (mode sombre des applis Linux hors bureau) ------------
Say "Variables d'environnement"
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", "prefer-dark", "User")
$wslenv = [Environment]::GetEnvironmentVariable("WSLENV", "User")
if (-not $wslenv) { $wslenv = "ADW_DEBUG_COLOR_SCHEME" }
elseif ($wslenv -notmatch "ADW_DEBUG_COLOR_SCHEME") { $wslenv = "${wslenv}:ADW_DEBUG_COLOR_SCHEME" }
[Environment]::SetEnvironmentVariable("WSLENV", $wslenv, "User")

# --- 6. Lanceur + icône ----------------------------------------------------------
Say "Création du lanceur et de l'icône"
New-Item $AppDir -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $Root "assets\cyber-desktop.ico") $AppDir -Force
Copy-Item (Join-Path $Root "windows\launch.ps1")       $AppDir -Force
@{ Distro = $Distro; Port = $Port; Width = $Width; Height = $Height } |
  ConvertTo-Json | Set-Content (Join-Path $AppDir "config.json") -Encoding UTF8

$wsh  = New-Object -ComObject WScript.Shell
$dirs = @([Environment]::GetFolderPath("Desktop"), (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"))
foreach ($d in $dirs) {
  $lnk = $wsh.CreateShortcut((Join-Path $d "Cyber Desktop.lnk"))
  $lnk.TargetPath       = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments        = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$AppDir\launch.ps1`""
  $lnk.IconLocation     = "$AppDir\cyber-desktop.ico"
  $lnk.WorkingDirectory = $AppDir
  $lnk.Description      = "Bureau Linux (WSL) — Cyber Desktop"
  $lnk.Save()
}

# --- 7. Connexion automatique (mot de passe Linux dans le coffre Windows) --------
Say "Connexion automatique"
Warn "Entre ton mot de passe Linux ($LinuxUser) : il est stocké dans le Gestionnaire d'identification Windows."
& cmdkey.exe /generic:TERMSRV/localhost /user:$LinuxUser /pass

Say "Terminé ! Ouvre « Cyber Desktop » depuis ton Bureau ou le menu Démarrer."
Write-Host "    1re ouverture : si Windows signale un certificat inconnu, coche « Ne plus me demander » puis Oui."
