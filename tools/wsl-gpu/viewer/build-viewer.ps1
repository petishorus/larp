# WSL GPU viewer prototype: build "LarpView.exe" (LarpView.cs) with the C# compiler that ships with
# the .NET Framework (no SDK, nothing to install), into %LOCALAPPDATA%\Programs\LARP.
#   powershell -ExecutionPolicy Bypass -File tools\wsl-gpu\viewer\build-viewer.ps1
# Then:  & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"                 (window)
#        & "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe" --bench bench.txt (measurements)
# Options of the build: -Distro <WSL instance> (default Hypr-Test), -Shortcut (Start menu entry).
param([string]$Distro = "Hypr-Test", [switch]$Shortcut)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { throw "C# compiler not found: $csc (.NET Framework 4)" }

$outDir = Join-Path $env:LOCALAPPDATA "Programs\LARP"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$exe = Join-Path $outDir "LarpView.exe"
Get-Process -Name "LarpView" -ErrorAction SilentlyContinue | ForEach-Object {
    throw "LarpView is still running. Close it first:  Get-Process LarpView | Stop-Process"
}

# The WSL path of session.sh in this checkout (C:\a\b -> /mnt/c/a/b), compiled in.
$full = (Join-Path $repo "tools\wsl-gpu\session.sh")
$wslPath = "/mnt/" + $full.Substring(0, 1).ToLower() + $full.Substring(2).Replace([char]92, [char]47)
$info = Join-Path $env:TEMP "LarpView.BuildInfo.cs"
Set-Content -Path $info -Encoding UTF8 -Value @"
namespace LarpView { static class BuildInfo { public const string Script = "$wslPath"; public const string Distro = "$Distro"; } }
"@

$src = Join-Path $PSScriptRoot "LarpView.cs"
$icon = Join-Path $repo "assets\wsl-desktop.ico"
$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:x64", "/unsafe",
    "/out:$exe", "/win32icon:$icon",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    $src, $info
)
Write-Host "Building $exe"
& $csc @cscArgs
if ($LASTEXITCODE -ne 0) { throw "Build failed (see the errors above)." }
Remove-Item $info

if ($Shortcut) {
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Programs")) "LARP WSL viewer.lnk"))
    $lnk.TargetPath = $exe
    $lnk.WorkingDirectory = $outDir
    $lnk.IconLocation = "$exe,0"
    $lnk.Description = "LARP WSL GPU viewer (prototype)"
    $lnk.Save()
}
Write-Host "Built: $exe   Log: $env:LOCALAPPDATA\LARP\wslview.log"
