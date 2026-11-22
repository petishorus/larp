<#
  WSL Desktop — lanceur (utilisé par l'icône)
  Démarre la distribution, la garde allumée pendant la session, attend le
  serveur Bureau à distance, ouvre le bureau, puis relâche WSL à la fermeture.
#>
$cfg = Get-Content (Join-Path $PSScriptRoot "config.json") -Raw | ConvertFrom-Json

# WSL s'arrête au repos : un processus discret le garde allumé tant que le bureau est ouvert
$keepAlive = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -e /bin/sleep infinity" -WindowStyle Hidden -PassThru

# Attend xrdp (20 s max), le redémarre si besoin
& wsl.exe -d $cfg.Distro -e /bin/bash -c "for i in `$(seq 40); do ss -ltn | grep -q ':$($cfg.Port) ' && exit 0; sleep 0.5; done; exit 1"
if ($LASTEXITCODE -ne 0) {
  & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl reset-failed xrdp
  & wsl.exe -d $cfg.Distro -u root -e /usr/bin/systemctl restart xrdp
  Start-Sleep -Seconds 2
}

$mstsc = Start-Process mstsc.exe -ArgumentList "/v:localhost:$($cfg.Port) /w:$($cfg.Width) /h:$($cfg.Height)" -PassThru
$mstsc.WaitForExit()

if (-not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -Force -ErrorAction SilentlyContinue }
