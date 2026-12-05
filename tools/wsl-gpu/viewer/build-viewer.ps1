# WSL GPU viewer: build "LarpView.exe" (LarpView.cs) with the C# compiler that ships with the .NET
# Framework (no SDK, nothing to install), into %LOCALAPPDATA%\Programs\LARP.
#   powershell -ExecutionPolicy Bypass -File tools\wsl-gpu\viewer\build-viewer.ps1
# Then:  & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"                 (window)
#        & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe" --bench bench.txt (measurements)
# Options of the build: -Distro <WSL instance> (default Hypr-Test), -Shortcut (Start menu entry).
# -Full: LARP (decisions 0014, 0015): "LARP.exe" for the instance LARP-Full-WSL, with the window of
#   "LARP Full.exe" (tools/wsl-gpu/viewer/LarpFull.cs, made for the VM window, is compiled in for its start screen and
#   window helpers), and a "LARP" shortcut with the LARP logo on the Desktop and in the Start menu.
param([string]$Distro = "", [switch]$Shortcut, [switch]$Full)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc (.NET Framework 4)" }
if (-not $Distro) { $Distro = if ($Full) { "LARP-Full-WSL" } else { "Hypr-Test" } }

$outDir = Join-Path $env:LOCALAPPDATA "Programs\LARP"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$name = if ($Full) { "LARP" } else { "LarpView" }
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
$fullSrc = Join-Path $repo "tools\wsl-gpu\viewer\LarpFull.cs"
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
    $title = if ($Full) { "LARP" } else { "LARP WSL viewer" }
    $folders = @([Environment]::GetFolderPath("Programs"))
    if ($Full) { $folders += [Environment]::GetFolderPath("Desktop") }
    foreach ($folder in $folders) {
        $lnk = $shell.CreateShortcut((Join-Path $folder "$title.lnk"))
        $lnk.TargetPath = $exe
        $lnk.WorkingDirectory = $outDir
        $lnk.IconLocation = "$exe,0"     # the LARP logo (assets\wsl-desktop.ico, compiled in)
        $lnk.Description = if ($Full) { "LARP - Linux Aesthetic Rice Playground" } else { "LARP WSL GPU viewer (prototype)" }
        $lnk.Save()
    }
    if ($Full) {
        # Names used before LARP on WSL became plain "LARP" (decision 0015).
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $folders[0] "LARP Full (WSL).lnk")
        Get-Process -Name "LARP Full WSL" -ErrorAction SilentlyContinue | Stop-Process -Force
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $outDir "LARP Full WSL.exe")
    }
}
Write-Host "Built: $exe   Log: $env:LOCALAPPDATA\LARP\wslview.log"
