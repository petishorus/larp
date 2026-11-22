# This folder is a WSL Desktop rice — notes for AI assistants

You are helping the user make a **rice** (a complete look) for WSL Desktop, an XFCE desktop in WSL.
Edit only this folder. Full guide: `~/.local/share/wsl-desktop/docs/RICES.md`.
Complete examples: `~/.local/share/wsl-desktop/rices/command-center/` (eww widgets: bar + dashboard,
the model for "unixporn"-style rices) and `rices/hacker/` (XFCE panel, GTK CSS, prompt). Helpers: `~/.local/share/wsl-desktop/linux/lib.sh`.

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
eww.scss is GTK3 CSS: an unsupported property (line-height, display, gap…) disables the whole file;
labels with CSS letter-spacing need `:show-truncated false` (else eww cuts them with "…"). Other
components: eww, bspwm, i3, polybar, rofi, dunst, conky, feh. No Wayland tools (Hyprland, Quickshell).

**You cannot see the desktop, and you must not drive it.** `rice apply`, `rice dev`, `rice shot`
and `rice reset` act on the user's live desktop: never run them yourself — ask the user to run them
in a terminal *inside* the WSL Desktop window (they refuse to run elsewhere). You may run
`rice check <id>`, `rice info <id>`, `rice log`, `eww logs` and read files.

If you work in a Windows copy of the rice (Claude Desktop cannot open `\\wsl…` folders), the user runs
`rice apply <id> --from <that folder>` once, then `rice dev <id> --from <that folder>`: your saves
are copied into WSL within a second and shown live.

Loop: the user runs `rice apply <id>` once, then keeps `rice dev <id>` running: every file you save
shows at once (rice.toml, assets/eww, wallpapers, CSS, picom). Ask what they see (or for a
screenshot) → adjust. Work in small steps. When it looks right, the user runs `rice shot <id>`;
then `rice check <id>` must print `[ok]` (before the shot it reports the missing preview — normal).
`author` in rice.toml: suggest the user's GitHub name. Sharing: this folder is ideally a clone of the
rice's own GitHub repository (`rice export`); the user commits and pushes it (you may prepare the
commit message), others run `rice install <owner>/<repo>`, public or private — see "Your rice = your
GitHub repository" in `~/.local/share/wsl-desktop/docs/RICES.md`. Keep a `README.md` here up to date.
