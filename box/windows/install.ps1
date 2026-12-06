# LARP one-click installer (decision 0017, step 7). Double-click "Install LARP.cmd" at the top of
# the LARP folder (a release zip or a clone), or:
#   powershell -ExecutionPolicy Bypass -File box\windows\install.ps1
# Safe to re-run: an existing LARP is updated (a backup first: larp update), else LARP is installed.
# 1. checks Windows and WSL (2.4 or later; offers to install or update WSL);
# 2. copies LARP to %LOCALAPPDATA%\LARP\app: the window and `larp` run from there, so the folder
#    you started from can be moved or deleted afterwards (-Dev: everything runs from this folder
#    instead, for development);
# 3. the Box's instance: the one it has (LARP-Full-WSL is adopted as it is), else a new LARP-Arch
#    (larp install): Arch Linux, packages pinned to one day, Hyprland 0.57 on the GPU, the
#    "Jade & Tide" desktop and the default extensions (Ricing); about 10 minutes and a few GB
#    downloaded the first time. Your other WSL distros are never touched;
# 4. the LARP window (LARP.exe) and the "LARP" shortcut with its logo on the Desktop and in the
#    Start menu;
# 5. the `larp` command on your PATH, and LARP in Windows' installed apps (Uninstall: larp uninstall).
# Options: -Distro <name>, -User <linux user> (default: your Windows name), -ArchiveDate YYYY/MM/DD,
#          -Extensions "" (the Box alone, without Ricing; new instance only), -Dev, -Yes (no questions).
param([string]$Distro = "", [string]$User = "", [string]$ArchiveDate = "", [string]$Extensions = "",
      [switch]$Dev, [switch]$Yes)
$ErrorActionPreference = "Stop"
function Say([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Warn([string]$m) { Write-Host "  ! $m" -ForegroundColor Yellow }
function Ask([string]$q) {
    if ($Yes) { return $true }
    return ((Read-Host "$q [y/N]") -match '^(y|yes|o|oui)$')
}

$src = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$Home_ = Join-Path $env:LOCALAPPDATA "LARP"
$app = Join-Path $Home_ "app"
$version = (Get-Content (Join-Path $src "VERSION") -ErrorAction SilentlyContinue | Select-Object -First 1)
Write-Host "LARP $version - Linux Aesthetic Rice Playground" -ForegroundColor Cyan

# --- 1. Windows and WSL ------------------------------------------------------------------------
Say "Windows and WSL"
if (-not [Environment]::Is64BitOperatingSystem) { throw "LARP needs 64-bit Windows." }
$build = [Environment]::OSVersion.Version.Build
if ($build -lt 19044) { throw "LARP needs Windows 11 (or Windows 10 21H2 and later); this is build $build." }
if ($build -lt 22000) { Warn "Windows 10: LARP is tested on Windows 11 only." }

function Get-WslVersion {
    # wsl --version exists in the Store WSL only (the old built-in one prints its help and fails)
    try { $o = (& wsl.exe --version 2>$null) -replace "`0", "" } catch { return $null }
    if ($LASTEXITCODE -ne 0) { return $null }
    $m = [regex]::Match(($o -join "`n"), '(\d+)\.(\d+)\.(\d+)')
    if (-not $m.Success) { return $null }
    return [version]"$($m.Groups[1].Value).$($m.Groups[2].Value).$($m.Groups[3].Value)"
}
$wv = Get-WslVersion
if (-not $wv) {
    Warn "WSL is not installed (or it is the old built-in one)."
    if (Ask "Install WSL now? Windows asks for administrator rights, then Windows must restart.") {
        Start-Process wsl.exe -ArgumentList "--install", "--no-distribution" -Verb RunAs -Wait
        Write-Host "`nRestart Windows, then run Install LARP again."
    } else { Write-Host "Nothing changed. To do it yourself, in an administrator terminal:  wsl --install --no-distribution" }
    exit 1
}
if ($wv -lt [version]"2.4.0") {
    Warn "WSL $wv is too old (2.4 or later is needed)."
    if (-not (Ask "Update WSL now (wsl --update)?")) { Write-Host "Nothing changed."; exit 1 }
    & wsl.exe --update
    $wv = Get-WslVersion
    if (-not $wv -or $wv -lt [version]"2.4.0") { throw "WSL is still too old ($wv): run wsl --update, restart Windows, then run Install LARP again." }
}
Write-Host "  Windows build $build, WSL $wv"
$free = (Get-PSDrive ($env:LOCALAPPDATA.Substring(0, 1))).Free
if ($free -lt 15GB) {
    Warn ("{0:N0} GB free on {1}: LARP takes about 10 GB, and each backup about 6 GB." -f ($free / 1GB), $env:LOCALAPPDATA.Substring(0, 2))
    if (-not (Ask "Go on anyway?")) { Write-Host "Nothing changed."; exit 1 }
}

# --- 2. The installed copy ---------------------------------------------------------------------
if ($Dev -or $src -eq [IO.Path]::GetFullPath($app)) {
    $root = $src
    Say "LARP runs from $root"
} else {
    Say "Copying LARP to $app"
    $new = "$app.new"; $old = "$app.old"
    foreach ($d in $new, $old) { if (Test-Path $d) { Remove-Item -Recurse -Force $d } }
    New-Item -ItemType Directory -Force $new | Out-Null
    # What the Box and its instances use; not legacy/, tools/ (development) or .git
    foreach ($item in "box", "distros", "extensions", "rices", "docs", "assets", "VERSION", "LICENSE", "README.md", "CHANGELOG.md", "Install LARP.cmd") {
        $p = Join-Path $src $item
        if (Test-Path $p) { Copy-Item -Recurse -Force $p $new }
    }
    if (Test-Path $app) { Rename-Item $app $old }
    Rename-Item $new $app
    if (Test-Path $old) { Remove-Item -Recurse -Force $old -ErrorAction SilentlyContinue }
    Set-Content -Encoding UTF8 (Join-Path $app ".installed-from") "$src`r`n$((Get-Date).ToString('s'))"
    $root = $app
}
$larp = Join-Path $root "box\windows\larp.ps1"
function Invoke-Larp([hashtable]$a) {
    # larp.ps1 in this process: its questions use this console; `exit 1` there sets LASTEXITCODE
    $global:LASTEXITCODE = 0
    & $larp @a
    if ($LASTEXITCODE -ne 0) { throw "larp $($a.Command) $($a.Name) failed (see above)." }
}

# --- 3. The instance ---------------------------------------------------------------------------
Invoke-Larp @{ Command = "list" }          # also adopts LARP-Full-WSL, made before the Box
$boxFile = Join-Path $Home_ "box.json"
$owned = @()
if (Test-Path $boxFile) { $owned = @((Get-Content $boxFile -Raw -Encoding UTF8 | ConvertFrom-Json).instances | Where-Object { $_ } | ForEach-Object { $_.name }) }
if (-not $Distro) { $Distro = if ($owned.Count) { $owned[0] } else { "LARP-Arch" } }
$exists = @((& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() }) -contains $Distro
if ($owned -contains $Distro -and $exists) {
    Say "$Distro is installed: updating it (a backup first)"
    if ($PSBoundParameters.ContainsKey("Extensions")) { Warn "-Extensions is for a new instance; here use larp ext install|remove <extension>" }
    Invoke-Larp @{ Command = "update"; Name = $Distro; Yes = $Yes }
    Invoke-Larp @{ Command = "window"; Name = $Distro }
} else {
    Say "Installing $Distro"
    $a = @{ Command = "install"; Name = $Distro; User = $User; ArchiveDate = $ArchiveDate }
    if ($PSBoundParameters.ContainsKey("Extensions")) { $a.Extensions = $Extensions }
    Invoke-Larp $a
}

# --- 4. `larp`, and LARP in Windows' installed apps --------------------------------------------
Say "The larp command"
Invoke-Larp @{ Command = "path" }
$key = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\LARP"
New-Item -Force $key | Out-Null
$exe = Join-Path $env:LOCALAPPDATA "Programs\LARP\LARP.exe"
$values = @{
    DisplayName = "LARP"; DisplayVersion = "$version"; Publisher = "LARP (Linux Aesthetic Rice Playground)"
    DisplayIcon = "$exe,0"; InstallLocation = $root; URLInfoAbout = "https://github.com/petishorus/larp"
    InstallDate = (Get-Date).ToString("yyyyMMdd")
    UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$larp`" uninstall"
}
foreach ($k in $values.Keys) { New-ItemProperty -Force -Path $key -Name $k -Value $values[$k] | Out-Null }
foreach ($k in "NoModify", "NoRepair") { New-ItemProperty -Force -Path $key -Name $k -Value 1 -PropertyType DWord | Out-Null }

Write-Host "`nLARP is ready: the LARP icon on the Desktop or in the Start menu." -ForegroundColor Green
Write-Host "In a new terminal: larp list, larp check, larp update, larp ext list. Uninstall: Windows Settings > Apps, or larp uninstall."
