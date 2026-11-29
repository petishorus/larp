# LARP Full: create the VMware VM and install everything, unattended.
#   powershell -ExecutionPolicy Bypass -File tools\full-proto\install-full.ps1
# Needs VMware Workstation (Pro, free for personal use) and an Internet connection. Steps:
#   1. downloads the official Arch Linux ISO (checksum verified, cached in %LOCALAPPDATA%\LARP\iso);
#   2. creates the VM "LARP Full Arch" in Documents\Virtual Machines (EFI, 3D, NAT, shared folder
#      "larp" = this repository);
#   3. the ISO installs Arch by itself (install-arch.sh, started by cloud-init from a small seed
#      disk made here), then powers off;
#   4. first boot: setup-arch.sh runs as your user (Hyprland, LARP helpers), then the VM stops;
#   5. builds "LARP Full.exe" (window\build-window.ps1): open LARP Full from the Start menu.
# About 10-20 minutes. Options: -Name, -MemoryGB (8), -Cpus (half the logical CPUs, 2-8), -DiskGB
# (40), -User (default: your Windows name), -NoBuild. An existing VM of that name is never touched,
# unless -Replace is given and its name typed again (it is then stopped and deleted).
param(
    [string]$Name = "LARP Full Arch",
    [int]$MemoryGB = 8,
    [int]$Cpus = 0,
    [int]$DiskGB = 40,
    [string]$User = "",
    [switch]$NoBuild,
    [switch]$Replace
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Say([string]$text) { Write-Host ""; Write-Host "==> $text" -ForegroundColor Cyan }
function Fail([string]$text) { Write-Host ""; Write-Host "[!] $text" -ForegroundColor Red; exit 1 }

$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))
$here = $PSScriptRoot

# --- VMware Workstation -------------------------------------------------------------------------
$vmwareDir = $null
foreach ($key in @("HKLM:\SOFTWARE\WOW6432Node\VMware, Inc.\VMware Workstation", "HKLM:\SOFTWARE\VMware, Inc.\VMware Workstation")) {
    try { $p = (Get-ItemProperty -Path $key -ErrorAction Stop).InstallPath } catch { $p = $null }
    if ($p -and (Test-Path (Join-Path $p "vmrun.exe"))) { $vmwareDir = $p; break }
}
if (-not $vmwareDir) {
    foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if ($pf -and (Test-Path (Join-Path $pf "VMware\VMware Workstation\vmrun.exe"))) { $vmwareDir = Join-Path $pf "VMware\VMware Workstation"; break }
    }
}
if (-not $vmwareDir) { Fail "VMware Workstation is not installed (https://www.vmware.com/products/desktop-hypervisor/workstation-and-fusion)." }
$vmrun = Join-Path $vmwareDir "vmrun.exe"
$vdisk = Join-Path $vmwareDir "vmware-vdiskmanager.exe"
if (-not (Test-Path $vdisk)) { Fail "vmware-vdiskmanager.exe not found in $vmwareDir" }

function Vmrun([string[]]$a) {
    $out = & $vmrun -T ws @a 2>&1 | Out-String
    return $out.Trim()
}
function Running([string]$vmx) { return (Vmrun @("list")).ToLower().Contains($vmx.ToLower()) }
function GuestVar([string]$vmx, [string]$var) {
    # vmrun's own errors are told apart by the exit code: the value itself may start with "error:".
    $o = & $vmrun -T ws readVariable $vmx guestVar $var 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { return "" }
    return $o.Trim()
}

$vmDir = Join-Path ([Environment]::GetFolderPath("MyDocuments")) "Virtual Machines\$Name"
$vmx = Join-Path $vmDir "$Name.vmx"
if (Test-Path $vmx) {
    if (-not $Replace) { Fail "A VM already exists at ${vmx}: delete it in VMware Workstation first, or use -Name (or -Replace)." }
    $typed = Read-Host "Delete the VM '$Name' and everything in it? Type its name to confirm"
    if ($typed -cne $Name) { Fail "Not confirmed: nothing deleted." }
    if (Running $vmx) { Vmrun @("stop", $vmx, "hard") | Out-Null; Start-Sleep -Seconds 2 }
    Vmrun @("deleteVM", $vmx) | Out-Null
    if (Test-Path $vmDir) { Remove-Item -Recurse -Force $vmDir }
    Write-Host "Deleted $vmDir"
}

# --- Questions ----------------------------------------------------------------------------------
$default = ($env:USERNAME.ToLower() -replace '[^a-z0-9_-]', '')
if ($default -cnotmatch '^[a-z_][a-z0-9_-]{0,31}$') { $default = "larp" }
if (-not $User) {
    $User = Read-Host "User name in the VM [$default]"
    if (-not $User) { $User = $default }
}
if ($User -cnotmatch '^[a-z_][a-z0-9_-]{0,31}$') { Fail "User name: lowercase letters, digits, - and _ only (starting with a letter)." }
while ($true) {
    $p1 = Read-Host "Password for $User in the VM" -AsSecureString
    $p2 = Read-Host "Same password again" -AsSecureString
    $s1 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p1))
    $s2 = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p2))
    if ($s1.Length -eq 0) { Write-Host "Empty password, again." -ForegroundColor Yellow; continue }
    if ($s1 -ne $s2) { Write-Host "The passwords differ, again." -ForegroundColor Yellow; continue }
    break
}
$password = $s1

# Console keyboard and time zone from Windows (the Hyprland layout is set in hyprland.lua).
$keymaps = @{ "040C" = "fr"; "0409" = "us"; "0809" = "uk"; "0407" = "de"; "040A" = "es"; "0C0A" = "es"; "0410" = "it";
              "080C" = "be-latin1"; "100C" = "fr_CH"; "0807" = "de_CH-latin1"; "0816" = "pt-latin1"; "0416" = "br-abnt2";
              "0413" = "nl"; "0C0C" = "cf"; "1009" = "cf" }
$keymap = "us"
try {
    $tip = (Get-WinUserLanguageList)[0].InputMethodTips[0]
    $klid = $tip.Split(":")[1].Substring(4, 4).ToUpper()
    if ($keymaps.ContainsKey($klid)) { $keymap = $keymaps[$klid] }
} catch { }
$zones = @{ "Romance Standard Time" = "Europe/Paris"; "W. Europe Standard Time" = "Europe/Berlin";
            "Central Europe Standard Time" = "Europe/Budapest"; "Central European Standard Time" = "Europe/Warsaw";
            "GMT Standard Time" = "Europe/London"; "E. Europe Standard Time" = "Europe/Chisinau";
            "GTB Standard Time" = "Europe/Bucharest"; "FLE Standard Time" = "Europe/Helsinki";
            "Eastern Standard Time" = "America/New_York"; "Central Standard Time" = "America/Chicago";
            "Mountain Standard Time" = "America/Denver"; "Pacific Standard Time" = "America/Los_Angeles";
            "UTC" = "UTC" }
$tz = "UTC"
$winTz = [TimeZoneInfo]::Local.Id
if ($zones.ContainsKey($winTz)) { $tz = $zones[$winTz] }
if ($Cpus -le 0) { $Cpus = [Math]::Max(2, [Math]::Min(8, [int]([Environment]::ProcessorCount / 2))) }

Write-Host ""
Write-Host "VM: $vmDir"
Write-Host "    $MemoryGB GB memory, $Cpus CPUs, $DiskGB GB disk (grows as needed), user $User, keyboard $keymap, time zone $tz"

# SSH key for Claude Desktop (rice connect, decision 0013): made here, put in the VM by the install.
$sshDir = Join-Path $env:USERPROFILE ".ssh"
New-Item -ItemType Directory -Force -Path $sshDir | Out-Null
$sshKey = Join-Path $sshDir "larp_full"
$keygen = Join-Path $env:WINDIR "System32\OpenSSH\ssh-keygen.exe"
$sshPub = ""
if ((Test-Path $keygen) -and -not (Test-Path $sshKey)) { & $keygen -q -t ed25519 -N '""' -C "larp-full" -f $sshKey | Out-Null }
if (Test-Path "$sshKey.pub") { $sshPub = (Get-Content -Raw "$sshKey.pub").Trim() }
if ($sshPub -notmatch '^ssh-ed25519 [A-Za-z0-9+/=]+ larp-full$') { $sshPub = "" }
# Rices edited on Windows (rice dev --from): shared with the VM as /mnt/hgfs/rices
$ricesDir = Join-Path $env:USERPROFILE "LARP\rices"
New-Item -ItemType Directory -Force -Path $ricesDir | Out-Null

# --- Arch ISO -----------------------------------------------------------------------------------
Say "Arch Linux ISO"
$mirror = "https://geo.mirror.pkgbuild.com/iso/latest"
$isoDir = Join-Path $env:LOCALAPPDATA "LARP\iso"
New-Item -ItemType Directory -Force -Path $isoDir | Out-Null
$iso = Join-Path $isoDir "archlinux-x86_64.iso"
$sums = (Invoke-WebRequest -UseBasicParsing "$mirror/sha256sums.txt").Content
$line = ($sums -split "`n") | Where-Object { $_ -match '\sarchlinux-x86_64\.iso\s*$' } | Select-Object -First 1
if (-not $line) { Fail "No checksum for archlinux-x86_64.iso in $mirror/sha256sums.txt" }
$want = ($line -split '\s+')[0].ToLower()
$have = if (Test-Path $iso) { (Get-FileHash -Algorithm SHA256 $iso).Hash.ToLower() } else { "" }
if ($have -ne $want) {
    Write-Host "Downloading (about 1.4 GB)..."
    & curl.exe -L --fail --retry 3 -o "$iso.part" "$mirror/archlinux-x86_64.iso"
    if ($LASTEXITCODE -ne 0) { Fail "Download failed." }
    $have = (Get-FileHash -Algorithm SHA256 "$iso.part").Hash.ToLower()
    if ($have -ne $want) { Remove-Item "$iso.part" -Force; Fail "Checksum mismatch for the downloaded ISO." }
    Move-Item -Force "$iso.part" $iso
}
Write-Host "ISO ok (sha256 $want)"

# --- VM -----------------------------------------------------------------------------------------
Say "Creating the VM"
New-Item -ItemType Directory -Force -Path $vmDir | Out-Null
$disk = Join-Path $vmDir "$Name.vmdk"
& $vdisk -c -s "${DiskGB}GB" -a lsilogic -t 0 $disk | Out-Null
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $disk)) { Fail "Could not create the disk $disk" }

# Seed disk for cloud-init on the ISO (volume CIDATA): the install settings, password included.
# It is deleted as soon as the install is done.
$seedDir = Join-Path $vmDir "seed"
New-Item -ItemType Directory -Force -Path $seedDir | Out-Null
$passB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($password))
$userData = @"
#cloud-config
write_files:
  - path: /root/larp-install.env
    permissions: '0600'
    content: |
      LARP_USER=$User
      LARP_PASS_B64=$passB64
      LARP_KEYMAP=$keymap
      LARP_TZ=$tz
      LARP_SSH_KEY='$sshPub'
runcmd:
  - [bash, -c, "mkdir -p /run/larp-src; vmhgfs-fuse .host:/ /run/larp-src -o allow_other || vmware-rpctool 'info-set guestinfo.larp.install error: shared folder larp not available'; bash /run/larp-src/larp/tools/full-proto/install-arch.sh > /root/larp-install.log 2>&1"]
"@
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllText((Join-Path $seedDir "user-data"), $userData.Replace("`r`n", "`n"), $utf8)
[IO.File]::WriteAllText((Join-Path $seedDir "meta-data"), "instance-id: larp-full-install`n", $utf8)

Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
public static class LarpIso {
    public static void Write(string path, object image, int blockSize, int blocks) {
        var input = (System.Runtime.InteropServices.ComTypes.IStream)image;
        byte[] buf = new byte[blockSize];
        IntPtr read = Marshal.AllocHGlobal(4);
        try {
            using (var output = File.Create(path)) {
                while (blocks-- > 0) {
                    input.Read(buf, blockSize, read);
                    output.Write(buf, 0, Marshal.ReadInt32(read));
                }
            }
        } finally { Marshal.FreeHGlobal(read); }
    }
}
'@
$seedIso = Join-Path $vmDir "seed.iso"
$fsi = New-Object -ComObject IMAPI2FS.MsftFileSystemImage
$fsi.FileSystemsToCreate = 3      # ISO 9660 + Joliet
$fsi.VolumeName = "CIDATA"
$fsi.Root.AddTree($seedDir, $false)
$result = $fsi.CreateResultImage()
[LarpIso]::Write($seedIso, $result.ImageStream, $result.BlockSize, $result.TotalBlocks)
Remove-Item -Recurse -Force $seedDir

$memMB = $MemoryGB * 1024
$vmxText = @"
.encoding = "UTF-8"
config.version = "8"
virtualHW.version = "19"
displayName = "$Name"
guestOS = "other5xlinux-64"
firmware = "efi"
uefi.secureBoot.enabled = "FALSE"
memsize = "$memMB"
numvcpus = "$Cpus"
cpuid.coresPerSocket = "$Cpus"
mks.enable3d = "TRUE"
svga.graphicsMemoryKB = "8388608"
pciBridge0.present = "TRUE"
pciBridge4.present = "TRUE"
pciBridge4.virtualDev = "pcieRootPort"
pciBridge4.functions = "8"
pciBridge5.present = "TRUE"
pciBridge5.virtualDev = "pcieRootPort"
pciBridge5.functions = "8"
pciBridge6.present = "TRUE"
pciBridge6.virtualDev = "pcieRootPort"
pciBridge6.functions = "8"
pciBridge7.present = "TRUE"
pciBridge7.virtualDev = "pcieRootPort"
pciBridge7.functions = "8"
vmci0.present = "TRUE"
hpet0.present = "TRUE"
nvme0.present = "TRUE"
nvme0:0.present = "TRUE"
nvme0:0.fileName = "$Name.vmdk"
sata0.present = "TRUE"
sata0:0.present = "TRUE"
sata0:0.deviceType = "cdrom-image"
sata0:0.fileName = "$iso"
sata0:0.startConnected = "TRUE"
sata0:1.present = "TRUE"
sata0:1.deviceType = "cdrom-image"
sata0:1.fileName = "seed.iso"
sata0:1.startConnected = "TRUE"
ethernet0.present = "TRUE"
ethernet0.connectionType = "nat"
ethernet0.virtualDev = "e1000"
ethernet0.addressType = "generated"
sound.present = "FALSE"
floppy0.present = "FALSE"
usb.present = "FALSE"
isolation.tools.hgfs.disable = "FALSE"
sharedFolder.maxNum = "2"
sharedFolder0.present = "TRUE"
sharedFolder0.enabled = "TRUE"
sharedFolder0.readAccess = "TRUE"
sharedFolder0.writeAccess = "TRUE"
sharedFolder0.hostPath = "$repo"
sharedFolder0.guestName = "larp"
sharedFolder0.expiration = "never"
sharedFolder1.present = "TRUE"
sharedFolder1.enabled = "TRUE"
sharedFolder1.readAccess = "TRUE"
sharedFolder1.writeAccess = "TRUE"
sharedFolder1.hostPath = "$ricesDir"
sharedFolder1.guestName = "rices"
sharedFolder1.expiration = "never"
tools.syncTime = "TRUE"
tools.upgrade.policy = "manual"
powerType.powerOff = "soft"
powerType.suspend = "soft"
powerType.reset = "soft"
msg.autoAnswer = "TRUE"
hints.hideAll = "TRUE"
bios.bootDelay = "0"
"@
[IO.File]::WriteAllText($vmx, $vmxText, $utf8)
Write-Host "Created $vmx"

# --- Install ------------------------------------------------------------------------------------
function Follow([string]$what, [string]$doneWord, [int]$minutes, [bool]$untilOff) {
    $last = ""
    $deadline = (Get-Date).AddMinutes($minutes)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Seconds 5
        # Guest variables vanish when the VM powers off: the last state seen counts.
        $state = GuestVar $vmx "larp.install"
        if ($state -and $state -ne $last) { Write-Host ("  " + (Get-Date -Format "HH:mm:ss") + "  " + $state); $last = $state }
        if ($last -like "error*") { return $false }
        $on = Running $vmx
        if ($last -eq $doneWord -and (-not $untilOff -or -not $on)) { return $true }
        if (-not $on -and $last -ne $doneWord) {
            Write-Host "  the VM stopped before the end ($what)" -ForegroundColor Yellow
            return $false
        }
    }
    Write-Host "  no end after $minutes minutes ($what)" -ForegroundColor Yellow
    return $false
}

Say "Installing Arch Linux (the VM runs in the background; Workstation shows it if you want to watch)"
$o = Vmrun @("start", $vmx, "nogui")
if ($o) { Write-Host $o }
if (-not (Follow "install" "installed" 60 $true)) {
    Fail "The install did not finish. Open the VM in VMware Workstation to see it (log: /root/larp-install.log in the VM)."
}

# The install media go away, the seed (with the password) is deleted.
$lines = [IO.File]::ReadAllLines($vmx) | Where-Object { $_ -notmatch '^sata0:[01]\.' }
[IO.File]::WriteAllLines($vmx, $lines, $utf8)
Remove-Item -Force $seedIso -ErrorAction SilentlyContinue

Say "First boot: LARP setup (packages, Hyprland)"
$o = Vmrun @("start", $vmx, "nogui")
if ($o) { Write-Host $o }
if (-not (Follow "first boot" "done" 60 $false)) {
    Fail "The first boot setup did not finish (log in the VM: /var/log/larp-firstboot.log)."
}
# It reboots into Hyprland; stopped here, LARP Full starts it next time. A soft stop needs VMware
# Tools up in the guest: retried, then a hard stop (nothing to lose at this point).
Start-Sleep -Seconds 20
for ($i = 0; $i -lt 6 -and (Running $vmx); $i++) {
    Vmrun @("stop", $vmx, "soft") | Out-Null
    for ($j = 0; $j -lt 10 -and (Running $vmx); $j++) { Start-Sleep -Seconds 2 }
}
if (Running $vmx) { Vmrun @("stop", $vmx, "hard") | Out-Null }

if (-not $NoBuild) {
    Say "LARP Full app"
    & (Join-Path $here "window\build-window.ps1") -Vmx $vmx
}
if ($sshPub) {
    Say "Claude Desktop (rice connect)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $here "connect-claude.ps1") -User $User -SkipKeyCopy
    if ($LASTEXITCODE -ne 0) { Write-Host "Later: tools\full-proto\connect-claude.ps1 -SkipKeyCopy" -ForegroundColor Yellow }
}
Say "Done"
if ($NoBuild) { Write-Host "VM ready: $vmx (LARP Full.exe not built: -NoBuild)." }
else { Write-Host "Open LARP Full from the Start menu or the desktop." }
