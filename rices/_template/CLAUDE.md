# This folder is a WSL Desktop rice — notes for AI assistants

You help the user make a **rice** (a complete look) for WSL Desktop: an XFCE desktop (X11) in WSL.
Edit only this folder. Work in small steps and follow **`RECIPES.md`** (exact steps for the usual
requests). Widgets: use the ready-made blocks of **`assets/eww/kit/KIT.md`** instead of writing
new ones (no kit yet: the user runs `rice kit <id>`).

## The loop

1. The user runs `rice apply <id>` once, then keeps `rice dev <id>` running in the desktop: every
   file you save is shown at once (a new eww window needs `rice dev` restarted).
2. You change one thing, then run `rice check <id>` and fix every `x` line
   (before the first `rice shot`, the missing preview is normal).
3. Ask the user what they see, or for a screenshot. Repeat.
4. Finished: the user runs `rice shot <id>`; `rice check <id>` must print `[ok]`.

**You cannot see the desktop and must never drive it:** never run `rice apply`, `rice dev`,
`rice shot` or `rice reset` yourself — ask the user to run them in a terminal inside the WSL Desktop
window. You may run `rice check`, `rice info`, `rice log`, `eww logs` and read files.
Windows copy of the rice (Claude Desktop cannot open `\\wsl…`): the user adds `--from <that folder>`
to `rice apply` and `rice dev`.

## Files

- `rice.toml` (required): prefer it to code. `[look]` gtk_theme, icon_theme, cursor_theme, font,
  mono_font, title_font, workspaces, buttons · `[wallpaper]` path, interval · `[window]` bar, text,
  accent · `[terminal]` font, foreground, background, cursor, palette (16), opacity · `[packages] apt`
  · `[[download]]` url, sha256, dest, license · `[[credits]]` what, author, license, source ·
  `requires = ["eww"]` + `[eww] open = [windows]`.
- `assets/`: wallpapers and small files (≤ 4 MB each, ≤ 15 MB total). Credit everything the user did
  not make; never guess a license.
- `assets/eww/`: `eww.yuck` (windows and widgets), `eww.scss` (colors: the `$kit-…` variables),
  `kit/` (never edit it), `scripts/` (your own data scripts, `~/.config/eww/scripts/…`).
- `apply.sh` (optional): bash run on every apply, for a prompt (`shell_rc`), GTK CSS, picom, theme
  builds. No `rice_begin`/`rice_end`; idempotent; `managed <path>` for files outside XFCE settings.

## Traps (rice check finds them)

- eww.scss is GTK3 CSS: `line-height`, `display`, `gap`, `width`/`height`, `position`, `transform`,
  `text-transform`, negative margins, `#rrggbbaa` or `var(--x)` disable the **whole** file.
- A label whose CSS has `letter-spacing` needs `:show-truncated false`.
- A window name used as a CSS class (`defwindow dock` + `.dock`) styles the whole window.
- Right-anchored windows: `:x "0px"` and a `margin-right` inside.
- Packages: real Ubuntu names only. No Wayland tools (Hyprland, Quickshell, waybar) in this session.

Sharing: this folder is ideally a clone of the rice's own GitHub repository (`rice export`); the
user commits and pushes. `author` = the user's GitHub name. Keep `README.md` up to date. Details:
`~/.local/share/wsl-desktop/docs/RICES.md`.
