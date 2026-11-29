# 0009 — LARP Full: a VMware virtual machine made to feel like a Windows app

**Status:** proposed (2026-11-28) — prototype running; first results below (2026-11-29)

## Context

GPU-based rice tools cannot run in WSL ([0008](0008-hyprland-on-wsl.md)). The author wants them
anyway, without giving up Windows, and with the same "one click, it just works" feeling as Lite.

## Options on a Windows 11 host

| Option | Hyprland in it | Why |
|---|---|---|
| **VMware Workstation Pro** (free for personal use) | best possible on Windows | SVGA3D: the guest's 3D is translated to the host GPU (OpenGL 4.3 in the guest since Workstation 17) |
| Hyper-V | no | no 3D for Linux guests on Windows client; GPU partitioning and DDA are Windows Server only |
| VirtualBox | unreliable | VMSVGA 3D is unstable with Wayland guests |
| QEMU on Windows | no | no 3D acceleration on a Windows host |
| Proxmox | out of scope | a bare-metal system that replaces Windows (with GPU passthrough: native speed, but on a dedicated machine) |
| Containers | no | they run in WSL2 or a VM: same limits as WSL |
| Native Linux (dual boot, USB) | perfect | not "inside Windows" |

No VM on Windows 11 is as fluid as native: giving the whole GPU to a VM (DDA) is not available on
client Windows. VMware is the closest.

## Proposed design

- A minimal Linux guest (e.g. Ubuntu 26.04 server + Hyprland + rice tools), created automatically
  by an installer. VMware itself is installed by the user (Broadcom account).
- Feels like an app: a "LARP Full" Start menu shortcut with its own icon resumes the VM from
  suspend in seconds and shows it full screen, without VMware's interface (`vmware-kvm.exe`); a hot
  key returns to Windows; closing suspends the VM.
- Shared clipboard and a Windows folder through open-vm-tools (Wayland support to verify).
- Same `rice` command and rice format; Hyprland-specific settings added to the format.

## Prototype to run before deciding

1. VMware Workstation Pro + Ubuntu Server 26.04, 3D acceleration on, enough video memory.
2. Hyprland + a terminal + blur and animations: measure fluidity on the author's G14
   (Ryzen AI, Radeon 890M, RTX 5060).
3. Clipboard, shared folder, resize, full screen with `vmware-kvm.exe`, suspend / resume time.
4. Same tests with **niri** (blur, custom-shader animations, often described as more stable than
   Hyprland), and with the integrated Radeon vs the RTX forced: the compositor becomes a rice
   setting, with Quickshell as the common base for shells, if both behave.

Scripts and steps: [tools/full-proto/](../../tools/full-proto/README.md).

If it is fluid enough → build LARP Full. If not → GPU rices stay on native Linux, documented here.

## Prototype results (2026-11-29, first session)

Host: ASUS Zephyrus G14 (Ryzen AI, Radeon 890M, RTX 5060), Windows 11 with WSL installed (so
VMware runs on the Windows hypervisor), VMware Workstation Pro 26H1. Guest: Ubuntu Server 26.04.1,
kernel 7.0, Mesa 26.0, vmwgfx 2.21, 6 vCPU, 8 GB, 3D on. GPU left to Windows' choice (not forced).

- **3D works**: `/dev/dri/renderD128` present, renderer `SVGA3D` (hardware), shader model 5.1.
  GLES 3.2 contexts are refused (`EGL_BAD_MATCH`); compositors fall back to GLES 3.0.
- **Hyprland (Ubuntu 26.04 package) is not usable**: it starts and draws the wallpaper, then stalls
  — `drm: Cannot commit when a page-flip is awaiting`, input events dropped (`SYN_DROPPED`), IPC
  unresponsive. Same with `AQ_NO_ATOMIC=1`, without any effect, and with VMware's Hyper-V
  side-channel mitigations disabled. Not a performance limit: a page-flip completion problem
  between Hyprland's backend (aquamarine) and vmwgfx.
- **niri 26.04 (PPA avengemedia/danklinux) is fluid**: same SVGA3D path, live background blur behind
  terminals, rounded corners, gradient focus ring, shadows, animated overview and column scrolling,
  smooth pointer. Its log shows why it copes: `running faster than expected, throttling vblanks …
  got vblank after 1.284ms` — vmwgfx signals vblanks early and niri throttles them.
- Practical notes: the text console has no clipboard (use SSH); the shared folder must be remounted
  after a reboot unless added to `/etc/fstab`; niri is not in Ubuntu's archive.

**Direction**: LARP Full can be built on VMware with **niri** as the default compositor; Hyprland
stays a rice option, to retest with a newer release and to report upstream with these logs.
Still to measure: glmark2 numbers, clipboard, resize and full screen (`vmware-kvm.exe`), suspend /
resume time, RTX forced vs integrated GPU.

