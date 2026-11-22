<#
  WSL Cyber Desktop — lanceur
  Démarre la distribution WSL, la garde allumée pendant la session,
  attend que le serveur Bureau à distance soit prêt, puis ouvre le bureau.
#>
$cfg = Get-Content (Join-Path $PSScriptRoot "config.json") -Raw | ConvertFrom-Json

# Garde WSL allumé tant que le bureau est ouvert (sinon WSL s'arrête au repos)
$keepAlive = Start-Process wsl.exe -ArgumentList "-d $($cfg.Distro) -- sleep infinity" -WindowStyle Hidden -PassThru

# Attend le serveur xrdp (20 s max)
& wsl.exe -d $cfg.Distro -- bash -c "for i in `$(seq 40); do ss -ltn | grep -q ':$($cfg.Port) ' && exit 0; sleep 0.5; done; exit 1"
if ($LASTEXITCODE -ne 0) {
  & wsl.exe -d $cfg.Distro -u root -- systemctl restart xrdp
  Start-Sleep -Seconds 2
}

$mstsc = Start-Process mstsc.exe -ArgumentList "/v:localhost:$($cfg.Port) /w:$($cfg.Width) /h:$($cfg.Height)" -PassThru
$mstsc.WaitForExit()

# Bureau fermé : on relâche WSL
if (-not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -Force -ErrorAction SilentlyContinue }
