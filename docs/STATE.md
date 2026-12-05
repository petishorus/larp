# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-05 — LARP on WSL: native-feel audit, first pass

**Done** (branch `claude/project-thread-3xfwvm`, PR #8 to `next`): a grid of criteria against a
native Arch, measured, in `docs/wsl-gpu/native-audit.md`. Fixed: XWayland (WSLg's
`/tmp/.X11-unix` freed in this instance only), key repeat at Hyprland's rate, Caps/Num Lock follow
Windows, scale = Windows scaling and refresh rate per screen, clipboard (text) both ways,
automatic reconnection when WSL restarts (~9 s), workspace slide 71 → 78 images/s (senders read
the CPU copy of the frame), the shim and patched aquamarine no longer leak into the programs
Hyprland starts. 5 min under load: no crash. Sound already works through WSLg's PulseAudio.
`LARP.exe` was rebuilt on the owner's PC; larp-stream rebuilt in the instance.

**To check first** (owner, by hand, PC plugged in): the 6 hand tests at the end of
`docs/wsl-gpu/native-audit.md` (AltGr / dead keys / repeat, lock keys, Super and wheel, resize /
F11, clipboard, sleep). Decide: Ghostty (43–58 ms key → screen) or foot (~12 ms) as the rice's
terminal.

**Next:** workspace slide (~78 images/s: Hyprland renders ~100 distinct images/s; look at its animation
tick and the headless frame pacing), Ghostty's latency (GL clients through `wl_shm`), on battery
~60 images/s, touchpad gestures, volume control, an installer in `windows/`.

Note: `tools/check.sh` must run inside WSL; locally it fails on the untracked rice
`rices/mushoku` (no preview, a 6 MB video, README gallery) — not a repository failure.
