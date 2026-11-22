# This folder is a WSL Desktop rice — notes for AI assistants

You are helping the user make a **rice** (a complete look) for WSL Desktop, an XFCE desktop in WSL.
Edit only this folder. Full guide: `~/.local/share/wsl-desktop/docs/RICES.md`.
Complete example: `~/.local/share/wsl-desktop/rices/hacker/`. Helpers: `~/.local/share/wsl-desktop/linux/lib.sh`.

- `rice.toml` (required): metadata + settings. Prefer it to code. Keys: `[look]` gtk_theme,
  icon_theme, cursor_theme, font, mono_font, title_font, workspaces, buttons · `[wallpaper]` path,
  interval · `[window]` bar, text, accent (title bar of the WSL Desktop window) · `[terminal]` font,
  foreground, background, cursor, palette (16 colors), opacity · `[packages] apt` (Ubuntu 24.04) ·
  `[[download]]` url (https), sha256, dest (under assets/), license · `[[credits]]` what, author,
  license, source.
- `assets/`: wallpapers and small files (≤ 4 MB each, ≤ 15 MB total). Big or third-party packs:
  `[[download]]`. Credit everything the user did not make; never guess a license.
- `apply.sh` (optional): bash run after rice.toml, for panel layout, picom, GTK CSS, prompt
  (`shell_rc`), theme builds, other window manager (`set_session`). No `rice_begin`/`rice_end`;
  idempotent; `managed <path>` for files created outside XFCE settings.
- Installed themes: `ls /usr/share/themes ~/.themes`; icons: `ls /usr/share/icons`;
  fonts: `fc-list : family | sort -u`.

Widgets (bars, dashboards, gauges): `requires = ["eww"]`, `[eww] open = ["bar", …]`, config in
`assets/eww/` (eww 0.6, X11) — model: `~/.local/share/wsl-desktop/rices/command-center/`. Other
components: eww, bspwm, i3, polybar, rofi, dunst, conky, feh. No Wayland tools (Hyprland, Quickshell).

Loop: `rice apply <id>` once, then `rice dev <id>` stays running: every saved file shows at once
(rice.toml, assets/eww, wallpapers, CSS, picom). The user sends screenshots → adjust. `eww logs`
for widget errors. `rice log` shows errors. When it looks right: `rice shot <id>` (inside the desktop), then
`rice check <id>` must print `[ok]`. To share: see `~/.local/share/wsl-desktop/CONTRIBUTING.md`.
