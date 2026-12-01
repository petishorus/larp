# State — latest session notes

Short notes for the next session (Claude Code or a chat): what was just done, what is half done,
what to check first. Replace them at the end of each session (`/session-end`); the long-term
plan is `ROADMAP.md`.

## 2026-12-01 — move to Claude Code

Done (chat sessions, Nov 29 – Dec 1):
- Base rice "Jade & Tide" on LARP Full: title bars (hyprbars), Windows-like placement
  (Super+arrows, maximize toggle, arrange, show desktop, close all, cascade), taskbar, four desktop
  dots, rofi start menu and launcher, calendar on the clock, terminal (starship capsule prompt,
  fastfetch banner, glow + cursor-trail shaders), Firefox, GTK/Qt, jade folders, notifications.
- Development loop for Claude Code: `tools/vm`, `tools/full-proto/vm.sh`, `dev-vm.sh`,
  `.claude/` (settings, skills), `docs/DEVELOPING.md`.

To check first (not yet confirmed by the owner):
- Window dropped on a screen edge: `larp-edges` now uses a 32 px zone and the bar for the top.
  `bash tools/vm logs` shows `edges.log`; ask the owner to drag a window with the pointer against
  the left edge, then against the bar.
- Ghostty cursor trail (`linux/full/base/assets/ghostty/trail.glsl`): visible when the cursor
  jumps (Enter, click)? Liked? Terminal still fluid with both shaders?

Next: see "Rices on LARP Full" in `ROADMAP.md` (LARP taskbar, sound, personal rice test, preview).
