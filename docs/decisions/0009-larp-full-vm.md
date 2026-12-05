# 0009 — LARP Full: a VMware virtual machine made to feel like a Windows app

**Status:** proposed (2026-11-28) — prototype running; first results below (2026-11-29). Set aside by [0017](0017-box-and-extensions.md) (2026-12-05): kept in `legacy/vm/`, not maintained.
Since [0015](0015-larp-on-wsl.md) (2026-12-04) the VM is kept as it is but is no longer the main
path: LARP runs on WSL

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

Scripts and steps: [tools/full-proto/](../../legacy/vm/README.md).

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

## Prototype results (2026-11-29, second session: Hyprland)

- **Root causes found for Hyprland on VMware**, all reproducible:
  1. *Display stalls* ("Cannot commit when a page-flip is awaiting"): resolution changes during a
     page flip — VMware's *Autofit guest* and `vmware-user` resizing the guest. Fix: autofit off,
     no `vmware-user` in the session, fixed mode.
  2. *Slowdown after a minute*: Hyprland 0.53 was told to redraw constantly (`misc:vfr = false`)
     while vmwgfx reports vblanks after ~1 ms. Fix: render only on change (default; the option is
     gone in 0.57).
  3. *Every GPU client killed* ("invalid arguments for wl_surface.attach", kitty, glmark2):
     Hyprland checks client dmabufs with `drmPrimeFDToHandle` + `drmCloseBufferHandle`
     (`LinuxDMABUF.cpp`, `commence()`); the close fails on vmwgfx, so valid buffers are refused.
     Same on 0.53 and 0.57.2. niri skips that check. Confirmed with a preload library that reports
     the close as successful (`tools/full-proto/drmclose-shim.c`): kitty runs, with live blur.
     The import returns a TTM *surface* handle (`ttm_prime_fd_to_handle`, one reference per
     check), not a GEM handle: only reporting success leaked every checked buffer (guest out of
     memory under glmark2, 3 GB shmem). The shim now drops it with `DRM_VMW_UNREF_SURFACE`.
     Measured after the fix: guest memory steady (~1.2 GB used, 4 MB shmem, was 7.7 GB and
     3 GB); glmark2-es2-wayland 563-735 FPS per scene, score 632 (407 while leaking).
     Soak: used memory after consecutive full glmark2 runs 1022, 1096, 1048 MB (flat).
- **Guest distribution: Arch Linux** (owner's choice after this run). Hyprland 0.57.2 and niri 26.04
  come from the official repositories in minutes; on Ubuntu 26.04 Hyprland is 0.53 and the current
  release had to be compiled for an hour (hyprbuntu). Arch also matches most community rices.
- Hyprland 0.57 configures in **Lua** (`hyprland.lua`); the old `.conf` puts it in emergency mode.

- **Window size follows VMware** (resize, maximize, full screen) on Hyprland 0.57: open-vm-tools
  `resolutionKMS` plugin (off by default on Arch, enabled in `/etc/vmware-tools/tools.conf`) passes
  each size to vmwgfx, which raises a drm change event; aquamarine re-probes but keeps the old mode
  list of a connector that stays connected, so `larp-autofit` (`tools/full-proto/autofit.sh`)
  applies the new preferred mode with `hyprctl eval`. Tested: 1434x1562, 2878x1577, 2880x1800.

- **LARP Full window** (Windows): the VM screen is a `MKSEmbedded` child window owned by
  `vmware-vmx`, embedded in Workstation. `larp-full-window.ps1` starts or resumes the VM with
  `vmrun`, hides the Workstation window and moves only its VM view (the ActiveX host around
  `VMware.GuestWindow`) into its own window, keeps a start screen up until the guest sets
  `guestinfo.larp.ready` (VMware Tools), and suspends the VM on close. First attempt shifted the
  whole Workstation window to hide its chrome: Windows caps a window at the screen size, so the
  status bar showed when maximized; measuring the guest window (it follows the guest resolution)
  also fed back into autofit and resized endlessly.
  Workstation's autofit follows its own (now hidden) window, so the LARP Full window writes its
  view size to `guestinfo.larp.size` and `larp-autofit` applies it (VMware autofit stays the
  fallback for a plain Workstation window).
- **LARP Full.exe** (`tools/full-proto/window/`): the window as a real program, built on the PC
  with the .NET Framework's `csc` (C# 5, no SDK). Workstation windows are caught by a WinEvent hook
  as they are created and never shown; VMware questions are answered by default
  (`msg.autoAnswer`). Suspending 8 GB of guest memory took ~2 min, so closing the window pauses
  the VM (instant) and the app waits hidden: reopening within 15 min is instant; after that, or at
  Windows shutdown, the VM is suspended and the app exits.
- **Resize**: a snapshot of the desktop, captured when Windows announces the size change
  (`WM_WINDOWPOSCHANGING`, before other windows show through), is shown stretched over the view
  until the guest reports the new size. Each `vmrun` call costs about half a second, so the size
  goes through `larp-bridge` (guest, TCP 47811 on the VM's NAT address, one line each way,
  milliseconds); `vmrun` guest variables stay the fallback.
- **Clipboard**: VMware Tools share it with X11 desktops only. `larp-clipboard` (guest) stores each
  Wayland clipboard change in `guestinfo.larp.clip` and copies `guestinfo.larp.hostclip`; the
  LARP Full window reads the first when it loses focus and writes the second when it regains it
  (text, up to 48 KB guest side / 24,000 characters Windows side). `vmware-kvm.exe` (full screen only, hard
  to leave) was rejected.
- **Transitions**: the snapshot is shown at the window's future size from `WM_WINDOWPOSCHANGING`
  (then `DwmFlush`), held during edge drags, and lifted once the bridge reports the mode really
  applied (`hyprctl monitors`) and three edge checks in a row see no black or VMware scrollbars;
  the view is watched 800 ms more and covered again if it turns dark. The snapshot is excluded from
  screen capture (so the window can look behind it): screen recordings do not show it.
- **Start and stop**: cold start 29 s → 21 s. The VM is powered on in the background (`vmrun start
  nogui`, ~5 s) and Workstation opened on it while the guest boots; the bridge address comes from
  the last one that worked or `guestinfo.larp.ip` (VMware Tools reports it ~30 s late); boot menu
  timeout 0. VMware's EFI firmware still takes ~7 s before Linux (boot order already right).
  Running VM: ~7 s; dormant: 0.6 s. A shutdown from inside closes LARP Full; Super+F11 / Alt+F11 in
  Hyprland toggles its full screen through the bridge; Workstation windows lose their taskbar button.

**Direction**: LARP Full = VMware + Arch guest + Hyprland (with our dmabuf and autofit
workarounds; no upstream report planned) and niri, both offered by rices, shown in the LARP Full
window. The VM is created and installed by `tools/full-proto/install-full.ps1` (Arch ISO + cloud-init
seed + own install script rather than an archinstall JSON, whose format changes between
releases). Next: the Arch-based LARP Lite decision.

