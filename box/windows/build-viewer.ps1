# WSL GPU viewer: build "NakaniwaView.exe" (NakaniwaView.cs) with the C# compiler that ships with the .NET
# Framework (no SDK, nothing to install), into %LOCALAPPDATA%\Programs\Nakaniwa.
#   powershell -ExecutionPolicy Bypass -File box\windows\build-viewer.ps1
# Then:  & "$env:LOCALAPPDATA\Programs\Nakaniwa\NakaniwaView.exe"                 (window)
#        & "$env:LOCALAPPDATA\Programs\Nakaniwa\NakaniwaView.exe" --bench bench.txt (measurements)
# Options of the build: -Distro <WSL instance> (default Hypr-Test), -Shortcut (Start menu entry).
# -Full: Nakaniwa (decisions 0014, 0015): "Nakaniwa.exe" for an instance of the Box, with the start screen
#   (StartScreen.cs) and a "Nakaniwa" shortcut with the Nakaniwa logo on the Desktop and in the Start menu.
#   -Name "Nakaniwa Arch" -Port 50610: the window of another instance of the Box (its own exe, shortcut,
#   log and Hyper-V socket port, so two windows can be open at once); the default one is "Nakaniwa", 50600.
param([string]$Distro = "", [switch]$Shortcut, [switch]$Full, [string]$Name = "Nakaniwa", [int]$Port = 50600)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc (.NET Framework 4)" }
if (-not $Distro) { $Distro = if ($Full) { "LARP-Full-WSL" } else { "Hypr-Test" } }

$outDir = Join-Path $env:LOCALAPPDATA "Programs\Nakaniwa"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$name = if ($Full) { $Name } else { "NakaniwaView" }
$log = if ($name -eq "Nakaniwa" -or -not $Full) { "wslview.log" } else { "wslview-$Distro.log" }
$exe = Join-Path $outDir "$name.exe"
Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe } | ForEach-Object {
    throw "$name is still running. Close it first:  Get-Process '$name' | Stop-Process"
}

# The WSL path of session.sh in this checkout (C:\a\b -> /mnt/c/a/b), compiled in.
$sessionSh = (Join-Path $repo "box\linux\session.sh")
$wslPath = "/mnt/" + $sessionSh.Substring(0, 1).ToLower() + $sessionSh.Substring(2).Replace([char]92, [char]47)
$fullFlag = if ($Full) { "true" } else { "false" }
$info = Join-Path $env:TEMP "NakaniwaView.BuildInfo.cs"
Set-Content -Path $info -Encoding UTF8 -Value @"
namespace NakaniwaView { static class BuildInfo { public const string Script = "$wslPath"; public const string Distro = "$Distro"; public const bool Full = $fullFlag; public const string Title = "$(if ($Full) { $name } else { 'Nakaniwa' })"; public const int Port = $Port; public const string Log = "$log"; } }
"@

$src = Join-Path $PSScriptRoot "NakaniwaView.cs"
$startSrc = Join-Path $PSScriptRoot "StartScreen.cs"
$icon = Join-Path $repo "assets\nakaniwa-icon.ico"
$logo = Join-Path $repo "assets\nakaniwa.png"
$wall = Join-Path $repo "assets\wallpapers\naka-jade-tide.jpg"
$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:x64", "/unsafe",
    "/out:$exe", "/win32icon:$icon", "/main:NakaniwaView.Viewer",
    "/resource:$logo,Nakaniwa.logo.png", "/resource:$wall,Nakaniwa.wallpaper.jpg",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    $src, $startSrc, $info
)
Write-Host "Building $exe"
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "Build failed (see the errors above)." }
Remove-Item $info

if ($Shortcut -or $Full) {
    $shell = New-Object -ComObject WScript.Shell
    $title = if ($Full) { $name } else { "Nakaniwa WSL viewer" }
    $folders = @([Environment]::GetFolderPath("Programs"))
    if ($Full) { $folders += [Environment]::GetFolderPath("Desktop") }
    foreach ($folder in $folders) {
        $lnk = $shell.CreateShortcut((Join-Path $folder "$title.lnk"))
        $lnk.TargetPath = $exe
        $lnk.WorkingDirectory = $outDir
        $lnk.IconLocation = "$exe,0"     # the Nakaniwa logo (assets\nakaniwa-icon.ico, compiled in)
        $lnk.Description = if ($Full) { "Nakaniwa - a Linux garden inside Windows" } else { "Nakaniwa WSL GPU viewer (prototype)" }
        $lnk.Save()
    }
    if ($Full -and $name -eq "Nakaniwa") {
        # Names used before Nakaniwa on WSL became plain "Nakaniwa" (decision 0015).
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $folders[0] "LARP Full (WSL).lnk")
        Get-Process -Name "LARP Full WSL" -ErrorAction SilentlyContinue | Stop-Process -Force
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $env:LOCALAPPDATA "Programs\LARP\LARP Full WSL.exe")
    }
}
Write-Host "Built: $exe   Log: $env:LOCALAPPDATA\Nakaniwa\$log"
