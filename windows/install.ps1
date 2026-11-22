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
     -Distro <nom>          distribution WSL (sinon : détectée, ou Ubuntu-24.04 installée)
     -Rice <nom>            appliquer ce rice (sinon : le rice actif est conservé)
     -Width / -Height       taille de la fenêtre (sinon : conservée, ou ~85 % de l'écran)
=============================================================================
#>
param(
  [string]$Distro = "",
  [string]$Rice   = "",
  [int]$Width  = 0,
  [int]$Height = 0,
  [switch]$Quick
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

# --- 2. Distribution : paramètre > installation précédente > existante > nouvelle --
$all = Get-Distros
if (-not $Distro -and $prev) { $Distro = $prev.Distro }
if (-not $Distro) {
  if ($all -contains "Ubuntu-24.04") { $Distro = "Ubuntu-24.04" }
  elseif ($all -contains "Ubuntu") {
    $ver = (& wsl.exe -d Ubuntu -- bash -c ". /etc/os-release; echo `$VERSION_ID").Trim()
    if ($ver -eq "24.04") { $Distro = "Ubuntu" }
  }
}
if (-not $Distro) { $Distro = "Ubuntu-24.04" }
if ($all -notcontains $Distro) {
  if ($Quick) { Fail "La distribution $Distro n'existe pas : lance d'abord l'installation complète (sans -Quick)." }
  Say "Installation de $Distro"
  Warn "Choisis un nom d'utilisateur et un mot de passe Linux. Si un terminal Ubuntu reste ouvert ensuite, tape 'exit'."
  & wsl.exe --install -d $Distro
  if ((Get-Distros) -notcontains $Distro) { Fail "$Distro n'a pas été installée." }
} else { Info "Distribution utilisée : $Distro" }

# --- 3. systemd ------------------------------------------------------------------
$hasSystemd = (& wsl.exe -d $Distro -u root -- bash -c "grep -q '^systemd=true' /etc/wsl.conf 2>/dev/null && echo yes").Trim()
if ($hasSystemd -ne "yes") {
  Say "Activation de systemd"
  & wsl.exe -d $Distro -u root -- bash -c "printf '\n[boot]\nsystemd=true\n' >> /etc/wsl.conf"
  & wsl.exe --terminate $Distro *> $null
  Start-Sleep -Seconds 2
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
$installSh = (& wsl.exe -d $Distro -- wslpath -a ($Root + "\linux\install.sh")).Trim()
$shArgs = @("--scale", $scale, "--dpi", $xdpi)
if ($Rice)  { $shArgs += @("--rice", $Rice) }
if ($Quick) { $shArgs += "--quick" }
& wsl.exe -d $Distro -- bash $installSh @shArgs
if ($LASTEXITCODE -ne 0) { Fail "La partie Linux a échoué (voir les messages ci-dessus)." }
$LinuxUser = (& wsl.exe -d $Distro -- whoami).Trim()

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
foreach ($old in @("Ubuntu Desktop.lnk", "Cyber Desktop.lnk", "Ubuntu-Desktop.rdp", "Ubuntu-Omarchy.rdp")) {
  Remove-Item (Join-Path $desk $old), (Join-Path $start $old) -ErrorAction SilentlyContinue
}
Remove-Item (Join-Path $env:LOCALAPPDATA "UbuntuDesktop"), (Join-Path $env:LOCALAPPDATA "CyberDesktop") -Recurse -Force -ErrorAction SilentlyContinue

New-Item $AppDir -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $Root "assets\wsl-desktop.ico") $AppDir -Force
Copy-Item (Join-Path $Root "windows\launch.ps1")     $AppDir -Force
[ordered]@{ Distro = $Distro; Port = $Port; Width = $Width; Height = $Height; Version = $Version; Source = $Root } |
  ConvertTo-Json | Set-Content $CfgFile -Encoding UTF8

$wsh = New-Object -ComObject WScript.Shell
foreach ($d in @($desk, $start)) {
  $lnk = $wsh.CreateShortcut((Join-Path $d "WSL Desktop.lnk"))
  $lnk.TargetPath       = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
  $lnk.Arguments        = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$AppDir\launch.ps1`""
  $lnk.IconLocation     = "$AppDir\wsl-desktop.ico"
  $lnk.WorkingDirectory = $AppDir
  $lnk.Description      = "Bureau Linux (WSL)"
  $lnk.Save()
}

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
