# 0009 — LARP Full: a VMware virtual machine made to feel like a Windows app

**Status:** proposed (2026-11-28) — decided after a prototype on real hardware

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
