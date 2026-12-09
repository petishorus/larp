# LARP Setup: build the graphical installer (box/windows/Setup.cs, decision 0020) with the C#
# compiler that ships with the .NET Framework (Windows 10 and 11: nothing to install).
#   powershell -ExecutionPolicy Bypass -File box\windows\build-setup.ps1 -Run
#       what "Install LARP.cmd" does: builds %LOCALAPPDATA%\LARP\setup\LARP Setup.exe without LARP
#       inside, and starts it on this folder (--source)
#   powershell -ExecutionPolicy Bypass -File box\windows\build-setup.ps1 -Payload -Out dist\LARP-Setup.exe
#       the one file attached to each release (.github/workflows/release.yml): LARP is inside it
#       (resource Larp.payload.zip: what install.ps1 copies), unpacked when it starts
param([switch]$Payload, [string]$Out = "", [switch]$Run)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR "Microsoft.NET\Framework\v4.0.30319\csc.exe" }
if (-not (Test-Path $csc)) { throw "C# compiler not found (.NET Framework 4): $csc" }
$fw = Split-Path $csc

if ($Out) { $exe = [IO.Path]::GetFullPath($Out) } else { $exe = Join-Path $env:LOCALAPPDATA "LARP\setup\LARP Setup.exe" }
New-Item -ItemType Directory -Force (Split-Path $exe) | Out-Null
$open = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe })
if ($open.Count) {
    if ($Run) { Write-Host "LARP Setup is open already."; exit 0 }
    throw "$exe is running: close it first."
}

$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:anycpu",
    "/out:$exe", "/win32icon:$(Join-Path $repo 'assets\wsl-desktop.ico')",
    "/resource:$(Join-Path $repo 'assets\larp.png'),Larp.logo.png",
    "/resource:$(Join-Path $repo 'assets\wallpapers\larp-jade-tide.jpg'),Larp.wallpaper.jpg",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    "/reference:$(Join-Path $fw 'System.IO.Compression.dll')", "/reference:$(Join-Path $fw 'System.IO.Compression.FileSystem.dll')"
)
$stage = $null
if ($Payload) {
    # The same items install.ps1 copies to %LOCALAPPDATA%\LARP\app
    $stage = Join-Path $env:TEMP ("larp-payload-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force (Join-Path $stage "larp") | Out-Null
    foreach ($item in "box", "distros", "extensions", "rices", "docs", "assets", "VERSION", "LICENSE", "README.md", "CHANGELOG.md", "Install LARP.cmd") {
        $p = Join-Path $repo $item
        if (Test-Path $p) { Copy-Item -Recurse -Force $p (Join-Path $stage "larp") }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = Join-Path $stage "payload.zip"
    [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $stage "larp"), $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
    $cscArgs += "/resource:$zip,Larp.payload.zip"
}
$cscArgs += (Join-Path $PSScriptRoot "Setup.cs")
Write-Host "Building $exe"
& $csc @cscArgs
$code = $LASTEXITCODE
if ($stage) { Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue }
if ($code -ne 0) { throw "Build failed (see the errors above)." }
Write-Host ("Built: {0} ({1:N1} MB)" -f $exe, ((Get-Item $exe).Length / 1MB))
if ($Run) { Start-Process -FilePath $exe -ArgumentList "--source", "`"$repo`"" }
