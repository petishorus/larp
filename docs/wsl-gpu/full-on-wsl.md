# LARP Full on WSL — the VM's desktop in an Arch WSL instance

**Status:** experimental (2026-12-04), criterion 2 of [decision 0014](../decisions/0014-hyprland-gpu-in-wsl.md)
("prototype ported to a throwaway Arch WSL instance with Hyprland 0.57, the aquamarine patch
rebased, the shim checked, and the base rice applied unchanged"). Nothing of the VMware VM was
changed. Since [decision 0015](../decisions/0015-larp-on-wsl.md) this is LARP's main engine, and
its window is called simply "LARP" (`LARP.exe`, an icon on the Desktop).
**Code:** `box/` and `distros/arch/` (install: its [README](../../box/README.md)).
**Glitches, latency, smoothness:** [smoothness.md](smoothness.md) (2026-12-04: incomplete captures fixed,
key -> screen 33 ms in Ghostty and 15 ms in foot, glmark2 117 images/s).

## Result

The same desktop as the VM, in a window that looks like "LARP Full.exe":

| | LARP Full (VM) | LARP Full on WSL |
|---|---|---|
| System | Arch, Hyprland 0.57.2, aquamarine 0.16.0 | same versions (Arch Linux Archive of 2026-12-03) |
| Config | `box/desktop/hyprland.lua` + `settings.lua` + rice | the same files, unchanged |
| Rice | Jade & Tide (`rice reset`) | the same, applied by the same `rice` command |
| Renderer | vmwgfx (SVGA3D) | D3D12 (AMD Radeon 890M) through Mesa d3d12 |
| Screen | window size, scale 2 (`larp-autofit`) | window size, scale 2 (`larp-stream --lua --scale 2`) |
| Window | `LARP Full.exe`: title "LARP Full", icon, start screen, title bar in the rice's colors, F11, place kept | `LARP.exe` ("LARP" on the Desktop, decision 0015): the same, titled "LARP" (its start screen and helpers are `LarpFull.cs`, compiled in) |
| Cold start (window → desktop) | ~21 s | ~5 s (WSL instance ~2 s, Hyprland ~1.5 s) |
| Images/s while active | — | 105–118 at 120 Hz; 0 when idle |

Checked on the PC (2434×1452 window, 200 % Windows scaling): the bar, the wallpaper, Ghostty with
the fastfetch banner and the starship prompt, the hyprbars title bars, borders, blur and opacity
match the VM screenshot of the same size (`legacy/vm/.probe/screen.png`) pixel for pixel
in layout. The title bar colors arrive through `larp-bridge notify frame` as in the VM.

Not checked yet (needs the owner): the keyboard and mouse by hand (criterion 1), F11 and the
full-screen button of the bar, resizing the window.

## Criteria 3 to 5 of decision 0014 (2026-12-04, same machine)

**3. Another GPU — passed for the RTX 5060.** `LARP_GPU=NVIDIA` (or the word in
`~/.config/wsl-desktop/full/gpu`) sets `MESA_D3D12_DEFAULT_ADAPTER_NAME` for Hyprland and
larp-stream (they share the capture buffers, so both must use the same adapter). Hyprland's log:
`Renderer: D3D12 (NVIDIA GeForce RTX 5060 Laptop GPU)`; the desktop and a kitty window render
correctly; `larp-stream --probe`: 116 captures/s through dmabuf. Default (no setting): the
Radeon 890M, Windows' choice. No GPU of a third vendor was available.

**4. Memory over time — passed (15 minutes instead of one hour, owner's choice).** glmark2
(`build`, `shading`, `texture`, 60 s per run) in a loop, `larp-stream --probe` (120 dmabuf
captures through the shim) in a loop, and the window streaming at the same time; Hyprland
sampled every minute:

| Minute | 0 | 1 | 5 | 10 | 15 |
|---|---|---|---|---|---|
| Hyprland RSS | 230 MB (start) | 245.4 MB | 245.3 MB | 245.4 MB | 245.4 MB |
| Hyprland fds | 72 | 72 | 72 | 79 | 84 |

14 glmark2 runs, 273 probe runs (~33,000 captures with a fake handle from the shim); memory flat
after the first minute, free memory in WSL steady (22.7–22.9 GB). The VMware shim's leak showed
within minutes; none here.

**5. Components — passed, with numbers to judge.** Images that changed on screen per second,
from larp-stream's statistics (screen at 120 Hz, window 2434×1452, scale 2, Radeon 890M):

| | Changed images/s |
|---|---|
| quickshell (`PanelWindow` with a looping animation) | 112–117 |
| kitty printing ~500 lines/s | 74–81 |
| workspace slide (Hyprland animation, blur on) | ~79 |
| waybar redraws (signal 8 ten times) | 51–56 |
| rofi | opens at once (first second ~30, then idle); typing filters as expected |

quickshell reaches the screen's rate; kitty and the workspace slide stay near 80 images/s at this
size with blur (the prototype measured 111 for a slide at 1080p without the rice). Whether that
feels fluid is for the owner's hand test.

## What the port needed

- **aquamarine 0.16.0**: the 0.10 patch (`aquamarine-headless-d3d12.patch`) applies unchanged
  (offsets only). Built into `/opt/aqp`; Hyprland is started with `LD_LIBRARY_PATH=/opt/aqp/lib`.
- **dxg-dmabuf-shim**: unchanged; Hyprland 0.57 still checks client dmabufs with
  `drmPrimeFDToHandle`.
- **The monitor in Lua**: `hyprctl keyword monitor` is gone with the Lua config. larp-stream
  `--lua` runs `hyprctl eval 'hl.monitor({...})'` and writes the rule to
  `~/.cache/wsl-desktop/full/monitor.lua`, which the protected base loads on every reload (like
  `larp-autofit` in the VM), so applying a rice keeps the size and scale. Output `LARP-1`.
- **larp-bridge**: `bridge-wsl.sh` instead of the VM's TCP bridge: `notify` writes a line to a FIFO
  of larp-stream (`$XDG_RUNTIME_DIR/larp-stream.notify`), which sends it to the window on the
  control connection (`LVN1` + length + text). `clip-set` / `clip-get` use the Wayland clipboard
  only. No `larp-autofit` or `larp-clipboard` in WSL (the base config's calls to them do nothing).
- **Keyboard layout**: `settings.lua` is `fr`, the keymap of larp-stream's virtual keyboard.

## Pitfalls found

- `system()` in larp-stream always "failed": `main()` ignores `SIGCHLD`, so `system()` loses the
  exit status. Commands whose result matters go through `run_wait()`.
- `wsl.exe -d X -- bash -c '... $VAR ...'` expands `$VAR` in an outer shell first; use
  `wsl.exe -d X -e bash -c '...'` for scripts with variables.
- `rice reset` without a running Hyprland stopped on `sig: unbound variable` in `hypr_env`
  (`extensions/ricing/lib.sh`); fixed (the VM always had Hyprland running).
- First start: Hyprland 0.57 shows its "Hyprland updated" window once, as in the VM.
- The image's first-run script (pacman keyring) does not run with `--no-launch`:
  `bootstrap-root.sh` does it.

## Limits

Those of the viewer ([viewer.md](viewer.md)): no Windows clipboard, sound, several monitors or
reconnection; Super goes to Hyprland; one machine and one GPU tested. Plus: `larp-edges` (drop a
window on a screen edge) reads `/dev/input`, which does not exist in WSL, so it stops at start
("no readable mouse" in `edges.log`); GPU clients reach Hyprland by CPU copy (`wl_shm`); XWayland does not
start (`/tmp/.X11-unix` belongs to WSLg), so X11-only programs do not run. Latency and smoothness:
[smoothness.md](smoothness.md).
