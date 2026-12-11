#!/usr/bin/env bash
# =============================================================================
#  LARP — the programs of the current rice (larp-session start | stop | restart | wallpaper)
#  Started by the protected Hyprland base when the desktop starts, restarted by `rice apply` and
#  `rice dev`: wallpaper (swaybg, rotation), then each line of ~/.config/wsl-desktop/full/session.list
#  ("name<TAB>command": bar, widgets, notifications…). Each program runs in its own process group,
#  so a restart stops all of it. Logs: ~/.cache/wsl-desktop/full/<name>.log
# =============================================================================
set -u
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
FULL="$HOME/.config/wsl-desktop/full"
RUN="$HOME/.cache/wsl-desktop/full"
mkdir -p "$RUN"

outside=0
# LARP_OUTSIDE: set by the look engine's hypr_env when it found Hyprland from a wsl.exe shell
# (it exports HYPRLAND_INSTANCE_SIGNATURE, so that alone does not tell; 2026-12-06)
[ -n "${LARP_OUTSIDE:-}" ] && outside=1
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  outside=1
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do   # old folders stay after a restart
    HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$sig; break; }
  done
fi
# Started from outside the desktop (a wsl.exe shell: setup-wsl.sh, `rice apply`): the programs
# must get Hyprland's environment (hl.env: QT_QPA_PLATFORMTHEME=qt6ct for the icon theme,
# GSK_RENDERER…), so Hyprland starts them. Without it the dock and the apps grid showed the apps'
# own icons instead of the rice's (2026-12-06).
case "${1:-}" in start|restart)
  if [ "$outside" = 1 ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] &&
     hyprctl dispatch "hl.dsp.exec_cmd(\"bash '$(readlink -f "$0")' $1\")" >/dev/null 2>&1; then
    exit 0
  fi ;;
esac
# Hyprland's own socket, always: from a wsl.exe shell, WAYLAND_DISPLAY is WSLg's wayland-0, where
# the bar, the notifications and the wallpaper cannot start (no layer shell).
sock=$(hyprctl instances -j 2>/dev/null | jq -r --arg s "${HYPRLAND_INSTANCE_SIGNATURE:-}" \
  '.[] | select(.instance == $s) | .wl_socket' 2>/dev/null)
if [ -n "$sock" ]; then export WAYLAND_DISPLAY="$sock"
elif [ -z "${WAYLAND_DISPLAY:-}" ]; then
  for s in "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"/wayland-*; do
    case "$s" in *.lock) ;; *) [ -S "$s" ] && { export WAYLAND_DISPLAY="${s##*/}"; break; } ;; esac
  done
fi

launch() { # launch <name> <command>
  # setsid runs it as the leader of a new process group (stopped as a whole later)
  setsid sh -c "$2" >"$RUN/$1.log" 2>&1 < /dev/null &
  echo "$! $1" >> "$RUN/pids"
}

stop() {
  [ -f "$RUN/pids" ] || return 0
  local pid name
  while read -r pid name; do
    [ -n "$pid" ] && kill -TERM -- "-$pid" 2>/dev/null
  done < "$RUN/pids"
  sleep 0.3
  while read -r pid name; do
    [ -n "$pid" ] && kill -KILL -- "-$pid" 2>/dev/null
  done < "$RUN/pids"
  rm -f "$RUN/pids"
}

wallpaper_cmd() {
  # your own choice (Settings › Appearance) wins over the rice's
  local conf="$FULL/wallpaper.conf"
  [ -f "$FULL/user-wallpaper.conf" ] && conf="$FULL/user-wallpaper.conf"
  [ -f "$conf" ] || return 1
  local WP="" CYCLE=0
  # shellcheck disable=SC1091
  . "$conf"
  [ -e "$WP" ] || return 1
  if [ -d "$WP" ]; then
    # A folder: a random image, another one every CYCLE minutes
    printf 'while :; do f=$(find %q -maxdepth 1 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) | shuf -n 1); [ -n "$f" ] || exit 1; swaybg -m fill -i "$f" & p=$!; if [ %d -gt 0 ]; then sleep %d; kill $p; else wait $p; exit; fi; done' \
      "$WP" "$CYCLE" "$((CYCLE * 60))"
  else
    printf 'exec swaybg -m fill -i %q' "$WP"
  fi
}

start() {
  local cmd name
  if cmd=$(wallpaper_cmd); then launch wallpaper "$cmd"; fi
  [ -s "$FULL/cursor" ] && hyprctl setcursor "$(cat "$FULL/cursor")" 24 >/dev/null 2>&1
  [ -x "$HOME/.local/bin/larp-settings" ] && "$HOME/.local/bin/larp-settings" night   # the night light, if on
  [ -f "$FULL/session.list" ] || return 0
  while IFS=$'\t' read -r name cmd; do
    [ -n "$name" ] && [ -n "$cmd" ] && launch "$name" "$cmd"
  done < "$FULL/session.list"
}

welcome() { # once per user: how to find one's way (the LARP menu, the essentials)
  local mark="$HOME/.config/wsl-desktop/full/welcomed"
  [ -e "$mark" ] && return 0
  ( sleep 4
    notify-send -a LARP -t 20000 "$(t "Welcome to LARP" "Bienvenue dans LARP")" \
      "$(t "The LARP menu: the first button of the bar, or Super+Escape.\nSuper+Enter: terminal · Super: Activities · Super+A: apps · Super+arrows: place a window\nShortcuts: LARP menu › Shortcuts" \
           "Le menu LARP : le premier bouton de la barre, ou Super+Échap.\nSuper+Entrée : terminal · Super : Activités · Super+A : applis · Super+flèches : placer une fenêtre\nRaccourcis : menu LARP › Raccourcis")" 2>/dev/null \
      && mkdir -p "${mark%/*}" && touch "$mark" ) >/dev/null 2>&1 &
}

case "${1:-start}" in
  start) stop; start; welcome ;;
  stop) stop ;;
  restart) stop; start ;;
  wallpaper)   # only the wallpaper again (rice dev)
    if [ -f "$RUN/pids" ]; then
      while read -r pid name; do [ "$name" = wallpaper ] && kill -TERM -- "-$pid" 2>/dev/null; done < "$RUN/pids"
      grep -v ' wallpaper$' "$RUN/pids" > "$RUN/pids.new"; mv "$RUN/pids.new" "$RUN/pids"
    fi
    if cmd=$(wallpaper_cmd); then launch wallpaper "$cmd"; fi ;;
  *) echo "Usage: larp-session start | stop | restart | wallpaper"; exit 1 ;;
esac
