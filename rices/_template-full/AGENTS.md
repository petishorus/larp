# This folder is a Nakaniwa rice — notes for AI assistants

For any AI agent opened in this folder (Claude Code, Gemini CLI, Codex, GitHub Copilot, Cursor,
Cline…). You help the user make a **rice** (a complete look) for Nakaniwa: **Hyprland 0.57** (Lua
config, Wayland) on Arch Linux in WSL, shown as a Windows app. Edit only this folder. Work in small
steps and follow **`RECIPES.md`** (exact steps for the usual requests). Full reference:
`~/.local/share/nakaniwa/docs/RICES.md`. The rice's id is the `id` of `rice.toml`.

## The loop

1. The user runs `rice apply <id>` once, then keeps `rice dev <id>` running (in a terminal of the
   desktop, Super+Enter, or any terminal of the Nakaniwa instance): every file you save is shown at once — Hyprland, waybar,
   quickshell, eww, wallpaper, terminal colors.
2. You change one thing, then run `rice check <id>` (if you cannot run commands, ask the user to) and fix every `x` line (it also checks the Lua
   syntax of `assets/hypr/rice.lua`; before the first `rice shot`, the missing preview is normal).
3. Ask the user what they see, or for a screenshot. Repeat.
4. Finished: the user runs `rice shot <id>`; `rice check <id>` must print `[ok]`.

**You cannot see the desktop and must never drive it:** never run `rice apply`, `rice dev`,
`rice shot` or `rice reset` yourself. You may run `rice check`, `rice info`, `rice log`,
`hyprctl configerrors`, read the logs in `~/.cache/nakaniwa/full/` and read files.

## Files

- `rice.toml` (required, `engine = "full"`): prefer it to code. `[hyprland]` gaps_in, gaps_out,
  border_size, active_border (1-4 colors), border_angle, inactive_border, rounding, active_opacity,
  inactive_opacity, blur, blur_size, blur_passes, shadow, shadow_color, animations
  (default/fast/none), layout (dwindle/master), terminal, launcher · `[look]` icon_theme,
  cursor_theme, gtk_theme, font, mono_font · `[wallpaper]` path, interval · `[window]` bar, text,
  accent (title bars of the windows) · `[terminal]` font, foreground, background, cursor,
  palette (16), opacity · `[packages] pacman` (official Arch packages only) · `requires`
  (components) · `[[download]]` · `[[credits]]`.
- `assets/hypr/rice.lua`: everything else in Hyprland Lua — curves and animations, extra
  shortcuts, `hl.config({...})` for any option; window rules and the rest: https://wiki.hypr.land
- `assets/<component>/`: the configuration of each component of `requires`, linked as
  `~/.config/<component>`: `waybar/config.jsonc` + `style.css`, `quickshell/shell.qml`,
  `eww/eww.yuck` + `eww.scss` (+ `[eww] open`), `rofi/config.rasi`, `mako/config`…
- `assets/wallpapers/`: images (≤ 4 MB each, ≤ 15 MB total). Credit everything the user did not
  make; never guess a license.
- `apply.sh` (optional): bash run on every apply: `autostart <name> <command>` (a program started
  with the desktop), `set_wallpaper`, `shell_rc` (prompt), `link_config`, `pacman_install`.

## Nakaniwa's protected base (never fight it)

Nakaniwa owns the screen size (`hl.monitor`), the keyboard layout (`kb_layout`), its helpers
(naka-autofit, naka-bridge, naka-clipboard) and these shortcuts: Super alone (Activities),
Super+Enter (terminal), Alt+F2 / Super+R / Alt+D (launcher), Super+Escape (Nakaniwa menu), Super+ A, S,
D, E, G, H, M, Q, T, V, C, Tab, F11, arrows, Page Up / Page Down, 1…9 (some also with Shift or
Ctrl), Alt+Tab, Alt+F4, Ctrl+Alt+T, Ctrl+Alt+Left / Right, Print; Enter, Escape and F11 also with
Alt. The full table: docs/RICES.md, "The protected base". Keep the bar's buttons for `naka-menu`, full screen
(`naka-bridge notify fullscreen`) and `naka-menu power`: people rely on them, and
`naka-windows bar` (hidden windows) if the bar has room. Windows are free (floating) or tiled by
the user's choice: a rice styles them, it does not force one mode. The rice adds its own shortcuts on other keys and chooses the terminal and launcher
with `[hyprland] terminal` / `launcher`.

## Traps (rice check finds most of them)

- Hyprland 0.57 is configured in **Lua** (`hl.config`, `hl.bind`, `hl.animation`…), not the old
  `hyprland.conf` syntax. A Lua error shows at the top of the screen; `hyprctl configerrors` tells it.
- Packages: official Arch names only (`pacman -Si <name>`); the AUR is not used.
- Wayland only: no X11 tools (picom, polybar, xfce4-*, feh). eww is the Wayland build here: its
  windows use `:exclusive`, `:focusable`, `:stacking "fg|bg|overlay|bottom"`, not `:windowtype`.
- One notification daemon (mako, swaync or dunst).

Sharing: this folder is ideally a clone of the rice's own GitHub repository (`rice export`); the
user commits and pushes. `author` = the user's GitHub name. Keep `README.md` up to date.
