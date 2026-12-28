# WSL GPU viewer prototype — Hyprland headless shown in a Direct3D window over vsock

**Status:** prototype (2026-12-03), branch `wsl-gpu`, step 4 of [the feasibility study](feasibility.md).
**Question:** can our own viewer beat VNC (60 images/s, ~17 ms key → screen in the study) for
showing a GPU-rendered Hyprland that runs in WSL?
**Code:** `box/` and `distros/arch/` (how to build and run: its [README](../../box/README.md)).
**Next step:** the LARP Full desktop on this path, [full-on-wsl.md](full-on-wsl.md).

## Summary

| | Nakaniwa viewer (vsock) | VNC, same Hyprland, re-measured today |
|---|---|---|
| Images/s, fullscreen GL animation | **115** (screen at 120 Hz) | 49–56 updates/s |
| Images/s, windowed GL animation | **116** | 50–52 |
| Images/s, workspace slide | **111** | — |
| Key → frame **presented** (idle desktop) | **median 22.8 ms** (min 16, p95 27) | key → update *received*: median 42–48 ms |
| Key → frame presented, GL animation next to it | **median 19.2 ms** | — |
| Idle desktop | **0 images/s, 0 % CPU** | — |
| CPU at full rate (one core = 100 %) | naka-stream 53 %, Hyprland 32 %, viewer 31 % | wayvnc 21 %, Hyprland 23 % |
| Wire | 41 MB/s (damage + LZ4) | 42–47 MB/s (raw) |

The viewer follows the screen's refresh rate (115–117 of 120 images/s) and is twice as fast as
VNC measured on the same machine today. Its latency is ~22 ms from key press to the image on screen,
of which ~20 ms happen in Linux before the frame is ready (see below); vsock, decoding and
presenting add only ~1.5–2 ms.

**On the VNC comparison:** the study measured 17.2 ms and 62 images/s with a PowerShell RFB client;
today, with the same Hyprland and an RFB client inside the viewer (same method as the study: key
sent, time until the first framebuffer update arrives), wayvnc gave 42–48 ms and ~50 updates/s,
with or without the shim, capped at 60 or 120. This could not be explained in the session
(candidates: the WSL localhost TCP relay, Nagle, the client). So the honest comparison is:
**images/s clearly better (×2); latency better than VNC as measured today, ~5 ms worse than the
study's VNC figure** — and the study's figure did not include a viewer's decode and present
(about one more frame).

## How it works

```
 WSL (Hypr-Test)                                         Windows
 ┌──────────────────────────────────────────┐            ┌──────────────────────────────┐
 │ Hyprland 0.53 headless, d3d12 GPU        │            │ NakaniwaView.exe (C#, D3D11)     │
 │  (patched aquamarine + dxg-dmabuf-shim)  │            │  listens on AF_HYPERV, VmId  │
 │        ▲ screencopy      ▲ virtual kbd,  │  control   │  of the WSL VM, port 50600   │
 │        │ into GBM bo     │ virtual ptr   │ ◄────────► │  hello: size, refresh rate   │
 │ naka-stream ─ diff ─ LZ4 ─ 4 stripes ────┼──────────► │  4 receive threads, LZ4      │
 │  (C, wayland-client)                     │  4 data    │  decode, UpdateSubresource,  │
 └──────────────────────────────────────────┘  vsock     │  Present, keyboard hook      │
                                                         └──────────────────────────────┘
```

1. **Start.** `NakaniwaView.exe` listens on AF_HYPERV (address family 34) with the VmId of the WSL
   utility VM (read from `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\HostComputeService\
   VolatileStore\ComputeSystem`) and service id `{port:x8}-facb-11e6-bd58-64006a7986d3`, then runs
   `wsl.exe -d Hypr-Test -- bash box/linux/session.sh --port 50600`. Linux connects to the host
   (CID 2): **guest → host needs no admin rights**; host → guest timed out.
2. **Session.** `session.sh` starts Hyprland headless on the GPU if needed, creates output
   `NAKA-1` and runs `naka-stream`. The viewer's hello carries its size and the screen's refresh
   rate; naka-stream sets the monitor to `WxH@Hz` (`hyprctl keyword monitor`). A window resize sends
   a new size.
3. **Capture.** `wlr-screencopy` v3 into a GBM buffer (`GBM_BO_USE_RENDERING`, d3d12, offered to
   Hyprland through `zwp_linux_dmabuf_v1`): Hyprland copies on the GPU, naka-stream reads it back
   with `gbm_bo_map` (~1.5–2 ms at 1080p). Three buffers: one being captured, one waiting, one
   being sent; the next capture is asked for before the previous one is processed.
4. **Pacing.** (Since [smoothness.md](smoothness.md) the default is to wait for damage; the hybrid mode
   below is `--hybrid`.) Hybrid: while the user is active (input, or a changed frame in the last 500 ms),
   plain `copy` requests make Hyprland render at the monitor's rate, which follows the Windows
   screen (120 Hz here). When idle, `copy_with_damage` waits for a change and costs nothing. A key or
   mouse event cancels a waiting capture and requests a plain one at once.
5. **Encoding.** The frame is compared with the last one sent to shrink the damage box; small
   changes go as one stripe, large ones as 4 horizontal stripes, each LZ4-compressed by its own
   thread and sent on its own vsock connection (one stream does ~200–320 MB/s, four ~550 MB/s).
6. **Display.** The viewer decodes each stripe on its receive thread, copies it into a D3D11
   texture (`UpdateSubresource`) and presents (flip-discard swap chain, 2 buffers, maximum frame
   latency 1). Raw COM vtables, no extra library; built by the .NET Framework `csc` of Windows.
7. **Input.** A low-level keyboard hook turns Windows scancodes into evdev codes, sent to a
   `zwp_virtual_keyboard_v1` whose (pc105) keymap is the layout Windows uses (the viewer sends it
   as xkb names at start, when it comes back in front and when Windows changes it; Settings >
   Keyboard can choose another): the layout is applied by xkb in Linux, so every key, dead key and
   AltGr combination works as on a native session, AZERTY or QWERTY (AltGr's
   fake Left Ctrl is dropped; Alt+Tab goes to Linux, Ctrl+Alt+Tab stays with Windows). The mouse goes to
   `zwlr_virtual_pointer_v1` (absolute position, buttons, wheel); Hyprland draws the cursor.

### The capture blocker and the shim

Hyprland refused the d3d12 capture buffers: it checks every dmabuf a client sends with
`drmPrimeFDToHandle` on its render node, and in WSL those buffers are `dxgresource` fds, not kernel
dma-bufs, so the check fails ("invalid arguments for copy") although Hyprland's renderer imports
them fine. `dxg-dmabuf-shim.so`, preloaded into Hyprland only, lets that check pass for
`dxgresource` fds with a fake handle. Without it the capture goes through `wl_shm`, which costs
~9 ms of GPU sync plus ~8 ms of `glReadPixels` per 1080p frame inside Hyprland: ~50 images/s and
44 ms key → screen with the first version of the viewer. The proper fix belongs in Hyprland (skip
the handle check when the renderer can import the buffer) or in the WSL kernel driver.

## Measurements

Machine: see the study (AMD Radeon 890M, Windows 11 26200, WSL 3.0.5, Hyprland 0.53.3), screen
1920×1080 at 120 Hz. Measured by `NakaniwaView.exe --bench FILE`, which drives Linux itself through
the control connection (keys sent through the same path as a real key press, `weston-simple-egl`
started and stopped, `top` for Linux CPU).

- **Key → screen** = time from sending a key event (`a` typed in foot, then BackSpace) to the
  `Present` call of the first frame that changes (section 3: the first frame that changes the
  terminal's rectangle). Each sample waits for the screen to be idle first.
- **Images/s** = frames presented per second over 5 s, plus the worst and best second.
- **VNC** = naka-stream paused, `wayvnc --max-fps=N -o NAKA-1` on the same Hyprland, a raw-encoding
  RFB 3.8 client in the viewer connecting to `127.0.0.1:5900`; key → first framebuffer update
  received (no decoding or display counted, as in the study).

| Mode of naka-stream | Images/s (fullscreen GL) | Key → presented, idle | Idle cost |
|---|---|---|---|
| **hybrid (default)** | **115** | **22.8 ms** | none |
| `--poll` (always plain copy) | 117 | 21.3 ms | Hyprland renders 120 images/s with nothing changing |
| `--damage` (always wait for damage) | ~100 | 26.8 ms | none |
| first version (wl_shm, one capture at a time) | ~50 | 44 ms | — |

Where the ~22 ms go (naka-stream's own stats, idle desktop): ~20 ms from the key event to a frame
ready in Linux (foot reacting, Hyprland rendering at the next 120 Hz tick, the copy, the readback),
then ~0.5 ms diff + compress, ~1 ms vsock, ~0.3 ms decode, up to one Windows frame to present.
Hyprland itself is the main part: it renders a key press at its next frame, and the headless
output is paced by the plain copies we ask for.

The AZERTY check (`--bench-keys`) typed `azerty &é"'(-è_çà 1234567890 <> ~#€@ m,;:!` through the
virtual keyboard; foot showed exactly that.

## Limits and what is left

- **Not tested by hand yet:** the real Windows keyboard hook (AltGr, dead keys, Super) and the
  mouse; the benches inject keys through the protocol, not through the hook.
- **Super key:** the hook passes Windows+L and Ctrl+Alt+Del to Windows (they cannot be caught);
  Super alone is sent to Hyprland, so Windows' Start menu does not open while the viewer has focus.
- **Latency floor:** ~20 ms is spent in Linux before the frame exists. To go lower: a damage-driven
  render (Hyprland renders on input instead of at the next tick), or zero-copy sharing of the
  d3d12 texture with Windows (the frame is a `dxgresource` already: in theory a shared NT handle
  could be opened by D3D11 on Windows with no copy at all — not tried).
- **CPU:** naka-stream ~53 % of one core at 115 images/s (readback, diff, LZ4). Fine for a
  prototype; a GPU diff or the zero-copy path would remove most of it.
- **The shim** must be preloaded into Hyprland; a real build needs the fix upstream or a patched
  Hyprland, like the patched aquamarine.
- Not done: clipboard, several monitors, HiDPI scale, reconnection when WSL restarts, sound.
- **VNC figure:** the 17 ms of the study could not be reproduced today (42–48 ms with the same
  method). Worth re-checking with a real VNC viewer before using VNC numbers in a decision.
