# Components

Software a rice can ask for with `requires = ["…"]` in its `rice.toml`. Each `<name>.sh` defines
`component_install` (idempotent: does nothing when already installed). They are sourced by
`rice apply` with the helpers of `linux/lib.sh`.

| Component | What | Notes |
|---|---|---|
| `eww` | widgets: bars, dashboards, clocks, gauges (X11 build) | built from source the first time (~5 min); config in the rice's `assets/eww/`, windows listed in `[eww] open` |
| `bspwm` | tiling window manager + sxhkd | use with `set_session bspwm` in apply.sh; config in the rice |
| `i3` | tiling window manager | `set_session i3` |
| `polybar` | status bar | |
| `rofi` | app launcher / menus | |
| `dunst` | notifications | |
| `conky` | desktop system monitor | |
| `feh` | wallpaper setter for non-XFCE sessions | |

Add a component: a new `<name>.sh` here, a line in this table, and a pull request.
