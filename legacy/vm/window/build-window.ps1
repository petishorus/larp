# LARP Full prototype: build "LARP Full.exe" (LarpFull.cs) with the C# compiler that ships with the
# .NET Framework (no SDK, nothing to install), then put "LARP Full" in the Start menu and on the
# desktop. Safe to re-run (rebuilds and replaces).
#   powershell -ExecutionPolicy Bypass -File legacy\vm\window\build-window.ps1
# Options: -Vmx <path to the VM's .vmx> (default: Documents\Virtual Machines\LARP Full Arch).
param([string]$Vmx = "")
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc (.NET Framework 4)" }

$outDir = Join-Path $env:LOCALAPPDATA "Programs\LARP"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$exe = Join-Path $outDir "LARP Full.exe"

# A running LARP Full keeps its exe locked.
Get-Process -Name "LARP Full" -ErrorAction SilentlyContinue | ForEach-Object {
    throw "LARP Full is still running (after you close it, it waits 15 minutes in the background with the VM paused). Stop it first:  Get-Process LARP Full | Stop-Process -Force"
}

$src = Join-Path $repo "tools\wsl-gpu\viewer\LarpFull.cs"   # shared with LARP.exe
$icon = Join-Path $repo "assets\wsl-desktop.ico"
$logo = Join-Path $repo "assets\larp.png"
$wall = Join-Path $repo "assets\wallpapers\larp-jade-tide.jpg"
$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:anycpu",
    "/out:$exe", "/win32icon:$icon",
    "/resource:$logo,Larp.logo.png", "/resource:$wall,Larp.wallpaper.jpg",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    $src
)
Write-Host "Building $exe"
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "Build failed (see the errors above)." }

$shell = New-Object -ComObject WScript.Shell
foreach ($dir in @([Environment]::GetFolderPath("Programs"), [Environment]::GetFolderPath("Desktop"))) {
    $lnk = $shell.CreateShortcut((Join-Path $dir "LARP Full.lnk"))
    $lnk.TargetPath = $exe
    $lnk.Arguments = if ($Vmx) { "--vmx `"$Vmx`"" } else { "" }
    $lnk.WorkingDirectory = $outDir
    $lnk.IconLocation = "$exe,0"
    $lnk.Description = "LARP Full"
    $lnk.Save()
}
Write-Host "LARP Full is ready: Start menu and desktop. Log: $env:LOCALAPPDATA\LARP\full.log"
