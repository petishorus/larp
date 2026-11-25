#!/usr/bin/env bash
# =============================================================================
#  rice dev <name> — live mode for making a rice (run in a terminal inside the desktop)
#  Watches the rice folder; every saved file is shown at once, without closing the desktop:
#    rice.toml   theme, icons, fonts, terminal, wallpaper, window title bar colors
#    assets/eww  eww widgets reloaded           assets/wallpapers  wallpaper
#    *.css       GTK CSS reloaded               picom.conf         effects restarted
#    apply.sh    not re-run live: "rice apply <name>" when you are done
#  Ctrl+C to stop. Changes made live are those "rice apply" makes; apply once at the end.
#  WSLD_DEV_FROM=<folder> (rice dev <name> --from <folder>): the rice is edited there (e.g. a Windows
#  folder an AI assistant works in) and copied into the rice folder every second.
# =============================================================================
set -uo pipefail
D="$1"
WSLD_ROOT="${WSLD_ROOT:-$HOME/.local/share/wsl-desktop}"
KIT="$WSLD_ROOT/linux/ricekit.py"
STATE="$HOME/.config/wsl-desktop"
EWW="$HOME/.local/bin/eww"
# Inside the desktop only: WSLg sets DISPLAY=:0 in every terminal (VS Code too), the desktop is elsewhere
if [ -z "${XRDP_SESSION:-}${WSLD_TRANSPORT:-}" ] || [ -z "${DISPLAY:-}" ] || [ "${DISPLAY:-}" = "${WSLD_HOST_DISPLAY:-none}" ]; then
  echo "rice dev must run in a terminal INSIDE the WSL Desktop window (not VS Code, not Windows Terminal)."; exit 1
fi
command -v inotifywait >/dev/null || { echo "Missing inotify-tools: sudo apt install inotify-tools"; exit 1; }
[ -f "$D/rice.toml" ] || { echo "Live mode needs a rice.toml (format v2)."; exit 1; }
ID=$(basename "$D")
if [ "$(cat "$STATE/current" 2>/dev/null)" != "$ID" ]; then
  echo "Tip: apply it once first (rice apply $ID) so packages and components are installed."
fi

c() { printf '\033[1;36m[dev]\033[0m %s\n' "$*"; }
xq() { xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4" 2>/dev/null; }

apply_toml() {
  local out; out=$(python3 "$KIT" env "$D" 2>&1) || { c "rice.toml has an error:"; echo "$out" | tail -3; return; }
  local R_GTK R_ICONS R_CURSOR R_FONT R_MONO R_TITLE_FONT R_WALLPAPER R_WP_INTERVAL R_EWW_OPEN
  eval "$out"
  EWW_OPEN=$R_EWW_OPEN
  [ -n "$R_GTK" ] && xq xsettings /Net/ThemeName string "$R_GTK" && xq xfwm4 /general/theme string "$R_GTK"
  [ -n "$R_ICONS" ] && xq xsettings /Net/IconThemeName string "$R_ICONS"
  [ -n "$R_CURSOR" ] && xq xsettings /Gtk/CursorThemeName string "$R_CURSOR"
  [ -n "$R_FONT" ] && xq xsettings /Gtk/FontName string "$R_FONT"
  [ -n "$R_MONO" ] && xq xsettings /Gtk/MonospaceFontName string "$R_MONO"
  [ -n "$R_TITLE_FONT" ] && xq xfwm4 /general/title_font string "$R_TITLE_FONT"
  # Terminal and window colors: same files as "rice apply", then pushed to the live settings
  local tmpx; tmpx=$(mktemp -d)
  python3 "$KIT" write "$D" "$STATE" "$tmpx" >/dev/null
  if [ -f "$tmpx/xfce4-terminal.xml" ]; then
    python3 - "$tmpx/xfce4-terminal.xml" <<'PY' | while IFS=$'\t' read -r n t v; do xq xfce4-terminal "/$n" "$t" "$v"; done
import sys, xml.etree.ElementTree as E
for p in E.parse(sys.argv[1]).getroot():
    print(p.get("name"), p.get("type"), p.get("value"), sep="\t")
PY
  fi
  rm -rf "$tmpx"
  if [ -n "$R_WALLPAPER" ]; then
    # A wallpaper fetched by [[download]] lives in rice-data (where "rice apply" put it)
    local wp="$D/$R_WALLPAPER"
    [ -e "$wp" ] || wp="$STATE/rice-data/$ID/$R_WALLPAPER"
    [ -e "$wp" ] || c "wallpaper not found: $R_WALLPAPER (downloads are fetched by 'rice apply $ID')"
    printf 'WP="%s"\nCYCLE=%s\n' "$wp" "$R_WP_INTERVAL" > "$STATE/wallpaper.conf"
    bash "$WSLD_ROOT/linux/base/wallpaper.sh" >/dev/null 2>&1
  fi
  c "rice.toml applied (theme, fonts, terminal, wallpaper, window colors)"
}

# eww: show exactly the windows of [eww] open, from the current files. close-all first: a reload
# alone keeps windows that were renamed or removed on screen (seen as doubled widgets).
eww_refresh() {
  [ -x "$EWW" ] || { c "eww is not installed yet: rice apply $ID"; return; }
  if [ "$(pgrep -u "$(id -u)" -xc eww)" -gt 1 ]; then   # two daemons draw twice
    "$EWW" kill >/dev/null 2>&1; pkill -u "$(id -u)" -x eww; sleep 0.5
  fi
  "$EWW" ping >/dev/null 2>&1 || { "$EWW" daemon; sleep 1; }
  "$EWW" close-all >/dev/null 2>&1
  if ! "$EWW" reload >/dev/null 2>&1; then c "eww: error, see: eww logs  (rice check $ID finds most mistakes)"; return; fi
  # shellcheck disable=SC2086
  [ -n "$EWW_OPEN" ] && "$EWW" open-many $EWW_OPEN >/dev/null 2>&1
  c "eww: ${1:-reloaded} — windows: ${EWW_OPEN:-none}"
}

reload_gtk() {   # GTK reads CSS on theme change: switch away and back
  local t; t=$(xfconf-query -c xsettings -p /Net/ThemeName)
  xq xsettings /Net/ThemeName string Adwaita; sleep 0.3; xq xsettings /Net/ThemeName string "$t"
}

if [ -n "${WSLD_DEV_FROM:-}" ]; then
  # Windows folders send no inotify events: poll and copy what changed (cp -u), which triggers them here
  ( while sleep 1; do cp -ru "$WSLD_DEV_FROM/." "$D/" 2>/dev/null; done ) &
  SYNC=$!; trap 'kill $SYNC 2>/dev/null' EXIT
  c "Copying $WSLD_DEV_FROM -> $D every second"
fi
c "Live mode on $D — save files to see the result. Ctrl+C to stop."
EWW_OPEN=""
apply_toml
if [ -x "$EWW" ] && [ -d "$D/assets/eww" ]; then
  # Live edits need the eww config to be this rice's folder (rice apply links it)
  if [ "$(readlink -f "$HOME/.config/eww")" != "$(readlink -f "$D/assets/eww")" ]; then
    c "eww shows another config: run 'rice apply $ID' once, then 'rice dev $ID' again"
  else
    eww_refresh "started"
  fi
fi
# Editors save through hidden temporary files (.goutputstream-*, .swp…) then rename: ignore
# hidden files, and debounce per file (the same file saved twice within 300 ms counts once)
declare -A seen
inotifywait -m -r -q -e close_write,moved_to --exclude '(/\.[^/]*$|\.git/|~$|\.part$)' --format '%w%f' "$D" |
while read -r f; do
  now=$(date +%s%N); prev=${seen[$f]:-0}; seen[$f]=$now
  [ $(( (now - prev) / 1000000 )) -lt 300 ] && continue
  rel=${f#"$D"/}
  case "$rel" in
    rice.toml)
      old_open=$EWW_OPEN; apply_toml
      [ "$EWW_OPEN" != "$old_open" ] && [ -d "$D/assets/eww" ] && eww_refresh "window list changed" ;;
    assets/eww/*) eww_refresh "reloaded ($rel)" ;;
    assets/wallpapers/*|assets/*.jpg|assets/*.png) apply_toml ;;
    *.css)
      case "$rel" in *gtk*.css) cp "$f" "$HOME/.config/gtk-3.0/gtk.css" ;; esac
      reload_gtk; c "GTK style reloaded ($rel)" ;;
    *picom*.conf)
      cp "$f" "$HOME/.config/picom/picom.conf"; pkill -x picom; sleep 0.3
      setsid picom --config "$HOME/.config/picom/picom.conf" >/dev/null 2>&1 & c "picom restarted" ;;
    apply.sh) c "apply.sh changed: it runs with 'rice apply $ID' (not live)" ;;
    preview.*|README.md|CLAUDE.md|.source|.from|.gitignore) ;;
    *) c "$rel saved (applied by 'rice apply $ID')" ;;
  esac
done
