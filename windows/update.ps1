<#
  LARP Lite — windows/update.ps1
  Gets the latest version of the repository (git pull), then re-runs the installer,
  which keeps everything (active rice, window, saved login).
  Usage : powershell -ExecutionPolicy Bypass -File .\windows\update.ps1 [-Quick] [same options as install.ps1]
#>
$Root = Split-Path -Parent $PSScriptRoot
$cfg  = Join-Path $env:LOCALAPPDATA "WSLDesktop\config.json"
$distro = if (Test-Path $cfg) { (Get-Content $cfg -Raw | ConvertFrom-Json).Distro } else { "WSL-Desktop" }

if (Test-Path (Join-Path $Root ".git")) {
  Write-Host "[+] Pulling updates from the repository" -ForegroundColor Green
  if (Get-Command git -ErrorAction SilentlyContinue) {
    & git -C $Root pull --ff-only
  } else {
    # No Git for Windows: use the one in Ubuntu
    if ($Root -match '^([A-Za-z]):\\(.*)$') { $p = "/mnt/" + $matches[1].ToLower() + "/" + ($matches[2] -replace '\\', '/') }
    else { $p = (& wsl.exe -d $distro -e /usr/bin/wslpath -a ($Root -replace '\\', '/')).Trim() }
    $origin = (& wsl.exe -d $distro -e /usr/bin/git -c safe.directory='*' -C $p remote get-url origin 2>$null)
    if ($origin -match 'wsl-desktop-larp') { & wsl.exe -d $distro -e /usr/bin/git -c safe.directory='*' -C $p remote set-url origin ($origin -replace 'wsl-desktop-larp', 'larp') }
    & wsl.exe -d $distro -e /usr/bin/git -c core.fileMode=false -c safe.directory='*' -C $p pull --ff-only
  }
  if ($LASTEXITCODE -ne 0) {
    Write-Host "[!] git pull failed (uncommitted local changes?). Update cancelled." -ForegroundColor Yellow
    exit 1
  }
} else {
  Write-Host "[!] This folder is not a git clone: download the new version (ZIP) from GitHub and run install.ps1 from it." -ForegroundColor Yellow
  exit 1
}

& (Join-Path $PSScriptRoot "install.ps1") @args
