# LARP Full: let Claude Desktop work on your rices in the VM (rice connect, decision 0013).
#   powershell -ExecutionPolicy Bypass -File tools\full-proto\connect-claude.ps1
# 1. an SSH key for the VM (%USERPROFILE%\.ssh\larp_full, made once), copied into the VM (your VM
#    password is asked once; -SkipKeyCopy when install-full.ps1 already put it there);
# 2. %LOCALAPPDATA%\LARP\ssh_config: host "larp-full" (the LARP Full window keeps its address up to
#    date when the VM's address changes);
# 3. Claude Desktop's config: the MCP server "larp-full" = ssh into the VM, rice-mcp.py there.
# Options: -User (default: the user of the last run, else asked), -Address (default: the VM address
# LARP Full last used), -SkipKeyCopy. LARP Full must be running (the VM on) for the key copy.
param([string]$User = "", [string]$Address = "", [switch]$SkipKeyCopy)
$ErrorActionPreference = "Stop"

function Say([string]$text) { Write-Host ""; Write-Host "==> $text" -ForegroundColor Cyan }
function Fail([string]$text) { Write-Host ""; Write-Host "[!] $text" -ForegroundColor Red; exit 1 }

$ssh = Join-Path $env:WINDIR "System32\OpenSSH\ssh.exe"
$keygen = Join-Path $env:WINDIR "System32\OpenSSH\ssh-keygen.exe"
if (-not (Test-Path $ssh) -or -not (Test-Path $keygen)) {
    Fail "The OpenSSH client of Windows is missing: Settings > System > Optional features > OpenSSH Client."
}
$larpDir = Join-Path $env:LOCALAPPDATA "LARP"
New-Item -ItemType Directory -Force -Path $larpDir | Out-Null
$sshDir = Join-Path $env:USERPROFILE ".ssh"
New-Item -ItemType Directory -Force -Path $sshDir | Out-Null
$key = Join-Path $sshDir "larp_full"
$config = Join-Path $larpDir "ssh_config"
$known = Join-Path $sshDir "known_hosts_larp_full"

if (-not $User -and (Test-Path $config)) {
    $m = Select-String -Path $config -Pattern '^\s*User\s+(\S+)' | Select-Object -First 1
    if ($m) { $User = $m.Matches[0].Groups[1].Value }
}
if (-not $User) { $User = Read-Host "Your user name in the LARP Full VM" }
if ($User -cnotmatch '^[a-z_][a-z0-9_-]{0,31}$') { Fail "Not a Linux user name: $User" }
if (-not $Address) {
    $saved = Join-Path $larpDir "bridge-ip.txt"
    if (Test-Path $saved) { $Address = (Get-Content -Raw $saved).Trim() }
}
if (-not $Address) { $Address = "larp-full-not-started-yet" }

Say "SSH key"
if (-not (Test-Path $key)) {
    & $keygen -q -t ed25519 -N '""' -C "larp-full" -f $key
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $key)) { Fail "ssh-keygen failed." }
    Write-Host "Made $key"
} else {
    Write-Host "Using $key"
}
$pub = (Get-Content -Raw "$key.pub").Trim()
if ($pub -notmatch '^ssh-ed25519 [A-Za-z0-9+/=]+ larp-full$') { Fail "Unexpected public key in $key.pub" }

$keyFwd = $key -replace '\\', '/'
$knownFwd = $known -replace '\\', '/'
$lines = @(
    "# Made by LARP (connect-claude.ps1). HostName is kept up to date by the LARP Full window.",
    "Host larp-full",
    "  HostName $Address",
    "  User $User",
    "  IdentityFile $keyFwd",
    "  IdentitiesOnly yes",
    "  HostKeyAlias larp-full",
    "  StrictHostKeyChecking accept-new",
    "  UserKnownHostsFile $knownFwd",
    "  ConnectTimeout 10",
    "  ServerAliveInterval 30"
)
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllLines($config, $lines, $utf8)

if (-not $SkipKeyCopy) {
    Say "Copying the key into the VM ($User@$Address): type your VM password"
    if ($Address -eq "larp-full-not-started-yet") { Fail "Open LARP Full first (the VM must be on), then run this again." }
    if (Test-Path $known) { Remove-Item -Force $known }      # a VM made again has a new host key
    $remote = "mkdir -p ~/.ssh && chmod 700 ~/.ssh && touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys && (grep -qxF '$pub' ~/.ssh/authorized_keys || echo '$pub' >> ~/.ssh/authorized_keys)"
    & $ssh -F $config -o BatchMode=no -o IdentitiesOnly=no larp-full $remote
    if ($LASTEXITCODE -ne 0) { Fail "Could not copy the key (wrong password, or the VM is off)." }
}

Say "Test"
$out = & $ssh -F $config -o BatchMode=yes larp-full "python3 -c 'import tomllib; print(42)' && test -f ~/.local/share/wsl-desktop/linux/rice-mcp.py && cat ~/.config/wsl-desktop/engine" 2>&1 | Out-String
if ($out -match '42\s+full') { Write-Host "SSH to the VM works, LARP Full tools found." }
elseif ($Address -eq "larp-full-not-started-yet") { Write-Host "Not tested (the VM address is not known yet: open LARP Full once)." -ForegroundColor Yellow }
else { Write-Host "SSH test failed:`n$out" -ForegroundColor Yellow; Write-Host "Is LARP Full open? Was setup-arch.sh run in the VM?" -ForegroundColor Yellow }

Say "Claude Desktop"
$entry = [ordered]@{ command = $ssh; args = @("-F", $config, "-o", "BatchMode=yes", "larp-full", "python3", "-u", "~/.local/share/wsl-desktop/linux/rice-mcp.py") }
$configs = @(Join-Path $env:APPDATA "Claude\claude_desktop_config.json")
foreach ($p in @(Get-ChildItem -Directory -ErrorAction SilentlyContinue (Join-Path $env:LOCALAPPDATA "Claude-Data") -Filter "claude_*") +
               @(Get-ChildItem -Directory -ErrorAction SilentlyContinue (Join-Path $env:LOCALAPPDATA "Packages") -Filter "Claude_*" |
                 ForEach-Object { Join-Path $_.FullName "LocalCache\Roaming\Claude" } | Where-Object { Test-Path $_ } | Get-Item)) {
    $configs += Join-Path $p.FullName "claude_desktop_config.json"
}
$done = 0
foreach ($cfg in $configs) {
    if (-not (Test-Path (Split-Path $cfg))) { continue }
    $data = [ordered]@{}
    if (Test-Path $cfg) {
        $raw = (Get-Content -Raw -Encoding UTF8 $cfg)
        if ($raw -and $raw.Trim()) {
            try { $obj = $raw | ConvertFrom-Json } catch { Write-Host "  ! $cfg is not valid JSON: left untouched" -ForegroundColor Yellow; continue }
            foreach ($prop in $obj.PSObject.Properties) { $data[$prop.Name] = $prop.Value }
        }
        Copy-Item -Force $cfg "$cfg.bak"
    }
    $servers = [ordered]@{}
    if ($data.Contains("mcpServers") -and $data["mcpServers"]) {
        foreach ($prop in $data["mcpServers"].PSObject.Properties) { $servers[$prop.Name] = $prop.Value }
    }
    $servers["larp-full"] = $entry
    $data["mcpServers"] = $servers
    [IO.File]::WriteAllText($cfg, ($data | ConvertTo-Json -Depth 20), $utf8)
    Write-Host "Updated: $cfg"
    $done++
}
if ($done -eq 0) { Fail "Claude Desktop not found: install it (https://claude.ai/download), open it once, then run this again." }

Say "Done"
Write-Host "Claude Desktop rewrites its config while it runs: quit it completely (right-click its icon near the clock > Quit), run this again if it was open, then open it."
Write-Host "In a new chat, + > Connectors lists larp-full. Then for instance: ""Use larp-full: make me a rice <your idea>""."
Write-Host "Keep  rice dev <id>  running in LARP Full (Super+Enter opens a terminal) and tell Claude what you see."
