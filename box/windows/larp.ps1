# LARP Box manager v0 (decision 0017, step 5): the WSL instances the Box owns, their backups.
#   larp list                         the Box's instances, their state and backups
#   larp check   [name] [-Start]      health of an instance (box/linux/health.sh)
#   larp backup  [name]               stop the instance, export it (.tar) and record its sha256
#   larp update  [name]               backup, then apply the repository (setup-wsl.sh), then check;
#                                     the backup is kept as the way back
#   larp restore [name] [-From file]  put the last good backup back (asks first; the current state
#                [-As newname]        is saved before); -As imports it as a new instance instead
#   larp install [name]               create an Arch instance (default LARP-Arch), own it, give it
#                [-User u] [-ArchiveDate YYYY/MM/DD] [-Extensions "ricing"]   its window
#   larp remove  name                 unregister an instance of the Box and its window (asks first;
#                                     backups kept)
#   larp window  [name]               build the instance's window (LARP.exe) and its shortcuts again
#   larp ext list|check [name]        the extensions of an instance (larp-ext inside it)
#   larp ext install|remove ext [name]  add or take away an extension (e.g. ricing)
#   larp path                         make `larp` a command: %LOCALAPPDATA%\LARP\bin\larp.cmd, on your PATH
#   larp uninstall                    remove LARP from Windows: every instance of the Box, windows,
#                                     shortcuts, `larp`, the installed copy (asks first; backups kept)
# [name] defaults to the Box's default instance (the first one: LARP-Full-WSL adopted as it is, or
# LARP-Arch). -Yes answers the questions. Only instances listed in %LOCALAPPDATA%\LARP\box.json are
# ever touched: the owner's other distros (e.g. Ubuntu) never are. State and backups:
# %LOCALAPPDATA%\LARP\. The one-click installer (install.ps1) runs install / update, window, path.
param(
    [Parameter(Position = 0)][string]$Command = "help",
    [Parameter(Position = 1)][string]$Name = "",
    [Parameter(Position = 2)][string]$Arg2 = "",
    [Parameter(Position = 3)][string]$Arg3 = "",
    [string]$From = "", [string]$As = "", [switch]$Start, [switch]$Yes,
    [string]$User = "", [string]$ArchiveDate = "", [string]$Extensions = ""
)
$ErrorActionPreference = "Stop"
$Home_ = Join-Path $env:LOCALAPPDATA "LARP"
$BoxFile = Join-Path $Home_ "box.json"
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$wslRepo = "/mnt/" + $repo.Substring(0, 1).ToLower() + $repo.Substring(2).Replace([char]92, [char]47)
$Known = @("LARP-Full-WSL", "LARP-Arch")   # instances the Box adopts as they are (record 0010)

function Say([string]$m) { Write-Host "`n==> $m" -ForegroundColor Cyan }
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
    if (Test-Path $BoxFile) { $box = Get-Content $BoxFile -Raw -Encoding UTF8 | ConvertFrom-Json }
    if (-not $box) { $box = [pscustomobject]@{ version = 1; backupDir = (Join-Path $Home_ "backups"); keep = 1; instances = @() } }
    $box.instances = @($box.instances | Where-Object { $_ })
    foreach ($i in $box.instances) { $i.backups = @($i.backups | Where-Object { $_ }) }
    # Adopt the LARP instances made before the Box existed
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
        if (-not $n) { throw "The Box has no instance yet: larp install." }
    }
    $i = $box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
    if (-not $i) { throw "'$n' is not an instance of the Box (larp list). The Box never touches other WSL distros." }
    return $i
}

function Confirm-Step([string]$question) {
    if ($Yes) { return }
    $a = Read-Host "$question [y/N]"
    if ($a -notmatch '^(y|yes|o|oui)$') { throw "Stopped, nothing changed." }
}

function Get-WindowName([string]$n) {
    # The window of an instance: "LARP" for the default one (instances from before the installer
    # have no record of it), "LARP <short name>" for the others (larp install)
    $i = $script:box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
    if ($i -and $i.PSObject.Properties["window"] -and $i.window) { return $i.window }
    return "LARP"
}

function Stop-Instance([string]$n) {
    # The LARP window reconnects (and so restarts the instance): close it first (this instance's only)
    $names = @(Get-WindowName $n); if ($names[0] -eq "LARP") { $names += "LARP Full WSL" }
    $win = Get-Process -Name $names -ErrorAction SilentlyContinue
    if ($win) { $win | Stop-Process -Force; $win | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }
    & wsl.exe --terminate $n *> $null
}

function Test-Health([string]$n, [switch]$StartHyprland) {
    $a = @("-d", $n, "--", "bash", "$wslRepo/box/linux/health.sh")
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
    if ($states[$n] -eq "Running") { Confirm-Step "$n is running: it will be stopped and the LARP window closed (save your work in it). Continue?" }
    Say "Health of $n before the backup"
    $good = Test-Health $n
    if (-not $good) { Warn "some checks failed: the backup is kept, but not counted as a good state" }
    $dir = Join-Path $box.backupDir $n
    New-Item -ItemType Directory -Force $dir | Out-Null
    $drive = (Get-Item $dir).PSDrive
    $need = 1.2 * (Get-InstanceDiskBytes $n)
    if ($drive -and $drive.Free -lt $need) { throw ("Not enough space on {0}: for {1:N1} GB free, about {2:N1} GB needed." -f $drive.Name, ($drive.Free / 1GB), ($need / 1GB)) }
    $file = Join-Path $dir ((Get-Date).ToString("yyyyMMdd-HHmmss") + ".tar")
    Say "Backup of $n ($reason) -> $file"
    Stop-Instance $n
    # A tar, not a .vhdx: the WSL VM keeps a stopped instance's disk attached, so --format vhd fails
    # (ERROR_SHARING_VIOLATION) until wsl --shutdown, which would stop the owner's other distros too.
    & wsl.exe --export $n $file | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $file)) { throw "wsl --export failed: no backup made." }
    Write-Host "  sha256…"
    $hash = (Get-FileHash -Algorithm SHA256 $file).Hash.ToLower()
    $b = [pscustomobject]@{ date = (Now); file = $file; bytes = (Get-Item $file).Length; sha256 = $hash; reason = $reason; good = $good }
    $inst.backups = @($inst.backups) + $b
    Save-Box $box
    Write-Host ("  done: {0:N1} GB" -f ($b.bytes / 1GB))
    return $b
}

function Get-InstanceDiskBytes([string]$n) {
    foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
        $p = Get-ItemProperty $k.PSPath
        if ($p.DistributionName -eq $n) {
            $v = Join-Path ($p.BasePath -replace '^\\\\\?\\', '') "ext4.vhdx"
            if (Test-Path $v) { return (Get-Item $v).Length }
        }
    }
    return 0
}

function Show-List($box) {
    $states = Get-WslStates
    Say "Instances of the Box ($BoxFile)"
    if (-not $box.instances.Count) { Write-Host "  none (larp install)" }
    foreach ($i in $box.instances) {
        $st = $states[$i.name]; if (-not $st) { $st = "missing from WSL" }
        Write-Host ("  {0,-16} {1,-6} {2,-10} {3}, since {4}" -f $i.name, $i.distro, $st, $i.origin, $i.since)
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
    # The first instance with a window gets "LARP" and the port 50600; the others "LARP <name>"
    # (LARP-Arch -> "LARP Arch") and their own port, so their windows can be open at the same time
    if ($inst.PSObject.Properties["window"] -and $inst.window) { return }
    $others = @($box.instances | Where-Object { $_.name -ne $inst.name })
    $taken = @($others | ForEach-Object { Get-WindowName $_.name })
    $ports = @($others | Where-Object { $_.PSObject.Properties["port"] } | ForEach-Object { [int]$_.port })
    if ($taken -notcontains "LARP") { $w = "LARP"; $p = 50600 }
    else {
        $w = "LARP " + ($inst.name -replace '^LARP-', '')
        $p = 50610; while (($ports -contains $p) -or $p -eq 50600) { $p += 10 }
    }
    $inst | Add-Member -Force NoteProperty window $w
    $inst | Add-Member -Force NoteProperty port $p
}

function Get-ShortcutFiles([string]$w) {
    return @((Join-Path ([Environment]::GetFolderPath("Programs")) "$w.lnk"),
             (Join-Path ([Environment]::GetFolderPath("Desktop")) "$w.lnk"))
}

function New-Window($box, $inst) {
    Set-WindowOf $box $inst
    Save-Box $box
    $w = $inst.window
    $open = Get-Process -Name $w -ErrorAction SilentlyContinue
    if ($open) { $open | Stop-Process -Force; $open | Wait-Process -Timeout 10 -ErrorAction SilentlyContinue }   # the build needs the file free
    $port = if ($inst.PSObject.Properties["port"]) { [int]$inst.port } else { 50600 }
    & (Join-Path $PSScriptRoot "build-viewer.ps1") -Full -Distro $inst.name -Name $w -Port $port
}

function Remove-Window([string]$w) {
    Get-Process -Name $w -ErrorAction SilentlyContinue | Stop-Process -Force
    foreach ($f in (Get-ShortcutFiles $w) + (Join-Path $env:LOCALAPPDATA "Programs\LARP\$w.exe")) {
        if (Test-Path $f) { Remove-Item -Force $f }
    }
}

function Remove-Instance($box, $inst) {
    $n = $inst.name
    Stop-Instance $n
    if ((Get-WslStates).ContainsKey($n)) {
        & wsl.exe --unregister $n | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "wsl --unregister $n failed." }
    }
    $dir = Join-Path (Join-Path $Home_ "instances") $n
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
    Remove-Window (Get-WindowName $n)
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
        Write-Host "`nBackup made. The LARP icon opens LARP again."
    }

    "update" {
        $inst = Get-Instance $box $Name
        $b = New-Backup $box $inst "before update"
        if (-not $b.good) { Confirm-Step "$($inst.name) was not healthy before the update. Update anyway?" }
        Say "Update of $($inst.name): setup-wsl.sh"
        & wsl.exe -d $inst.name -- bash "$wslRepo/distros/arch/setup-wsl.sh"
        $ok = ($LASTEXITCODE -eq 0)
        if ($ok) {
            Say "Health of $($inst.name) after the update"
            $ok = Test-Health $inst.name -StartHyprland
        }
        if (-not $ok) {
            Write-Host "`nThe update failed. Your LARP from before it is saved in $($b.file)." -ForegroundColor Red
            Write-Host "Put it back with:  larp restore $($inst.name)"
            exit 1
        }
        $inst.lastUpdate = (Now)
        Remove-OldBackups $box $inst
        Save-Box $box
        Write-Host "`nUpdate done. The backup from before it stays as the way back (larp restore)."
    }

    "restore" {
        $inst = Get-Instance $box $Name
        if ($From) {
            $full = [IO.Path]::GetFullPath($From)
            $b = $inst.backups | Where-Object { $_.file -eq $full } | Select-Object -First 1
            if (-not $b) { throw "$From is not a backup of $($inst.name) recorded in box.json." }
        } else {
            $b = $inst.backups | Where-Object { $_.good } | Sort-Object date -Descending | Select-Object -First 1
            if (-not $b) { throw "$($inst.name) has no good backup (larp list)." }
        }
        if (-not (Test-Path $b.file)) { throw "The backup file is missing: $($b.file)" }
        Say "Checking the backup of $($b.date) (sha256)"
        if ((Get-FileHash -Algorithm SHA256 $b.file).Hash.ToLower() -ne $b.sha256) { throw "The backup file changed since it was made (sha256): not used." }
        Write-Host "  ok"
        $target = if ($As) { $As } else { $inst.name }
        if ($As) {
            if ((Get-WslStates).ContainsKey($As)) { throw "A WSL instance named $As exists already." }
        } else {
            Confirm-Step "Replace $target by its backup of $($b.date)? What changed in it since then is lost (it is saved first)."
            New-Backup $box $inst "before restore" | Out-Null
            Say "Unregistering $target"
            Stop-Instance $target
            & wsl.exe --unregister $target | Out-Host
            if ($LASTEXITCODE -ne 0) { throw "wsl --unregister $target failed." }
        }
        $dir = Join-Path (Join-Path $Home_ "instances") $target
        if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }   # left by an earlier import of this name, unregistered since
        New-Item -ItemType Directory -Force $dir | Out-Null
        Say "Importing the backup as $target ($dir)"
        & wsl.exe --import $target $dir $b.file | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "wsl --import failed. The backup is untouched: $($b.file)" }
        if ($As) {
            $box.instances = @($box.instances) + [pscustomobject]@{ name = $As; distro = $inst.distro; since = (Now); origin = "restored from $($inst.name) $($b.date)"; lastUpdate = $null; backups = @() }
        } else {
            $inst.origin = "restored from $($b.date)"
        }
        Save-Box $box
        Say "Health of $target"
        if (-not (Test-Health $target)) { Warn "some checks failed after the restore" }
        Write-Host "`n$target is back to $($b.date)."
    }

    "install" {
        $n = if ($Name) { $Name } else { "LARP-Arch" }
        if ($n -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw "Invalid instance name '$n'." }
        $states = Get-WslStates
        $inst = $box.instances | Where-Object { $_.name -eq $n } | Select-Object -First 1
        if ($states.ContainsKey($n) -and -not $inst) { throw "$n exists in WSL but is not the Box's: choose another name." }
        $u = if ($User) { $User } else { $env:USERNAME.ToLower() -replace '[^a-z0-9_-]', '' }
        if ($u -notmatch '^[a-z_][a-z0-9_-]*$') { throw "Invalid Linux user name '$u': pass -User <name>." }
        if (-not $states.ContainsKey($n)) {
            Say "Creating the WSL instance $n (Arch Linux)"
            & wsl.exe --install archlinux --name $n --no-launch | Out-Host
            if (-not (Get-WslStates).ContainsKey($n)) { throw "Could not create $n (WSL 2.4 or later is needed for --name: wsl --update)." }
        }
        if (-not $inst) {
            # Owned from now on, so a failure below can be cleaned with larp remove
            $inst = [pscustomobject]@{ name = $n; distro = "arch"; since = (Now); origin = "installed"; lastUpdate = $null; backups = @() }
            $box.instances = @($box.instances) + $inst
            Save-Box $box
        }
        Say "System and user ($u)"
        $bootArgs = @("-d", $n, "-u", "root", "--", "bash", "$wslRepo/distros/arch/bootstrap-root.sh", $u)
        if ($ArchiveDate) { $bootArgs += $ArchiveDate }
        & wsl.exe @bootArgs
        if ($LASTEXITCODE -ne 0) { throw "bootstrap-root.sh failed (see above). Try again: larp install $n" }
        & wsl.exe --terminate $n *> $null   # the default user and groups apply from the next start
        Say "Desktop (setup-wsl.sh, about 10 minutes the first time)"
        $setup = @("-d", $n, "--")
        if ($PSBoundParameters.ContainsKey("Extensions")) { $setup += @("env", "LARP_EXTENSIONS=$Extensions") }
        $setup += @("bash", "$wslRepo/distros/arch/setup-wsl.sh")
        & wsl.exe @setup
        if ($LASTEXITCODE -ne 0) { throw "setup-wsl.sh failed (see above). Try again: larp install $n" }
        Say "Health of $n"
        if (-not (Test-Health $n -StartHyprland)) { Warn "some checks failed (larp check $n)" }
        $inst.lastUpdate = (Now)
        Save-Box $box
        Say "Window"
        New-Window $box $inst
    }

    "remove" {
        if (-not $Name) { throw "Name the instance to remove: larp remove <name>." }
        $inst = Get-Instance $box $Name
        Confirm-Step "Unregister $Name? Everything in it is deleted (its backups are kept)."
        Remove-Instance $box $inst
        $left = @($inst.backups | Where-Object { Test-Path $_.file })
        Write-Host "`n$Name removed."
        if ($left.Count) { Write-Host "Its backups stay in $(Split-Path $left[0].file) (delete them by hand when you no longer want them)." }
    }

    "window" {
        $inst = Get-Instance $box $Name
        New-Window $box $inst
    }

    "uninstall" {
        $names = @($box.instances | ForEach-Object { $_.name })
        $what = if ($names.Count) { "the instances $($names -join ', ') are unregistered and everything in them deleted" } else { "no instance to remove" }
        Confirm-Step "Remove LARP from Windows? $what; the windows, shortcuts and the larp command go too. Backups are kept in $($box.backupDir). Continue?"
        foreach ($i in @($box.instances)) { Say "Removing $($i.name)"; Remove-Instance $box $i }
        Remove-Window "LARP"
        $bin = Join-Path $Home_ "bin"
        $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
        if ($userPath -and (($userPath -split ';') -contains $bin)) {
            [Environment]::SetEnvironmentVariable("Path", ((@($userPath -split ';') | Where-Object { $_ -and $_ -ne $bin }) -join ';'), "User")
        }
        if (Test-Path $bin) { Remove-Item -Recurse -Force $bin }
        $progs = Join-Path $env:LOCALAPPDATA "Programs\LARP"
        if ((Test-Path $progs) -and -not (Get-ChildItem $progs)) { Remove-Item -Force $progs }
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\LARP"
        $app = Join-Path $Home_ "app"
        if ($repo -eq [IO.Path]::GetFullPath($app)) {
            # This script runs from the installed copy: delete it once PowerShell has let it go
            Start-Process -WindowStyle Hidden cmd.exe -ArgumentList "/c", "ping -n 4 127.0.0.1 >nul & rmdir /s /q `"$app`""
        }
        Write-Host "`nLARP removed. Kept: its backups and box.json in $Home_ (delete that folder by hand to remove them)."
    }

    "ext" {
        # larp ext list|check [instance]; larp ext install|remove <extension> [instance]
        $sub = $Name
        if ($sub -in @("install", "remove")) {
            if (-not $Arg2) { throw "Name the extension: larp ext $sub <extension> [instance] (larp ext list)." }
            $exts = @($Arg2); $inst = Get-Instance $box $Arg3
        } elseif ($sub -in @("list", "check")) {
            $exts = @(); $inst = Get-Instance $box $Arg2
        } else { throw "larp ext list | check | install <extension> | remove <extension>  [instance]" }
        if (-not ((Get-WslStates).ContainsKey($inst.name))) { throw "$($inst.name) is missing from WSL (larp list)." }
        Say "Extensions of $($inst.name): $sub $($exts -join ' ')"
        & wsl.exe -d $inst.name --cd "~" -- ./.local/bin/larp-ext $sub @exts
        if ($LASTEXITCODE -eq 127) { throw "larp-ext is not in $($inst.name) yet: larp update $($inst.name) first." }
        if ($LASTEXITCODE -ne 0) { exit 1 }
    }

    "path" {
        # larp.cmd calls this script; its folder goes on the user's PATH (the installer runs this)
        $bin = Join-Path $Home_ "bin"
        New-Item -ItemType Directory -Force $bin | Out-Null
        $cmd = "@powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" %*`r`n"
        [IO.File]::WriteAllText((Join-Path $bin "larp.cmd"), $cmd, (New-Object Text.ASCIIEncoding))
        $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
        if (-not (($userPath -split ';') -contains $bin)) {
            [Environment]::SetEnvironmentVariable("Path", (($userPath.TrimEnd(';') + ";" + $bin).TrimStart(';')), "User")
            Write-Host "$bin added to your PATH: open a new terminal, then type larp list."
        } else { Write-Host "larp is ready (open a new terminal if it is not found)." }
    }

    default {        $head = @(Get-Content $PSCommandPath -Encoding UTF8); $end = [array]::FindIndex($head, [Predicate[string]] { param($l) $l -notmatch '^#' }); $head[0..($end - 1)] | ForEach-Object { $_ -replace '^# ?', '' }
    }
}
