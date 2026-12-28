# Nakaniwa Setup: build the graphical installer (box/windows/Setup.cs, decision 0020) with the C#
# compiler that ships with the .NET Framework (Windows 10 and 11: nothing to install).
#   powershell -ExecutionPolicy Bypass -File box\windows\build-setup.ps1 -Run
#       what "Install Nakaniwa.cmd" does: builds %LOCALAPPDATA%\Nakaniwa\setup\Nakaniwa Setup.exe without Nakaniwa
#       inside, and starts it on this folder (--source)
#   powershell -ExecutionPolicy Bypass -File box\windows\build-setup.ps1 -Payload -Out dist\Nakaniwa-Setup.exe
#       the one file attached to each release (.github/workflows/release.yml): Nakaniwa is inside it
#       (resource Nakaniwa.payload.zip: what install.ps1 copies), unpacked when it starts
param([switch]$Payload, [string]$Out = "", [switch]$Run)
$ErrorActionPreference = "Stop"

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $csc)) { $csc = Join-Path $env:WINDIR "Microsoft.NET\Framework\v4.0.30319\csc.exe" }
if (-not (Test-Path $csc)) { throw "C# compiler not found (.NET Framework 4): $csc" }
$fw = Split-Path $csc

if ($Out) { $exe = [IO.Path]::GetFullPath($Out) } else { $exe = Join-Path $env:LOCALAPPDATA "Nakaniwa\setup\Nakaniwa Setup.exe" }
New-Item -ItemType Directory -Force (Split-Path $exe) | Out-Null
$open = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe })
if ($open.Count) {
    if ($Run) { Write-Host "Nakaniwa Setup is open already."; exit 0 }
    throw "$exe is running: close it first."
}

$cscArgs = @(
    "/nologo", "/target:winexe", "/optimize+", "/platform:anycpu",
    "/out:$exe", "/win32icon:$(Join-Path $repo 'assets\nakaniwa-icon.ico')",
    "/resource:$(Join-Path $repo 'assets\nakaniwa.png'),Nakaniwa.logo.png",
    "/resource:$(Join-Path $repo 'assets\naka-panorama.jpg'),Nakaniwa.panorama.jpg",
    "/resource:$(Join-Path $repo 'assets\setup\make.png'),Nakaniwa.icon.make.png",
    "/resource:$(Join-Path $repo 'assets\setup\desktop.png'),Nakaniwa.icon.desktop.png",
    "/resource:$(Join-Path $repo 'assets\setup\restart.png'),Nakaniwa.icon.restart.png",
    "/reference:System.Windows.Forms.dll", "/reference:System.Drawing.dll",
    "/reference:$(Join-Path $fw 'System.IO.Compression.dll')", "/reference:$(Join-Path $fw 'System.IO.Compression.FileSystem.dll')"
)
# The manifest: no administrator rights, Windows 10/11 (else Windows reports itself as 6.2)
$manifest = Join-Path $env:TEMP "NakaniwaSetup.manifest"
Set-Content -Encoding UTF8 -Path $manifest -Value @'
<?xml version="1.0" encoding="utf-8"?>
<assembly manifestVersion="1.0" xmlns="urn:schemas-microsoft-com:asm.v1">
  <assemblyIdentity version="1.0.0.0" name="Nakaniwa.Setup"/>
  <trustInfo xmlns="urn:schemas-microsoft-com:asm.v2">
    <security><requestedPrivileges xmlns="urn:schemas-microsoft-com:asm.v3">
      <requestedExecutionLevel level="asInvoker" uiAccess="false"/>
    </requestedPrivileges></security>
  </trustInfo>
  <compatibility xmlns="urn:schemas-microsoft-com:compatibility.v1">
    <application><supportedOS Id="{8e0f7a12-bfb3-4fe8-b9a5-48fd50a15a9a}"/></application>
  </compatibility>
</assembly>
'@
$cscArgs += "/win32manifest:$manifest"
$stage = $null
if ($Payload) {
    # The same items install.ps1 copies to %LOCALAPPDATA%\Nakaniwa\app
    $stage = Join-Path $env:TEMP ("naka-payload-" + [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force (Join-Path $stage "nakaniwa") | Out-Null
    foreach ($item in "box", "distros", "extensions", "rices", "docs", "assets", "VERSION", "LICENSE", "README.md", "CHANGELOG.md", "Install Nakaniwa.cmd") {
        $p = Join-Path $repo $item
        if (Test-Path $p) { Copy-Item -Recurse -Force $p (Join-Path $stage "nakaniwa") }
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = Join-Path $stage "payload.zip"
    [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $stage "nakaniwa"), $zip, [IO.Compression.CompressionLevel]::Optimal, $false)
    $cscArgs += "/resource:$zip,Nakaniwa.payload.zip"
}
$cscArgs += (Join-Path $PSScriptRoot "Setup.cs")
Write-Host "Building $exe"
& $csc @cscArgs
$code = $LASTEXITCODE
if ($stage) { Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue }
Remove-Item -Force $manifest -ErrorAction SilentlyContinue
if ($code -ne 0) { throw "Build failed (see the errors above)." }
Write-Host ("Built: {0} ({1:N1} MB)" -f $exe, ((Get-Item $exe).Length / 1MB))
if ($Run) { Start-Process -FilePath $exe -ArgumentList "--source", "`"$repo`"" }
