# naka: Nakaniwa from a Windows terminal, its WSL instances and their backups (the Box).
#   naka list                         the Box's instances, their state and backups
#   naka check   [name] [-Start]      health of an instance (box/linux/health.sh)
#   naka backup  [name]               stop the instance, export it (.tar.gz, package caches emptied
#                                     first: about 2-3 GB) and record its sha256
#   naka update  [name] [-NoBackup]   backup, then apply the repository (setup-wsl.sh), then check;
#                                     the backup is kept as the way back (-NoBackup: none, at your risk)
#                [-Language fr|en]    also set Nakaniwa's language (Settings > Region & Language)
#   naka restore [name] [-From file]  put the last good backup back (asks first; the current state
#                [-As newname]        is saved before); -As imports it as a new instance instead
#   naka install [name]               create an Arch instance (default Nakaniwa-Arch), own it, give it
#                [-User u] [-ArchiveDate YYYY/MM/DD] [-Extensions "ricing"]   its window;
#                [-Location D:\Nakaniwa]  its disk in D:\Nakaniwa\<name>, its backups in D:\Nakaniwa\backups
#   naka move    [name] -To D:\Nakaniwa
#                                     move an instance (and its backups) to another folder or disk
#                                     (asks first; wsl --manage --move: nothing is reinstalled; WSL has to
#                                     stop whole, it asks if your other distros are running)
#   naka remove  name                 unregister an instance of the Box and its window (asks first;
#                                     backups kept)
#   naka window  [name]               build the instance's window (Nakaniwa.exe) and its shortcuts again
#   naka report  [name]               Nakaniwa-report.txt on the Desktop: what is needed to see why Nakaniwa
#                                     does not start (Windows, WSL, the window's log, Linux's logs)
#   naka ext list|check [name]        the extensions of an instance (naka-ext inside it)
#   naka ext install|remove ext [name]  add or take away an extension (e.g. ricing)
#   naka path                         make `naka` a command: %LOCALAPPDATA%\Nakaniwa\bin\naka.cmd, on your PATH
#   naka uninstall                    remove Nakaniwa from Windows: every instance of the Box, windows,
#                                     shortcuts, `naka`, the installed copy (asks first; backups kept)
# [name] defaults to the Box's default instance (the first one: LARP-Full-WSL or LARP-Arch adopted as
# it is, or Nakaniwa-Arch). -Yes answers the questions. Only instances listed in %LOCALAPPDATA%\Nakaniwa\box.json are
# ever touched: your other distros (e.g. Ubuntu) never are. State: %LOCALAPPDATA%\Nakaniwa\;
# backups there too, or next to the instance when it has a location (-Location, naka move).
# The one-click installer (install.ps1) runs install / update, window, path.
param(
    [Parameter(Position = 0)][string]$Command = "help",
    [Parameter(Position = 1)][string]$Name = "",
    [Parameter(Position = 2)][string]$Arg2 = "",
    [Parameter(Position = 3)][string]$Arg3 = "",
    [string]$From = "", [string]$As = "", [switch]$Start, [switch]$Yes,
    [string]$User = "", [string]$ArchiveDate = "", [string]$Extensions = "",
    [string]$Location = "", [string]$To = "", [string]$Language = "", [switch]$NoBackup,
    [switch]$Pause     # uninstall from Windows' Settings: its window waits for Enter instead of closing at once
)
$ErrorActionPreference = "Stop"
# An error typed at the prompt is one red line, not PowerShell's position and category; a script that calls
# this one (install.ps1) gets the error itself
$CalledBy = $MyInvocation.ScriptName
trap {
    if ($CalledBy) { break }
    [Console]::ForegroundColor = "Red"; [Console]::Error.WriteLine($_.Exception.Message); [Console]::ResetColor()
    exit 1
}
$Home_ = Join-Path $env:LOCALAPPDATA "Nakaniwa"
$BoxFile = Join-Path $Home_ "box.json"
. (Join-Path $PSScriptRoot "from-larp.ps1")   # what LARP (its name until 2.6.0) left on this PC
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$wslRepo = "/mnt/" + $repo.Substring(0, 1).ToLower() + $repo.Substring(2).Replace([char]92, [char]47)
# Scripts of $wslRepo are started with wsl -e, not --: no shell reads the path, so the folder of an
# account named O'Neil or Tom&Jo works
$Known = @("LARP-Full-WSL", "LARP-Arch", "Nakaniwa-Arch")   # instances the Box adopts as they are

function Say([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
function Mark([string]$m) { if ($env:NAKA_SETUP_GUI) { Write-Host "@@$m" } }   # read by Nakaniwa-Setup.exe (Setup.cs)
function Warn([string]$m) { Write-Host "  ! $m" -ForegroundColor Yellow }
function Now { (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss") }

function Get-WslStates {
    # name -> state (Running / Stopped / Installing…) of every WSL instance
    $s = @{}
    foreach ($l in ((& wsl.exe -l -v) -replace "`0", "")) {
        if ($l -match '^\s*\*?\s*(\S+)\s+(\S+)\s+\d+\s*$' -and $Matches[1] -ne "NAME") { $s[$Matches[1]] = $Matches[2] }
    }
    return $s
}

function Read-Box {
    $box = $null
    Copy-LarpBox $Home_
    if (Test-Path $BoxFile) { $box = Get-Content $BoxFile -Raw -Encoding UTF8 | ConvertFrom-Json }
    if (-not $box) { $box = [pscustomobject]@{ version = 1; backupDir = (Join-Path $Home_ "backups"); keep = 1; instances = @() } }
    $box.instances = @($box.instances | Where-Object { $_ })
    foreach ($i in $box.instances) { $i.backups = @($i.backups | Where-Object { $_ }) }
    # Adopt the Nakaniwa instances made before the Box existed
    $states = Get-WslStates
    foreach ($n in $Known) {
        if ($states.ContainsKey($n) -and -not ($box.instances | Where-Object { $_.name -eq $n })) {
            $box.instances += [pscustomobject]@{ name = $n; distro = "arch"; since = (Now); origin = "adopted"; lastUpdate = $null; backups = @() }
            Save-Box $box
        }
    }
    return $box
}

function Save-Box($box) {
    New-Item -ItemType Directory -Force $Home_ | Out-Null
    $tmp = "$BoxFile.tmp"
    [IO.File]::WriteAllText($tmp, ($box | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))
    Move-Item -Force $tmp $BoxFile
}

function Get-Instance($box, [string]$n) {
    if (-not $n) {
        $n = @($box.instances | ForEach-Object { $_.name }) | Select-Object -First 1
        if (-not $n) { throw "The Box has no instance yet: naka install." }
    }
    $i = $box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
    if (-not $i) { throw "'$n' is not an instance of the Box (naka list). The Box never touches other WSL distros." }
    return $i
}

function Confirm-Step([string]$question) {
    if ($Yes) { return }
    $a = Read-Host "$question [y/N]"
    if ($a -notmatch '^(y|yes|o|oui)$') { throw "Stopped, nothing changed." }
}

function Get-WindowName([string]$n) {
    # The window of an instance: "Nakaniwa" for the default one (instances from before the installer
    # have no record of it), "Nakaniwa <short name>" for the others (naka install)
    $i = $script:box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
    if ($i -and $i.PSObject.Properties["window"] -and $i.window) { return $i.window }
    # "Nakaniwa" is another instance's window: this one has none yet
    if (@($script:box.instances | Where-Object { $_.name -ne $n -and $_.PSObject.Properties["window"] -and $_.window -eq "Nakaniwa" }).Count) { return "Nakaniwa $n" }
    return "Nakaniwa"
}

function Get-Locale([string]$lang) {
    # -Language fr|en (or a locale) -> the locale of Settings > Region & Language
    switch -Regex ($lang) { '^fr' { return "fr_FR.UTF-8" } '^en' { return "en_US.UTF-8" } '\.UTF-8$' { return $lang } }
    throw "Unknown -Language '$lang': fr or en."
}
# Names a fresh Arch Linux already uses (users and groups): not for a person (the same list in Setup.cs)
$SystemUsers = "root bin daemon mail ftp http nobody dbus sys adm log wheel users audio video render input disk storage games network power lp kvm tty git" -split " "
function Get-LinuxName([string]$windows) {
    # A Linux name from the Windows one: "Jérôme Dupont" -> jeromedupont; nothing usable (Анна) -> nakaniwa
    $u = $windows.Normalize([Text.NormalizationForm]::FormD).ToLowerInvariant() -creplace '[^a-z0-9_-]', '' -creplace '^[0-9-]+', ''
    if ($u.Length -gt 32) { $u = $u.Substring(0, 32) }
    if (-not $u -or $SystemUsers -contains $u) { return "nakaniwa" }
    return $u
}
function Set-NakaLanguage([string]$lang) {
    # Nakaniwa's windows on Windows (Nakaniwa.exe, Nakaniwa Setup) read it: %LOCALAPPDATA%\Nakaniwa\language
    New-Item -ItemType Directory -Force $Home_ | Out-Null
    Set-Content -Encoding ASCII (Join-Path $Home_ "language") $(if ($lang -match '^fr') { "fr" } else { "en" })
}
function Stop-Window([string[]]$names) {
    # Close these windows of the Box: its own programs, not another program called Nakaniwa
    $dir = Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa\"
    $names = @($names) + @($names | ForEach-Object { Get-LarpName $_ })
    $win = @(Get-Process -Name $names -ErrorAction SilentlyContinue |
             Where-Object { $_.Path -and ($_.Path.StartsWith($dir, [StringComparison]::OrdinalIgnoreCase) -or
                                          $_.Path.StartsWith("$LarpPrograms\", [StringComparison]::OrdinalIgnoreCase)) })
    if ($win) { $win | Stop-Process -Force; $win | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }
}
function Stop-Instance([string]$n) {
    # The Nakaniwa window reconnects (and so restarts the instance): close it first (this instance's only)
    $names = @(Get-WindowName $n); if ($names[0] -eq "Nakaniwa") { $names += "LARP Full WSL" }
    Stop-Window $names
    & wsl.exe --terminate $n *> $null
}

function Test-Health([string]$n, [switch]$StartHyprland) {
    $a = @("-d", $n, "-e", "bash", "$wslRepo/box/linux/health.sh")
    # Still LARP inside: its own check, this one looks for the new names
    if (Test-LarpInside $n) { $a = @("-d", $n, "--cd", "~", "-e", "bash", ".local/share/wsl-desktop/box/linux/health.sh") }
    if ($StartHyprland) { $a += "--start" }
    & wsl.exe @a | Out-Host
    return ($LASTEXITCODE -eq 0)
}

function Remove-OldBackups($box, $inst) {
    # Keep the `keep` newest good backups, and any backup newer than the oldest of those; delete the rest
    $good = @($inst.backups | Where-Object { $_.good } | Sort-Object date -Descending | Select-Object -First ([int]$box.keep))
    if ($good.Count -eq 0) { return }
    $oldest = ($good | Select-Object -Last 1).date
    $keep = @(); $gone = @()
    foreach ($b in $inst.backups) {
        if (($good -contains $b) -or ($b.date -gt $oldest)) { $keep += $b } else { $gone += $b }
    }
    foreach ($b in $gone) {
        if (Test-Path $b.file) { Remove-Item -Force $b.file }
        Write-Host "  removed the older backup $($b.date) ($($b.reason))"
    }
    $inst.backups = $keep
}

function New-Backup($box, $inst, [string]$reason) {
    $n = $inst.name
    $states = Get-WslStates
    if ($states[$n] -eq "Running") { Confirm-Step "$n is running: it will be stopped and the Nakaniwa window closed (save your work in it). Continue?" }
    Say "Health of $n before the backup"
    $good = Test-Health $n
    if (-not $good) { Warn "some checks failed: the backup is kept, but not counted as a good state" }
    $dir = Get-BackupDir $box $inst
    New-Item -ItemType Directory -Force $dir | Out-Null
    # A backup is a .part until it is complete: one that was stopped (window closed, Stop in Nakaniwa
    # Setup) is cleared here, instead of taking 1 to 3 GB for ever
    Get-ChildItem -LiteralPath $dir -Filter "*.part" -File | Remove-Item -Force -ErrorAction SilentlyContinue
    Assert-FreeSpace $dir (1.2 * (Get-InstanceDiskBytes $n)) "the backup"
    $stamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
    $file = Join-Path $dir "$stamp.tar.gz"; $part = Join-Path $dir "$stamp.part"
    Say "Backup of $n ($reason) -> $file"
    # Lighter: what can be downloaded again does not go in it (pacman's packages, aquamarine's sources)
    & wsl.exe -d $n -u root -- sh -c 'rm -rf /var/cache/pacman/pkg/* /home/*/.cache/naka-aquamarine /home/*/.cache/larp-aquamarine; journalctl --vacuum-size=64M >/dev/null 2>&1; true' *> $null
    Stop-Instance $n
    # A tar, not a .vhdx: the WSL VM keeps a stopped instance's disk attached, so --format vhd fails
    # (ERROR_SHARING_VIOLATION) until wsl --shutdown, which would stop the owner's other distros too.
    # Compressed (WSL 2.4 and later; wsl --import reads it as it is); a plain .tar if that fails.
    & wsl.exe --export $n $part --format tar.gz | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $part)) {
        Remove-Item -Force $part -ErrorAction SilentlyContinue
        $file = Join-Path $dir "$stamp.tar"
        Write-Host "  (compressed export refused: a plain .tar)"
        & wsl.exe --export $n $part | Out-Host
    }
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $part)) { throw "wsl --export failed: no backup made." }
    Write-Host "  sha256…"
    $hash = (Get-FileHash -Algorithm SHA256 $part).Hash.ToLower()
    Move-Item -Force $part $file
    $b = [pscustomobject]@{ date = (Now); file = $file; bytes = (Get-Item $file).Length; sha256 = $hash; reason = $reason; good = $good }
    $inst.backups = @($inst.backups) + $b
    Save-Box $box
    Write-Host ("  done: {0:N1} GB" -f ($b.bytes / 1GB))
    return $b
}

function Get-InstanceBase([string]$n) {
    # The folder that holds the instance's ext4.vhdx (WSL's registry), or "" if WSL does not know it
    foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath
        if ($p.DistributionName -eq $n -and $p.BasePath) { return ($p.BasePath -replace '^\\\\\?\\', '') }
    }
    return ""
}

function Test-DiskHeld([string]$n) {
    # True while WSL keeps the instance's disk attached: from its first start, even once it is stopped,
    # until WSL stops whole
    $v = Join-Path (Get-InstanceBase $n) "ext4.vhdx"
    if (-not (Test-Path -LiteralPath $v)) { return $false }
    try { [IO.File]::Open($v, "Open", "ReadWrite", "None").Close(); return $false } catch { return $true }
}

function Clear-DiskHold([string]$n) {
    # Before wsl --manage --move, which fails with ERROR_SHARING_VIOLATION on a held disk. WSL has no
    # command to let go of one: it stops whole, after a question if other distros are running
    if (-not (Test-DiskHeld $n)) { return }
    $states = Get-WslStates
    $others = @($states.Keys | Where-Object { $_ -ne $n -and $states[$_] -eq "Running" } | Sort-Object)
    if ($others.Count) {
        $why = "WSL holds the disk of $n until it stops whole, which also stops $($others -join ', ')."
        if ($Yes) { throw "$why Nothing was moved: save your work there, run wsl --shutdown, then the same naka move." }
        Confirm-Step "$why Save your work there first. Stop WSL now?"
    }
    Say "Stopping WSL, which holds the disk of $n (wsl --shutdown)"
    & wsl.exe --shutdown | Out-Host
    for ($i = 0; $i -lt 40 -and (Test-DiskHeld $n); $i++) { Start-Sleep -Milliseconds 500 }
    if (Test-DiskHeld $n) { throw "The disk of $n is still in use: nothing was moved. Restart Windows, then the same naka move before you open Nakaniwa." }
}

function Test-NoDisk([string]$n) {
    # True when WSL knows the instance's folder but its ext4.vhdx is not there (a failed install)
    # (WSL 2 only: a WSL 1 instance has no .vhdx)
    foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath
        if ($p.DistributionName -eq $n -and $p.BasePath -and $p.Version -ne 1) {
            return (-not (Test-Path (Join-Path ($p.BasePath -replace '^\\\\\?\\', '') $(if ($p.VhdFileName) { $p.VhdFileName } else { "ext4.vhdx" }))))
        }
    }
    return $false
}

function Get-InstanceDiskBytes([string]$n) {
    $base = Get-InstanceBase $n
    if ($base) {
        $v = Join-Path $base "ext4.vhdx"
        if (Test-Path $v) { return (Get-Item $v).Length }
    }
    return 0
}

function Get-InstanceLocation($inst) {
    # The folder chosen for an instance (naka install -Location, naka move -To), or "" for the default
    if ($inst.PSObject.Properties["location"] -and $inst.location) { return $inst.location }
    return ""
}

function Get-BackupDir($box, $inst) {
    # Backups stay on the instance's disk when it has a location: <location>\backups\<name>
    $loc = Get-InstanceLocation $inst
    if ($loc) { return (Join-Path (Join-Path $loc "backups") $inst.name) }
    return (Join-Path $box.backupDir $inst.name)
}

function Get-FreeBytes([string]$path) {
    # Free space of the drive that holds $path (it may not exist yet); -1 if unknown
    try {
        $root = [IO.Path]::GetPathRoot([IO.Path]::GetFullPath($path))
        return [int64](New-Object IO.DriveInfo $root).AvailableFreeSpace
    } catch { return -1 }
}

function Assert-FreeSpace([string]$path, [double]$need, [string]$what) {
    $free = Get-FreeBytes $path
    if ($free -ge 0 -and $free -lt $need) {
        $d = [IO.Path]::GetPathRoot([IO.Path]::GetFullPath($path))
        Mark "fail space"
        throw ("Not enough space on {0} for {1}: {2:N1} GB free, about {3:N1} GB needed." -f $d, $what, ($free / 1GB), ($need / 1GB))
    }
}

function Move-SwapFile([string]$from, [string]$to) {
    # The installer may have put WSL's swap file in the old location (.wslconfig): follow the instance;
    # no $to (uninstall): back to WSL's own place
    $cfg = Join-Path $env:USERPROFILE ".wslconfig"
    if (-not $from -or -not (Test-Path $cfg)) { return }
    $old = "swapFile=" + ([IO.Path]::Combine($from, "swap.vhdx") -replace '\\', '\\')
    $new = if ($to) { "swapFile=" + ([IO.Path]::Combine($to, "swap.vhdx") -replace '\\', '\\') } else { @() }
    $lines = @(Get-Content $cfg)
    if (-not @($lines | Where-Object { $_.Trim() -eq $old }).Count) { return }
    Copy-Item -Force $cfg "$cfg.bak"
    $lines = @($lines | ForEach-Object { if ($_.Trim() -eq $old) { $new } else { $_ } })
    [IO.File]::WriteAllLines($cfg, [string[]]$lines, (New-Object Text.UTF8Encoding $false))
    Write-Host "  WSL's swap file -> $(if ($to) { [IO.Path]::Combine($to, 'swap.vhdx') } else { "WSL's own place" }) once WSL restarts (wsl --shutdown, or restart Windows)"
}

function Resolve-Location([string]$p) {
    # A folder on a local disk, as a full path: D:\Nakaniwa (not a network share, not a drive root alone)
    if ($p -match '^[A-Za-z]:\\?$') { $p = $p.Substring(0, 2) + "\Nakaniwa" }   # D: -> D:\Nakaniwa, not the drive's root
    if ($p -match '^\\\\') { throw "$p is a network path: WSL needs a local disk (D:\Nakaniwa for example)." }
    $full = [IO.Path]::GetFullPath($p).TrimEnd('\')
    $root = [IO.Path]::GetPathRoot($full)
    try { $di = New-Object IO.DriveInfo $root } catch { throw "No drive $root." }
    if (-not $di.IsReady) { throw "The drive $root is not ready." }
    if ($di.DriveType -ne [IO.DriveType]::Fixed) { Warn "$root is not a fixed disk ($($di.DriveType)): Nakaniwa will not start while it is unplugged." }
    if ($di.DriveFormat -ne "NTFS") { throw "$root is $($di.DriveFormat): WSL needs an NTFS disk." }
    return $full
}

function Show-List($box) {
    $states = Get-WslStates
    Say "Instances of the Box ($BoxFile)"
    if (-not $box.instances.Count) { Write-Host "  none (naka install)" }
    foreach ($i in $box.instances) {
        $st = $states[$i.name]; if (-not $st) { $st = "missing from WSL" }
        Write-Host ("  {0,-16} {1,-6} {2,-10} {3}, since {4}" -f $i.name, $i.distro, $st, $i.origin, $i.since)
        $base = Get-InstanceBase $i.name
        if ($base) { Write-Host "      disk: $base" }
        if ($i.lastUpdate) { Write-Host "      last good update: $($i.lastUpdate)" }
        foreach ($b in ($i.backups | Sort-Object date -Descending)) {
            $tag = if ($b.good) { "good" } else { "not checked good" }
            $here = if (Test-Path $b.file) { "" } else { "  FILE MISSING" }
            Write-Host ("      backup {0}  {1,5:N1} GB  {2}, {3}{4}" -f $b.date, ($b.bytes / 1GB), $b.reason, $tag, $here)
        }
    }
    $others = @($states.Keys | Where-Object { $n = $_; -not ($box.instances | Where-Object { $_.name -eq $n }) } | Sort-Object)
    if ($others.Count) { Write-Host "`n  Other WSL distros (never touched by the Box): $($others -join ', ')" }
}

function Set-WindowOf($box, $inst) {
    # The first instance with a window gets "Nakaniwa" and the port 50600; the others "Nakaniwa <name>"
    # (Nakaniwa-Arch -> "Nakaniwa Arch") and their own port, so their windows can be open at the same time
    if ($inst.PSObject.Properties["window"] -and $inst.window) { return }
    $others = @($box.instances | Where-Object { $_.name -ne $inst.name })
    $taken = @($others | ForEach-Object { Get-WindowName $_.name })
    $ports = @($others | Where-Object { $_.PSObject.Properties["port"] } | ForEach-Object { [int]$_.port })
    if ($taken -notcontains "Nakaniwa") { $w = "Nakaniwa"; $p = 50600 }
    else {
        $w = "Nakaniwa " + ($inst.name -replace '^(Nakaniwa|LARP)-', '')
        if ($taken -contains $w) { $w = "Nakaniwa " + $inst.name }   # LARP-Arch and Nakaniwa-Arch
        $p = 50610; while (($ports -contains $p) -or $p -eq 50600) { $p += 10 }
    }
    $inst | Add-Member -Force NoteProperty window $w
    $inst | Add-Member -Force NoteProperty port $p
}

function Get-ShortcutFiles([string]$w) {
    return @((Join-Path ([Environment]::GetFolderPath("Programs")) "$w.lnk"),
             (Join-Path ([Environment]::GetFolderPath("Desktop")) "$w.lnk"))
}

function Set-AppEntry {
    # Nakaniwa in Windows' installed apps (Uninstall: naka uninstall). The installer writes it again for a
    # new version; the other ways to a window (naka update of a LARP, naka window) only when it is missing.
    $key = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Nakaniwa"
    if (-not $CalledBy -and (Test-Path $key)) { return }
    New-Item -Force $key | Out-Null
    $values = @{
        DisplayName = "Nakaniwa"; Publisher = "Nakaniwa (a Linux garden inside Windows)"
        DisplayVersion = "$(Get-Content (Join-Path $repo 'VERSION') -ErrorAction SilentlyContinue | Select-Object -First 1)".Trim()
        DisplayIcon = "$(Join-Path $env:LOCALAPPDATA 'Programs\Nakaniwa\Nakaniwa.exe'),0"
        InstallLocation = $repo; URLInfoAbout = "https://github.com/petishorus/nakaniwa"
        InstallDate = (Get-Date).ToString("yyyyMMdd")
        UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$([IO.Path]::GetFullPath($PSCommandPath))`" uninstall -Pause"
    }
    foreach ($k in $values.Keys) { New-ItemProperty -Force -Path $key -Name $k -Value $values[$k] | Out-Null }
    foreach ($k in "NoModify", "NoRepair") { New-ItemProperty -Force -Path $key -Name $k -Value 1 -PropertyType DWord | Out-Null }
}

function New-Window($box, $inst) {
    if (Test-LarpInside $inst.name) { throw "$($inst.name) is still LARP inside: naka update $($inst.name) first." }
    Set-WindowOf $box $inst
    Save-Box $box
    $w = $inst.window
    Stop-Window $w   # the build needs the file free
    $port = if ($inst.PSObject.Properties["port"]) { [int]$inst.port } else { 50600 }
    & (Join-Path $PSScriptRoot "build-viewer.ps1") -Full -Distro $inst.name -Name $w -Port $port
    Set-AppEntry
    Remove-LarpWindow (Get-LarpName $w)
    Remove-LarpRest   # its programs and its command, once no window of LARP is left
}

function Remove-Window([string]$w) {
    Stop-Window $w
    foreach ($f in (Get-ShortcutFiles $w) + (Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa\$w.exe")) {
        if (Test-Path $f) { Remove-Item -Force $f }
    }
}

function Set-UserPath([string]$dir, [bool]$wanted, [string]$key = "Environment") {
    # Add $dir to the user's PATH or take it away; $true if it changed. Written in the registry with
    # its kind: [Environment]::SetEnvironmentVariable would replace the %USERPROFILE%\... of the other
    # entries by what they are worth today.
    $k = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($key)
    try {
        $old = [string]$k.GetValue("Path", "", [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $kind = if ($k.GetValueNames() -contains "Path") { $k.GetValueKind("Path") } else { [Microsoft.Win32.RegistryValueKind]::ExpandString }
        $parts = @($old -split ';' | Where-Object { $_ })
        if (($parts -contains $dir) -eq $wanted) { return $false }
        $parts = if ($wanted) { $parts + $dir } else { @($parts | Where-Object { $_ -ne $dir }) }
        $k.SetValue("Path", ($parts -join ';'), $kind)
    } finally { $k.Close() }
    [Environment]::SetEnvironmentVariable("NAKA_PATH_CHANGED", $null, "User")   # tells Windows: new terminals see it
    return $true
}

function Remove-Instance($box, $inst) {
    $n = $inst.name
    Stop-Instance $n
    if ((Get-WslStates).ContainsKey($n)) {
        & wsl.exe --unregister $n | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "wsl --unregister $n failed." }
    }
    $dir = Join-Path (Join-Path $Home_ "instances") $n
    foreach ($d in $dir, (Join-Path $LarpHome "instances\$n")) { if (Test-Path $d) { Remove-Item -Recurse -Force $d } }
    Remove-Window (Get-WindowName $n)
    Remove-LarpWindow (Get-LarpName (Get-WindowName $n))
    $box.instances = @($box.instances | Where-Object { $_.name -ne $n })
    Save-Box $box
}

$box = Read-Box
switch ($Command) {
    "list" { Show-List $box }

    "check" {
        $inst = Get-Instance $box $Name
        Say "Health of $($inst.name)"
        if (-not (Test-Health $inst.name -StartHyprland:$Start)) { Warn "some checks failed"; exit 1 }
    }

    "backup" {
        $inst = Get-Instance $box $Name
        $b = New-Backup $box $inst "by hand"
        if ($b.good) { Remove-OldBackups $box $inst; Save-Box $box }
        Write-Host "`nBackup made. The Nakaniwa icon opens Nakaniwa again."
    }

    "update" {
        $inst = Get-Instance $box $Name
        $b = $null
        if ($NoBackup) { Warn "no backup before this update (-NoBackup): naka restore can only put back an older one" }
        else {
            $b = New-Backup $box $inst "before update"
            if (-not $b.good) { Confirm-Step "$($inst.name) was not healthy before the update. Update anyway?" }
        }
        if (Test-LarpInside $inst.name) { Stop-Instance $inst.name }   # nothing of LARP runs while it is converted
        Say "Update of $($inst.name): setup-wsl.sh"
        $setup = @("-d", $inst.name, "-e")
        if ($Language) { $setup += @("env", "NAKA_LANGUAGE=$(Get-Locale $Language)"); Set-NakaLanguage $Language }
        & wsl.exe @setup bash "$wslRepo/distros/arch/setup-wsl.sh"
        $ok = ($LASTEXITCODE -eq 0)
        if ($ok) {
            Say "Health of $($inst.name) after the update"
            $ok = Test-Health $inst.name -StartHyprland
        }
        if (-not $ok) {
            if ($b) {
                Write-Host "`nThe update failed. Your Nakaniwa from before it is saved in $($b.file)." -ForegroundColor Red
                Write-Host "Put it back with:  naka restore $($inst.name)"
            } else { Write-Host "`nThe update failed (no backup was made before it). Try again: naka update $($inst.name)" -ForegroundColor Red }
            Mark "fail update"
            exit 1
        }
        $inst.lastUpdate = (Now)
        if ($b) { Remove-OldBackups $box $inst }
        Save-Box $box
        if ($b) { Write-Host ("`nUpdate done. The backup from before it ({0:N1} GB, {1}) stays as the way back (naka restore)." -f ($b.bytes / 1GB), $b.file) }
        else { Write-Host "`nUpdate done." }
        # The window of LARP cannot open a converted instance: the new one at once (the installer builds it next)
        if (-not $CalledBy -and (Test-Path (Join-Path $LarpPrograms "$(Get-LarpName (Get-WindowName $inst.name)).exe"))) { New-Window $box $inst }
    }

    "restore" {
        $inst = Get-Instance $box $Name
        if ($From) {
            $full = [IO.Path]::GetFullPath($From)
            $b = $inst.backups | Where-Object { $_.file -eq $full } | Select-Object -First 1
            if (-not $b) { throw "$From is not a backup of $($inst.name) recorded in box.json." }
        } else {
            $b = $inst.backups | Where-Object { $_.good } | Sort-Object date -Descending | Select-Object -First 1
            if (-not $b) { throw "$($inst.name) has no good backup (naka list)." }
        }
        if (-not (Test-Path $b.file)) { throw "The backup file is missing: $($b.file)" }
        Say "Checking the backup of $($b.date) (sha256)"
        if ((Get-FileHash -Algorithm SHA256 $b.file).Hash.ToLower() -ne $b.sha256) { throw "The backup file changed since it was made (sha256): not used." }
        Write-Host "  ok"
        $target = if ($As) { $As } else { $inst.name }
        if ($As) {
            if ((Get-WslStates).ContainsKey($As)) { throw "A WSL instance named $As exists already." }
            $restoreTo = if (Get-InstanceLocation $inst) { Get-InstanceLocation $inst } else { $Home_ }
            Assert-FreeSpace $restoreTo (1.5 * $b.bytes) "the restored instance"
        } else {
            Confirm-Step "Replace $target by its backup of $($b.date)? What changed in it since then is lost (it is saved first)."
            New-Backup $box $inst "before restore" | Out-Null
            Say "Unregistering $target"
            Stop-Instance $target
            & wsl.exe --unregister $target | Out-Host
            if ($LASTEXITCODE -ne 0) { throw "wsl --unregister $target failed." }
        }
        $loc = Get-InstanceLocation $inst
        if ($loc) {
            $dir = Join-Path $loc $target
            if (Test-Path (Join-Path $dir "ext4.vhdx")) { throw "$dir\ext4.vhdx exists already (left by an earlier instance?): move it away, then try again." }
        } else {
            $dir = Join-Path (Join-Path $Home_ "instances") $target
            if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }   # left by an earlier import of this name, unregistered since
        }
        New-Item -ItemType Directory -Force $dir | Out-Null
        Say "Importing the backup as $target ($dir)"
        & wsl.exe --import $target $dir $b.file | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "wsl --import failed. The backup is untouched: $($b.file)" }
        if ($As) {
            $box.instances = @($box.instances) + [pscustomobject]@{ name = $As; distro = $inst.distro; since = (Now); origin = "restored from $($inst.name) $($b.date)"; lastUpdate = $null; backups = @(); location = $loc }
        } else {
            $inst.origin = "restored from $($b.date)"
        }
        Save-Box $box
        Say "Health of $target"
        if (-not (Test-Health $target)) { Warn "some checks failed after the restore" }
        if (Test-LarpInside $target) {
            Warn ("this backup is from LARP, before it was called Nakaniwa: " +
                  $(if ($As) { "naka update $target first" } else { "it opens as it was; naka update $target makes it Nakaniwa again" }))
        }
        if ($As) { Write-Host "`n$target is a copy of $($inst.name) as it was on $($b.date). Its window and icon: naka window $target" }
        else { Write-Host "`n$target is back to $($b.date)." }
    }

    "install" {
        $n = if ($Name) { $Name } else { "Nakaniwa-Arch" }
        if ($n -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw "Invalid instance name '$n'." }
        $states = Get-WslStates
        $inst = $box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
        if ($states.ContainsKey($n) -and -not $inst) { throw "$n exists in WSL but is not the Box's: choose another name." }
        $u = if ($User) { $User } else { Get-LinuxName $env:USERNAME }
        if (($u -cnotmatch '^[a-z_][a-z0-9_-]{0,31}$') -or ($SystemUsers -contains $u)) { throw "Invalid Linux user name '$u': pass -User <name>." }
        if ($states.ContainsKey($n) -and (Test-NoDisk $n)) {
            # Left by an install that failed half-way (e.g. virtualization off): registered, no disk.
            # Nothing is in it: unregister it and make it again.
            Warn "$n is registered in WSL but its disk is missing (an earlier install failed): making it again."
            & wsl.exe --unregister $n | Out-Host
            if ((Get-WslStates).ContainsKey($n)) { throw "wsl --unregister $n failed: run it yourself, then try again." }
            $states.Remove($n)
            if ($inst) { $inst.backups = @(); Save-Box $box }
        }
        $loc = ""
        if ($Location -and -not $states.ContainsKey($n)) {
            $loc = Resolve-Location $Location
            if (Test-Path (Join-Path (Join-Path $loc $n) "ext4.vhdx")) { throw "$loc\$n\ext4.vhdx exists already: choose another folder or name." }
            Assert-FreeSpace $loc 12GB "a new Nakaniwa (about 10 GB)"
        } elseif ($Location) { Warn "$n exists already: -Location is ignored (naka move $n -To $Location moves it)." }
        if (-not $states.ContainsKey($n)) {
            Say "Creating the WSL instance $n (Arch Linux)"
            $wslArgs = @("--install", "archlinux", "--name", $n, "--no-launch")
            if ($loc) {
                New-Item -ItemType Directory -Force $loc | Out-Null   # WSL makes <location>\<name> itself
                $wslArgs += @("--location", (Join-Path $loc $n))
                Write-Host "  in $(Join-Path $loc $n)"
            }
            Write-Host "  downloading Arch Linux (a minute or two)"
            # stdout only: with 2>&1, PowerShell 5.1 turns wsl.exe's stderr into errors that stop the script
            $said = @(& wsl.exe @wslArgs | ForEach-Object { "$_" -replace "`0", "" })
            $code = $LASTEXITCODE
            $said | Out-Host
            if (-not (Get-WslStates).ContainsKey($n)) {
                # WSL turned on a Windows feature it needs (Virtual Machine Platform): Windows must restart.
                # 3010 = ERROR_SUCCESS_REBOOT_REQUIRED; the text is in the language of Windows.
                if ($code -eq 3010 -or (($said -join " ") -match 'restart|reboot|red.{1,3}marr|neustart|riavvi|reinici')) {
                    Write-Host "`nWindows must restart to finish turning on WSL. Restart Windows, then run Install Nakaniwa again: it goes on from here." -ForegroundColor Yellow
                    Mark "need restart"
                    exit 3010
                }
                if (($said -join " ") -match 'HYPERV_NOT_INSTALLED|enablevirtualization|VIRTUALIZATION') {
                    Write-Host "`nWSL cannot start virtual machines on this PC: virtualization is off." -ForegroundColor Yellow
                    Write-Host "  1. In an administrator terminal: wsl --install --no-distribution, then restart Windows."
                    Write-Host "  2. Task Manager > Performance > CPU must say 'Virtualization: Enabled'. If it says Disabled,"
                    Write-Host "     turn it on in the BIOS/UEFI (restart, then F2/Del/F10): 'SVM Mode' on AMD, 'Intel VT-x' or"
                    Write-Host "     'Virtualization Technology' on Intel. Help: https://aka.ms/enablevirtualization"
                    Write-Host "  3. Run Install Nakaniwa again: it goes on from here."
                    Mark "fail virtualization"
                    exit 3010
                }
                throw "Could not create $n (see WSL's message above; if it does not know --name or --location, run wsl --update)."
            }
        }
        if (-not $inst) {
            # Owned from now on, so a failure below can be cleaned with naka remove
            $inst = [pscustomobject]@{ name = $n; distro = "arch"; since = (Now); origin = "installed"; lastUpdate = $null; backups = @(); location = $loc }
            $box.instances = @($box.instances) + $inst
            Save-Box $box
        }
        Say "System and user ($u)"
        $bootArgs = @("-d", $n, "-u", "root", "-e", "bash", "$wslRepo/distros/arch/bootstrap-root.sh", $u)
        if ($ArchiveDate) { $bootArgs += $ArchiveDate }
        & wsl.exe @bootArgs
        if ($LASTEXITCODE -ne 0) { throw "bootstrap-root.sh failed (see above). Try again: naka install $n" }
        & wsl.exe --terminate $n *> $null   # the default user and groups apply from the next start
        Say "Desktop (setup-wsl.sh, about 10 minutes the first time)"
        $setup = @("-d", $n, "-e")
        if ($PSBoundParameters.ContainsKey("Extensions")) { $setup += @("env", "NAKA_EXTENSIONS=$Extensions") }
        if ($Language) { $setup += @("env", "NAKA_LANGUAGE=$(Get-Locale $Language)"); Set-NakaLanguage $Language }
        $setup += @("bash", "$wslRepo/distros/arch/setup-wsl.sh")
        & wsl.exe @setup
        if ($LASTEXITCODE -ne 0) { throw "setup-wsl.sh failed (see above). Try again: naka install $n" }
        Say "Health of $n"
        if (-not (Test-Health $n -StartHyprland)) { Warn "some checks failed (naka check $n)" }
        $inst.lastUpdate = (Now)
        Save-Box $box
        Say "Window"
        New-Window $box $inst
    }

    "move" {
        $inst = Get-Instance $box $Name
        $n = $inst.name
        if (-not $To) { throw "Say where: naka move $n -To D:\Nakaniwa (the instance goes to D:\Nakaniwa\$n, its backups to D:\Nakaniwa\backups\$n)." }
        if (-not (Get-WslStates).ContainsKey($n)) { throw "$n is missing from WSL (naka list)." }
        $loc = Resolve-Location $To
        $dir = Join-Path $loc $n
        $base = Get-InstanceBase $n
        if ($base -and ([IO.Path]::GetFullPath($base).TrimEnd('\') -eq $dir)) {
            # Made there by hand (wsl --install --location): record it, so its backups go there too
            $inst | Add-Member -Force NoteProperty location $loc; Save-Box $box
            Write-Host "$n is in $dir already: its backups now go to $(Get-BackupDir $box $inst)."; break
        }
        if (Test-Path (Join-Path $dir "ext4.vhdx")) { throw "$dir\ext4.vhdx exists already: choose another folder." }
        $bytes = Get-InstanceDiskBytes $n
        $olds = @($inst.backups | Where-Object { Test-Path $_.file })
        $bbytes = 0; foreach ($b in $olds) { $bbytes += $b.bytes }
        $sameDrive = $base -and ([IO.Path]::GetPathRoot($base) -eq [IO.Path]::GetPathRoot($dir))
        if (-not $sameDrive) { Assert-FreeSpace $loc (1.1 * ($bytes + $bbytes) + 1GB) ("{0} and its backups" -f $n) }
        Confirm-Step ("Move {0} ({1:N1} GB) to {2}, and its {3} backup(s) ({4:N1} GB) to {5}? The Nakaniwa window closes; it takes a few minutes." -f $n, ($bytes / 1GB), $dir, $olds.Count, ($bbytes / 1GB), (Join-Path (Join-Path $loc "backups") $n))
        Say "Moving $n to $dir"
        Stop-Instance $n
        Clear-DiskHold $n
        New-Item -ItemType Directory -Force $loc | Out-Null   # WSL makes $dir itself
        & wsl.exe --manage $n --move $dir | Out-Host
        if ($LASTEXITCODE -ne 0) {
            if ((Test-Path $dir) -and -not (Get-ChildItem -Force $dir)) { Remove-Item -Force $dir }   # WSL made it first
            throw "wsl --manage $n --move failed: $n stays where it was ($base). WSL says why above; if it does not know --move, it is older than 2.4: wsl --update."
        }
        $was = Get-InstanceLocation $inst
        $inst | Add-Member -Force NoteProperty location $loc
        Save-Box $box
        Move-SwapFile $was $loc
        if ($olds.Count) {
            $bdir = Get-BackupDir $box $inst
            Say "Moving the backups of $n to $bdir"
            New-Item -ItemType Directory -Force $bdir | Out-Null
            foreach ($b in $olds) {
                $f = Join-Path $bdir (Split-Path $b.file -Leaf)
                Move-Item -Force $b.file $f
                $b.file = $f
                Save-Box $box   # after each file: box.json always says where every backup is
            }
        }
        Write-Host "`n$n is now in $dir. The Nakaniwa icon opens it as before."
    }

    "remove" {
        if (-not $Name) { throw "Name the instance to remove: naka remove <name>." }
        $inst = Get-Instance $box $Name
        Confirm-Step "Unregister $Name? Everything in it is deleted (its backups are kept)."
        Remove-Instance $box $inst
        Remove-LarpRest
        $left = @($inst.backups | Where-Object { Test-Path $_.file })
        Write-Host "`n$Name removed."
        if ($left.Count) { Write-Host "Its backups stay in $(Split-Path $left[0].file) (delete them by hand when you no longer want them)." }
    }

    "report" {
        & (Join-Path $PSScriptRoot "report.ps1") -Distro $Name
    }

    "window" {
        $inst = Get-Instance $box $Name
        New-Window $box $inst
    }

    "uninstall" {
        $names = @($box.instances | ForEach-Object { $_.name })
        $what = if ($names.Count) { "the instances $($names -join ', ') are unregistered and everything in them deleted" } else { "no instance to remove" }
        Confirm-Step "Remove Nakaniwa from Windows? $what; the windows, shortcuts and the naka command go too. Backups are kept. Continue?"
        $kept = @($box.instances | ForEach-Object { $_.backups } | Where-Object { $_.file -and (Test-Path $_.file) } | ForEach-Object { Split-Path $_.file } | Select-Object -Unique)
        try {
            foreach ($i in @($box.instances)) {
                Say "Removing $($i.name)"
                $was = Get-InstanceLocation $i
                Remove-Instance $box $i
                Move-SwapFile $was ""
            }
        }
        catch {
            if (-not $Pause) { throw }
            Write-Host "$_" -ForegroundColor Red; [void](Read-Host "Press Enter to close"); exit 1
        }
        Remove-Window "Nakaniwa"
        Remove-LarpWindow "LARP"
        Remove-LarpRest
        $bin = Join-Path $Home_ "bin"
        [void](Set-UserPath $bin $false)
        $progs = Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa"
        foreach ($d in $progs, (Join-Path $Home_ "instances")) { if ((Test-Path $d) -and -not (Get-ChildItem -Force $d)) { Remove-Item -Force $d } }
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue (Join-Path $Home_ "setup")     # what Nakaniwa Setup unpacked
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Nakaniwa"
        # naka.cmd, which may have started this script, and the installed copy it runs from: deleted once
        # cmd and PowerShell have let them go
        $app = Join-Path $Home_ "app"
        $later = @($bin) + $(if ($repo -eq [IO.Path]::GetFullPath($app)) { $app }) | Where-Object { $_ -and (Test-Path $_) }
        if ($later) {
            $rm = ($later | ForEach-Object { "rmdir /s /q `"$_`"" }) -join " & "
            Start-Process -WindowStyle Hidden cmd.exe -ArgumentList "/c", "ping -n 4 127.0.0.1 >nul & $rm"
        }
        Write-Host "`nNakaniwa removed. Kept, to delete by hand when you no longer want them:"
        foreach ($d in $kept) { Write-Host "  backups: $d" }
        Write-Host "  logs and settings: $Home_"
        if ($Pause) { [void](Read-Host "Press Enter to close") }
    }

    "ext" {
        # naka ext list|check [instance]; naka ext install|remove <extension> [instance]
        $sub = $Name
        if ($sub -in @("install", "remove")) {
            if (-not $Arg2) { throw "Name the extension: naka ext $sub <extension> [instance] (naka ext list)." }
            $exts = @($Arg2); $inst = Get-Instance $box $Arg3
        } elseif ($sub -in @("list", "check")) {
            $exts = @(); $inst = Get-Instance $box $Arg2
        } else { throw "naka ext list | check | install <extension> | remove <extension>  [instance]" }
        if (-not ((Get-WslStates).ContainsKey($inst.name))) { throw "$($inst.name) is missing from WSL (naka list)." }
        Say "Extensions of $($inst.name): $sub $($exts -join ' ')"
        & wsl.exe -d $inst.name --cd "~" -- ./.local/bin/naka-ext $sub @exts
        if ($LASTEXITCODE -eq 127) { throw "naka-ext is not in $($inst.name) yet: naka update $($inst.name) first." }
        if ($LASTEXITCODE -ne 0) { exit 1 }
    }

    "path" {
        # naka.cmd calls this script; its folder goes on the user's PATH (the installer runs this)
        $bin = Join-Path $Home_ "bin"
        New-Item -ItemType Directory -Force $bin | Out-Null
        # The installed copy is found from naka.cmd's own folder: no account name (Jérôme) in the file,
        # which cmd reads in the console's code page. A checkout elsewhere: its path, in that code page.
        $me = [IO.Path]::GetFullPath($PSCommandPath)
        if ($me.StartsWith("$Home_\", [StringComparison]::OrdinalIgnoreCase)) { $me = "%~dp0..\" + $me.Substring($Home_.Length + 1) }
        $cmd = "@powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$me`" %*`r`n"
        # nakaniwa is the same command in full, larp its name until 2.6.0
        foreach ($c in "naka", "nakaniwa", "larp") {
            [IO.File]::WriteAllText((Join-Path $bin "$c.cmd"), $cmd, [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage))
        }
        [void](Set-UserPath (Join-Path $LarpHome "bin") $false)   # larp is this command from now on
        if (Set-UserPath $bin $true) { Write-Host "$bin added to your PATH: open a new terminal, then type naka list." }
        else { Write-Host "naka is ready (open a new terminal if it is not found)." }
    }

    default {
        if ($Command -notin @("help", "-h", "--help", "/?")) { throw "naka has no command '$Command': naka help lists them." }
        $head = @(Get-Content $PSCommandPath -Encoding UTF8); $end = [array]::FindIndex($head, [Predicate[string]] { param($l) $l -notmatch '^#' }); $head[0..($end - 1)] | ForEach-Object { $_ -replace '^# ?', '' }
    }
}
# Success: callers (install.ps1, naka.cmd) read the exit code, and the last wsl.exe call may have
# failed harmlessly (wsl -l -v exits non-zero on a PC without any WSL distro yet)
exit 0
