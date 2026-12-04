# LARP on WSL — glitches, latency and smoothness

**Status:** done (2026-12-04), on top of [full-on-wsl.md](full-on-wsl.md) (decision
[0015](../decisions/0015-larp-on-wsl.md)). Goal: get as close as possible to a native Linux
desktop: no glitches, lower latency, smoother animations. The VM path was not touched.
**Measure:** `LARP.exe --bench-full FILE` (below); `larp-stream --probe-sync N` and
`--probe-changes S` inside the instance, without the window.

## Summary

Same machine as before (Radeon 890M, screen 120 Hz, window 2434×1452, scale 2, rice Jade & Tide).
"Before" is the code of decision 0015 (hybrid capture, no GPU sync); "after" is this change.

| | Before | After |
|---|---|---|
| Captures with parts of the previous image (glmark2 running, 300 captures) | **234 (78 %)** | **0** |
| Key → screen, Ghostty (the rice's terminal), median | 45.4 ms (p95 61) | **32.7 ms** (p95 39) |
| Key → screen, foot (CPU-drawn terminal), median | 21.6 ms (p95 38) | **15.1 ms** (p95 18) |
| glmark2 window, images/s | 82 | **117** |
| glmark2 window, stutters (frame interval > 1.5 periods) | 46 % | **2 %** |
| kitty printing ~400 lines/s, images/s / stutters | 84 / 35 % | 88 / **6 %** |
| Workspace slide loop, images/s | 52 | 50 (unchanged, see "Left") |
| Idle desktop | ~2 images/s, ~0 % CPU | same |

## What was wrong, and the fixes

### 1. The glitches: captures read before Hyprland finished them

Mesa d3d12 has no `EGL_ANDROID_native_fence_sync`, so Hyprland runs without explicit sync. Its
`endRender` then only calls `glFlush()` and, at once, the "rendering done" callback, which sends
the screencopy `ready` event: it relies on the kernel's implicit sync of dma-bufs. In WSL the
capture buffers are dxgkrnl resources shared by two D3D12 devices (Hyprland's and
larp-stream's), with no implicit sync. larp-stream read the buffer back while Hyprland's GPU copy
was still running, and got rows of the previous capture: on screen, bands or patches of an older
image for one frame, whenever something moved.

`larp-stream --probe-sync N` shows it: each capture is read back at once, then 30 ms later; a
difference means the first read raced the copy. With an animation on screen: 234 of 300 captures
before the fix (78 %), 6 of 200 with only the clock and the cursor blinking; 0 after.

**Fix:** `dxg-dmabuf-shim.so` (already preloaded into Hyprland) turns Hyprland's `glFlush()`
into `glFinish()`, so `ready` is true. `LARP_SYNC=0` in Hyprland's environment turns it off (for
measurements). Its cost was measured: no loss on any case above (larp-stream's readback got
faster, from ~2.2 to ~1.1 ms, as it no longer waits for the copy itself).

### 2. Latency and stutters: every capture forced a full repaint

In Hyprland 0.57 a plain screencopy (`copy`, not `copy_with_damage`) damages the whole monitor
(`CScreencopyFrame::shareFrame`). larp-stream's "hybrid" mode asked for plain copies at the
screen rate while the user was active, so Hyprland repainted the whole 2434×1452 screen, blur
included, 120 times a second, on the GPU the applications use too.

**Fix:** larp-stream waits for damage by default (`copy_with_damage`): Hyprland only repaints
what changed, and the capture is the frame it rendered anyway. `--hybrid` (the old default) and
`--poll` stay for comparison. Since 0.57 the damage Hyprland reports is always the whole frame
(a `TODO` in `CScreenshareFrame::share`); larp-stream's own diff still finds the changed box.

### 3. Clients were told the screen runs at 60 Hz

aquamarine's headless output sends its `present` event with no refresh period, so Hyprland's
`wp_presentation` feedback said `refresh = 0`, and GTK (Ghostty) paced itself as on a 60 Hz
screen. The aquamarine patch now gives the refresh period (and a sequence number and a time):
Ghostty sees 8.33 ms. Alone it brought a few ms; the frame pacing of the client is now right.

`setup-wsl.sh` rebuilds the patched aquamarine when the patch changes (`/opt/aqp/version` holds
the version and the patch's checksum).

### 4. Found on the way

- **Hyprland did not start after another WSL instance started.** `/dev` is shared by every
  instance; Ubuntu's udev sets `/dev/dri/card0` to its own "video" group (gid 44), which does not
  exist in Arch, so Hyprland could not open it and aborted (`CHyprOpenGLImpl`, "failed to open
  /dev/dri/card0: Permission denied"). `session.sh` now gives the user access back with an ACL
  entry (`sudo setfacl`) before starting Hyprland. Nothing else changes on the device.
- **Commands run for the window opened in WSLg.** larp-stream inherited WSLg's `DISPLAY`, so an
  X11 program started through it (a bench) opened in a WSLg window. `session.sh` unsets it.
- **XWayland does not start** in the instance (`/tmp/.X11-unix` belongs to WSLg and is writable
  by others): X11-only programs do not run on the LARP desktop. Not fixed here.

## Where the time goes now

Key → screen in foot, 15 ms: the key reaches Hyprland, foot draws (CPU), Hyprland renders at its
next tick (up to 8.3 ms), copy + readback ~1 ms, diff + LZ4 + vsock ~2 ms, decode + present
~1.5 ms. Ghostty takes ~18 ms more than foot, in Ghostty itself: GL clients render on the GPU
but reach Hyprland through `wl_shm` (Mesa's Wayland platform cannot use d3d12 directly: "failed
to create dri2 screen", then "failed to export DMABUF, falling back to CPU presentation"), so
each Ghostty frame is read back (~4 ms at this size) and needs ~8.5 ms, a little more than one
120 Hz period: it often waits one more frame.

## Left (not done)

- **Workspace slide ~50 images/s.** Neither larp-stream (LZ4 ~3.4 ms and send ~3.4 ms per
  stripe) nor the window (upload 0.5 ms, present 1.4 ms) limits it: about half of the frames
  Hyprland renders during the loop are identical to the previous one. The prototype reached 111
  at 1080p without the rice; to investigate in Hyprland (blur, the slide at this size).
- **Zero-copy GL clients.** If Mesa's Wayland platform could hand d3d12 buffers to Hyprland as
  dma-bufs (as larp-stream's capture buffers are, through the shim), Ghostty would lose its
  readback; it needs work in Mesa (d3d12 has no DRM screen in WSL).
- `--render-hz N` (Hyprland renders at N Hz, e.g. 240, the window still at the screen's rate)
  helps clients that need a bit more than one period (kitty 59 → 82 images/s before the other
  fixes); not the default, as GPU games would then render twice as many frames.

## How to measure

- `LARP.exe --bench-full FILE` (or the dev build): key → screen in Ghostty (40 keys) and foot
  (25), images/s and frame pacing (idle, glmark2 window, kitty printing, workspace slide loop),
  key → screen with glmark2 next to the terminal. Takes ~3 minutes, opens the window; the
  render thread's and larp-stream's per-stage times go to `%LOCALAPPDATA%\LARP\wslview.log`
  once a second (also with `--stats`).
- Inside the instance (Hyprland running, no window needed): `~/.cache/larp-stream/larp-stream
  --probe-sync 300` (incomplete captures) and `--probe-changes 4` (images/s that really change).

## Native-feel audit, first pass (2026-12-05, in progress)

Fixed (measured with `LARP.exe --bench-full`, new sections 1b and 1c):
- **XWayland**: `session.sh` replaces WSLg's read-only `/tmp/.X11-unix` (made private first, so
  other instances are not affected) by a 1777 directory; Hyprland starts XWayland (`DISPLAY=:0`)
  and X11 programs open on the LARP desktop.
- **Key repeat**: Windows' repeated "down" events are dropped (window and larp-stream); a held
  key repeats at Hyprland's `repeat_rate` / `repeat_delay`, as on a native session (1.5 s held:
  25 characters, Hyprland's rate; before: Windows' ~45).
- **Caps Lock / Num Lock**: the keys go to Windows; Linux gets Windows' state at start, when the
  window comes back in front and after each press (keypad digits work when Num Lock is on).
- **Scale and refresh rate follow the screen**: the window sends its DPI; `--scale auto`
  (default) = Windows scaling to the nearest 0.25 (2 if the window sends none, as before);
  size, refresh rate and DPI are checked again after a move, a DPI or a display change.
- Pointer move -> cursor on screen: median 9.7 ms (new measure).

Measured, left: Ghostty key -> screen 33–41 ms (GL clients through `wl_shm`; llvmpipe was
tried: much worse, ~125 ms); workspace slide ~55–60 images/s with 45 % stutters; Windows
clipboard, sound, reconnection after a WSL restart, sleep / resume. Wheel: Hyprland already turns
small Windows deltas into `value120` (high-resolution wheels and touchpads scroll smoothly).
