# Nakaniwa report: gathers what is needed to see why Nakaniwa does not start, into one text file on the
# Desktop (Nakaniwa-report.txt), to send to whoever helps you. It only reads: nothing is changed.
#   naka report [name]   (or: powershell -ExecutionPolicy Bypass -File box\windows\report.ps1 [-Distro n])
param([string]$Distro = "")
$ErrorActionPreference = "Continue"
$out = Join-Path ([Environment]::GetFolderPath("Desktop")) "Nakaniwa-report.txt"
$Home_ = Join-Path $env:LOCALAPPDATA "Nakaniwa"
$sb = New-Object Text.StringBuilder
function Add([string]$t) { [void]$sb.AppendLine($t) }
function Head([string]$t) { Add ""; Add "===== $t ====="; Write-Host "  $t" }
function Run([string]$exe, [string]$a, [int]$sec = 60) {
    # A command with a time limit: a stuck WSL must not stop the report
    $o = [IO.Path]::GetTempFileName(); $e = [IO.Path]::GetTempFileName()
    try {
        $p = Start-Process -FilePath $exe -ArgumentList $a -NoNewWindow -PassThru -RedirectStandardOutput $o -RedirectStandardError $e
        if (-not $p.WaitForExit($sec * 1000)) { try { $p.Kill() } catch { }; Add "(stopped after $sec s: no answer)" }
        foreach ($f in $o, $e) {
            $b = [IO.File]::ReadAllBytes($f)
            if ($b.Length -gt 1 -and $b[1] -eq 0) { Add ([Text.Encoding]::Unicode.GetString($b)) } else { Add ([Text.Encoding]::UTF8.GetString($b)) }
        }
    } catch { Add "(failed: $($_.Exception.Message))" }
    finally { Remove-Item -Force $o, $e -ErrorAction SilentlyContinue }
}
# A part that fails is a line of the report: the others follow, and the file is always written
trap { Add "(failed: $($_.Exception.Message))"; continue }

Write-Host "Nakaniwa report -> $out"
Head "Date"; Add (Get-Date).ToString("s")
Head "Windows"
try {
    $os = Get-CimInstance Win32_OperatingSystem
    Add "$($os.Caption) $($os.Version) build $($os.BuildNumber), RAM $([math]::Round($os.TotalVisibleMemorySize / 1MB, 1)) GB"
    $cs = Get-CimInstance Win32_ComputerSystem
    Add "Hypervisor present: $($cs.HypervisorPresent)"
    foreach ($c in Get-CimInstance Win32_Processor) { Add "CPU: $($c.Name), virtualization in firmware: $($c.VirtualizationFirmwareEnabled)" }
    foreach ($g in Get-CimInstance Win32_VideoController) { Add "GPU: $($g.Name), driver $($g.DriverVersion) ($($g.DriverDate))" }
    foreach ($d in [IO.DriveInfo]::GetDrives() | Where-Object { $_.IsReady -and $_.DriveType -eq "Fixed" }) {
        Add ("Disk {0} {1} {2:N0} GB free" -f $d.Name, $d.DriveFormat, ($d.AvailableFreeSpace / 1GB))
    }
    try { foreach ($p in Get-PhysicalDisk) { Add "Physical disk $($p.DeviceId): $($p.FriendlyName), $($p.MediaType)" } } catch { }
} catch { Add "(failed: $($_.Exception.Message))" }
Head "wsl --version"; Run "wsl.exe" "--version" 30
Head "wsl -l -v"; Run "wsl.exe" "-l -v" 30
Head ".wslconfig"
$cfg = Join-Path $env:USERPROFILE ".wslconfig"
if (Test-Path $cfg) { Add (Get-Content $cfg -Raw) } else { Add "(none)" }
Head "box.json"
$boxFile = Join-Path $Home_ "box.json"
$app = Join-Path $Home_ "app"
if (Test-Path $boxFile) { Add (Get-Content $boxFile -Raw) } else { Add "(none)" }
if (-not $Distro -and (Test-Path $boxFile)) {
    try { $Distro = @((Get-Content $boxFile -Raw | ConvertFrom-Json).instances | Where-Object { $_ } | ForEach-Object { $_.name })[0] } catch { }
}
if (-not $Distro) { $Distro = "Nakaniwa-Arch" }
Add "Instance looked at: $Distro"
Head "Instance folder (WSL registry)"
foreach ($k in Get-ChildItem HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction SilentlyContinue) {
    $p = Get-ItemProperty $k.PSPath
    if (-not $p.BasePath) { continue }   # not an instance: WSL keeps another key there (Notifications)
    $base = "$($p.BasePath)" -replace '^\\\\\?\\', ''
    $vhd = if ($p.VhdFileName) { $p.VhdFileName } else { "ext4.vhdx" }
    $f = Join-Path $base $vhd
    $size = if (Test-Path $f) { "{0:N1} GB" -f ((Get-Item $f).Length / 1GB) } else { "MISSING" }
    Add "$($p.DistributionName): version $($p.Version), $f ($size)"
}
Head "Nakaniwa windows running"
Get-Process | Where-Object { $_.Name -like "Nakaniwa*" } | ForEach-Object { Add "$($_.Name) pid $($_.Id), started $($_.StartTime)" }
foreach ($log in Get-ChildItem $Home_ -Filter "wslview*.log" -ErrorAction SilentlyContinue) {
    Head "$($log.Name) (last 250 lines, $($log.LastWriteTime))"
    Add ((Get-Content $log.FullName -Tail 250) -join "`r`n")
}
foreach ($log in Get-ChildItem $Home_ -Filter "install*.log" -ErrorAction SilentlyContinue) {
    # Nakaniwa Setup's log (install.log, the run before it: install.prev.log)
    Head "$($log.Name) (last 300 lines, $($log.LastWriteTime))"
    Add ((Get-Content $log.FullName -Tail 300 -Encoding UTF8) -join "`r`n")
}
if (Test-Path $app) {
    Head "Installed Nakaniwa"; Add "$app, version $(Get-Content (Join-Path $app 'VERSION') -ErrorAction SilentlyContinue)"
}

# Inside Linux (read only; each part has a time limit)
$wslApp = "/mnt/" + $app.Substring(0, 1).ToLower() + $app.Substring(2).Replace([char]92, [char]47)
$sh = @'
echo "== uname"; uname -a; head -3 /etc/os-release
echo "== user"; id
echo "== GPU devices"; ls -l /dev/dxg /dev/dri 2>&1
echo "== OpenGL"; timeout 20 glxinfo -B 2>&1 | head -25
echo "== memory, disk"; free -h; df -h / /tmp
echo "== Nakaniwa processes"; ps -eo pid,etime,stat,cmd | grep -Ei 'hypr|naka|quickshell|waybar|swaybg|session|ghostty|foot' | grep -v grep
c=~/.cache/nakaniwa; h="$1/box/linux/health.sh"
if [ ! -d ~/.local/share/nakaniwa ] && [ -d ~/.local/share/wsl-desktop ]; then      # still LARP inside
  echo "== not converted from LARP yet"; c=~/.cache/wsl-desktop; h=~/.local/share/wsl-desktop/box/linux/health.sh
fi
echo "== hyprland.log (last 200)"; tail -n 200 "$c/hyprland.log" 2>&1
for f in "$c"/*.log "$c"/full/*.log; do [ -f "$f" ] && { echo "== $f (last 60)"; tail -n 60 "$f"; }; done
echo "== health"; [ -f "$h" ] && timeout 90 bash "$h" 2>&1
'@
$tmpSh = Join-Path $env:TEMP "naka-report.sh"
[IO.File]::WriteAllText($tmpSh, ($sh -replace "`r", ""), (New-Object Text.UTF8Encoding $false))
$wslTmp = "/mnt/" + $tmpSh.Substring(0, 1).ToLower() + $tmpSh.Substring(2).Replace([char]92, [char]47)
Head "Inside $Distro"
Run "wsl.exe" "-d $Distro -e bash `"$wslTmp`" `"$wslApp`"" 180
Remove-Item -Force $tmpSh -ErrorAction SilentlyContinue

[IO.File]::WriteAllText($out, $sb.ToString(), (New-Object Text.UTF8Encoding $false))
Write-Host "`nDone: $out" -ForegroundColor Green
Write-Host "Send this file. It holds your Windows user name, PC name and folder paths: read it before posting it in public."
