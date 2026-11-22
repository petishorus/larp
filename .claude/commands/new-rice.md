---
description: Create a WSL Desktop rice from a description of the look you want
argument-hint: <id> <description of the look>
---
Create a new WSL Desktop rice. Arguments: $ARGUMENTS (first word = rice id, the rest = the look).

1. Read `CLAUDE.md`, `docs/RICES.md`, `rices/_template/` and `rices/hacker/` (example).
2. Create `rices/<id>/` from `rices/_template/` (replace `__ID__` and `__AUTHOR__`; ask the user
   their GitHub name for `author`). Remove `rices/<id>/CLAUDE.md`.
3. Design a coherent palette (bar, terminal 16 colors, accent) matching the description, choose
   a GTK theme / icons / fonts available as Ubuntu 24.04 packages (or a theme from its official
   repository installed in `apply.sh`), and fill `rice.toml`. Use `apply.sh` only when needed.
4. Wallpapers: only images the user provides or that are clearly licensed for sharing; put small
   ones in `assets/wallpapers/`, big packs in `[[download]]` with sha256; add `[[credits]]`.
5. Run `python3 linux/ricekit.py check rices/<id>` and fix everything except the missing preview.
6. Tell the user how to try it: `.\windows\install.ps1 -Quick` from Windows (or copy the folder to
   `~/.config/wsl-desktop/rices/`), then `rice apply <id>` inside the desktop, send a screenshot;
   iterate. Finally `rice shot <id>`, copy `preview.jpg` here, `python3 linux/ricekit.py gallery`,
   `bash tools/check.sh`, and open a pull request (CONTRIBUTING.md).
