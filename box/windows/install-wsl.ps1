# Kept for older notes and links: the installer is box\windows\install.ps1 now (decision 0017,
# step 7; "Install Nakaniwa.cmd" at the top of the folder). This runs it from this folder (-Dev), as
# install-wsl.ps1 always did:
#   powershell -ExecutionPolicy Bypass -File box\windows\install-wsl.ps1 [-Distro n] [-User u] [-ArchiveDate d] [-Location D:\Nakaniwa]
param([string]$Distro = "", [string]$User = "", [string]$ArchiveDate = "", [string]$Location = "")
& (Join-Path $PSScriptRoot "install.ps1") -Dev @PSBoundParameters
exit $LASTEXITCODE
