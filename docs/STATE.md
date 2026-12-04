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

## 2026-12-04 — LARP on WSL: port, criteria of 0014, then "LARP", the main engine (0015)

Done (on `next`, PRs #2, #4, #5):
- `tools/wsl-gpu/install-wsl.ps1` installs the Arch instance `LARP-Full-WSL` (Arch Linux Archive
  of 2026-12-03: Hyprland 0.57.2, aquamarine 0.16.0 patched in `/opt/aqp`), the LARP tools and the
  base rice "Jade & Tide", and builds `LARP.exe` with a "LARP" shortcut (LARP logo) on the Desktop
  and in the Start menu. Verified on the PC: same layout as the VM screenshot, ~115 images/s active,
  0 idle, cold start ~5 s; window title "LARP"; Desktop shortcut target and icon correct.
- Criteria 3–5 of 0014 passed: RTX 5060 (`LARP_GPU=NVIDIA`), memory flat over 15 min with glmark2,
  quickshell/kitty/waybar/rofi measured (`docs/wsl-gpu/full-on-wsl.md`).
- Decision [0015](decisions/0015-larp-on-wsl.md) (proposed, owner's choice): LARP stays on WSL and
  everything is built on it; the VM ("LARP Full") is kept but gets no new features.
- Fixed on the way: `hypr_env` in `linux/full/lib.sh` (unbound `sig` without Hyprland), the
  window started minimized (0x0 monitor), Hyprland's start-hyprland warning.

To check first (owner, by hand — criterion 1 of 0014, not done yet): open "LARP" from the Desktop,
type, AltGr (`@ # €`), dead keys (`^` + `e`), Super shortcuts, wheel, Super+drag, resize the
window, F11. Log: `%LOCALAPPDATA%\LARP\wslview.log`; `~/hyprland.log` in the instance.

Next: the "LARP on WSL" item in `ROADMAP.md`: hand test, then clipboard with Windows, sound,
reconnection when WSL restarts, an installer in `windows/`.
