# 0008 — Hyprland and GPU-based tools cannot run properly in WSL

**Status:** accepted (2026-11-28) — re-test with `tools/hyprland/probe4.sh` when WSL changes
— superseded in part by [0014](0014-hyprland-gpu-in-wsl.md) (2026-12-04): Hyprland renders on the
GPU headless in WSL with a patched aquamarine; the finding on WSLg below stays true

## Context

GPU-based rice tools (Hyprland, Quickshell / Caelestia, shaders, real blur and fluid animations)
allow far richer rices than X11 + eww. The goal was to get them in WSL, "even with heavy
modifications", cleanly.

## Investigation (Windows 11, WSL 3.0.5, kernel 6.18.58.1, WSLg 1.0.79, Ubuntu 26.04, Hyprland 0.53.3, AMD Radeon 890M + RTX 5060)

Four probes in a throwaway instance (`tools/hyprland/`):

| What was checked | Result |
|---|---|
| `/dev/dri/card0`, `renderD128` | exist, but the driver is `faux_driver`: a placeholder, no display, no acceleration |
| OpenGL through X11 | real GPU only when forced: `D3D12 (AMD Radeon 890M)` with `GALLIUM_DRIVER=d3d12` |
| EGL (GBM, Wayland) and Vulkan — what Hyprland uses | software only (`llvmpipe`) |
| Hyprland nested in WSLg | `CBackend::create() failed!` with every setting (5 variants) |
| WSLg's Wayland globals (`wayland-info`) | no `zwp_linux_dmabuf_v1`, `wl_compositor` v4 |
| Hyprland nested in Weston 14 (X11 backend, GL) | Weston offers dmabuf but no main device, and `wl_compositor` v5: Hyprland requires **v6** → abort |
| Kernel virtual display (`vkms`) | not built in the WSL kernel (`CONFIG_DRM_VKMS` not set) |
| Containers (Docker Desktop, Podman) | run inside WSL2 or a VM: same limits; Docker GPU support is NVIDIA compute (CUDA) only |

## Root cause

WSL reaches the GPU only through Microsoft's paravirtual channel (`/dev/dxg` + Mesa `d3d12`). It
cannot allocate GPU buffers and share them between processes (GBM / dma-buf), which every modern
Wayland compositor needs. Fixing it means driver work in Microsoft's `dxgkrnl` and in Mesa — not
something a project can do cleanly. Microsoft has announced nothing in that direction.

## Possible but rejected

- **Patch Hyprland** to accept `wl_compositor` v5 and no render device: hours of work per release,
  more obstacles likely, CPU rendering anyway.
- **Headless sway + Hyprland nested + VNC viewer**: runs, but CPU-rendered and through VNC: not
  fluid, not clean.
- **Custom WSL kernel with `vkms`** + Hyprland on a virtual display + VNC: instructive, but still
  CPU rendering; the kernel is shared by all distros.

## Decision

LARP Lite stays on X11 (XFCE + eww + picom), which already gives most of the look (a
Caelestia-like vertical bar and cards are in the eww kit). GPU-based tools go to **LARP Full**, a
virtual machine with real 3D acceleration ([0009](0009-larp-full-vm.md)).
