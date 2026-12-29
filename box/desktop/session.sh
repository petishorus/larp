#!/usr/bin/env bash
# =============================================================================
#  Nakaniwa — the programs of the current rice (naka-session start | stop | restart | wallpaper)
#  Started by the protected Hyprland base when the desktop starts, restarted by `rice apply` and
#  `rice dev`: wallpaper (swaybg, rotation), then each line of ~/.config/nakaniwa/full/session.list
#  ("name<TAB>command": bar, widgets, notifications…). Each program runs in its own process group,
#  so a restart stops all of it. Logs: ~/.cache/nakaniwa/full/<name>.log
# =============================================================================
set -u
# French or English, as Settings › Region & Language (LANG): t "English" "Français"
case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) FR=1 ;; *) FR="" ;; esac
t() { if [ -n "$FR" ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
FULL="$HOME/.config/nakaniwa/full"
RUN="$HOME/.cache/nakaniwa/full"
mkdir -p "$RUN"

outside=0
# NAKA_OUTSIDE: set by the look engine's hypr_env when it found Hyprland from a wsl.exe shell
# (it exports HYPRLAND_INSTANCE_SIGNATURE, so that alone does not tell; 2026-12-06)
[ -n "${NAKA_OUTSIDE:-}" ] && outside=1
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
    # A folder: a random image, another one every CYCLE minutes (the next one shows before the
    # last one goes, or the screen darkens in between)
    printf 'old=""; while :; do f=$(find %q -maxdepth 1 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) | shuf -n 1); [ -n "$f" ] || exit 1; swaybg -m fill -i "$f" & p=$!; if [ %d -gt 0 ]; then [ -n "$old" ] && { sleep 2; kill $old; }; old=$p; sleep %d; else wait $p; exit; fi; done' \
      "$WP" "$CYCLE" "$((CYCLE * 60))"
  else
    printf 'exec swaybg -m fill -i %q' "$WP"
  fi
}

wallpaper_key() { # what is shown: the command, and the date and size of the image(s)
  local conf="$FULL/wallpaper.conf" WP="" CYCLE=0
  [ -f "$FULL/user-wallpaper.conf" ] && conf="$FULL/user-wallpaper.conf"
  # shellcheck disable=SC1090,SC1091
  [ -f "$conf" ] && . "$conf"
  printf '%s\n' "$1"
  find -L "$WP" -maxdepth 1 -type f -printf '%p %s %T@\n' 2>/dev/null | sort
}

wallpaper_pids() { # the wallpapers on the screen, one pid per line
  hyprctl layers -j 2>/dev/null | jq -r '.[].levels[][] | select(.namespace == "wallpaper") | .pid' 2>/dev/null | sort -u
}

# The wallpaper again (rice dev, Settings): nothing when it is already the one shown; otherwise the
# old one goes only once the new one covers it, or the empty background shows in between.
wallpaper() {
  local cmd="" key="" pid name shown old=()
  if [ -f "$RUN/pids" ]; then
    while read -r pid name; do [ "$name" = wallpaper ] && old+=("$pid"); done < "$RUN/pids"
  fi
  if cmd=$(wallpaper_cmd); then
    key=$(wallpaper_key "$cmd")
    if [ ${#old[@]} -gt 0 ] && kill -0 -- "-${old[0]}" 2>/dev/null &&
       [ "$key" = "$(cat "$RUN/wallpaper.key" 2>/dev/null)" ]; then return 0; fi
  fi
  shown=$(wallpaper_pids)
  if [ -f "$RUN/pids" ]; then
    grep -v ' wallpaper$' "$RUN/pids" > "$RUN/pids.new"; mv "$RUN/pids.new" "$RUN/pids"
  fi
  if [ -n "$cmd" ]; then launch wallpaper "$cmd"; printf '%s\n' "$key" > "$RUN/wallpaper.key"; fi
  [ ${#old[@]} -gt 0 ] || return 0
  (
    if [ -n "$cmd" ]; then
      for _ in $(seq 30); do   # 3 s at most: a big image takes a while to decode
        [ -n "$(comm -13 <(printf '%s\n' "$shown") <(wallpaper_pids))" ] && break
        sleep 0.1
      done
      sleep 0.3   # drawn (no fade: the layer rule naka-wallpaper in hyprland.lua)
    fi
    for pid in "${old[@]}"; do kill -TERM -- "-$pid" 2>/dev/null; done
  ) >/dev/null 2>&1 &
}

start() {
  local cmd name
  if cmd=$(wallpaper_cmd); then launch wallpaper "$cmd"; wallpaper_key "$cmd" > "$RUN/wallpaper.key"; fi
  [ -s "$FULL/cursor" ] && hyprctl setcursor "$(cat "$FULL/cursor")" 24 >/dev/null 2>&1
  [ -x "$HOME/.local/bin/naka-settings" ] && "$HOME/.local/bin/naka-settings" night   # the night light, if on
  [ -f "$FULL/session.list" ] || return 0
  while IFS=$'\t' read -r name cmd; do
    [ -n "$name" ] && [ -n "$cmd" ] && launch "$name" "$cmd"
  done < "$FULL/session.list"
}

welcome() { # once per user: how to find one's way (the Nakaniwa menu, the essentials)
  local mark="$HOME/.config/nakaniwa/full/welcomed"
  [ -e "$mark" ] && return 0
  ( sleep 4
    notify-send -a Nakaniwa -t 20000 "$(t "Welcome to Nakaniwa" "Bienvenue dans Nakaniwa")" \
      "$(t "The Nakaniwa menu: the first button of the bar, or Super+Escape.\nSuper+Enter: terminal · Super: Activities · Super+A: apps · Super+arrows: place a window\nShortcuts: Nakaniwa menu › Shortcuts" \
           "Le menu Nakaniwa : le premier bouton de la barre, ou Super+Échap.\nSuper+Entrée : terminal · Super : Activités · Super+A : applis · Super+flèches : placer une fenêtre\nRaccourcis : menu Nakaniwa › Raccourcis")" 2>/dev/null \
      && mkdir -p "${mark%/*}" && touch "$mark" ) >/dev/null 2>&1 &
}

case "${1:-start}" in
  start) stop; start; welcome ;;
  stop) stop ;;
  restart) stop; start ;;
  wallpaper) wallpaper ;;   # only the wallpaper again (rice dev, Settings)
  *) echo "Usage: naka-session start | stop | restart | wallpaper"; exit 1 ;;
esac
