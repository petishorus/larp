# Nakaniwa one-click installer (decision 0017, step 7). Double-click "Install Nakaniwa.cmd" at the top of
# the Nakaniwa folder (a release zip or a clone), or:
#   powershell -ExecutionPolicy Bypass -File box\windows\install.ps1
# Safe to re-run: an existing Nakaniwa is updated (a backup first: naka update), else Nakaniwa is installed.
# 1. checks Windows and WSL (3.0.5 or later: its kernel has the GPU render node Hyprland needs;
#    offers to install or update WSL);
# 2. copies Nakaniwa to %LOCALAPPDATA%\Nakaniwa\app: the window and `naka` run from there, so the folder
#    you started from can be moved or deleted afterwards (-Dev: everything runs from this folder
#    instead, for development);
# 3. the Box's instance: the one it has (LARP-Full-WSL is adopted as it is), else a new Nakaniwa-Arch
#    (naka install): Arch Linux, packages pinned to one day, Hyprland 0.57 on the GPU, the
#    "Jade & Tide" desktop and the default extensions (Ricing); about 10 minutes and a few GB
#    downloaded the first time. With more than one disk, it asks which one (about 10 GB, and
#    about 3 GB per backup; Enter keeps the Windows disk). On another disk, its backups and WSL's
#    swap file go there too (swapFile in %USERPROFILE%\.wslconfig, the old one kept as .bak), so
#    about 1 GB free on C: is enough. Your other WSL distros are never touched;
# 4. the Nakaniwa window (Nakaniwa.exe) and the "Nakaniwa" shortcut with its logo on the Desktop and in the
#    Start menu;
# 5. the `naka` command on your PATH, and Nakaniwa in Windows' installed apps (Uninstall: naka uninstall).
# Nakaniwa-Setup.exe (box/windows/Setup.cs, decision 0020) is the window over this script: it runs
# -Probe first (what this PC has, nothing changed), then this script hidden with -Yes, and reads
# the @@ lines it prints when NAKA_SETUP_GUI is set (steps, why it stopped).
# Options: -Distro <name>, -User <linux user> (default: your Windows name), -ArchiveDate YYYY/MM/DD,
#          -Extensions "" or none (the Box alone, without Ricing; new instance only),
#          -Location D:\Nakaniwa (where a new instance and its backups go; an installed one: naka move),
#          -Language fr|en (Nakaniwa's language, as Settings > Region & Language; Nakaniwa-Setup.exe passes its own),
#          -NoBackup (an update without the backup before it),
#          -Dev, -Yes (no questions), -Probe (print what this PC has for Nakaniwa-Setup.exe, change nothing).
param([string]$Distro = "", [string]$User = "", [string]$ArchiveDate = "", [string]$Extensions = "",
      [string]$Location = "", [string]$Language = "", [switch]$NoBackup, [switch]$Dev, [switch]$Yes, [switch]$Probe)
$ErrorActionPreference = "Stop"
if ($Extensions -eq "none") { $Extensions = "" }   # Nakaniwa-Setup.exe: no Ricing (an empty argument is awkward to pass)
$Gui = [bool]$env:NAKA_SETUP_GUI
if ($Gui) { try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch { } }
function Mark([string]$m) { if ($Gui) { Write-Host "@@$m" } }   # read by Nakaniwa-Setup.exe
function Say([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Warn([string]$m) { Write-Host "  ! $m" -ForegroundColor Yellow }
function Ask([string]$q) {
    if ($Yes) { return $true }
    return ((Read-Host "$q [y/N]") -match '^(y|yes|o|oui)$')
}

$src = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$Home_ = Join-Path $env:LOCALAPPDATA "Nakaniwa"
. (Join-Path $PSScriptRoot "from-larp.ps1")   # what LARP (its name until 2.6.0) left on this PC
$app = Join-Path $Home_ "app"
$version = (Get-Content (Join-Path $src "VERSION") -ErrorAction SilentlyContinue | Select-Object -First 1)
Write-Host "Nakaniwa $version - a Linux garden inside Windows" -ForegroundColor Cyan

# --- 1. Windows and WSL ------------------------------------------------------------------------
$build = [Environment]::OSVersion.Version.Build

function Get-WslVersion {
    # wsl --version exists in the Store WSL only (the old built-in one prints its help and fails)
    try { $o = (& wsl.exe --version 2>$null) -replace "`0", "" } catch { return $null }
    if ($LASTEXITCODE -ne 0) { return $null }
    $m = [regex]::Match(($o -join "`n"), '(\d+)\.(\d+)\.(\d+)')
    if (-not $m.Success) { return $null }
    return [version]"$($m.Groups[1].Value).$($m.Groups[2].Value).$($m.Groups[3].Value)"
}
function Test-Virtualization {
    # WSL 2 needs the CPU's virtualization: on in the firmware (BIOS/UEFI), or a hypervisor running.
    # $true, $false, or $null (no WMI answer: wsl --install says it later if need be)
    try {
        $hv = (Get-CimInstance Win32_ComputerSystem).HypervisorPresent
        $fw = @(Get-CimInstance Win32_Processor | Where-Object { $_.VirtualizationFirmwareEnabled }).Count -gt 0
        return [bool]($hv -or $fw)
    } catch { return $null }
}
if ($Probe) { $wv = $null } else {
Mark "step check"
Say "Windows and WSL"
if (-not [Environment]::Is64BitOperatingSystem) { throw "Nakaniwa needs 64-bit Windows." }
if ($build -lt 19044) { throw "Nakaniwa needs Windows 11 (or Windows 10 21H2 and later); this is build $build." }
if ($build -lt 22000) { Warn "Windows 10: Nakaniwa is tested on Windows 11 only." }
$wv = Get-WslVersion
if (-not $wv) {
    Warn "WSL is not installed (or it is the old built-in one)."
    if (Ask "Install WSL now? Windows asks for administrator rights, then Windows must restart.") {
        Start-Process wsl.exe -ArgumentList "--install", "--no-distribution" -Verb RunAs -Wait
        Write-Host "`nRestart Windows, then run Install Nakaniwa again."
        Mark "need restart"
        exit 3010
    } else { Write-Host "Nothing changed. To do it yourself, in an administrator terminal:  wsl --install --no-distribution" }
    exit 1
}
if ($wv -lt [version]"3.0.5") {
    Warn "WSL $wv is too old (3.0.5 or later is needed: its kernel has the GPU render node Nakaniwa uses)."
    if (-not (Ask "Update WSL now (wsl --update)?")) { Write-Host "Nothing changed."; exit 1 }
    & wsl.exe --update
    $wv = Get-WslVersion
    if (-not $wv -or $wv -lt [version]"3.0.5") { Mark "fail wsl-old"; throw "WSL is still too old ($wv): run wsl --update, restart Windows, then run Install Nakaniwa again." }
}
Write-Host "  Windows build $build, WSL $wv"
if ((Test-Virtualization) -eq $false) {
    Warn "Virtualization looks off on this PC (Task Manager > Performance > CPU: 'Virtualization')."
    Write-Host "    WSL 2 cannot run without it: turn it on in the BIOS/UEFI ('SVM Mode' on AMD, 'Intel VT-x' on"
    Write-Host "    Intel), and run  wsl --install --no-distribution  in an administrator terminal, then restart."
    Write-Host "    Help: https://aka.ms/enablevirtualization"
    if (-not (Ask "Go on anyway?")) { Write-Host "Nothing changed."; exit 1 }
}
}   # not -Probe

function Get-Disks {
    # Local NTFS disks WSL can use, with their free space
    return @([IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -eq [IO.DriveType]::Fixed -and $_.DriveFormat -eq "NTFS" })
}
function Get-MediaType([string]$letter) {
    # "SSD", "HDD" or "" (unknown) for a drive letter, from Windows' storage module
    try {
        $dn = (Get-Partition -DriveLetter $letter -ErrorAction Stop | Select-Object -First 1).DiskNumber
        $pd = Get-PhysicalDisk -ErrorAction Stop | Where-Object { "$($_.DeviceId)" -eq "$dn" } | Select-Object -First 1
        if ($pd -and ("$($pd.MediaType)" -eq "SSD" -or "$($pd.MediaType)" -eq "HDD")) { return "$($pd.MediaType)" }
    } catch { }
    return ""
}
function Select-Location {
    # "" = WSL's default place on the Windows disk (as before); else "<X>:\Nakaniwa"
    $sys = $env:SystemDrive.ToUpper()
    $disks = Get-Disks
    if ($Yes -or $disks.Count -le 1) { return "" }
    Say "Which disk for Nakaniwa? About 10 GB, and about 3 GB for each backup. An SSD is much faster"
    $types = @{}
    for ($k = 0; $k -lt $disks.Count; $k++) {
        $d = $disks[$k]; $l = $d.Name.Substring(0, 2).ToUpper()
        $types[$l] = Get-MediaType $l.Substring(0, 1)
        $label = if ($d.VolumeLabel) { " ($($d.VolumeLabel))" } else { "" }
        $kind = if ($types[$l]) { "  $($types[$l])" } else { "" }
        $tag = if ($l -eq $sys) { "  Windows disk" } else { "" }
        Write-Host ("  {0}. {1}{2}  {3:N0} GB free{4}{5}" -f ($k + 1), $l, $label, ($d.AvailableFreeSpace / 1GB), $kind, $tag)
    }
    while ($true) {
        $a = (Read-Host "Number or letter of the disk [Enter: $sys]").Trim().TrimEnd(':', '\').ToUpper()
        if (-not $a) { return "" }
        $pick = $null
        if ($a -match '^\d+$' -and [int]$a -ge 1 -and [int]$a -le $disks.Count) { $pick = $disks[[int]$a - 1] }
        elseif ($a -match '^[A-Z]$') { $pick = $disks | Where-Object { $_.Name.Substring(0, 1).ToUpper() -eq $a } | Select-Object -First 1 }
        if ($pick) {
            $l = $pick.Name.Substring(0, 2).ToUpper()
            if ($types[$l] -eq "HDD") {
                Warn "$l is a hard disk (HDD): Nakaniwa starts and runs much slower there. An SSD is recommended."
                if (-not (Ask "Use $l anyway?")) { continue }
            }
            if ($l -eq $sys) { return "" }
            return "$l\Nakaniwa"
        }
        Write-Host "  Type a number from the list, a letter such as D, or Enter."
    }
}
function Set-WslSwapFile([string]$loc) {
    # WSL's swap file (up to a quarter of the RAM) is on C: by default: put it in $loc\swap.vhdx.
    # Only the swapFile line of [wsl2] changes; the rest of .wslconfig is kept, and saved as .bak.
    $cfg = Join-Path $env:USERPROFILE ".wslconfig"
    $want = "swapFile=" + ((Join-Path $loc "swap.vhdx") -replace '\\', '\\')
    $lines = @()
    if (Test-Path $cfg) {
        $lines = @(Get-Content $cfg)
        if (@($lines | Where-Object { $_.Trim() -eq $want }).Count) { Write-Host "  WSL's swap file is in $loc already"; return }
        Copy-Item -Force $cfg "$cfg.bak"
    }
    $out = New-Object System.Collections.Generic.List[string]
    $section = ""; $done = $false
    foreach ($l in $lines) {
        if ($l -match '^\s*\[(.+)\]\s*$') {
            if ($section -eq "wsl2" -and -not $done) { $out.Add($want); $done = $true }
            $section = $Matches[1].Trim().ToLower()
            $out.Add($l)
            continue
        }
        if ($section -eq "wsl2" -and $l -match '^\s*swapFile\s*=') {
            if (-not $done) { $out.Add($want); $done = $true }
            continue
        }
        $out.Add($l)
    }
    if (-not $done) {
        if ($section -ne "wsl2") { $out.Add("[wsl2]") }
        $out.Add($want)
    }
    [IO.File]::WriteAllLines($cfg, $out.ToArray(), (New-Object Text.UTF8Encoding $false))
    Write-Host "  WSL's swap file -> $(Join-Path $loc 'swap.vhdx') ($cfg$(if ($lines.Count) { ', the old one kept as .wslconfig.bak' }))"
    $running = @()
    foreach ($l in ((& wsl.exe -l -v) -replace "`0", "")) {
        if ($l -match '^\s*\*?\s*(\S+)\s+Running\s+\d+\s*$') { $running += $Matches[1] }
    }
    if ($running.Count) {
        Warn "WSL is running ($($running -join ', ')): the swap file moves only once WSL restarts."
        if (-not $Yes -and (Ask "Stop WSL now (wsl --shutdown)? Save your work in those distros first.")) { & wsl.exe --shutdown }
        else { Warn "Then it moves when Windows restarts." }
    }
}
function Test-RoomFor([string]$where) {
    # About 10 GB for Nakaniwa and 3 GB per backup: below 15 GB free, ask before going on
    $root = if ($where) { [IO.Path]::GetPathRoot([IO.Path]::GetFullPath($where)) } else { [IO.Path]::GetPathRoot($env:LOCALAPPDATA) }
    try { $free = (New-Object IO.DriveInfo $root).AvailableFreeSpace } catch { return }
    if ($free -lt 15GB) {
        Warn ("{0:N0} GB free on {1}: Nakaniwa takes about 10 GB, and each backup about 3 GB." -f ($free / 1GB), $root.TrimEnd('\'))
        if (-not (Ask "Go on anyway?")) { Write-Host "Nothing changed."; exit 1 }
    }
    if ($where) {
        # The instance, its backups and the swap file go to $where: C: needs about 1 GB (Arch's download)
        $sysRoot = [IO.Path]::GetPathRoot($env:LOCALAPPDATA)
        if ($sysRoot -ne $root) {
            $cFree = (New-Object IO.DriveInfo $sysRoot).AvailableFreeSpace
            if ($cFree -lt 1GB) { throw ("Only {0:N1} GB free on {1}: free at least 1 GB there (the download while installing), then run Install Nakaniwa again." -f ($cFree / 1GB), $sysRoot.TrimEnd('\')) }
        }
    }
}

function Get-Owned {
    # The instances the Box owns (box.json), the default one first
    $boxFile = Join-Path $Home_ "box.json"
    if (-not (Test-Path $boxFile)) { $boxFile = Join-Path $LarpHome "box.json" }   # LARP's, copied by naka
    if (-not (Test-Path $boxFile)) { return @() }
    return @((Get-Content $boxFile -Raw -Encoding UTF8 | ConvertFrom-Json).instances | Where-Object { $_ } | ForEach-Object { $_.name })
}
function Test-NoDisk([string]$name) {
    # Registered in WSL but without its disk: left by an install that failed half-way
    foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath
        if ($p.DistributionName -eq $name -and $p.BasePath -and $p.Version -ne 1 -and -not (Test-Path (Join-Path ($p.BasePath -replace '^\\\\\?\\', '') $(if ($p.VhdFileName) { $p.VhdFileName } else { "ext4.vhdx" })))) { return $true }
    }
    return $false
}

# --- -Probe: what Nakaniwa-Setup.exe shows before anything is done (nothing changes) ----------------
if ($Probe) {
    function P([string]$k, [string]$v) { Write-Host "@@probe $k $v" }
    P version "$version"
    P build $build
    if ($build -lt 22000) { P win10 1 }
    if (-not [Environment]::Is64BitOperatingSystem) { P blocker "Nakaniwa needs 64-bit Windows." }
    elseif ($build -lt 19044) { P blocker "Nakaniwa needs Windows 11, or Windows 10 21H2 (build 19044) and later; this PC is build $build. Windows Update can bring it there." }
    $wv = Get-WslVersion
    if (-not $wv) { P wsl none } else { P wsl "$wv"; if ($wv -lt [version]"3.0.5") { P wslold 1 } }
    $v = Test-Virtualization
    P virt $(if ($v -eq $false) { "off" } elseif ($v) { "on" } else { "unknown" })
    $names = @()
    if ($wv) { $names = @((& wsl.exe -l -q 2>$null) -replace "`0", "" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    $owned = @(Get-Owned)
    $d = if ($Distro) { $Distro } elseif ($owned.Count) { $owned[0] } elseif ($names -contains "LARP-Full-WSL") { "LARP-Full-WSL" } elseif ($names -contains "LARP-Arch") { "LARP-Arch" } else { "Nakaniwa-Arch" }
    $isUpdate = ($names -contains $d) -and -not (Test-NoDisk $d) -and (($owned -contains $d) -or $d -in @("LARP-Full-WSL", "LARP-Arch"))
    P mode $(if ($isUpdate) { "update" } else { "install" })
    P distro $d
    foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath
        if ($p.DistributionName -eq $d -and $p.BasePath) { P instdisk (($p.BasePath -replace '^\\\\\?\\', '').Substring(0, 2).ToUpper()) }
    }
    $progs = Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa\"
    if (@(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and ($_.Path.StartsWith($progs, [StringComparison]::OrdinalIgnoreCase) -or $_.Path.StartsWith("$LarpPrograms\", [StringComparison]::OrdinalIgnoreCase)) }).Count) { P running 1 }
    $sys = $env:SystemDrive.ToUpper()
    foreach ($dk in Get-Disks) {
        $l = $dk.Name.Substring(0, 2).ToUpper()
        $label = "$($dk.VolumeLabel)" -replace '\|', ' '
        Write-Host ("@@disk {0}|{1}|{2}|{3}|{4}" -f $l, $label, $dk.AvailableFreeSpace, (Get-MediaType $l.Substring(0, 1)), $(if ($l -eq $sys) { 1 } else { 0 }))
    }
    exit 0
}

# --- 2. The installed copy ---------------------------------------------------------------------
Mark "step copy"
if ($Dev -or $src -eq [IO.Path]::GetFullPath($app)) {
    $root = $src
    Say "Nakaniwa runs from $root"
} else {
    Say "Copying Nakaniwa to $app"
    $new = "$app.new"; $old = "$app.old"
    foreach ($d in $new, $old) { if (Test-Path $d) { Remove-Item -Recurse -Force $d } }
    New-Item -ItemType Directory -Force $new | Out-Null
    # What the Box and its instances use; not legacy/, tools/ (development) or .git
    foreach ($item in "box", "distros", "extensions", "rices", "docs", "assets", "VERSION", "LICENSE", "README.md", "CHANGELOG.md", "Install Nakaniwa.cmd") {
        $p = Join-Path $src $item
        if (Test-Path $p) { Copy-Item -Recurse -Force $p $new }
    }
    if (Test-Path $app) { Rename-Item $app $old }
    Rename-Item $new $app
    if (Test-Path $old) { Remove-Item -Recurse -Force $old -ErrorAction SilentlyContinue }
    Set-Content -Encoding UTF8 (Join-Path $app ".installed-from") "$src`r`n$((Get-Date).ToString('s'))"
    $root = $app
}
$naka = Join-Path $root "box\windows\naka.ps1"
function Invoke-Naka([hashtable]$a) {
    # naka.ps1 in this process: its questions use this console; `exit 1` there sets LASTEXITCODE
    $global:LASTEXITCODE = 0
    & $naka @a
    if ($LASTEXITCODE -eq 3010) { exit 3010 }   # Windows must restart, or virtualization is off: nakaniwa said so
    if ($LASTEXITCODE -ne 0) { throw "nakaniwa $($a.Command) $($a.Name) failed (see above)." }
}

# --- 3. The instance ---------------------------------------------------------------------------
Mark "step instance"
Invoke-Naka @{ Command = "list" }          # also adopts LARP-Full-WSL, made before the Box, and takes over LARP's box.json
# An update from LARP: `naka` on the PATH now, so that naka restore is there if the update fails
if (Test-Path $LarpHome) { Invoke-Naka @{ Command = "path" } }
$owned = @(Get-Owned)
if (-not $Distro) { $Distro = if ($owned.Count) { $owned[0] } else { "Nakaniwa-Arch" } }
$exists = @((& wsl.exe -l -q) -replace "`0", "" | ForEach-Object { $_.Trim() }) -contains $Distro
if ($exists -and (Test-NoDisk $Distro)) {
    # naka install makes it again
    Warn "$Distro is left from an install that did not finish (no disk): it is made again."
    $exists = $false
}
if ($owned -contains $Distro -and $exists) {
    Say "$Distro is installed: updating it$(if (-not $NoBackup) { ' (a backup first)' })"
    if ($PSBoundParameters.ContainsKey("Extensions")) { Warn "-Extensions is for a new instance; here use naka ext install|remove <extension>" }
    $u = @{ Command = "update"; Name = $Distro; Yes = $Yes; NoBackup = $NoBackup }
    if ($Language) { $u.Language = $Language }
    Invoke-Naka $u
    if ($Location) { Warn "-Location is for a new instance; to move ${Distro}: naka move $Distro -To $Location" }
    Mark "step window"
    Invoke-Naka @{ Command = "window"; Name = $Distro }
} else {
    if (-not $Location -and -not $exists) { $Location = Select-Location }
    Test-RoomFor $Location
    if ($Location -and ([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Location)) -ne [IO.Path]::GetPathRoot($env:LOCALAPPDATA))) {
        Say "WSL's swap file on $(Split-Path -Qualifier $Location)"
        Set-WslSwapFile $Location
    }
    $where = if ($Location) { " in $Location\$Distro" } else { "" }
    Say "Installing $Distro$where"
    $a = @{ Command = "install"; Name = $Distro; User = $User; ArchiveDate = $ArchiveDate }
    if ($PSBoundParameters.ContainsKey("Extensions")) { $a.Extensions = $Extensions }
    if ($Location) { $a.Location = $Location }
    if ($Language) { $a.Language = $Language }
    Invoke-Naka $a
}

# --- 4. `naka`, and Nakaniwa in Windows' installed apps --------------------------------------------
Mark "step path"
Say "The naka command"
Invoke-Naka @{ Command = "path" }
$key = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Nakaniwa"
New-Item -Force $key | Out-Null
$exe = Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa\Nakaniwa.exe"
$values = @{
    DisplayName = "Nakaniwa"; DisplayVersion = "$version"; Publisher = "Nakaniwa (a Linux garden inside Windows)"
    DisplayIcon = "$exe,0"; InstallLocation = $root; URLInfoAbout = "https://github.com/petishorus/nakaniwa"
    InstallDate = (Get-Date).ToString("yyyyMMdd")
    UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$naka`" uninstall -Pause"
}
foreach ($k in $values.Keys) { New-ItemProperty -Force -Path $key -Name $k -Value $values[$k] | Out-Null }
foreach ($k in "NoModify", "NoRepair") { New-ItemProperty -Force -Path $key -Name $k -Value 1 -PropertyType DWord | Out-Null }

Write-Host "`nNakaniwa is ready: the Nakaniwa icon on the Desktop or in the Start menu." -ForegroundColor Green
Write-Host "In a new terminal: naka list, naka check, naka update, naka ext list. Uninstall: Windows Settings > Apps, or naka uninstall."
Mark "done"
exit 0
