#!/usr/bin/env bash
# =============================================================================
#  Nakaniwa — naka-windows: hidden windows and the window mode (protected base, every rice)
#    naka-windows restore          choose a hidden window and bring it back (Super+Shift+H)
#    naka-windows restore-all      bring every hidden window back
#    naka-windows bar              one line of JSON for a waybar custom module (hidden windows)
#    naka-windows mode free|tiled|toggle   free (floating) or tiled windows (Super+T)
#    naka-windows hide [address]   hide a window (title bar button, Super+H)
#    naka-windows close            close the active window
#    naka-windows close-all        close every window (the apps may still ask to save)
#    naka-windows desktop          hide the windows of the workspace; again: bring them back
#    naka-windows ws N | ws-go N | ws-send N   desktop N for the bar (JSON) / go there / send the
#                                  active window there (the bar's desktop dots)
#    … --cursor                    (anywhere) act on the window under the pointer: title bar buttons
#    naka-windows snap left|right|top|bottom|max|restore   place the active window like on Windows:
#                                  a half of the screen, maximized, or back to its size (Super+arrows)
#    naka-windows arrange          all the windows of the workspace side by side / in a grid (Super+G)
#  Hidden windows live in the special workspace "hidden" with the tag "hidden" (hyprland.lua).
# =============================================================================
set -u
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
FULL="$HOME/.config/nakaniwa/full"

hidden() { # address<TAB>app name<TAB>title<TAB>icon of each hidden window
  hyprctl clients -j 2>/dev/null | python3 -c 'import glob, json, os, sys
apps = {}   # window class (lower case) -> (name, icon), from the apps menu entries
for d in ("/usr/share/applications", os.path.expanduser("~/.local/share/applications")):
    for f in glob.glob(d + "/*.desktop"):
        e = {}
        try:
            for line in open(f, encoding="utf-8", errors="replace"):
                if line.startswith("[") and line.strip() != "[Desktop Entry]" and e:
                    break
                k, _, v = line.strip().partition("=")
                e.setdefault(k, v)
        except OSError:
            continue
        if e.get("Hidden") == "true" or "Name" not in e:
            continue
        for key in (os.path.basename(f)[:-8], e.get("StartupWMClass", "")):
            if key:
                apps.setdefault(key.lower(), (e["Name"], e.get("Icon", "")))
for c in json.load(sys.stdin):
    if c.get("workspace", {}).get("name") == "special:hidden":
        cls = c.get("class", "")
        name, icon = apps.get(cls.lower(), (cls, cls.lower()))
        print(c["address"], name, (c.get("title") or "").replace("\t", " "), icon, sep="\t")'
}

GEOM="$HOME/.cache/nakaniwa/full/geometry"   # size and place of a window before it was snapped
MENU_THEME="$HOME/.local/share/nakaniwa/box/desktop/menu.rasi"

pick() { # pick <prompt>: the number (from 0) of the chosen line of stdin, as a list with icons
  rofi -dmenu -i -show-icons -format i -p "$1" -theme "$MENU_THEME" -theme-str 'window { width: 640px; }
    listview { columns: 1; lines: 8; } element { orientation: horizontal; padding: 8px 12px; spacing: 12px; }
    element-icon { size: 28px; } element-text { horizontal-align: 0; }' 2>/dev/null
}

LOG="$HOME/.cache/nakaniwa/windows.log"   # the dispatches Hyprland refused (naka report shows it)
d() { # d <dispatch>: one Hyprland dispatch; a refusal is logged, never shown
  local out
  out=$(hyprctl dispatch "$1" 2>&1)
  case "$out" in
    ok|"") return 0 ;;
    *) mkdir -p "${LOG%/*}"
       printf '%s naka-windows %s: %s -> %s\n' "$(date '+%F %T')" "$ARGS" "$1" "$(echo "$out" | head -3 | tr '\n' ' ')" >> "$LOG"
       [ "$(wc -l < "$LOG")" -gt 400 ] && { tail -200 "$LOG" > "$LOG.new"; mv "$LOG.new" "$LOG"; }
       return 1 ;;
  esac
}
ARGS="$*"

is_address() { [[ "${1:-}" =~ ^(0x)?[0-9a-fA-F]+$ ]]; }

hide() { # hide [address]
  local a="${1:-}"
  is_address "$a" || a=""   # an option ("--cursor"…) is never a window
  [ -n "$a" ] || a=$(hyprctl activewindow -j | python3 -c 'import json, sys; print(json.load(sys.stdin).get("address", ""))' 2>/dev/null)
  [ -n "$a" ] || return 0
  d "hl.dsp.window.tag({ tag = \"+hidden\", window = \"address:$a\" })"
  d "hl.dsp.window.move({ workspace = \"special:hidden\", follow = false, window = \"address:$a\" })"
}

# The usable area of the active screen (without the bar) and the active window, as shell variables
area() {
  M="$(hyprctl monitors -j)" W="$(hyprctl activewindow -j 2>/dev/null)" G="$(hyprctl getoption general:gaps_out -j 2>/dev/null)" \
    B="$(hyprctl getoption plugin:hyprbars:bar_height -j 2>/dev/null)" python3 -c '
import json, os
def js(k, d):
    try:
        return json.loads(os.environ.get(k) or "")
    except ValueError:
        return d
mons, win, g, bar = js("M", []), js("W", {}), js("G", {}), js("B", {})
bar = bar.get("int", 0) if isinstance(bar, dict) else 0   # the title bar sits above the window
win = win if isinstance(win, dict) else {}
try:
    gap = int(str(g.get("custom", g.get("int", 10))).split()[0])
except (ValueError, AttributeError):
    gap = 10
m = next((m for m in mons if m.get("focused")), mons[0])
s = m.get("scale") or 1
l, t, r, b = (m.get("reserved") or [0, 0, 0, 0])[:4]
print("AX=%d AY=%d AW=%d AH=%d GAP=%d BAR=%d" % (m["x"] + l + gap, m["y"] + t + gap,
      int(m["width"] / s) - l - r - 2 * gap, int(m["height"] / s) - t - b - 2 * gap, gap, bar))
at, size = win.get("at") or [0, 0], win.get("size") or [0, 0]
print("WA=%s WFLOAT=%d WFS=%d WX=%d WY=%d WW=%d WH=%d" % (win.get("address", ""), bool(win.get("floating")),
      int(win.get("fullscreen") or 0), at[0], at[1], size[0], size[1]))'
}

place() { # place <address> <x> <y> <w> <h>: the window with its title bar (BAR px above it)
  d "hl.dsp.window.resize({ x = $4, y = $(( $5 - ${BAR:-0} )), window = \"address:$1\" })"
  d "hl.dsp.window.move({ x = $2, y = $(( $3 + ${BAR:-0} )), window = \"address:$1\" })"
}

snap() { # snap left|right|top|bottom|max|maxon|restore (the active window)
  local AX AY AW AH GAP BAR WA WFLOAT WFS WX WY WW WH saved mode hw hh
  eval "$(area)"
  [ -n "$WA" ] || return 0
  mkdir -p "$GEOM"; saved="$GEOM/$WA"
  mode=$(cat "$saved.mode" 2>/dev/null)
  [ "$WFS" != 0 ] && d "hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" })"   # leave a full screen first
  back() { # to the size and place it had before it was snapped
    local x y w h; read -r x y w h < "$saved"; rm -f "$saved" "$saved.mode"
    BAR=0 place "$WA" "$x" "$y" "$w" "$h"
  }
  case "$1" in
    restore)
      if [ -f "$saved" ]; then back
      else hide "$WA"; fi   # like Windows: Win+Down on a normal window minimizes it
      return ;;
    max) if [ "$mode" = max ] && [ -f "$saved" ]; then back; return; fi ;;   # maximize button: a toggle
    maxon) [ "$mode" = max ] && return ;;
  esac
  [ "$WFLOAT" = 1 ] || d "hl.dsp.window.float({ action = \"toggle\", window = \"address:$WA\" })"
  [ -f "$saved" ] || echo "$WX $WY $WW $WH" > "$saved"   # the size to come back to
  hw=$(( (AW - GAP) / 2 )); hh=$(( (AH - GAP) / 2 ))
  case "$1" in
    left)     place "$WA" "$AX" "$AY" "$hw" "$AH" ;;
    right)    place "$WA" $(( AX + AW - hw )) "$AY" "$hw" "$AH" ;;
    top)      place "$WA" "$AX" "$AY" "$AW" "$hh" ;;
    bottom)   place "$WA" "$AX" $(( AY + AH - hh )) "$AW" "$hh" ;;
    max|maxon) place "$WA" "$AX" "$AY" "$AW" "$AH" ;;   # the whole screen, bar and title bar kept
  esac
  case "$1" in maxon) echo max ;; *) echo "$1" ;; esac > "$saved.mode"
}

# The window whose title bar (or body) is under the pointer: title bar buttons act on their own
# window, even when another one has the focus
under_cursor() {
  P="$(hyprctl cursorpos)" C="$(hyprctl clients -j)" M="$(hyprctl monitors -j)" \
    B="$(hyprctl getoption plugin:hyprbars:bar_height -j 2>/dev/null)" python3 -c '
import json, os
try:
    x, y = (float(v) for v in os.environ["P"].split(","))
    clients, mons = json.loads(os.environ["C"]), json.loads(os.environ["M"])
except ValueError:
    raise SystemExit
try:
    bar = json.loads(os.environ.get("B") or "{}").get("int", 0)
except ValueError:
    bar = 0
shown = {m.get("activeWorkspace", {}).get("id") for m in mons}
best = None
for c in clients:
    if (c.get("workspace") or {}).get("id") not in shown or not c.get("mapped", True):
        continue
    (cx, cy), (cw, ch) = c["at"], c["size"]
    if cx <= x <= cx + cw and cy - bar - 2 <= y <= cy + ch:
        if best is None or c.get("focusHistoryID", 99) < best.get("focusHistoryID", 99):
            best = c
if best:
    print(best["address"])'
}

arrange() { # every window of the active workspace in a grid (2: side by side, 3-4: 2x2…)
  local AX AY AW AH GAP BAR WA WFLOAT WFS WX WY WW WH rows
  eval "$(area)"
  mapfile -t rows < <(hyprctl clients -j | WS="$(hyprctl activeworkspace -j | python3 -c 'import json, sys; print(json.load(sys.stdin)["id"])')" \
    AX=$AX AY=$AY AW=$AW AH=$AH GAP=$GAP BAR=$BAR python3 -c '
import json, math, os, sys
ws = int(os.environ["WS"]); ax, ay, aw, ah, gap = (int(os.environ[k]) for k in ("AX", "AY", "AW", "AH", "GAP"))
wins = [c for c in json.load(sys.stdin) if (c.get("workspace") or {}).get("id") == ws and c.get("mapped", True)]
wins.sort(key=lambda c: (c["at"][1], c["at"][0]))
n = len(wins)
if not n:
    sys.exit()
cols = math.ceil(math.sqrt(n)) if n != 2 else 2
rows = math.ceil(n / cols)
cw, ch = (aw - (cols - 1) * gap) // cols, (ah - (rows - 1) * gap) // rows
for i, c in enumerate(wins):
    r, k = divmod(i, cols)
    print(c["address"], int(bool(c.get("floating"))), c.get("fullscreen", 0) or 0,
          ax + k * (cw + gap), ay + r * (ch + gap), cw, ch)')
  local a fl fs x y w h
  for r in "${rows[@]}"; do
    read -r a fl fs x y w h <<< "$r"
    [ "$fs" != 0 ] && d "hl.dsp.focus({ window = \"address:$a\" })" && d "hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\" })"
    [ "$fl" = 1 ] || d "hl.dsp.window.float({ action = \"toggle\", window = \"address:$a\" })"
    rm -f "$GEOM/$a"
    place "$a" "$x" "$y" "$w" "$h"
  done
}

bring_back() { # bring_back <address>
  local ws
  # the special workspace may be shown (a hidden window was activated): close it first
  hyprctl monitors -j | grep -q '"special:hidden"' && hyprctl dispatch 'hl.dsp.workspace.toggle_special("hidden")' >/dev/null 2>&1
  ws=$(hyprctl activeworkspace -j | python3 -c 'import json, sys; print(json.load(sys.stdin)["id"])')
  hyprctl dispatch "hl.dsp.window.move({ workspace = $ws, window = \"address:$1\" })" >/dev/null
  hyprctl dispatch "hl.dsp.window.tag({ tag = \"-hidden\", window = \"address:$1\" })" >/dev/null
  hyprctl dispatch "hl.dsp.focus({ window = \"address:$1\" })" >/dev/null
}

# --cursor (anywhere): act on the window under the pointer (title bar buttons). hyprbars focuses
# the window of the pressed bar itself; the pointer is a second guard (a button of an inactive
# window, a script). The window is also passed by address, not only through the focus.
CURSOR=""
args=()
for x in "$@"; do [ "$x" = --cursor ] && CURSOR=1 || args+=("$x"); done
set -- "${args[@]+"${args[@]}"}"
UNDER=""
if [ -n "$CURSOR" ]; then
  UNDER=$(under_cursor)
  [ -n "$UNDER" ] && d "hl.dsp.focus({ window = \"address:$UNDER\" })"
fi

case "${1:-}" in
  close) if [ -n "$UNDER" ]; then d "hl.dsp.window.close({ window = \"address:$UNDER\" })"; else d "hl.dsp.window.close()"; fi ;;
  close-all)
    hyprctl clients -j | python3 -c 'import json, sys
for c in json.load(sys.stdin):
    print(c["address"])' | while read -r a; do d "hl.dsp.window.close({ window = \"address:$a\" })"; done
    rm -f "$GEOM"/* 2>/dev/null ;;
  desktop)   # like Windows+D: everything out of the way, then back
    list="$HOME/.cache/nakaniwa/full/desktop.list"
    shown=$(hyprctl clients -j | WS="$(hyprctl activeworkspace -j | python3 -c 'import json, sys; print(json.load(sys.stdin)["id"])')" python3 -c '
import json, os, sys
ws = int(os.environ["WS"])
print("\n".join(c["address"] for c in json.load(sys.stdin) if (c.get("workspace") or {}).get("id") == ws))')
    if [ -n "$shown" ]; then
      printf '%s\n' "$shown" > "$list"
      while read -r a; do [ -n "$a" ] && hide "$a"; done <<< "$shown"
    elif [ -s "$list" ]; then
      while read -r a; do [ -n "$a" ] && bring_back "$a"; done < "$list"
      rm -f "$list"
    fi ;;
  restore)
    mapfile -t rows < <(hidden)
    [ ${#rows[@]} -gt 0 ] || { notify-send -a Nakaniwa "$(t "No hidden window" "Aucune fenêtre masquée")" 2>/dev/null; exit 0; }
    if [ ${#rows[@]} -eq 1 ]; then bring_back "${rows[0]%%$'\t'*}"; exit 0; fi
    n=$(for r in "${rows[@]}"; do IFS=$'\t' read -r a c t i <<< "$r"
          if [ -n "$t" ] && [ "$t" != "$c" ]; then printf '%s   —   %s\0icon\x1f%s\n' "$c" "$t" "$i"
          else printf '%s\0icon\x1f%s\n' "$c" "$i"; fi; done |
        pick "$(t "Hidden windows" "Fenêtres masquées")")
    a=""; [ -n "$n" ] && a="${rows[$n]%%$'\t'*}"
    [ -n "$a" ] && bring_back "$a" ;;
  bring) [ -n "${2:-}" ] && bring_back "$2" ;;
  ws)
    FR="$FR" N="${2:-1}" A="$(hyprctl activeworkspace -j)" C="$(hyprctl clients -j)" python3 -c '
import json, os
n = int(os.environ["N"])
try:
    active = json.loads(os.environ["A"]).get("id")
    count = sum(1 for c in json.loads(os.environ["C"]) if (c.get("workspace") or {}).get("id") == n)
except ValueError:
    active, count = None, 0
state = "active" if active == n else ("busy" if count else "empty")
text = "\u25cf" if state != "empty" else "\u25cb"
if os.environ["FR"]:
    tip = f"Bureau {n} : " + (f"{count} fenêtre" + ("s" if count > 1 else "") if count else "vide")
    tip += "\nClic : y aller · clic droit : y envoyer la fenêtre active"
else:
    tip = f"Desktop {n}: " + (f"{count} window" + ("s" if count > 1 else "") if count else "empty")
    tip += "\nClick: go there · right click: send the active window there"
print(json.dumps({"text": text, "class": state, "tooltip": tip}))' ;;
  ws-go) d "hl.dsp.focus({ workspace = ${2:-1} })"; pkill -RTMIN+8 waybar 2>/dev/null ;;
  ws-send) d "hl.dsp.window.move({ workspace = ${2:-1}, follow = false })"; pkill -RTMIN+8 waybar 2>/dev/null ;;
  restore-all)
    while IFS=$'\t' read -r a _; do [ -n "$a" ] && bring_back "$a"; done < <(hidden) ;;
  bar)
    n=$(hidden | grep -c . )
    if [ "$n" -gt 0 ]; then
      tip=$(hidden | cut -f2,3 | sed 's/\t/ — /' | head -n 10 | sed 's/\\/\\\\/g; s/"/\\"/g' | paste -sd '|' - | sed 's/|/\\n/g')
      printf '{"text": "\\uf2d0 %s", "tooltip": "%s\\n%s", "class": "hidden"}\n' "$n" "$(t "Hidden windows (click to bring one back):" "Fenêtres masquées (clique pour en ramener une) :")" "$tip"
    else
      printf '{"text": "", "tooltip": "", "class": "none"}\n'
    fi ;;
  hide) a="${2:-}"; is_address "$a" || a="$UNDER"; hide "$a" ;;
  snap) case "${2:-}" in left|right|top|bottom|max|maxon|restore) snap "$2" ;; *) echo "Usage: naka-windows snap left|right|top|bottom|max|restore"; exit 1 ;; esac ;;
  arrange) arrange ;;
  mode)
    cur=$(cat "$FULL/windows" 2>/dev/null || echo free)
    case "${2:-toggle}" in
      free) new=free ;; tiled) new=tiled ;;
      toggle) [ "$cur" = tiled ] && new=free || new=tiled ;;
      *) echo "Usage: naka-windows mode free|tiled|toggle"; exit 1 ;;
    esac
    mkdir -p "$FULL"; echo "$new" > "$FULL/windows"
    hyprctl reload >/dev/null
    if [ "$new" = free ]; then notify-send -a Nakaniwa "$(t "Windows: free" "Fenêtres : libres")" "$(t "New windows open floating and centered." "Les nouvelles fenêtres s'ouvrent flottantes et centrées.")" 2>/dev/null
    else notify-send -a Nakaniwa "$(t "Windows: tiled" "Fenêtres : en mosaïque")" "$(t "New windows are tiled side by side." "Les nouvelles fenêtres se rangent côte à côte.")" 2>/dev/null; fi ;;
  *) sed -n '3,19p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
