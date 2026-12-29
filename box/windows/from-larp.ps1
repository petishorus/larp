# Nakaniwa was called LARP until 2.6.0 (decision 0024): what it left on a PC, and how it is taken over.
# Dot-sourced by naka.ps1 and install.ps1; the only Windows script that knows the old folders.
#   box.json, language, window place   copied to %LOCALAPPDATA%\Nakaniwa the first time naka runs
#   LARP.exe, its shortcuts            removed when the instance's new window is built (New-Window)
#   app, bin (PATH), Uninstall\LARP    removed once no window of LARP is left; until then LARP still works
#   instances, backups                 stay where they are: WSL and box.json know their full paths
$LarpHome = Join-Path $env:LOCALAPPDATA "LARP"
$LarpPrograms = Join-Path $env:LOCALAPPDATA "Programs\LARP"

function Get-LarpName([string]$window) { return ($window -replace '^Nakaniwa', 'LARP') }

function Copy-LarpBox([string]$to) {
    $new = Join-Path $to "box.json"; $old = Join-Path $LarpHome "box.json"
    if ((Test-Path $new) -or -not (Test-Path $old)) { return }
    New-Item -ItemType Directory -Force $to | Out-Null
    foreach ($f in "language", "full-wsl-window.txt") {
        $p = Join-Path $LarpHome $f
        if ((Test-Path $p) -and -not (Test-Path (Join-Path $to $f))) { Copy-Item $p $to }
    }
    $box = Get-Content $old -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($i in @($box.instances | Where-Object { $_ })) {
        if ($i.PSObject.Properties["window"] -and $i.window) { $i.window = $i.window -replace '^LARP', 'Nakaniwa' }
    }
    # New backups go to the new folder; the ones already made keep their paths
    if ($box.backupDir -eq (Join-Path $LarpHome "backups")) { $box.backupDir = Join-Path $to "backups" }
    $tmp = "$new.tmp"
    [IO.File]::WriteAllText($tmp, ($box | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding $false))
    Move-Item -Force $tmp $new   # last: once it is there, nothing is copied again
}

function Test-LarpInside([string]$n) {
    # True when the instance still has LARP's folders (not converted by setup-wsl.sh yet)
    $ErrorActionPreference = "Continue"   # PowerShell 5.1 stops on a line wsl.exe writes to stderr
    & wsl.exe -d $n -e sh -c 'test -d ~/.local/share/wsl-desktop && test ! -d ~/.local/share/nakaniwa' *> $null
    return ($LASTEXITCODE -eq 0)
}

function Remove-LarpWindow([string]$w) {
    # The window of LARP for one instance: its program, and the shortcuts that open it (no others)
    $exe = Join-Path $LarpPrograms "$w.exe"
    if (Test-Path $exe) {
        Get-Process -Name $w -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | Stop-Process -Force
        for ($i = 0; $i -lt 20 -and (Test-Path $exe); $i++) {
            Remove-Item -Force $exe -ErrorAction SilentlyContinue
            if (Test-Path $exe) { Start-Sleep -Milliseconds 250 }
        }
    }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($folder in [Environment]::GetFolderPath("Programs"), [Environment]::GetFolderPath("Desktop")) {
        $lnk = Join-Path $folder "$w.lnk"
        if ((Test-Path $lnk) -and $shell.CreateShortcut($lnk).TargetPath -eq $exe) { Remove-Item -Force $lnk -ErrorAction SilentlyContinue }
    }
}

function Remove-LarpRest {
    # LARP's programs, its command and its entry in Windows' apps. Not while an instance still opens in a window of
    # LARP: that window runs its scripts from here.
    if (-not (Test-Path $LarpHome) -and -not (Test-Path $LarpPrograms)) { return }
    [void](Set-UserPath (Join-Path $LarpHome "bin") $false)
    $key = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\LARP"
    $from = "$((Get-ItemProperty $key -ErrorAction SilentlyContinue).UninstallString)"
    # The entry of the installed copy, or one whose script is gone (-Dev); not the entry of another LARP
    if (($from.IndexOf("$LarpHome\", [StringComparison]::OrdinalIgnoreCase) -ge 0) -or ($from -match '-File "([^"]+)"' -and -not (Test-Path $Matches[1]))) {
        Remove-Item -Recurse -Force $key -ErrorAction SilentlyContinue
    }
    if (Get-ChildItem $LarpPrograms -Filter "LARP*.exe" -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin @("LARP Full.exe", "LARP Full WSL.exe", "LarpView.exe") }) { return }
    foreach ($d in "app", "app.new", "app.old", "bin", "setup") {
        $p = Join-Path $LarpHome $d
        if (Test-Path $p) { Remove-Item -Recurse -Force $p -ErrorAction SilentlyContinue }
    }
    foreach ($f in "box.json", "language", "full-wsl-window.txt") { Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $LarpHome $f) }
    Get-ChildItem $LarpHome -Filter "*.log" -File -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    $inside = @(Get-ChildItem -Directory (Join-Path $LarpHome "instances"), (Join-Path $LarpHome "backups") -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
    foreach ($d in $inside + @((Join-Path $LarpHome "instances"), (Join-Path $LarpHome "backups"), $LarpHome, $LarpPrograms)) {
        if ((Test-Path $d) -and -not (Get-ChildItem -Force $d)) { Remove-Item -Force $d -ErrorAction SilentlyContinue }
    }
}
