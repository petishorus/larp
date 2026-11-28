---
description: Create a LARP Lite rice from a description of the look you want
argument-hint: <id> <description of the look>
---
Create a new LARP Lite rice. Arguments: $ARGUMENTS (first word = rice id, the rest = the look).

1. Read `CLAUDE.md`, `docs/RICES.md`, `rices/_template/`, and the examples `rices/command-center/`
   (eww widgets) and `rices/hacker/` (XFCE panel). Ask 2-3 short questions about the look if the
   description leaves colors, widgets or wallpaper open.
2. Create `rices/<id>/` from `rices/_template/` (replace `__ID__` and `__AUTHOR__`; ask the user
   their GitHub name for `author`). Remove `rices/<id>/CLAUDE.md` and `RECIPES.md` (keep following
   the recipes). Widgets: copy `linux/eww-kit/` (kit.yuck, _kit.scss, KIT.md, scripts/) to
   `rices/<id>/assets/eww/kit/` and start from `linux/eww-kit/starter/` (eww files + apply.sh).
3. Design a coherent palette (bar, terminal 16 colors, accent) matching the description, choose
   a GTK theme / icons / fonts available as Ubuntu 24.04 packages (or a theme from its official
   repository installed in `apply.sh`), and fill `rice.toml`. Use `apply.sh` only when needed.
4. Wallpapers: only images the user provides or that are clearly licensed for sharing; put small
   ones in `assets/wallpapers/`, big packs in `[[download]]` with sha256; add `[[credits]]`.
5. Run `python3 linux/ricekit.py check rices/<id>` and fix everything except the missing preview
   (it also lints eww: GTK3 CSS, cut labels, window/class clashes, missing windows or scripts).
6. Tell the user how to try it — you must NOT run `rice apply/dev/shot` yourself (they act on the
   live desktop): copy the folder to `~/.config/wsl-desktop/rices/<id>` (in the LARP Lite distro (`WSL-Desktop`)),
   then the user runs `rice apply <id>` once and keeps `rice dev <id>` running inside the desktop.
   Edit `~/.config/wsl-desktop/rices/<id>` while they watch, in small steps; copy the final files
   back to `rices/<id>/`. Finally the user runs `rice shot <id>`; copy `preview.jpg` here, run
   `python3 linux/ricekit.py gallery` and `bash tools/check.sh`, and commit on a branch.
