# 0014 — Hyprland on the GPU in WSL: an experimental second engine for LARP Full rices

**Status:** proposed (2026-12-04) — supersedes [0008](0008-hyprland-on-wsl.md) in part; leaves
[0009](0009-larp-full-vm.md) unchanged for now. Superseded in part by
[0015](0015-larp-on-wsl.md): the WSL path became the main engine (points 2 and 5)

## Context

[0008](0008-hyprland-on-wsl.md) concluded that Hyprland cannot run properly in WSL, so GPU-based
rices went to LARP Full, a VMware VM ([0009](0009-larp-full-vm.md)). Two later pieces of work
change part of that conclusion:

- [docs/wsl-gpu/feasibility.md](../wsl-gpu/feasibility.md): Hyprland 0.53 renders on the GPU
  (Mesa d3d12) headless in WSL, with a two-change patch to aquamarine. No kernel work, no `vkms`.
- [docs/wsl-gpu/viewer.md](../wsl-gpu/viewer.md): our own viewer (`larp-stream` over vsock to
  `LarpView.exe`, Direct3D 11) shows it in a Windows window at **115 images/s at 120 Hz**, with
  **22.8 ms** median from key to screen and 0 % CPU when idle. VNC on the same Hyprland gave
  ~50 updates/s and 42–48 ms.

0008's finding about WSLg (no nested compositor, no dmabuf) is still true; the headless path
avoids WSLg entirely.

The question was whether this path goes on, and in which form: a Hyprland mode in LARP Lite, or a
replacement for the LARP Full VM.

## Comparison

| | Hyprland in WSL (own viewer) | VMware VM (LARP Full today) |
|---|---|---|
| Fluidity | 115 images/s at 120 Hz, 22.8 ms key → screen, 0 % CPU idle, ~1 core at full rate | SVGA3D, glmark2 ~630; latency not measured |
| GPU apps | client frames reach Hyprland by CPU copy (`wl_shm`), no Vulkan: fine for a rice, limited for games and video | accelerated GLES 3.0 for every client |
| User install | like Lite: nothing to install on Windows, no Broadcom account | VMware Workstation (Broadcom account), 8 GB reserved, ISO, cold start ~21 s |
| Maintenance | patched aquamarine (2 changes) to rebase on each release, `dxg-dmabuf-shim.so` preloaded into Hyprland, ~1,000 lines of our own (`larp-stream`, `LarpView`) | `drmclose-shim` (the same kind of workaround of Hyprland's dmabuf check), `larp-autofit`, a window that drives Workstation |
| Following Hyprland | each release can break the patch or the shim; Arch is rolling, so versions must be pinned | same shim, but aquamarine is stock |
| Risks | relies on undocumented behaviour (`dxgresource` fds through GBM, the WSL VmId read from the registry, AF_HYPERV); tested on one machine and one GPU (AMD 890M); no clipboard, sound, multi-monitor, HiDPI or reconnection yet | depends on Broadcom (free licence can change); a whole second stack to maintain |

Both paths work around the same Hyprland check (`drmPrimeFDToHandle` on client dmabufs). A fix
upstream (skip the handle check when the renderer can import the buffer) would help both.

## Decision

1. **No Hyprland mode in LARP Lite.** Lite runs Ubuntu, so Hyprland 0.53 configured in `.conf`,
   while LARP Full rices target 0.57 configured in Lua ([0013](0013-rices-on-larp-full.md)). A Lite
   mode would create a third rice target to maintain.
2. **The VMware VM stays LARP Full's engine** ([0009](0009-larp-full-vm.md) unchanged). It is much
   further along: install in ~3 minutes, window, clipboard, rice engine.
3. **The WSL path goes on as an experimental second engine for the same `engine = "full"`
   rices**: an Arch WSL instance, Hyprland 0.57 pinned, patched aquamarine, `dxg-dmabuf-shim`,
   `larp-stream` + `LarpView` over vsock.
4. **Go / no-go criteria**, checked in this order, in one or two sessions, before any product work:
   1. the owner's hand test of the real keyboard and mouse through the Windows hook (AltGr, dead
      keys, Super, wheel, Super+drag, window resize);
   2. the prototype ported to a throwaway Arch WSL instance with Hyprland 0.57, the aquamarine
      patch rebased, the shim checked, and the base rice "Jade & Tide" applied unchanged;
   3. the RTX 5060 forced instead of the Radeon 890M, and another GPU vendor if one is available;
   4. one hour of use including glmark2 with memory steady (the shim returns a fake handle, as
      the VMware one did when it leaked);
   5. waybar, quickshell, kitty and rofi fluid.
5. **If the criteria pass:** experimental integration (installer, clipboard, reconnection when WSL
   restarts). Replacing the VM is decided later, in its own record, after tests on other machines.
   **If not:** the path stays a documented study in `docs/wsl-gpu/`.

## Alternatives rejected

- **Hyprland mode in LARP Lite**: a third rice target (0.53 `.conf`) next to Lite's X11 rices and
  Full's 0.57 Lua rices.
- **Replace the VM now**: tested on one machine and one GPU, real keyboard not tested, no
  clipboard, sound or multi-monitor, while LARP Full is close to the product.
- **VNC as the display**: about half the images/s and twice the latency of our own viewer
  (re-measured 2026-12-03).

## Consequences

- An aquamarine patch and a preload shim to follow on every Hyprland release; versions pinned in
  the WSL instance.
- Dependence on undocumented WSL behaviour (`dxgresource` fds, VmId in the registry, AF_HYPERV):
  a WSL or Mesa update can break the path; re-test after each.
- 0008's status becomes "superseded in part by 0014" (its finding on WSLg stays true).
- `ROADMAP.md`: the item "Decide whether the WSL GPU path goes on" is replaced by these criteria;
  the priority stays on "Rices on LARP Full".
