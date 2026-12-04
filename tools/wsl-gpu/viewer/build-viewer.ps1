# WSL GPU viewer: build "LarpView.exe" (LarpView.cs) with the C# compiler that ships with the .NET
# Framework (no SDK, nothing to install), into %LOCALAPPDATA%\Programs\LARP.
#   powershell -ExecutionPolicy Bypass -File tools\wsl-gpu\viewer\build-viewer.ps1
# Then:  & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"                 (window)
#        & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe" --bench bench.txt (measurements)
# Options of the build: -Distro <WSL instance> (default Hypr-Test), -Shortcut (Start menu entry).
# -Full: LARP Full on WSL (decision 0014): "LARP Full WSL.exe" for the instance LARP-Full-WSL, with
#   the window of "LARP Full.exe" (tools/full-proto/window/LarpFull.cs is compiled in for its start
#   screen and window helpers), and a "LARP Full (WSL)" entry in the Start menu.
param([string]$Distro = "", [switch]$Shortcut, [switch]$Full)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc (.NET Framework 4)" }
if (-not $Distro) { $Distro = if ($Full) { "LARP-Full-WSL" } else { "Hypr-Test" } }

$outDir = Join-Path $env:LOCALAPPDATA "Programs\LARP"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$name = if ($Full) { "LARP Full WSL" } else { "LarpView" }
$exe = Join-Path $outDir "$name.exe"
Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object {
    throw "$name is still running. Close it first:  Get-Process '$name' | Stop-Process"
}

# The WSL path of session.sh in this checkout (C:\a\b -> /mnt/c/a/b), compiled in.
$sessionSh = (Join-Path $repo "tools\wsl-gpu\session.sh")
$wslPath = "/mnt/" + $sessionSh.Substring(0, 1).ToLower() + $sessionSh.Substring(2).Replace([char]92, [char]47)
$fullFlag = if ($Full) { "true" } else { "false" }
$info = Join-Path $env:TEMP "LarpView.BuildInfo.cs"
Set-Content -Path $info -Encoding UTF8 -Value @"
namespace LarpView { static class BuildInfo { public const string Script = "$wslPath"; public const string Distro = "$Distro"; public const bool Full = $fullFlag; } }
"@

# LarpFull.cs (the VM window) is always compiled in: the viewer uses its start screen and window
# helpers. Its own Main is not used (/main).
$src = Join-Path $PSScriptRoot "LarpView.cs"
$fullSrc = Join-Path $repo "tools\full-proto\window\LarpFull.cs"
$icon = Join-Path $repo "assets\wsl-desktop.ico"
$logo = Join-Path $repo "assets\larp.png"
$wall = Join-Path $repo "assets\wallpapers\larp-jade-tide.jpg"
$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:x64", "/unsafe",
    "/out:$exe", "/win32icon:$icon", "/main:LarpView.Viewer",
    "/resource:$logo,Larp.logo.png", "/resource:$wall,Larp.wallpaper.jpg",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    $src, $fullSrc, $info
)
Write-Host "Building $exe"
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "Build failed (see the errors above)." }
Remove-Item $info

if ($Shortcut -or $Full) {
    $shell = New-Object -ComObject WScript.Shell
    $title = if ($Full) { "LARP Full (WSL)" } else { "LARP WSL viewer" }
    $lnk = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Programs")) "$title.lnk"))
    $lnk.TargetPath = $exe
    $lnk.WorkingDirectory = $outDir
    $lnk.IconLocation = "$exe,0"
    $lnk.Description = if ($Full) { "LARP Full on WSL (experimental)" } else { "LARP WSL GPU viewer (prototype)" }
    $lnk.Save()
}
Write-Host "Built: $exe   Log: $env:LOCALAPPDATA\LARP\wslview.log"
