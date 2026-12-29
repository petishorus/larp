# Components

Software a Nakaniwa rice asks for with `requires = ["…"]` in its `rice.toml` (`engine = "full"`).
Each `<name>.sh` defines `component_install` (idempotent) and `component_setup <rice dir>`, sourced
by the look engine (`box/desktop/look/look.sh`: `naka-look base`, `rice apply`) with its helpers. The configuration is a folder of the rice,
`assets/<name>/`, linked as `~/.config/<name>`: `rice dev` shows every change at once. Programs
that keep running (bar, widgets, notifications) are started with the desktop and restarted when the
rice changes (`naka-session`).

| Component | What | Configuration in the rice |
|---|---|---|
| `waybar` | status bar | `assets/waybar/config.jsonc` (required), `style.css` |
| `quickshell` | QtQuick shells: bars, docks, dashboards, launchers | `assets/quickshell/shell.qml` (required) |
| `eww` | widgets (Wayland build, made from its source the first time, ~5 min) | `assets/eww/eww.yuck`, `eww.scss`; windows in `[eww] open` |
| `rofi` | launcher and menus (Wayland) | `assets/rofi/config.rasi` |
| `fuzzel` | launcher | `assets/fuzzel/fuzzel.ini` |
| `wofi` | launcher | `assets/wofi/config`, `style.css` |
| `mako` | notifications | `assets/mako/config` |
| `swaync` | notification center | `assets/swaync/config.json`, `style.css` |
| `dunst` | notifications | `assets/dunst/dunstrc` |

Use one notification daemon (mako, swaync or dunst). The launcher opened by Alt+F2 and Super+R is
`[hyprland] launcher` (default: rofi, with the look of the Nakaniwa menu when the rice has no `assets/rofi/config.rasi`).

Add a component: a new `<name>.sh` here, a line in this table, and a pull request.
