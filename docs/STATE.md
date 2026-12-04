# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-04 — LARP on WSL: the main engine, then glitches and latency fixed

**Done** (published on `main`, PRs #2, #4–#7):
- `LARP-Full-WSL` (Arch, Hyprland 0.57.2, patched aquamarine in `/opt/aqp`, rice Jade & Tide),
  window `LARP.exe` with a "LARP" shortcut on the Desktop and in the Start menu, installed by
  `tools/wsl-gpu/install-wsl.ps1`. Decision [0015](decisions/0015-larp-on-wsl.md): LARP stays on
  WSL; the VM is kept but frozen. Criteria 3–5 of 0014 passed (`docs/wsl-gpu/full-on-wsl.md`).
- Glitches fixed (verified by measure): captures were read before Hyprland's GPU copy ended (no
  implicit sync in WSL); the shim turns `glFlush` into `glFinish`: incomplete captures 234/300 → 0.
- Latency and stutters (measured with `LARP.exe --bench-full`): larp-stream waits for damage by
  default, aquamarine gives clients the refresh period. Ghostty key → screen 45 → 33 ms, foot
  22 → 15 ms, glmark2 82 → 117 images/s, stutters 46 → 2 %. Details: `docs/wsl-gpu/smoothness.md`.
- `session.sh` restores access to `/dev/dri/card0` when another instance's udev changed its group,
  and drops WSLg's `DISPLAY` for larp-stream's commands.

**To check first** (owner, by hand — criterion 1 of 0014): open "LARP" from the Desktop; say
whether any glitch is left (when: typing, moving a window, switching desktops); type, AltGr
(`@ # €`), dead keys (`^` + `e`), Super shortcuts, wheel, Super+drag, resize, F11. Logs:
`%LOCALAPPDATA%\LARP\wslview.log`, `~/hyprland.log` in the instance. `LARP.exe` was not rebuilt
since the fixes (only its bench changed).

Note: `tools/check.sh` must run inside WSL; locally it fails on the untracked rice
`rices/mushoku` (no preview, a 6 MB video, README gallery) — not a repository failure.

**Next:** "LARP on WSL" in `ROADMAP.md`: workspace slide (~50 images/s, Hyprland side),
XWayland, clipboard with Windows, sound, reconnection when WSL restarts, an installer in `windows/`.
