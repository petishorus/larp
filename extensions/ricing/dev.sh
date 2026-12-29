#!/usr/bin/env bash
# =============================================================================
#  rice dev <name> on Nakaniwa — live mode: every saved file of the rice is shown at once
#    rice.toml            Hyprland settings, terminal, theme, wallpaper, window colors
#                         (packages, components, downloads: rice apply)
#    assets/hypr/*.lua    Hyprland reloads by itself
#    assets/waybar        waybar reloads       assets/quickshell   quickshell reloads by itself
#    assets/eww           eww reloads          assets/mako|swaync|dunst   notifications reload
#    assets/fonts         installed, the rice's programs restart
#    assets/wallpapers    wallpaper            apply.sh            not live: rice apply <name>
#  Ctrl+C to stop. NAKA_DEV_FROM=<folder>: the rice is edited there (a Windows folder, under
#  /mnt/c) and copied into the rice folder every second.
# =============================================================================
set -uo pipefail
D="$1"
NAKA_ROOT="${NAKA_ROOT:-$HOME/.local/share/nakaniwa}"
# shellcheck disable=SC1091
. "$NAKA_ROOT/extensions/ricing/lib.sh"
hypr_env || { echo "rice dev needs the Nakaniwa desktop running (open Nakaniwa on Windows)."; exit 1; }
command -v inotifywait >/dev/null || { echo "Missing inotify-tools: sudo pacman -S inotify-tools"; exit 1; }
[ -f "$D/rice.toml" ] || { echo "No rice.toml in $D"; exit 1; }
ID=$(basename "$D")
FROM="${NAKA_DEV_FROM:-}"
RICE_LOG="$HOME/.cache/nakaniwa/rice.log"      # what rice log shows

c() { printf '\033[1;36m[dev]\033[0m %s\n' "$*"; }

if [ "$(cat "$STATE/current" 2>/dev/null)" != "$ID" ]; then
  c "applying $ID first (packages, components)…"
  ( apply_full "$D" ) || { c "rice apply failed: fix it (rice check $ID), then rice dev $ID again"; exit 1; }
fi

toml_state() { python3 - "$D" <<'PY'
import sys, tomllib, json
d = tomllib.load(open(sys.argv[1] + "/rice.toml", "rb"))
print(json.dumps([d.get("requires"), d.get("packages"), d.get("download"), d.get("eww")], sort_keys=True))
PY
}
LAST_DEPS=$(toml_state 2>/dev/null)

apply_toml() {
  if ! python3 "$KIT" check "$D" --draft >/dev/null 2>&1; then
    c "rice.toml has errors:"; python3 "$KIT" check "$D" --draft | grep -E '^\s+x' | head -5; return
  fi
  local R_ID R_NAME R_GTK R_ICONS R_CURSOR R_FONT R_MONO R_TITLE_FONT R_WORKSPACES R_BUTTONS R_WALLPAPER \
        R_WP_INTERVAL R_HAS_DOWNLOADS R_EWW_OPEN R_ENGINE R_APT R_REQUIRES R_PACMAN deps
  eval "$(python3 "$KIT" env "$D")"
  deps=$(toml_state 2>/dev/null)
  if [ "$deps" != "$LAST_DEPS" ]; then
    LAST_DEPS=$deps
    c "packages, components or downloads changed: applying the whole rice…"
    mkdir -p "${RICE_LOG%/*}"; echo "=== rice dev $ID — $(date) ===" > "$RICE_LOG"
    if ( apply_full "$D" ) >> "$RICE_LOG" 2>&1; then
      if grep -qF '[!]' "$RICE_LOG"; then c "rice applied, but something is missing (rice log):"; else c "rice applied"; fi
    else c "rice apply failed (rice log):"; fi
    sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' "$RICE_LOG" | grep -E '^\[[!x]\]' | head -8
    return
  fi
  python3 "$KIT" full-write "$D" "$FULL" >/dev/null           # Hyprland reloads rice.lua by itself
  pkill -USR1 -x kitty 2>/dev/null; pkill -USR2 -x ghostty 2>/dev/null
  gtk_settings "$R_GTK" "$R_ICONS" "$R_CURSOR" "$R_FONT" "$R_MONO"
  if [ -n "$R_WALLPAPER" ]; then
    local wp="$D/$R_WALLPAPER"; [ -e "$wp" ] || wp="$STATE/rice-data/$ID/$R_WALLPAPER"
    set_wallpaper "$wp" "$R_WP_INTERVAL"
  else
    rm -f "$FULL/wallpaper.conf"
  fi
  bash "$NAKA_ROOT/box/desktop/session.sh" wallpaper
  if [ -s "$FULL/frame.conf" ]; then
    # shellcheck disable=SC2046
    "$BIN/naka-bridge" notify frame $(cat "$FULL/frame.conf") >/dev/null 2>&1
  fi
  c "rice.toml applied (Hyprland, terminal, theme, wallpaper, window colors)"
}

restart_one() { # the session program <name> again
  bash "$NAKA_ROOT/box/desktop/session.sh" restart >/dev/null 2>&1; c "${1}: restarted"
}

on_change() {
  local rel="$1"
  case "$rel" in
    rice.toml) apply_toml ;;
    assets/hypr/*) c "Hyprland: $rel reloaded (errors show at the top of the screen; rice check $ID)" ;;
    assets/waybar/*) pkill -USR2 -x waybar 2>/dev/null && c "waybar reloaded" || restart_one waybar ;;
    assets/quickshell/*) c "quickshell reloads by itself" ;;
    assets/eww/*)
      if "$BIN/eww" reload >/dev/null 2>&1; then c "eww reloaded"; else c "eww: error, see: eww logs (rice check $ID)"; fi ;;
    assets/mako/*) makoctl reload 2>/dev/null && c "mako reloaded" ;;
    assets/swaync/*) swaync-client -R -rs >/dev/null 2>&1 && c "swaync reloaded" ;;
    assets/dunst/*) restart_one dunst ;;
    assets/wallpapers/*) bash "$NAKA_ROOT/box/desktop/session.sh" wallpaper; c "wallpaper" ;;
    assets/fonts/*) rice_fonts "$D/assets/fonts" "$STATE/rice-data/$ID/assets/fonts"
      restart_one "fonts installed, the rice's programs" ;;
    apply.sh) c "apply.sh changed: not live — rice apply $ID when you are done" ;;
    *) ;;
  esac
}

if [ -n "$FROM" ]; then
  c "copying $FROM into $D every second"
  ( while sleep 1; do cp -ru "$FROM/." "$D/" 2>/dev/null; done ) &
  COPY=$!
  trap 'kill $COPY 2>/dev/null' EXIT
fi
c "watching $D — save a file to see it (Ctrl+C to stop)"
LAST=""; LAST_T=0
inotifywait -mrq -e close_write,moved_to,create --format '%w%f' --exclude '(/\.git/|preview\.|\.swp$|~$)' "$D" |
while IFS= read -r path; do
  rel=${path#"$D"/}
  now=$(date +%s%N)
  # editors save in several steps: one reaction per file within 300 ms
  if [ "$rel" = "$LAST" ] && [ $(( (now - LAST_T) / 1000000 )) -lt 300 ]; then continue; fi
  LAST=$rel; LAST_T=$now
  on_change "$rel"
done
