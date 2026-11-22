<#
  WSL Desktop — windows/uninstall.ps1
  Removes the Windows integration: icons, launcher, saved login, variables.
  The Linux instance and your Linux files are NOT touched.
  Usage : powershell -ExecutionPolicy Bypass -File .\windows\uninstall.ps1
#>
$AppDir = Join-Path $env:LOCALAPPDATA "WSLDesktop"
Remove-Item (Join-Path ([Environment]::GetFolderPath("Desktop")) "WSL Desktop.lnk") -ErrorAction SilentlyContinue
foreach ($n in @("WSL Desktop.lnk", "WSL Desktop (Full screen).lnk", "WSL Desktop (Window).lnk", "WSL Desktop (Remote Desktop).lnk")) {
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
# WSLg setting added by the installer
$wslg = Join-Path $env:USERPROFILE ".wslgconfig"
if (Test-Path $wslg) {
  $c = Get-Content $wslg -Raw
  $c = [regex]::Replace($c, '(?s)# WSL Desktop \(begin\).*?# WSL Desktop \(end\)\r?\n?', '')
  if ($c.Trim() -eq "[system-distro-env]" -or -not $c.Trim()) { Remove-Item $wslg } else { Set-Content $wslg $c -Encoding ASCII }
}
Write-Host "Windows integration removed."
Write-Host "To also delete the Linux instance and ALL its data (cannot be undone): wsl --unregister <distro>"
