# Recipes — LARP Full (Hyprland)

Exact steps for the usual requests. After each one: `rice check <id>`, then ask the user what they
see (`rice dev <id>` shows it at once).

## Colors of the whole desktop

1. Pick a palette (background, surface, text, accent, second accent).
2. `rice.toml`: `[hyprland] active_border` (accent, or [accent, second accent] for a gradient),
   `inactive_border` (surface); `[window]` bar = background, text = text, accent = accent;
   `[terminal]` foreground / background / cursor and the 16 `palette` colors.
3. `assets/waybar/style.css`: the same colors (`rgba(r, g, b, a)` for transparency).

## Gaps, borders, rounded corners, blur

`rice.toml` `[hyprland]`: `gaps_in` (between windows), `gaps_out` (screen edges), `border_size`,
`rounding`, `blur = true` with `blur_size` / `blur_passes`, `active_opacity` / `inactive_opacity`
(0.3-1: transparent windows show the blur). Shadows: `shadow = true`, `shadow_color = "#rrggbbaa"`.

## Animations

- Quick: `[hyprland] animations = "fast"` (or `"none"`).
- Your own: in `assets/hypr/rice.lua`:
  ```lua
  hl.curve("smooth", { type = "bezier", points = { {0.25, 1}, {0.5, 1} } })
  hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4, bezier = "smooth", style = "popin 85%" })
  hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "smooth", style = "popin 85%" })
  hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "smooth", style = "slidevert" })
  ```
  (speed: tenths of a second; leaves: windows, windowsIn, windowsOut, windowsMove, border, fade,
  workspaces, layers.)

## The bar (waybar)

1. `requires` contains `"waybar"`.
2. `assets/waybar/config.jsonc`: `position` (top/bottom/left/right), `height` or `width`,
   `margin`, `modules-left/center/right` (e.g. `hyprland/workspaces`, `hyprland/window`, `clock`,
   `cpu`, `memory`, `network`, `pulseaudio`, `tray`, `custom/<name>` with `exec`).
3. `assets/waybar/style.css`: GTK CSS (`window#waybar`, `#workspaces button.active`, `#clock`…).
   Saved = waybar reloads. A vertical bar: `"position": "left"`, `"width": 44`, modules stacked.

## A shell with quickshell (bars, docks, dashboards in QML)

1. `requires = ["quickshell"]` (remove waybar if it replaces it).
2. `assets/quickshell/shell.qml` (entry point; other `.qml` files next to it). Quickshell reloads by
   itself on save. Docs: https://quickshell.org/docs/

## Launcher and notifications

- Launcher: `requires` + `[hyprland] launcher`: `"rofi -show drun"` (config `assets/rofi/config.rasi`),
  `"fuzzel"` (`assets/fuzzel/fuzzel.ini`) or `"wofi --show drun"` (`assets/wofi/style.css`).
- Notifications: one of `mako` (`assets/mako/config`), `swaync`, `dunst` in `requires`.

## Wallpaper

Images in `assets/wallpapers/`, `[wallpaper] path = "assets/wallpapers"` (a folder rotates every
`interval` minutes). Images from the web: `rice get <id> <https url> assets/wallpapers/`, plus a
`[[credits]]` block (author, license, source).

## Shortcuts

`assets/hypr/rice.lua`, on keys the base does not use:
```lua
hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"))
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("grim -g \"$(slurp)\" ~/Pictures/shot.png"))
```
Window rules and other options: the Lua pages of https://wiki.hypr.land (Hyprland 0.57).
Programs used there must be installed: `[packages] pacman`.

## Terminal prompt

`apply.sh`:
```bash
shell_rc <<'EOF'
PS1='\[\e[38;2;122;162;247m\]\w\[\e[0m\] ❯ '
EOF
```
then `rice apply <id>` (apply.sh is not live).

## Finish and share

The user runs `rice shot <id>` (desktop arranged as it should be shown), then `rice check <id>`
must print `[ok]`. Sharing: `rice export <id> <folder>` (a clone of the rice's GitHub repository),
commit, push; others run `rice install <owner>/<repo>` in LARP Full.
