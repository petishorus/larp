<#
  WSL Desktop — windows/update.ps1
  Récupère la dernière version du dépôt (git pull) puis relance l'installation,
  qui conserve tout l'existant (rice actif, fenêtre, identifiants).
  Usage : powershell -ExecutionPolicy Bypass -File .\windows\update.ps1 [-Quick] [mêmes options qu'install.ps1]
#>
$Root = Split-Path -Parent $PSScriptRoot
$cfg  = Join-Path $env:LOCALAPPDATA "WSLDesktop\config.json"
$distro = if (Test-Path $cfg) { (Get-Content $cfg -Raw | ConvertFrom-Json).Distro } else { "Ubuntu-24.04" }

if (Test-Path (Join-Path $Root ".git")) {
  Write-Host "[+] Récupération des mises à jour du dépôt" -ForegroundColor Green
  if (Get-Command git -ErrorAction SilentlyContinue) {
    & git -C $Root pull --ff-only
  } else {
    # Pas de Git pour Windows : on utilise celui d'Ubuntu
    if ($Root -match '^([A-Za-z]):\\(.*)$') { $p = "/mnt/" + $matches[1].ToLower() + "/" + ($matches[2] -replace '\\', '/') }
    else { $p = (& wsl.exe -d $distro -e /usr/bin/wslpath -a ($Root -replace '\\', '/')).Trim() }
    & wsl.exe -d $distro -e /usr/bin/git -c core.fileMode=false -c safe.directory='*' -C $p pull --ff-only
  }
  if ($LASTEXITCODE -ne 0) {
    Write-Host "[!] git pull impossible (modifications locales non commitées ?). Mise à jour annulée." -ForegroundColor Yellow
    exit 1
  }
} else {
  Write-Host "[!] Ce dossier n'est pas un clone git : télécharge la nouvelle version (ZIP) depuis GitHub, puis lance install.ps1 depuis celle-ci." -ForegroundColor Yellow
  exit 1
}

& (Join-Path $PSScriptRoot "install.ps1") @args
