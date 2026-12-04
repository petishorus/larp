# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-04 (evening) — LARP on WSL: glitches, latency, smoothness

Done (branch `claude/project-thread-j5awh8`, PR to `next`), results in `docs/wsl-gpu/smoothness.md`:
- The glitches: with an animation on screen, 78 % of captures held rows of the previous image
  (Hyprland said "ready" before its GPU copy was done; no implicit sync in WSL). The shim now
  turns Hyprland's `glFlush` into `glFinish`: 0 of 300 (`larp-stream --probe-sync 300`).
- larp-stream waits for damage by default (plain copies made Hyprland 0.57 repaint everything);
  the aquamarine patch gives clients the refresh period. Ghostty key -> screen 45 -> 33 ms, foot
  22 -> 15 ms, glmark2 82 -> 117 images/s, stutters 46 -> 2 %.
- `session.sh`: gives the user back `/dev/dri/card0` when another WSL instance changed its group
  (Hyprland aborted at start), and drops WSLg's `DISPLAY` for larp-stream's commands.
- `LARP.exe --bench-full FILE`: the desktop bench (Ghostty, foot, glmark2, kitty, slide).

To check first (owner): open "LARP" and say whether the glitches are gone. `LARP.exe` itself was
not rebuilt (only its bench changed); the Linux side is in use as soon as Hyprland restarts.
Left: workspace slide ~50 images/s (Hyprland side), XWayland, zero-copy GL clients.

## 2026-12-04 (later) — LARP on WSL becomes "LARP", the main engine (decision 0015)

Done (same branch and PR to `next`):
- Decision [0015](decisions/0015-larp-on-wsl.md) (proposed, owner's choice): LARP stays on WSL and
  everything is built on it; the VM is kept but gets no new features.
- The window is `LARP.exe`, title and start screen "LARP"; `install-wsl.ps1` (through
  `build-viewer.ps1 -Full`) puts a "LARP" shortcut with the LARP logo on the Desktop and in the
  Start menu, and removes the old "LARP Full (WSL)" entry and `LARP Full WSL.exe`. The VM window
  still says "LARP Full" (`Larp.StartScreen.Title` defaults to it).
- Built and opened on the PC: title "LARP", the desktop streams; the Desktop shortcut points to
  `LARP.exe` with its icon.

Next: the items of "LARP on WSL" in `ROADMAP.md` (hand test first).

## 2026-12-04 — LARP Full on WSL (criterion 2 of decision 0014)

Done (branch `claude/project-thread-3oi7kk`, PR to `next`):
- `tools/wsl-gpu/install-wsl.ps1` installs the Arch instance `LARP-Full-WSL` (packages of the
  Arch Linux Archive of 2026-12-03: Hyprland 0.57.2, aquamarine 0.16.0 patched in `/opt/aqp`),
  the LARP tools and the base rice; `LARP Full WSL.exe` (now `LARP.exe`, see above) is
  the window, built with `LarpFull.cs` for the same look. Results: `docs/wsl-gpu/full-on-wsl.md`.
- Seen on the PC: Jade & Tide, Ghostty, title bars, blur identical in layout to the VM screenshot
  of the same size; ~115 images/s active, 0 idle; cold start ~5 s.
- Fixed on the way: `hypr_env` in `linux/full/lib.sh` (unbound `sig` when Hyprland is not running).

To check first (owner): open "LARP", type, AltGr, dead keys, Super shortcuts, mouse,
resize the window, F11. Criteria 3–5 are done (RTX 5060 with LARP_GPU=NVIDIA, memory flat over 15 min, components measured: docs/wsl-gpu/full-on-wsl.md).

## 2026-12-03 — Hyprland on the GPU in WSL: study + own viewer prototype

Done (published on `main`, branch `wsl-gpu` merged):
- Study `docs/wsl-gpu/feasibility.md`: Hyprland 0.53 renders on the GPU (d3d12) headless in WSL
  with a 2-change aquamarine patch; no kernel work, no `vkms`.
- Viewer prototype `docs/wsl-gpu/viewer.md`, code `tools/wsl-gpu/`: `larp-stream` (Linux,
  screencopy → diff → LZ4 → vsock) + `LarpView.exe` (Windows, C#, raw D3D11, keyboard hook).
  Measured by `LarpView.exe --bench`: 115 images/s at 120 Hz, key → screen median 22.8 ms,
  idle 0 % CPU; wayvnc on the same Hyprland: ~50 updates/s, 42–48 ms (the study's 17 ms with VNC
  could not be reproduced). AZERTY verified with keys injected through the protocol.
- Everything was tested only in the throwaway instance `Hypr-Test` (Hyprland still running there,
  with `dxg-dmabuf-shim.so` preloaded).

To check first (not yet confirmed by the owner):
- The real keyboard and mouse (the benches bypass the Windows hook):
  `& "$env:LOCALAPPDATA\Programs\LARP\LarpView.exe"`, then AltGr (`@ # €`), dead keys (`^` + `e`),
  Super+Return, Super+`&é"`, wheel, Super+drag, window resize. Log: `%LOCALAPPDATA%\LARP\wslview.log`.

Next:
- The owner discusses in the LARP Project of Claude Desktop whether this path goes on (Hyprland
  mode in LARP Lite, or instead of the LARP Full VM); its summary becomes a record in
  `docs/decisions/` (would revisit 0008/0009).
- Otherwise: "Rices on LARP Full" in `ROADMAP.md`. Still unconfirmed from 2026-12-01: window drop
  on screen edges (`larp-edges`, 32 px zones) and the Ghostty cursor trail.
