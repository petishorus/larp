<#
  WSL Desktop — windows/uninstall.ps1
  Retire l'intégration Windows : icônes, lanceur, identifiants, variables.
  Ubuntu et tes fichiers Linux ne sont PAS touchés.
  Usage : powershell -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
#>
$AppDir = Join-Path $env:LOCALAPPDATA "WSLDesktop"
Remove-Item (Join-Path ([Environment]::GetFolderPath("Desktop")) "WSL Desktop.lnk") -ErrorAction SilentlyContinue
foreach ($n in @("WSL Desktop.lnk", "WSL Desktop (Full screen).lnk", "WSL Desktop (Window).lnk")) {
  Remove-Item (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$n") -ErrorAction SilentlyContinue
}
Remove-Item $AppDir -Recurse -Force -ErrorAction SilentlyContinue
& cmdkey.exe /delete:TERMSRV/localhost *> $null
[Environment]::SetEnvironmentVariable("ADW_DEBUG_COLOR_SCHEME", $null, "User")
$wslenv = [Environment]::GetEnvironmentVariable("WSLENV", "User")
if ($wslenv) {
  $rest = ($wslenv -split ":" | Where-Object { $_ -and $_ -ne "ADW_DEBUG_COLOR_SCHEME" }) -join ":"
  [Environment]::SetEnvironmentVariable("WSLENV", ($(if ($rest) { $rest } else { $null })), "User")
}
Write-Host "Intégration Windows retirée."
Write-Host "Pour supprimer aussi Ubuntu et TOUTES ses données (irréversible) : wsl --unregister <distribution>"
