# LARP Full — prototype

The test behind [docs/decisions/0009-larp-full-vm.md](../../docs/decisions/0009-larp-full-vm.md):
is Hyprland in a VMware virtual machine fluid enough to build LARP Full on it?

## 0. Automatic install (Arch guest, recommended)

With VMware Workstation installed (step 1 below), from the repository folder:

```powershell
powershell -ExecutionPolicy Bypass -File tools\full-proto\install-full.ps1
```

It asks for a user name and password, downloads the Arch ISO (checksum verified), creates the VM
*LARP Full Arch* in `Documents\Virtual Machines` (EFI, 3D with 8 GB graphics memory, NAT, shared
folder **larp** = this repository), lets the ISO install Arch on its own (`install-arch.sh`, started
by cloud-init from a small `CIDATA` seed disk that holds the settings and is deleted right after),
runs `setup-arch.sh` as the user at first boot (`firstboot.sh`), then builds `LARP Full.exe`.
About 10–20 minutes, progress shown in the console. Options: `-MemoryGB`, `-Cpus`, `-DiskGB`,
`-User`, `-Name`, `-NoBuild`. An existing VM with the same name is never touched.

Rices: the VM gets the `rice` command with the LARP Full engine (`linux/full/`, decision 0013):
see [docs/RICES-FULL.md](../../docs/RICES-FULL.md). Claude Desktop: `connect-claude.ps1` (done by
the installer when Claude Desktop is there). `verify-rices.sh` checks in the VM what the rices rely on.

Developing on the VM (with Claude Code or by hand): run `dev-vm.sh` once in the VM (sudo without
a password, tools), then drive it from Windows with `bash tools/vm …` — see
[docs/DEVELOPING.md](../../docs/DEVELOPING.md).

The manual steps below remain for the record and for other guests.

## 1. On Windows

1. **VMware Workstation Pro** (free, no license key): Broadcom support portal → My Downloads →
   VMware Workstation Pro → latest release for Windows. During setup, leave the license key empty.
2. **Ubuntu Server 26.04 LTS** ISO from ubuntu.com.
3. Laptop with two GPUs: *Settings → System → Display → Graphics*, add
   `C:\Program Files (x86)\VMware\VMware Workstation\x64\vmware-vmx.exe` → **High performance**.
4. New VM (Typical): the ISO, *Linux / Ubuntu 64-bit*, 60 GB disk, then **Customize hardware**:
   4–8 CPU cores, 8 GB RAM, Display → **Accelerate 3D graphics** on, graphics memory **8 GB**
   (maximum), monitor *Use host setting*.
5. VM → Settings → Options → Shared Folders → Always enabled → add the repository folder
   (e.g. `C:\Users\you\Projets\larp`) under the name **larp**.

## 2. In the VM

**Arch Linux guest (chosen for LARP Full, see decision 0009):** install with `archinstall`
(profile *Minimal*, plus `openssh git open-vm-tools`), then run `tools/full-proto/setup-arch.sh`
instead of `setup.sh` — Hyprland and niri come straight from Arch's repositories. After a reboot
the VM console opens straight into Hyprland (`larp-full`); with VMware's *Autofit guest* on, the
desktop follows the window (`autofit.sh`). `vmware-windows.ps1` (Windows, read-only) lists
VMware's window tree: the VM screen is a `MKSEmbedded` child owned by `vmware-vmx`, embedded in
the Workstation window. `larp-full-window.ps1` (Windows) builds on that: one click starts or resumes
the VM, hosts its Workstation window inside a LARP Full window showing only the VM screen, and
suspends the VM when closed (`-InstallShortcut` adds a "LARP Full" shortcut).
`window/LarpFull.cs` is the same app as a real Windows program ("LARP Full.exe": start screen,
VMware windows caught before they show, single instance, retry on errors, full screen with F11 or, from inside Hyprland, Super+F11 / Alt+F11 (sent through
`larp-bridge`), log in
`%LOCALAPPDATA%\LARP\full.log`); `window/build-window.ps1` compiles it with the .NET Framework's
own C# compiler and installs the shortcuts.

**Ubuntu Server guest (first prototype):**

Install Ubuntu Server with the defaults (OpenSSH optional), log in, then:

```bash
sudo apt install -y open-vm-tools
sudo mkdir -p /mnt/hgfs && sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other
bash /mnt/hgfs/larp/tools/full-proto/setup.sh
```

Log out, log in, type `larp-full` (Hyprland), or `larp-niri` to compare with niri. In Hyprland: Super (or Alt) + Enter opens a terminal; run
`larp-report` and keep the output.

## 3. What to look at

- Renderer: **SVGA3D** (hardware), not `llvmpipe` (software).
- Fluidity: moving and resizing windows with blur, workspace slides, glmark2 FPS.
- Resizing the VM window, full screen (`vmware-kvm.exe --preferences` / Ctrl+Alt+Enter).
- Clipboard both ways, shared folder, suspend / resume time.
- WSL is installed on the same PC, so VMware runs on the Windows hypervisor (Hyper-V mode); note
  whether VMware warns about it.

Results go in decision 0009, which then becomes *accepted* or *rejected*.
