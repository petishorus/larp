# WSL Desktop eww kit — ready-made widgets

Blocks that already work (tested on WSL Desktop), so a rice is **assembled**, not written from
scratch. Any assistant, even a small model, can build a rich rice by combining them and changing
colors.

- In a rice: `rice kit <id>` copies the kit to `assets/eww/kit/` (run it again to update it;
  never edit the files in `kit/`, write your own widgets in `eww.yuck` instead).
- `rice new <id> --widgets` creates a rice that already uses it (top bar, dock, two desktop cards).
- In `eww.yuck`: `(include "./kit/kit.yuck")` at the top.
- In `eww.scss`: your `$kit-…` colors, then `@import "kit/kit";`.
- `rice.toml`: `requires = ["eww"]`, `[eww] open = [your windows]`,
  `[packages] apt = ["wmctrl", "x11-utils"]` (workspaces, running apps). Add `"i3lock"` for the lock
  screen of the power menu.

## Colors (eww.scss, before the import)

| Variable | Used for | Default |
|---|---|---|
| `$kit-glass` | bars, pills, dock background | `rgba(16, 22, 32, 0.62)` |
| `$kit-card` | card background | `rgba(16, 22, 32, 0.66)` |
| `$kit-line` | thin borders | `rgba(111, 168, 245, 0.35)` |
| `$kit-text` / `$kit-dim` | main / secondary text | `#dbe4f0` / `#8a9ab3` |
| `$kit-accent` `$kit-accent2` `$kit-accent3` | tones `a1` `a2` `a3` | blue / gold / red |
| `$kit-on-accent` | text drawn on the accent (active workspace) | `#0f1520` |
| `$kit-radius` | roundness of pills and cards | `14px` |
| `$kit-font` / `$kit-mono` | fonts | `"Inter"` / `"JetBrains Mono"` |

Transparency is the 4th number of `rgba(…)`: 0.4 = very transparent, 0.9 = almost opaque.
Colors: `#rrggbb` or `rgba(r, g, b, a)` only (never `#rrggbbaa`).

## Widgets

Containers (put other widgets inside them):

| Widget | What |
|---|---|
| `(kit-pill …)` | glass capsule for bars |
| `(kit-card :title "WEATHER" :sub "optional" …)` | glass card with a header |

Bar pieces:

| Widget | What |
|---|---|
| `(kit-menu)` / `(kit-menu :icon "✦")` | opens the app menu |
| `(kit-workspaces)` / `(kit-workspaces :vertical true)` | workspace buttons, active one filled |
| `(kit-sysline)` | `CPU 12%  RAM 40%  DSK 63%` |
| `(kit-clock)` / `(kit-clock :vertical true)` | short date + time (vertical: three short lines, for a side bar) |
| `(kit-wallpaper-button)` | next wallpaper (wallpaper folder) |
| `(kit-power-button)` | opens the power menu (window `kit-power`: never list it in `[eww] open`) |

Gauges and information:

| Widget | What |
|---|---|
| `(kit-ring :value 42 :label "CPU" :tone "a2" :size 80)` | circular gauge (tone and size optional) |
| `(kit-rings)` | CPU / RAM / disk rings |
| `(kit-gauge :name "CPU" :value 42 :info "42%" :tone "a1")` | labelled bar |
| `(kit-gauges)` | CPU / memory / storage bars |
| `(kit-bigclock)` | huge clock, seconds, day and date |
| `(kit-weather)` | weather now + 3 days (wttr.in, needs internet; cached) |
| `(kit-calendar)` | month calendar |
| `(kit-procs)` | 4 busiest processes |
| `(kit-netline)` | download / upload speed |
| `(kit-sysinfo)` | user@host, uptime, load, memory |
| `(kit-kv :k "KEY" :v "value")` | one key / value line |

Launchers:

| Widget | What |
|---|---|
| `(kit-apps)` / `(kit-apps :vertical true)` | the 6 usual apps, a dot under the running ones |
| `(kit-app :icon "›_" :name "Terminal" :cmd "xfce4-terminal")` | one launcher button |
| `(kit-launch :icon "◎" :name "BROWSER" :sub "web" :cmd "exo-open --launch WebBrowser")` | big launch card |

Data you can show in your own labels: `kit_stats.cpu` `.mem` `.disk` `.load` `.up` `.memused`
`.memtotal` · `kit_net.down` `.up` · `kit_weather.temp` `.desc` `.icon` `.place` · `kit_clock`
`kit_secs` `kit_date` `kit_day` `kit_fulldate` `kit_month` `kit_user` `kit_home`.
Example: `(label :class "k-mono" :text "uptime ${kit_stats.up}")`.

## Windows: the patterns that work

```lisp
;; bar / dock (above windows, reserves screen space)
(defwindow topbar :monitor 0
  :geometry (geometry :x "0px" :y "0px" :width "100%" :height "40px" :anchor "top center")
  :stacking "fg" :windowtype "dock" :reserve (struts :side "top" :distance "40px") :wm-ignore false
  …)
;; vertical bar on the left (Caelestia style)
(defwindow sidebar :monitor 0
  :geometry (geometry :x "0px" :y "0px" :width "56px" :height "100%" :anchor "center left")
  :stacking "fg" :windowtype "dock" :reserve (struts :side "left" :distance "56px") :wm-ignore false
  (box :class "side" :orientation "v" :space-evenly false :spacing 10
    (kit-menu) (kit-workspaces :vertical true) (box :vexpand true)
    (kit-clock :vertical true) (kit-power-button)))
;; desktop widget (under the windows)
(defwindow left :monitor 0
  :geometry (geometry :x "20px" :y "56px" :width "340px" :height "420px" :anchor "top left")
  :stacking "bg" :windowtype "desktop" :wm-ignore false
  …)
```

Rules:
- Window names must not be used as CSS class names (`(defwindow dock …)` + `.dock { … }` styles the
  whole window: double frame). The kit uses `k-` classes; name yours `dock-box`, `bar-row`…
- A bar is as wide as its widest piece: in a 56 px side bar use the `:vertical true` versions
  (`kit-workspaces`, `kit-apps`, `kit-clock`), else the bar grows over the cards next to it.
- Windows anchored on the right: x = `0px` and a `margin-right` on the inner box (else they overflow).
- A label with CSS `letter-spacing` needs `:show-truncated false`.
- `rice check <id>` finds these mistakes: run it after each change.
