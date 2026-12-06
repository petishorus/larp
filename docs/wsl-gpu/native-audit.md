# LARP on WSL — does it feel like a native Arch?

**Status:** first audit (2026-12-04/05), on top of [smoothness.md](smoothness.md). Goal set by the
owner before any new feature: LARP must feel like an Arch Linux installed on the PC. Each
criterion has a native reference, a measure on LARP, and what was done.
**Machine:** Radeon 890M laptop, screen 120 Hz, window 2434×1452, Windows scaling 200 %, rice
Jade & Tide. **Measure:** `LARP.exe --bench-full FILE` (sections 1b and 1c are new) unless noted.

## The grid

"Native" is what a native Arch + Hyprland gives on the same screen (hardware cursor, direct
scanout, 120 Hz). Status: ✅ as native or close; 🟡 usable but measurably behind; ❌ missing.

### Smoothness and latency (on mains power)

| Criterion | Native | LARP | Status |
|---|---|---|---|
| GL animation in a window (glmark2) | 120 images/s | 114–117, stutters 2–5 % | ✅ |
| Terminal printing fast (kitty) | 120 | 88–95, stutters 3–6 % | 🟡 |
| Workspace slide | 120 | **78–79** (was 69–71), stutters ~48 % | ❌ (see below) |
| Key → screen, foot (CPU-drawn) | ~8–12 ms | 14–15 ms | ✅ |
| Key → screen, Ghostty (the rice's terminal, GL) | ~10–15 ms | **28–34 ms** (was 38–47; GTK draws with cairo, 2026-12-05) | 🟡 |
| Mouse move → cursor on screen | 1 frame (hardware cursor) | 9.7 ms median | ✅ |
| Idle desktop | ~0 % CPU | ~0 %, 0–2 images/s; **Ghostty focused: 2 %** (was 113 %: its shader animation loop) | ✅ |
| Glitches (captures read too early) | none | 0 of 300 (`--probe-sync`) | ✅ |

**On battery** (Windows "Balanced", 2026-12-05 morning) everything is capped near 60 images/s
(glmark2 52, kitty 67, slide 52) and Ghostty's key → screen goes up to ~67 ms. The window is
still told 120 Hz; the GPU runs slower on battery. Plug the PC in to judge smoothness. Not changed
here (it is a Windows power setting).

**2026-12-06, on mains, the ~64 images/s came back** (Windows' mode read, not changed: Balanced,
whose mains overlay is already "Best performance"). Searched on LARP's side, at the reference size
(2434×1452):
- Not a code regression: since the reference (06b4c92) `larp-stream.c` gained only the button
  FIFO and the faster slide, `LarpView.cs` only the Alt+Tab change; Hyprland's config changes
  (keys, the switcher, `follow_mouse`) do not draw. The desktop layer off: the same.
- Not the viewer: Linux reports ~97 frames/s sent while the window shows 69, but Hyprland alone
  (`--probe-changes`, glmark2, no window) renders only ~105; the Radeon 890M is busier or slower
  than on the reference day. A 1 ms Windows timer held by a process: pointer 16.9 → 12.8 ms,
  images/s unchanged.
- **Linux on the RTX 5060** (`LARP_GPU=NVIDIA`, see [full-on-wsl.md](full-on-wsl.md)): glmark2
  **119 images/s, stutters 0.2 %**, Ghostty printing 88, slide 54; but from an idle desktop the
  first reaction is slow (Ghostty key 82 ms, foot 26, pointer 22.5: the NVIDIA GPU sleeps
  between bursts; with glmark2 running, a key shows in 4.6 ms). Not made the default: the owner's
  choice (smoothness under load vs reaction from idle and battery).
- Not the laptop's own mode either: G-Helper shows Balanced 90 W, GPU Standard (both GPUs on),
  120 Hz (owner's screenshot).
- Keeping the RTX awake does not help: it never sleeps (nvidia-smi: P8, 4.5 W at idle), it runs
  at low clocks between bursts. A tiny GPU job every 50 ms: Ghostty key 68 ms; a heavy one every
  4 ms (P5, +6 W): 57 ms. Dropped.
- **Both at once, as PRIME offload on a native laptop:** the desktop (Hyprland, Ghostty) on the
  Radeon and only the GL program on the RTX (`MESA_D3D12_DEFAULT_ADAPTER_NAME=NVIDIA` for
  glmark2 alone; clients hand Hyprland `wl_shm` buffers anyway, so no cross-GPU cost): glmark2
  **105 images/s, interval median 8.3 ms**, while the desktop keeps the Radeon's reactions
  (Ghostty key 39.7 ms, foot 16.5, pointer 15.8). Ghostty printing and the slide stay on the
  Radeon (54, 47).
  **Done (2026-12-06):** `prime-run` (`box/desktop/prime-run.sh`); apps whose desktop file asks
  for it (`PrefersNonDefaultGPU`, Steam, games) start on the RTX by themselves; a right click in
  the dock or the apps grid offers "Launch using Discrete Graphics Card" (or Integrated), as
  GNOME does on a laptop with two GPUs. The rofi launcher (Super+R) does not (rofi ignores the key).

### Input

| Criterion | Native | LARP | Status |
|---|---|---|---|
| AZERTY, AltGr, dead keys | xkb `fr` | the same xkb `fr` keymap in Linux; bench types `azerty &é"'(-è_çà`, `~#€@` | ✅ (hand test left) |
| Held key repeat | Hyprland's `repeat_rate` / `repeat_delay` | **fixed**: before, Windows' repeats were sent as new presses (~45 characters in 1.5 s); now 25, Hyprland's rate | ✅ |
| Caps Lock / Num Lock | keyboard lights = state | **fixed**: before, Linux kept its own state (Num Lock off: the keypad moved the cursor); now Windows' state is sent at start, on focus and after each press | ✅ |
| Super, Super+keys | Hyprland | Hyprland (Start menu does not open); Win+L and Ctrl+Alt+Del stay Windows' (cannot be caught) | ✅ |
| Alt+Tab | Hyprland | **Hyprland** (LARP's switcher, owner, 2026-12-06); Ctrl+Alt+Tab stays Windows' (to leave the window with the keyboard) | to check by hand |
| Mouse buttons, drag outside the window | yes | yes (Windows captures the mouse while a button is down) | ✅ |
| Wheel, high-resolution wheel, touchpad | `value120` | Hyprland turns small Windows deltas into `value120` (smooth); no touchpad gestures (pinch, 3-finger swipe) | 🟡 |
| Cursor shapes (text, resize, hand) | yes | yes (Hyprland draws the cursor) | ✅ |

### Window, screen and apps

| Criterion | Native | LARP | Status |
|---|---|---|---|
| Resize | — | desktop follows the window ~150 ms after the drag | ✅ (hand test left) |
| F11 / full screen | — | borderless full screen | ✅ (hand test left) |
| Scale = Windows scaling | per screen | **fixed**: was always 2; now the window's DPI (to 0.25), re-read after a move to another screen | ✅ |
| Refresh rate = screen's | per screen | **fixed**: was read once; now re-read after a move or a display change | ✅ |
| X11 programs (XWayland) | yes | **fixed**: WSLg's read-only `/tmp/.X11-unix` blocked XWayland; now replaced in this instance only | ✅ |
| Clipboard with Windows | — | **new**: text both ways (wl-copy / wl-paste on Linux) | ✅ (text only) |
| Sound | PipeWire | through WSLg's PulseAudio server (`PULSE_SERVER` reaches Hyprland's apps); no volume control in the rice | 🟡 |
| GL clients zero-copy | dma-buf | `wl_shm` (a readback per frame) | 🟡 |

### Stability

| Criterion | LARP | Status |
|---|---|---|
| WSL instance restarted / Hyprland or larp-stream gone | **new**: the window shows "Reconnecting to Linux" and comes back by itself (terminate of the instance: desktop back in ~9 s, Hyprland restarted) | ✅ |
| Sleep / resume | the connection survives if the WSL VM does; otherwise the reconnection above | hand test left |
| Long sessions | 15 min with no memory growth ([full-on-wsl.md](full-on-wsl.md)); 5 min under load on 2026-12-05 (glmark2, captures, workspace slides): Hyprland 253 → 266 MB, the same start-up rise, no crash | ✅ |

## What was changed

- `session.sh`: frees `/tmp/.X11-unix` (makes WSLg's shared mount private, then unmounts it, in
  this instance only; `/mnt/wslg/.X11-unix` and the other instances keep theirs) so Hyprland starts
  XWayland; `--scale auto` by default (`LARP_SCALE` still forces a number).
- `larp-stream.c`: drops repeated "pressed" events; `IN_LOCKS` (Caps / Num Lock state); the
  window's DPI in the hello's `flags` and in `IN_RESIZE`; `IN_CLIP` and `LVP1` (clipboard);
  unknown messages are ignored instead of closing.
- `dxg-dmabuf-shim.c`: removes `LD_PRELOAD` and `LD_LIBRARY_PATH` from Hyprland's environment
  once loaded: every program Hyprland started used to inherit them (the shim and the patched
  aquamarine), so their own `glFlush` became a `glFinish`. Checked: started programs no longer
  have them, captures still all complete (`--probe-sync 300`: 0).
- `larp-stream.c` (slide): the senders compress from the CPU copy of the frame that the diff
  keeps (`S.prev`) instead of reading the mapped capture buffer a second time: that buffer is GPU
  memory, slow to read. Workspace slide 69–71 → 78–79 images/s; nothing else changed.
- `LarpView.cs`: lock keys go to Windows and their state to Linux; key repeat dropped; DPI,
  refresh rate and size re-checked on move / DPI / display change, size rounded so that the
  logical size is whole; clipboard listener; reconnection (`Lost`, `Reconnect`); bench sections 1b
  (mouse → screen) and 1c (key repeat, lock keys).

## Left, in order of how much it shows

1. **Workspace slide ~78 images/s.** Two limits, measured on 2026-12-05 (mains):
   - Hyprland itself: without the window (`larp-stream --probe-changes`), it renders ~100
     different images/s during the slide loop with blur (~103 without), not 120; and ~20 of the
     captures per second it hands over are identical to the previous one. Next step on its side:
     the animation tick and the headless output's frame pacing (aquamarine patch).
   - larp-stream: a whole-screen change costs each sender ~3.5 ms of LZ4 and ~3.5 ms of send per
     stripe, so ~7 ms + the diff per frame. Fixed the slow part (re-reading GPU memory: 71 → 78).
     Tried without gain: LZ4 acceleration 4 and 8, 8 connections, 8 MB socket send buffers,
     Hyprland at 240 Hz. Left: overlap compression and sending (smaller chunks), or no readback at
     all (share the GPU texture with Windows).
2. **Ghostty ~32 ms** (foot 12–16). Where the time goes (2026-12-05, Ghostty 1.4 source): Ghostty
   draws each frame with OpenGL on the GPU, tries to hand it to GTK as a dma-buf, which Mesa d3d12
   cannot export in WSL, and falls back to "CPU presentation": it reads the whole frame back
   (~12 MB at this size) and gives GTK a memory texture. With its default GL renderer, GTK then
   uploads that texture again, draws the window, and Mesa reads it back once more into `wl_shm`
   for Hyprland, which uploads it. Four whole-window copies per frame.
   - **Done:** `GSK_RENDERER=cairo` for GTK 4 programs on WSL (`hyprland.lua`): GTK draws the
     memory texture straight into `wl_shm`, two copies less. 5 runs: median 28–34 ms, against
     38–47 with GL (the bench varies by ~5 ms from run to run). Same look (screenshots compared).
   - **Done:** the rice's shaders made Ghostty run its animation loop while focused: a frame every
     refresh, each through the copies above, **113 % of a core with nothing happening**. On WSL
     the base rice keeps the glow with `custom-shader-animation = false` (drawn when the text
     changes) and drops the cursor trail, which needs the loop. Now 2 %. No effect on latency.
   - Tried without gain: GTK repainting without waiting for the frame clock (`GDK_DEBUG=no-vsync`
     through a preload, as Ghostty overwrites `GDK_DEBUG`: 35 ms, more jitter), no shaders at all
     (34 ms), and earlier software rendering (llvmpipe, ~125 ms) and Hyprland at 240 Hz (47 ms).
   - **Left:** the two remaining copies (Ghostty's read-back, Hyprland's upload). Removing them
     means Ghostty drawing into a buffer that can be shared (GBM, as larp-stream's capture
     buffers) and GTK passing it to Hyprland as a subsurface: a patched Ghostty build, days of
     work with an uncertain end. Or foot as the rice's terminal: `box/desktop/foot.ini` and the
     base rice's `assets/foot/foot.ini` make it look like the rice's Ghostty (no ligatures, no
     glow); a choice for the owner.
3. **Battery**: ~60 images/s; maybe a note in the window, or "Best performance" advice.
4. Touchpad gestures (Windows precision touchpad → Wayland swipe/pinch), volume control in the
   rice (`pactl` works), the owner's hand tests.

## Hand tests (owner)

Open "LARP" from the Desktop, PC plugged in, then:

1. Type in the terminal: `@ # €` (AltGr), `^` then `e` → `ê`, hold a key (it repeats evenly).
2. Caps Lock and Num Lock: the keyboard light and the typing agree; the keypad types digits.
3. Super shortcuts of the rice, the wheel / touchpad in Firefox, Super+drag a window.
4. Resize the window, F11 twice, move it to another screen if you have one.
5. Copy text in Windows, paste in LARP (Ctrl+Shift+V in the terminal), and the other way.
6. Sleep the PC, wake it: LARP comes back by itself (or after "Reconnecting to Linux").

Say what felt wrong, and when.
