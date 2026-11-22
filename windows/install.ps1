<#
=============================================================================
  WSL Desktop — windows/install.ps1
  Installe OU met à jour WSL Desktop. Relançable à volonté : ce qui existe
  déjà est détecté et conservé (distribution, rice actif, taille de fenêtre,
  identifiants), seuls les fichiers du projet et les réglages sont réappliqués.

  Usage (PowerShell, depuis le dossier du projet) :
     powershell -ExecutionPolicy Bypass -File .\windows\install.ps1
  Options :
     -Quick                 rapide : ne touche pas aux paquets (pour tester une modif)
     -Distro <nom>          distribution WSL à utiliser (sinon : instance dédiée « WSL-Desktop »)
     -Rice <nom>            appliquer ce rice (sinon : le rice actif est conservé)
     -Width / -Height       taille de la fenêtre (sinon : conservée, ou ~85 % de l'écran)
     -Fullscreen / -Windowed  ouvrir le bureau en plein écran ou en fenêtre (conservé ensuite)
=============================================================================
#>
param(
  [string]$Distro = "",
  [string]$Rice   = "",
  [int]$Width  = 0,
  [int]$Height = 0,
  [switch]$Quick,
  [switch]$Fullscreen,
  [switch]$Windowed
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
# -e : exécute directement (sans shell intermédiaire, qui casserait guillemets et antislashs)
function WslRun([string]$D, [string[]]$Cmd, [string]$User = "") {
  if ($User) { & wsl.exe -d $D -u $User -e @Cmd } else { & wsl.exe -d $D -e @Cmd }
}
function To-WslPath([string]$p) {
  if ($p -match '^([A-Za-z]):\\(.*)$') { return "/mnt/" + $matches[1].ToLower() + "/" + ($matches[2] -replace '\\', '/') }
  return (WslRun $Distro @("/usr/bin/wslpath", "-a", ($p -replace '\\', '/'))).Trim()
}

Write-Host "WSL Desktop $Version" -ForegroundColor Cyan
$prev = $null
if (Test-Path $CfgFile) { $prev = Get-Content $CfgFile -Raw | ConvertFrom-Json; Info "Installation existante détectée : mise à jour." }

# --- 1. WSL ------------------------------------------------------------------
Say "WSL"
& wsl.exe --status *> $null
if ($LASTEXITCODE -ne 0) {
  Warn "WSL n'est pas installé : installation (droits administrateur demandés)."
  Start-Process wsl.exe -ArgumentList "--install --no-distribution" -Verb RunAs -Wait
  Warn "Redémarre Windows, puis relance ce script."
  exit 0
}
if (-not $Quick) { & wsl.exe --update *> $null }
Info "WSL présent."

# --- 2. Distribution : paramètre > installation précédente > instance dédiée « WSL-Desktop »
#        Une distribution existante (perso) n'est JAMAIS réutilisée sans -Distro explicite.
$all = Get-Distros
if (-not $Distro -and $prev) { $Distro = $prev.Distro }
if (-not $Distro) { $Distro = "WSL-Desktop" }
if ($all -notcontains $Distro) {
  if ($Quick) { Fail "La distribution $Distro n'existe pas : lance d'abord l'installation complète (sans -Quick)." }
  Say "Création de l'instance dédiée $Distro (Ubuntu 24.04)"
  Info "Tes autres distributions WSL ne sont pas modifiées."
  & wsl.exe --install Ubuntu-24.04 --name $Distro --no-launch
  if ((Get-Distros) -notcontains $Distro) {
    # Anciennes versions de WSL sans --name : installation sous le nom standard
    if ($Distro -eq "WSL-Desktop" -and $all -notcontains "Ubuntu-24.04") {
      Warn "Ta version de WSL ne permet pas de nommer l'instance : installation sous le nom Ubuntu-24.04."
      $Distro = "Ubuntu-24.04"
      & wsl.exe --install -d $Distro --no-launch
    }
    if ((Get-Distros) -notcontains $Distro) { Fail "Impossible de créer l'instance $Distro. Mets WSL à jour (wsl --update) ou choisis une distribution avec -Distro." }
  }
} else { Info "Distribution utilisée : $Distro" }

# Utilisateur Linux : certaines installations finissent sans utilisateur (root par défaut)
$LinuxUser = ((WslRun $Distro @("/usr/bin/whoami")) -join "").Trim()
if ($LinuxUser -eq "root" -or -not $LinuxUser) {
  Say "Création de ton utilisateur Linux"
  do { $name = (Read-Host "Nom d'utilisateur Linux (minuscules, sans espace)").Trim().ToLower() } until ($name -match '^[a-z_][a-z0-9_-]*$')
  WslRun $Distro @("/usr/bin/id", "-u", $name) "root" *> $null
  if ($LASTEXITCODE -ne 0) {
    WslRun $Distro @("/usr/sbin/useradd", "-m", "-s", "/bin/bash", "-G", "sudo", $name) "root"
    if ($LASTEXITCODE -ne 0) { Fail "Impossible de créer l'utilisateur $name." }
  }
  Warn "Choisis le mot de passe Linux de $name (il sera demandé pour sudo et la connexion)."
  $ok = $false
  for ($i = 0; $i -lt 3 -and -not $ok; $i++) { WslRun $Distro @("/usr/bin/passwd", $name) "root"; $ok = ($LASTEXITCODE -eq 0) }
  if (-not $ok) { Fail "Mot de passe non défini. Relance le script." }
  WslRun $Distro @("/bin/sh", "-c", "grep -q '^\[user\]' /etc/wsl.conf 2>/dev/null || printf '\n[user]\ndefault=$name\n' >> /etc/wsl.conf") "root"
  & wsl.exe --terminate $Distro *> $null
  Start-Sleep -Seconds 2
  $LinuxUser = ((WslRun $Distro @("/usr/bin/whoami")) -join "").Trim()
  if ($LinuxUser -eq "root") { Fail "L'utilisateur par défaut est encore root : vérifie /etc/wsl.conf ([user] default=$name)." }
}
Info "Utilisateur Linux : $LinuxUser"

# --- 3. systemd ------------------------------------------------------------------
$hasSystemd = ((WslRun $Distro @("/bin/sh", "-c", "grep -q '^systemd=true' /etc/wsl.conf 2>/dev/null && echo yes") "root") -join "").Trim()
if ($hasSystemd -ne "yes") {
  Say "Activation de systemd"
  WslRun $Distro @("/bin/sh", "-c", "printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf") "root"
  & wsl.exe --terminate $Distro *> $null
  Start-Sleep -Seconds 2
}

# --- 3b. Un seul serveur Bureau à distance à la fois : toutes les distributions WSL partagent
#          le réseau (port 3390) et l'écran X de WSLg. On ne touche à rien sans accord.
$running = (& wsl.exe -l --running -q) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -ne $Distro }
foreach ($other in $running) {
  $enabled = ((WslRun $other @("/bin/sh", "-c", "systemctl is-enabled xrdp 2>/dev/null") "root") -join "").Trim()
  if ($enabled -eq "enabled") {
    Warn "La distribution « $other » fait aussi tourner un Bureau à distance (xrdp) : il bloquera WSL Desktop."
    $ans = Read-Host "Désactiver xrdp dans « $other » et arrêter cette distribution maintenant ? Rien d'autre n'est modifié (o/N)"
    if ($ans -match '^(o|oui|y|yes)$') {
      WslRun $other @("/usr/bin/systemctl", "disable", "--now", "xrdp") "root" *> $null
      & wsl.exe --terminate $other *> $null
      Info "xrdp désactivé dans « $other »."
    } else {
      Warn "Conservé. Si le bureau ne s'ouvre pas : wsl -d $other -u root -e /usr/bin/systemctl disable --now xrdp"
    }
  }
}

# --- 4. Affichage ------------------------------------------------------------------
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
Info "Échelle Linux x$scale (Windows $([int]($dpi/96*100)) %), fenêtre ${Width}x${Height}"

# --- 5. Partie Linux (copie du projet, paquets, session, rice) ------------------------------
if ($Quick) { Say "Mise à jour rapide côté Linux (fichiers + réglages)" }
else        { Say "Installation / mise à jour côté Linux (ton mot de passe Linux sera demandé)" }
$installSh = To-WslPath (Join-Path $Root "linux\install.sh")
$shArgs = @("--scale", "$scale", "--dpi", "$xdpi")
if ($Rice)  { $shArgs += @("--rice", $Rice) }
if ($Quick) { $shArgs += "--quick" }
WslRun $Distro (@("/bin/bash", $installSh) + $shArgs)
if ($LASTEXITCODE -ne 0) { Fail "La partie Linux a échoué (voir les messages ci-dessus)." }

# --- 6. Mode sombre des applis Linux ouvertes hors bureau -------------------------------------
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", "prefer-dark", "User")
$wslenv = [Environment]::GetEnvironmentVariable("WSLENV", "User")
if (-not $wslenv) { $wslenv = "ADW_DEBUG_COLOR_SCHEME" }
elseif ($wslenv -notmatch "ADW_DEBUG_COLOR_SCHEME") { $wslenv = "${wslenv}:ADW_DEBUG_COLOR_SCHEME" }
[Environment]::SetEnvironmentVariable("WSLENV", $wslenv, "User")

# --- 7. Lanceur + icônes (anciennes versions nettoyées) ------------------------------------------
Say "Lanceur et icônes"
$desk  = [Environment]::GetFolderPath("Desktop")
$start = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
foreach ($dir in @($desk, (Join-Path $env:USERPROFILE "Desktop"), $start)) {
  foreach ($old in @("Ubuntu Desktop.lnk", "Cyber Desktop.lnk", "Ubuntu-Desktop.rdp", "Ubuntu-Omarchy.rdp")) {
    Remove-Item -LiteralPath (Join-Path $dir $old) -ErrorAction SilentlyContinue
  }
}
Remove-Item (Join-Path $env:LOCALAPPDATA "UbuntuDesktop"), (Join-Path $env:LOCALAPPDATA "CyberDesktop") -Recurse -Force -ErrorAction SilentlyContinue

New-Item $AppDir -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $Root "assets\wsl-desktop.ico") $AppDir -Force
Copy-Item (Join-Path $Root "windows\launch.ps1")     $AppDir -Force
$full = ($prev -and $prev.Fullscreen -eq $true)
if ($Fullscreen) { $full = $true }
if ($Windowed)   { $full = $false }
[ordered]@{ Distro = $Distro; Port = $Port; Width = $Width; Height = $Height; Fullscreen = $full; Version = $Version; Source = $Root } |
  ConvertTo-Json | Set-Content $CfgFile -Encoding UTF8

# Linux needs the launcher folder for Ctrl+Alt+F (window <-> full screen)
$appWsl = To-WslPath $AppDir
WslRun $Distro @("/bin/sh", "-c", "mkdir -p `$HOME/.config/wsl-desktop && printf '%s\n' '$appWsl' > `$HOME/.config/wsl-desktop/winapp")

$wsh = New-Object -ComObject WScript.Shell
function New-Shortcut([string]$path, [string]$extra, [string]$desc) {
  $lnk = $wsh.CreateShortcut($path)
  $lnk.TargetPath       = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments        = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$AppDir\launch.ps1`" $extra"
  $lnk.IconLocation     = "$AppDir\wsl-desktop.ico"
  $lnk.WorkingDirectory = $AppDir
  $lnk.Description      = $desc
  $lnk.Save()
}
foreach ($d in @($desk, $start)) { New-Shortcut (Join-Path $d "WSL Desktop.lnk") "" "Linux desktop (WSL)" }
New-Shortcut (Join-Path $start "WSL Desktop (Full screen).lnk") "-Fullscreen" "Linux desktop (WSL), full screen"
New-Shortcut (Join-Path $start "WSL Desktop (Window).lnk")      "-Windowed"   "Linux desktop (WSL), in a window"
& "$env:windir\System32\ie4uinit.exe" -show 2>$null   # refresh Windows' icon cache

# --- 8. Connexion automatique (seulement si absente) -----------------------------------------------
$cred = (& cmdkey.exe /list:TERMSRV/localhost) -join "`n"
if ($cred -match [regex]::Escape($LinuxUser)) {
  Info "Identifiants de connexion déjà enregistrés."
} else {
  Say "Connexion automatique"
  Warn "Entre ton mot de passe Linux ($LinuxUser) : il est gardé dans le Gestionnaire d'identification Windows."
  & cmdkey.exe /delete:TERMSRV/localhost *> $null
  & cmdkey.exe /generic:TERMSRV/localhost /user:$LinuxUser /pass
}

Say "Terminé ! WSL Desktop $Version prêt — ouvre « WSL Desktop » (Bureau ou menu Démarrer)."
Write-Host "    Apparence : rice list / rice apply <nom> / rice reset (dans un terminal Linux)"
Write-Host "    Mettre à jour : powershell -ExecutionPolicy Bypass -File .\windows\update.ps1"
