# Recipes — exact steps for the usual requests

Follow the recipe that matches the request, one step at a time. After every edit:
`rice check <id>` (you may run it) must show no `x` line; then ask the user what they see.
`<id>` is the `id` in rice.toml. The user runs `rice apply` / `rice dev` / `rice shot`, never you.

## 1. Start (once)

1. Ask the user what they want: a theme (anime, game, film, colors…), light or dark, and how many
   widgets ("simple" = bar + dock, "rich" = cards on the desktop too).
2. If `assets/eww/` does not exist and they want widgets, tell them to run, in the desktop terminal:
   `rice kit <id>` (or start over with `rice new <id> --widgets`). Then copy
   `~/.local/share/wsl-desktop/linux/eww-kit/starter/eww.yuck` and `eww.scss` into `assets/eww/` and `starter/apply.sh` into the rice (it hides the XFCE panel and the Plank dock)
   and add to rice.toml: `requires = ["eww"]`, `[eww] open = ["topbar", "dock", "left", "right"]`,
   `[packages] apt = ["wmctrl", "x11-utils", "i3lock"]`.
3. The user runs `rice apply <id>` once, then keeps `rice dev <id>` open.

## 2. A color palette that matches (the most visible change)

Choose 1 background, 2 text colors and 3 accents, all `#rrggbb`. Write them in **three places**
with the same values:

| File | Keys |
|---|---|
| `assets/eww/eww.scss` | `$kit-glass` `$kit-card` (background as `rgba(r, g, b, 0.62)`), `$kit-line`, `$kit-text`, `$kit-dim`, `$kit-accent`, `$kit-accent2`, `$kit-accent3` |
| `rice.toml` `[window]` | `bar` = background, `text` = text, `accent` = accent |
| `rice.toml` `[terminal]` | `background`, `foreground` = text, `cursor` = accent, and a 16-color `palette` |

Rules: text must be readable on the background (light text on dark background or the reverse);
`#rrggbb` → `rgba()`: `#10161f` = `rgba(16, 22, 31, …)` (hex pairs to decimal).

## 3. Wallpapers

1. Put images in `assets/wallpapers/` (jpg/png, ≤ 4 MB each, ≤ 15 MB in all).
2. rice.toml: `[wallpaper] path = "assets/wallpapers"`, `interval = 20` (minutes, 0 = fixed).
3. One `[[credits]]` block per image you did not make: `what`, `author`, `license`, `source`.
   Unknown license → ask the user; for a personal rice write `license = "proprietary, personal use"`
   and keep the repository private.

## 4. Add a card on the desktop

1. In `eww.yuck`, copy the `(defwindow left …)` block, rename it (e.g. `procs-card`), change
   `:geometry` (`:x` `:y` from the anchor corner, `:width` `:height`). Cards in a column: same `:x`,
   `:y` = previous y + previous height + 14.
2. Inside, use a kit card: `(kit-card :title "PROCESSES" (kit-procs))`. All blocks: `kit/KIT.md`.
3. Add the window name to `[eww] open` in rice.toml.
4. Nothing to restart: `rice dev` shows exactly the windows of `[eww] open` after each save.
5. Anchored on the right (`:anchor "top right"`): `:x "0px"` and put the content in
   `(box :class "right-col" …)` (it has the right margin).

## 5. Vertical bar on the left (Caelestia / modern style)

Replace the `topbar` window by:
```lisp
(defwindow sidebar :monitor 0
  :geometry (geometry :x "0px" :y "0px" :width "56px" :height "100%" :anchor "center left")
  :stacking "fg" :windowtype "dock" :reserve (struts :side "left" :distance "56px") :wm-ignore false
  (box :class "side" :orientation "v" :space-evenly false :spacing 10
    (kit-menu) (kit-workspaces :vertical true) (box :vexpand true)
    (kit-apps :vertical true) (box :vexpand true) (kit-clock :vertical true) (kit-power-button)))
```
In eww.scss: `.side { background-color: $kit-glass; padding: 12px 6px; }`. Desktop cards on the
left move right of the bar: their `:x` = bar width + 20 (e.g. `"76px"`). Only `:vertical true`
pieces fit in a narrow bar (a horizontal one makes the bar grow over the cards). In rice.toml `[eww] open`,
replace `"topbar"` by `"sidebar"` (and remove `"dock"` if the apps are in the side bar).

## 6. Theme, icons, cursor, fonts

1. Ask the user to run `ls /usr/share/themes ~/.themes` and `fc-list : family | sort -u` (or run
   them yourself if you have a terminal in WSL) — use only names that exist.
2. rice.toml `[look]`: `gtk_theme`, `icon_theme` (e.g. `"Papirus-Dark"`), `cursor_theme`, `font`
   (`"Inter 10"`), `mono_font`. Missing font or theme: add its Ubuntu package to `[packages] apt`
   (e.g. `fonts-noto-cjk` for Japanese, `fonts-jetbrains-mono`). Never invent a package name.

## 7. Terminal: prompt, fetch

In `apply.sh` (create it if needed, it runs on every apply):
```bash
shell_rc <<'RC'
PS1='\[\e[38;2;111;168;245m\]✦\[\e[0m\] \u \w\n❯ '
RC
```
Colors in `\e[38;2;R;G;Bm` (decimal of your accent). The user re-runs `rice apply <id>` after an
apply.sh change (rice dev does not re-run apply.sh).

## 8. Something looks wrong

| The user sees | Cause | Fix |
|---|---|---|
| widgets without colors / style | eww.scss rejected | `rice check <id>`, or ask for `eww logs` |
| a text cut with "…" | letter-spacing | `:show-truncated false` on that label |
| a double frame around a bar | window name = class name | rename the class (`.dock` → `.dock-box`) |
| a card goes out of the screen on the right | anchor right with x ≠ 0 | `:x "0px"` + `right-col` margin |
| nothing changes | rice dev not running | start `rice dev <id>` in the desktop |
| windows open under the bar | struts | keep `:reserve (struts …)` on bars |

## 9. Finish and share

1. The user runs `rice shot <id>` (preview), then `rice check <id>` must print `[ok]` with no "no preview" line.
2. Update `README.md` (what it looks like, credits). `author` = the user's GitHub name.
3. Sharing: see "Your rice = your GitHub repository" in `~/.local/share/wsl-desktop/docs/RICES.md`.
