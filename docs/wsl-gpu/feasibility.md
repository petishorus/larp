# Full GPU access in WSL for Hyprland — feasibility

**Status:** study (2026-12-02), steps 1–3 done; step 4 (own viewer) prototyped 2026-12-03: [viewer.md](viewer.md).
**Question:** can LARP Lite (WSL) give Hyprland real GPU rendering, instead of moving to the VM?
**Related:** [decision 0008](../decisions/0008-hyprland-on-wsl.md) (Hyprland cannot run properly in
WSL), [0009](../decisions/0009-larp-full-vm.md) (LARP Full VM), probes in `tools/hyprland/`.

Test machine: Windows 11 (26200), WSL 3.0.5, kernel 6.18.58.1, WSLg 1.0.79, AMD Radeon 890M (+ RTX
5060), throwaway instance `Hypr-Test` (Ubuntu 26.04.1, Mesa 26.2.4, Hyprland 0.53.3, aquamarine
0.10.0, wayvnc 0.9.1).

## Summary

| Question | Answer |
|---|---|
| Can a GBM buffer be allocated on the d3d12 render node? | **Yes**, with `GALLIUM_DRIVER=d3d12`, but only implicit-modifier `RENDERING` buffers: `SCANOUT` and `LINEAR` are refused. |
| Can it be shared between processes as a "dmabuf"? | **Yes between d3d12 processes**: the fd is a `dxgresource`, not a real dma-buf, but another process imports it (GBM and EGL) and reads the right pixels. |
| Can Hyprland render on the GPU in WSL? | **Yes, headless**, with a ~25-line patch to aquamarine (not to Hyprland, not to the kernel): `D3D12 (AMD Radeon 890M)`, 0.6 ms render time per frame. |
| Can it be shown in a Windows window? | **Yes, through VNC** (wayvnc): 60 images/s at 1920×1080, ~17 ms from key press to the first screen update, measured from Windows. |
| What is still missing? | Client apps hand their GPU frames to Hyprland by CPU copy (`wl_shm`), not by dmabuf; no frame pacing on the headless output; no explicit sync; a Windows VNC viewer (or our own) is needed. |

This changes the conclusion of decision 0008 for one path: the blocking piece was not GBM itself
but how compositors ask for buffers. A GPU-rendered Hyprland in WSL is reachable without kernel
work and without `vkms`.

## 1. Prior art

### The two repositories

| Repository | What it does | Useful for a compositor? |
|---|---|---|
| [MatLN8/wsl-gpu-graphics-container](https://github.com/MatLN8/wsl-gpu-graphics-container) (one commit, Nov 2025) | Docker template running OpenGL 4.6 apps in a container on WSL2: passes `/dev/dxg`, mounts `/usr/lib/wsl`, sets `GALLIUM_DRIVER=d3d12`, uses Mesa from `ppa:kisak/turtle`, and shows windows through WSLg's X11/Wayland sockets. | **No.** It targets GL clients drawing into WSLg's compositor. No GBM, dmabuf, render node or compositor. It confirms the `GALLIUM_DRIVER=d3d12` recipe. |
| [jonstephens85/3DGS-WSL-Setup](https://github.com/jonstephens85/3DGS-WSL-Setup) (README only, May 2025) | Guide for 3D Gaussian Splatting on WSL2: CUDA 12.6, PyTorch, COLMAP. | **No.** CUDA compute only, no graphics stack at all. |

Both confirm what the coordinator suspected: they serve GL apps and CUDA, not a compositor.

### Others who hit the same wall (2026)

- [microsoft/wslg#1531](https://github.com/microsoft/wslg/issues/1531) (open, no Microsoft reply):
  nested wlroots compositors fall back to pixman; WSLg's Weston offers no `zwp_linux_dmabuf_v1` and
  no `wl_drm`. Since WSL 3.0.5 `CONFIG_DRM_VGEM=y` gives `/dev/dri/renderD128` at boot; `UDMABUF`
  and `VKMS` are still off (follow-up in [wslg#1532](https://github.com/microsoft/wslg/issues/1532)).
- [games-on-whales/wolf#448](https://github.com/games-on-whales/wolf/discussions/448): a streaming
  compositor on WSL2 renders on the CPU; the author reports `failed to create dri2 screen` with
  `MESA_LOADER_DRIVER_OVERRIDE=d3d12`.
- [HiganSakura/WaySL](https://github.com/HiganSakura/WaySL): a small Wayland compositor in WSL that
  forwards RGBA frames to a native Windows window. It notes that `GALLIUM_DRIVER=d3d12` is required
  (the loader override alone lands on llvmpipe) and reports `gbm_bo_create` failing.
- Mesa 26.3.0 release notes list "D3D12 driver and DRI broken under WSL in 25.0.4" as fixed: the
  d3d12 path is maintained, but nothing in the notes adds GBM or dma-buf for WSL.

What nobody reports, and what step 2 shows: with `GALLIUM_DRIVER=d3d12`, GBM **does** allocate on
`renderD128`. Earlier failures come from the default driver choice (vgem → llvmpipe/dumb buffers)
or from asking for `SCANOUT`/`LINEAR` buffers.

### How the GPU is reached (recap)

`/dev/dxg` (Microsoft's paravirtual GPU channel) + Mesa `d3d12` (OpenGL → Direct3D 12) and `dzn`
(Vulkan → D3D12). `/dev/dri/card0` and `renderD128` belong to `vgem` (`faux_driver`): no display, no
acceleration of their own, but Mesa can be told to put d3d12 behind them. No KMS device exists.

## 2. Blocking test: GBM + dmabuf on the d3d12 render node

Two small C programs (GBM, EGL, GLES2), run as root in `Hypr-Test`.

### Allocation

| Environment | Node | `gbm_bo_create` | EGL on GBM renderer |
|---|---|---|---|
| default | `renderD128` | **fails** (`DRM_IOCTL_MODE_CREATE_DUMB: Permission denied`) | llvmpipe |
| default | `card0` | OK, linear dumb buffer, real dma-buf | llvmpipe |
| `GALLIUM_DRIVER=d3d12` | `renderD128` or `card0` | `RENDERING`: **OK**, modifier `DRM_FORMAT_MOD_INVALID` (implicit). `RENDERING\|SCANOUT`, `LINEAR`, `RENDERING\|LINEAR`: **fail** | **D3D12 (AMD Radeon 890M)** |
| `MESA_LOADER_DRIVER_OVERRIDE=d3d12` alone | `renderD128` | fails (as default) | llvmpipe |

`EGL_MESA_image_dma_buf_export` on a surfaceless d3d12 context reports success but returns fd −1:
textures cannot be exported that way.

### Sharing between processes

Process A (d3d12) allocates a 256×256 ARGB8888 GBM buffer, renders a known colour into it, and
passes the fd to process B (fork; B opens its own device and EGL context):

```
A: renderer = D3D12 (AMD Radeon(TM) 890M Graphics)
A: bo fd=10 (anon_inode:dxgresource) stride=1024 fourcc=AR24 modifier=0xffffffffffffff
A: rendered, readback in A = 255,128,64,255
A: gbm_bo_map OK (CPU view of the same buffer)
B: renderer = D3D12 (AMD Radeon(TM) 890M Graphics)
B: gbm_bo_import(fd): OK
B: EGL dmabuf import OK, readback in B = 255,128,64,255
```

**Result: conclusive for d3d12-to-d3d12 sharing**, with limits:

- The fd is `anon_inode:dxgresource` (a dxgkrnl shared resource), **not a kernel dma-buf**. It works
  wherever both ends are Mesa d3d12 (compositor and GL clients). It will not work with anything that
  needs a real dma-buf: other drivers, V4L2, `DMA_BUF_IOCTL_EXPORT_SYNC_FILE` (implicit sync),
  `udmabuf`.
- No DRM syncobj on the vgem node: Hyprland turns explicit sync off ("DRM no syncobj support").
  Synchronisation relies on flushes; no tearing or garbage was seen in the tests.
- Only implicit-modifier, non-scanout, non-linear buffers. wlroots (sway) asks for `SCANOUT` and
  fails (`gbm_bo_create failed`), so sway/wlroots headless cannot use the GPU without a patch.

### Mesa work, where it is still needed

| Gap | Where | Size (estimate) |
|---|---|---|
| GBM refuses `SCANOUT` and `LINEAR` with d3d12 | Mesa d3d12 / GBM: accept `SCANOUT` as a no-op when there is no KMS; map `LINEAR` to a row-major resource (D3D12 limits apply) | small: tens of lines; or work around it in each compositor (done for aquamarine, below) |
| GPU clients use `wl_shm` (CPU copy) instead of linux-dmabuf | Mesa EGL Wayland platform: the dri2 path fails on the vgem node ("failed to create dri2 screen") and falls back to the software path with shm. It would need the loader to pick d3d12 for the faux node when `/dev/dxg` exists, and to send `dxgresource` fds through `zwp_linux_dmabuf_v1` (step 2 proves the compositor side imports them) | medium: a few hundred lines in the loader and platform code, plus upstream review by the d3d12 maintainers (Microsoft); acceptance uncertain because the fds are not real dma-bufs |
| Vulkan clients (dzn) | dzn has no dma-buf external memory | large, out of scope |
| Real dma-buf + sync | dxgkrnl (Microsoft kernel driver), not Mesa | out of our reach |

The shm fallback costs one GPU→CPU read and one upload per client frame. In practice
`weston-simple-egl` runs at ~300 images/s through it at 1920×1080, so it limits heavy GPU apps
(games, video), not terminals, bars or a rice.

## 3. Fallback prototype: Hyprland headless + VNC in a Windows window

### What it took

1. **Stock Hyprland cannot start without a display**: aquamarine's DRM backend finds no KMS device,
   the Wayland backend has no parent, and the headless fallback has no allocator: "Cannot open
   backend: no allocator available".
2. **Nesting in a headless sway does not work either**: sway's own GBM swapchain fails (it asks for
   `SCANOUT`), and Hyprland 0.53 needs `xdg_wm_base` v6 where sway 1.11 offers v5.
3. **Patched aquamarine** (built in `/opt/aqp` inside `Hypr-Test`, loaded with `LD_LIBRARY_PATH`;
   the system library is untouched), two changes active only when `AQ_HEADLESS_RENDER_NODE` is set:
   - `src/backend/Headless.cpp`: `drmFD()` and `drmRenderNodeFD()` return an fd opened on that node,
     so the backend creates a GBM allocator and Hyprland its EGL renderer;
   - `src/allocator/GBM.cpp`: allocate implicit-modifier `GBM_BO_USE_RENDERING` buffers (what d3d12
     accepts) instead of `SCANOUT`/`LINEAR`.
4. Launch: `GALLIUM_DRIVER=d3d12 AQ_HEADLESS_RENDER_NODE=/dev/dri/renderD128
   LD_LIBRARY_PATH=/opt/aqp/lib Hyprland`, then `hyprctl output create headless`, then
   `wayvnc --max-fps=60 0.0.0.0 5900`. Windows reaches it at `localhost:5900` (WSL forwarding).

Hyprland log: `Renderer: D3D12 (AMD Radeon(TM) 890M Graphics)`, monitor `1920x1080@60`, blur,
rounding and animations on, terminals and a GL client (`weston-simple-egl`) displayed correctly.

### Measurements

Measured from Windows with a minimal RFB client (PowerShell, raw encoding, loopback), so they
include capture, encoding and the WSL→Windows hop, but not a viewer's decode and display (add about
one Windows frame, ~16 ms at 60 Hz).

| Scenario | Result |
|---|---|
| Hyprland's own rendering (debug overlay, GL client animating) | **0.62 ms** render time per frame; 547 images/s because the headless output has no frame limit |
| VNC, fullscreen GL animation, wayvnc default | 30 images/s (wayvnc's default cap) |
| VNC, fullscreen GL animation, `--max-fps=60` | **62 images/s**, 50 MB/s raw, update round trip median 15.9 ms (p95 19.3 ms) |
| VNC, windowed animation next to terminals | 61 images/s, 15 MB/s |
| VNC, workspace slide animation loop | 61 images/s |
| Key typed in a terminal → first screen update | **median 17.2 ms**, min 15.2, max 23.3 (30 presses) |
| CPU while streaming 60 images/s | Hyprland 23 %, wayvnc 18 % of one core (24 threads available) |

Verdict: **fluid at 60 images/s with a latency comparable to a local compositor plus one frame.**
Raw encoding at 1080p would need ~500 MB/s for constant full-screen change; a real viewer would use
wayvnc's ZRLE/Tight encodings, which cost CPU instead.

**Re-measured 2026-12-03** with an RFB client inside our viewer, same Hyprland: 42–48 ms and ~50
updates/s; the 17 ms above could not be reproduced (see [viewer.md](viewer.md)).

### Limits found

- The headless output is not paced (aquamarine `FIXME`): Hyprland and clients render as fast as
  they can (hundreds of images/s). A frame limit is needed (aquamarine patch or Hyprland setting).
- No hardware video encoding path (VA-API under WSL is d3d12 video, untested here), so VNC frames
  are copied and compressed on the CPU.
- Explicit sync off; `hyprland-guiutils` and `start-hyprland` warnings to handle in a real build.
- `es2gears_wayland` crashes in its own Wayland code (also with software rendering): not a GPU issue.
- `weston-simple-dmabuf-egl` fails (`failed to get gbm_bo_handle`): d3d12 buffers have no GEM handle.

## 4. Remaining pieces

**Update 2026-12-03:** the display and input pieces are prototyped with our own viewer over vsock
(115 images/s at 120 Hz, ~22 ms key → screen, AZERTY through xkb): see [viewer.md](viewer.md).
The notes below are the plan as written before it.

The coordinator listed: virtual screen `vkms`, display on the Windows side, keyboard and mouse.

- **`vkms` is not needed** for this path: the headless backend replaces the virtual screen, so no
  custom WSL kernel (which would be shared by every distro).
- **Display on Windows**: a VNC viewer window (TigerVNC, or our own small viewer inside the LARP
  launcher, like `LARP Full.exe`), borderless, sized to the window, reconnecting on its own.
- **Keyboard and mouse**: carried by VNC (key and pointer events). To check: French layout mapping,
  Super key capture on Windows, mouse wheel, clipboard.
- **Packaging**: the patched aquamarine (two small changes) must be built and kept in step with the
  Hyprland version; or the patches proposed upstream.

Effort estimate for a usable LARP Lite "Hyprland" mode: a few days for the patched aquamarine
package, frame pacing, the start scripts and a viewer; no kernel work; Mesa work only if GPU apps
must avoid the CPU copy.
