# The demo of the README (docs/screenshots/demo.webp and fr/demo.webp): films the Nakaniwa window, scene by scene.
# Needs an instance made for it, with Nakaniwa in it: its rices, ~/Pictures and language are changed, never use yours.
#   powershell -ExecutionPolicy Bypass -File tools\demo\film.ps1 -Work <empty folder> -Distro <that instance> -Lang en
# Then, inside that instance (Pillow, NumPy, Inter), the film itself, in both languages:
#   python3 tools/demo/compose.py <work folder> en docs/screenshots/demo.webp
# -Scenes open,idea: only some of them (open always first). -Prepare: the first time in an instance, it builds
# linux.sh's small pointer program and paints the autumn wallpaper. The window is a private build of box\windows\NakaniwaView.cs, placed off the screen,
# without a taskbar button; it takes the keyboard's and the clipboard's events like any Nakaniwa window: leave the
# PC alone meanwhile. grab.cs takes its pictures with PrintWindow, linux.sh plays the scenes inside.
param([Parameter(Mandatory)][string]$Work, [Parameter(Mandatory)][string]$Distro, [ValidateSet("en", "fr")][string]$Lang = "en",
      [string]$Scenes = "open,idea,live,result", [int]$Port = 50690, [switch]$Prepare)
$ErrorActionPreference = "Stop"
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
New-Item -ItemType Directory -Force $Work | Out-Null
$Work = (Resolve-Path $Work).Path
function To-Wsl([string]$p) { "/mnt/" + $p.Substring(0, 1).ToLower() + $p.Substring(2).Replace([char]92, [char]47) }
function In-Linux { & wsl.exe -d $Distro -e bash -l (To-Wsl "$PSScriptRoot\linux.sh") @args }

# The private build: off the screen, always the same size, its own settings, the language of the film
function Edit-Source([string]$file, [string[]]$pairs) {
    $s = [IO.File]::ReadAllText("$repo\box\windows\$file").Replace("`r`n", "`n")
    for ($i = 0; $i -lt $pairs.Count; $i += 2) {
        if (-not $s.Contains($pairs[$i])) { throw "$file has changed, film.ps1 looks for: $($pairs[$i])" }
        $s = $s.Replace($pairs[$i], $pairs[$i + 1])
    }
    [IO.File]::WriteAllText("$Work\$file", $s, (New-Object Text.UTF8Encoding $true))
}
Edit-Source "StartScreen.cs" @("Fr = Pick();", 'Fr = Environment.GetEnvironmentVariable("FILM_LANG") == "fr";')
Edit-Source "NakaniwaView.cs" @(
    "        public Viewer()`n        {", "        protected override bool ShowWithoutActivation { get { return true; } }`n        public Viewer()`n        { ShowInTaskbar = false;",
    '"full-wsl-window.txt"', '"full-demo-window.txt"',
    "            start = new Nakaniwa.StartScreen {", "            Bounds = new Rectangle(-7000, 100, 1802, 1140); WindowState = FormWindowState.Normal;`n            start = new Nakaniwa.StartScreen {")
Set-Content "$Work\BuildInfo.cs" -Encoding UTF8 @"
namespace NakaniwaView { static class BuildInfo { public const string Script = "$(To-Wsl "$repo\box\linux\session.sh")"; public const string Distro = "$Distro"; public const bool Full = true; public const string Title = "Nakaniwa"; public const int Port = $Port; public const string Log = "wslview-demo.log"; } }
"@
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path "$Work\NakaFilm.exe") -or $Prepare) {
    & $csc /nologo /target:winexe /optimize+ /platform:x64 /unsafe "/out:$Work\NakaFilm.exe" "/win32icon:$repo\assets\nakaniwa-icon.ico" /main:NakaniwaView.Viewer "/resource:$repo\assets\nakaniwa.png,Nakaniwa.logo.png" "/resource:$repo\assets\wallpapers\naka-jade-tide.jpg,Nakaniwa.wallpaper.jpg" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll "$Work\NakaniwaView.cs" "$Work\StartScreen.cs" "$Work\BuildInfo.cs"
    if ($LASTEXITCODE -ne 0) { throw "The window was not built (see the errors above)." }
    & $csc /nologo /optimize+ /platform:x64 "/out:$Work\grab.exe" /reference:System.Drawing.dll "$PSScriptRoot\grab.cs"
    if ($LASTEXITCODE -ne 0) { throw "grab.cs was not built (see the errors above)." }
}
if ($Prepare) { In-Linux prepare }

# One scene: grab.exe films for that long while linux.sh plays it; its times go to take-<lang>-<scene>.log
function Take([string]$name, [int]$sec, [string]$scene) {
    $dir = "$Work\take-$Lang-$name"
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
    $g = Start-Process "$Work\grab.exe" -ArgumentList "$($script:view.Id) `"$dir`" $sec 15" -PassThru -NoNewWindow
    if ($scene) { In-Linux $scene $Lang | Tee-Object -Variable said; [IO.File]::WriteAllText("$dir.log", ($said -join "`n") + "`n") }
    $g.WaitForExit()
}
$env:FILM_LANG = $Lang; $env:NAKA_SCALE = "1.5"; $env:WSLENV = "NAKA_SCALE"
$view = $null
try {
    In-Linux quit $Lang
    $view = Start-Process "$Work\NakaFilm.exe" -PassThru
    foreach ($s in $Scenes.Split(",")) {
        switch ($s) {
            "open" { Take open 14 "" }
            "idea" { Take idea 24 idea }
            "live" { In-Linux live $Lang; Take live 15 steps }
            "result" { In-Linux full $Lang; Take result 16 result }
        }
    }
}
finally { if ($view -and -not $view.HasExited) { [void]$view.CloseMainWindow(); if (-not $view.WaitForExit(5000)) { $view.Kill() } } }
