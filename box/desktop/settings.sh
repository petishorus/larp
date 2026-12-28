#!/usr/bin/env bash
# =============================================================================
#  Nakaniwa — Settings (naka-settings), the counterpart of Ubuntu's Settings app (record 0018)
#    naka-settings [page]        open the window (Quickshell, box/desktop/settings/), or bring it back
#    naka-settings get           the current state, one "key=value" per line (read by the window)
#    naka-settings set KEY VALUE change one setting (see "set" below)
#  Your choices live in ~/.config/nakaniwa/full/settings.env. Those Hyprland reads (mouse,
#  focus) are written as a block at the end of settings.lua, then Hyprland reloads; the keyboard
#  layout is naka-stream's (the window's keys come through its virtual keyboard, whose keymap
#  Hyprland's kb_layout does not change): "auto" = the one Windows uses;
#  the rest goes where the desktop reads it (user-wallpaper.conf, user-apps.conf, mako's mode…).
#  Nothing here runs while the window is closed.
# =============================================================================
set -u
# The window alone is drawn by the CPU (see "open" below), not the programs started from it
unset QT_QUICK_BACKEND
FULL="$HOME/.config/nakaniwa/full"
ENV="$FULL/settings.env"
LUA="$FULL/settings.lua"
W="$HOME/.local/share/nakaniwa"
BIN="$HOME/.local/bin"
mkdir -p "$FULL"

hypr_env() { # the running Hyprland, also from a shell opened by wsl.exe (WSLg's wayland-0 is not it)
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] || ! hyprctl version >/dev/null 2>&1; then
    local sig
    for sig in $(ls -t "$XDG_RUNTIME_DIR/hypr" 2>/dev/null); do
      HYPRLAND_INSTANCE_SIGNATURE=$sig hyprctl version >/dev/null 2>&1 && { export HYPRLAND_INSTANCE_SIGNATURE=$sig; break; }
    done
  fi
  local sock
  sock=$(hyprctl instances -j 2>/dev/null | jq -r --arg s "${HYPRLAND_INSTANCE_SIGNATURE:-}" '.[] | select(.instance == $s) | .wl_socket' 2>/dev/null)
  [ -n "$sock" ] && export WAYLAND_DISPLAY="$sock"
}

val() { # val KEY DEFAULT: a saved choice, else the default
  local v
  v=$(grep -m1 "^$1=" "$ENV" 2>/dev/null | cut -d= -f2-)
  printf '%s' "${v:-$2}"
}
save() { # save KEY VALUE
  touch "$ENV"
  grep -v "^$1=" "$ENV" > "$ENV.new"; printf '%s=%s\n' "$1" "$2" >> "$ENV.new"; mv "$ENV.new" "$ENV"
}
lua_bool() { case "$1" in 1|true|on|yes) echo true ;; *) echo false ;; esac; }

# The night light: a warm veil over the screen (box/desktop/nightlight/), a small Quickshell
# process that runs only while it is on. hyprsunset and Hyprland's screen shader change what the
# monitor shows, not what the Nakaniwa window captures: they have no effect on WSL.
night() { # night on|off
  pkill -f "qs -n -p $W/box/desktop/nightlight" 2>/dev/null
  [ "$1" = on ] || return 0
  NAKA_NIGHT_LEVEL="$(val night_level 2)" setsid qs -n -p "$W/box/desktop/nightlight" >/dev/null 2>&1 < /dev/null &
}

write_lua() { # the block of settings.lua that belongs to this app, then a reload
  local sens nat tpnat follow anim lang
  sens=$(val sensitivity 0); nat=$(lua_bool "$(val natural_scroll 0)"); tpnat=$(lua_bool "$(val touchpad_natural_scroll 1)")
  follow=$(val follow_mouse 2); anim=$(lua_bool "$(val animations 1)"); lang=$(val language "")
  [ -f "$LUA" ] || echo "-- Your settings for Nakaniwa (kept when rices change). Hyprland reloads on save." > "$LUA"
  awk '/^-- naka-settings: begin/ { skip = 1 } !skip { print } /^-- naka-settings: end/ { skip = 0 }' "$LUA" > "$LUA.new"
  {
    echo "-- naka-settings: begin (written by the Settings app: change these there)"
    printf 'hl.config({ input = { sensitivity = %s, natural_scroll = %s,\n' "$sens" "$nat"
    printf '    follow_mouse = %s, touchpad = { natural_scroll = %s } } })\n' "$follow" "$tpnat"
    printf '_G.naka_animations = %s   -- false: none, whatever the rice says (read after rice.lua)\n' "$anim"
    [ -n "$lang" ] && printf 'hl.env("LANG", "%s")   -- Region & Language: the apps started from now on\n' "$lang"
    echo "-- naka-settings: end"
  } >> "$LUA.new"
  mv "$LUA.new" "$LUA"
  hyprctl reload >/dev/null 2>&1
}

get() {
  local f
  # sound
  echo "volume=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -o '[0-9]*%' | head -1 | tr -d %)"
  echo "muted=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{ print ($2 == "yes") }')"
  echo "mic=$(pactl get-source-volume @DEFAULT_SOURCE@ 2>/dev/null | grep -o '[0-9]*%' | head -1 | tr -d %)"
  echo "sink_default=$(pactl get-default-sink 2>/dev/null)"
  pactl -f json list sinks 2>/dev/null | jq -r '.[] | "sink=\(.name)\t\(.description)"' 2>/dev/null
  # notifications, windows, keyboard, mouse, night light
  echo "dnd=$(makoctl mode 2>/dev/null | grep -cx do-not-disturb)"
  echo "tiled=$(grep -cx tiled "$FULL/windows" 2>/dev/null)"
  # the layout: the choice ("auto", "fr", "us:intl"…), and the one in use ("fr - windows")
  local kl kv; kl=$(val kb_layout auto); kv=$(val kb_variant "")
  echo "kb_layout=$kl${kv:+:$kv}"
  local w1="same as Windows" w2="chosen here" w3="Nakaniwa default"
  case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) w1="comme Windows" w2="choisie ici" w3="par défaut de Nakaniwa" ;; esac
  echo "kb_active=$(awk -v w1="$w1" -v w2="$w2" -v w3="$w3" '{ s = $3 == "windows" ? w1 : $3 == "settings" ? w2 : w3
                           printf "%s%s (%s)", $1, ($2 == "-" ? "" : " " $2), s; exit }' "$XDG_RUNTIME_DIR/naka-keyboard" 2>/dev/null)"
  echo "sensitivity=$(val sensitivity 0)"
  echo "natural_scroll=$(val natural_scroll 0)"
  echo "touchpad_natural_scroll=$(val touchpad_natural_scroll 1)"
  echo "follow_mouse=$(val follow_mouse 2)"
  echo "animations=$(val animations 1)"
  echo "language=$(val language "$(. /etc/locale.conf 2>/dev/null; echo "${LANG:-en_US.UTF-8}")")"
  echo "night_light=$(val night_light 0)"
  echo "night_level=$(val night_level 2)"
  # appearance: the wallpaper, the looks (rices)
  local wp=""
  # shellcheck disable=SC1090,SC1091
  if [ -f "$FULL/user-wallpaper.conf" ]; then wp=$(. "$FULL/user-wallpaper.conf"; echo "${WP:-}"); echo "wallpaper_own=1"
  else wp=$(. "$FULL/wallpaper.conf" 2>/dev/null; echo "${WP:-}"); echo "wallpaper_own=0"; fi
  echo "wallpaper=$wp"
  # Nakaniwa's backgrounds and the user's pictures; not wsl-dark.jpg (LARP Lite's old one) nor
  # ~/Pictures/nakaniwa.jpg (setup-wsl.sh's copy of Jade & Tide) nor the old names of from-larp.sh:
  # the same pictures twice
  for f in "$W"/assets/wallpapers/* "$HOME"/Pictures/*; do
    case "$f" in */wsl-dark.jpg|"$W"/assets/wallpapers/larp-*|"$HOME/Pictures/nakaniwa.jpg") continue ;; esac
    case "${f,,}" in *.jpg|*.jpeg|*.png|*.webp) [ -f "$f" ] && echo "wallpapers=$f" ;; esac
  done
  echo "rice=$(cat "$HOME/.config/nakaniwa/current" 2>/dev/null || echo base)"
  # the rices of the Ricing extension; without it, the Box's default look alone (decision 0017)
  if [ -x "$BIN/rice" ]; then
    echo "ricing=1"
    "$BIN/rice" list --names 2>/dev/null | sed 's/^/rices=/'
  else
    echo "ricing=0"; printf 'rices=base\tJade & Tide\n'
  fi
  # apps
  local term=ghostty
  # shellcheck disable=SC1090,SC1091
  term=$( TERMINAL=ghostty; [ -f "$FULL/apps.conf" ] && . "$FULL/apps.conf"; [ -f "$FULL/user-apps.conf" ] && . "$FULL/user-apps.conf"; echo "$TERMINAL")
  echo "terminal=$term"
  # display (from Windows, through the Nakaniwa window)
  hyprctl monitors -j 2>/dev/null | jq -r '.[0] | "display=\(.width)×\(.height) · \(.refreshRate | floor) Hz · scale \(.scale)"' 2>/dev/null
  # date and time, network (Windows' own)
  echo "timezone=$(timedatectl show -p Timezone --value 2>/dev/null)"
  echo "ip=$(ip -4 -o addr show dev eth0 2>/dev/null | awk '{ print $4; exit }')"
  echo "online=$(getent hosts archlinux.org >/dev/null 2>&1 && echo 1 || echo 0)"
  # about
  echo "os=$(. /etc/os-release; echo "${PRETTY_NAME:-Arch Linux}")"
  echo "nakaniwa=$(cat "$W/VERSION" 2>/dev/null)"
  echo "kernel=$(uname -r)"
  echo "hyprland=$(hyprctl version -j 2>/dev/null | jq -r .tag 2>/dev/null)"
  echo "cpu=$(awk -F': ' '/^model name/ { print $2; exit }' /proc/cpuinfo) ($(nproc) threads)"
  local gpu="$HOME/.cache/nakaniwa/gpu-name"
  [ -s "$gpu" ] || { mkdir -p "${gpu%/*}"; GALLIUM_DRIVER=d3d12 eglinfo -B -p surfaceless 2>/dev/null \
      | sed -n 's/^OpenGL ES profile renderer: D3D12 (\(.*\))$/\1/p' | head -1 > "$gpu"; }
  echo "gpu=$(cat "$gpu" 2>/dev/null)"
  local of="used of"; case "${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}" in fr*) of="utilisés sur" ;; esac
  echo "memory=$(free -h --si | awk -v of="$of" '/^Mem:/ { print $3, of, $2 }')"
  echo "disk=$(df -h / | awk -v of="$of" 'NR == 2 { print $3, of, $2 }')"
  echo "packages=$(pacman -Q 2>/dev/null | wc -l)"
  echo "host=$(uname -n)"
  echo "archive=$(cat /etc/naka-archive-date 2>/dev/null)"
}

set_() {
  local key="$1" value="${2:-}"
  case "$key" in
    volume) pactl set-sink-volume @DEFAULT_SINK@ "$value%" ;;
    mute) pactl set-sink-mute @DEFAULT_SINK@ toggle ;;
    mic) pactl set-source-volume @DEFAULT_SOURCE@ "$value%" ;;
    sink) pactl set-default-sink "$value" ;;
    dnd) "$BIN/naka-notify" dnd 2>/dev/null || { if makoctl mode | grep -qx do-not-disturb; then makoctl mode -r do-not-disturb; else makoctl mode -a do-not-disturb; fi; } >/dev/null ;;
    tiled) "$BIN/naka-windows" mode toggle ;;
    kb_layout) # "auto", "fr" or "us:intl"; naka-stream reads settings.env again on SIGUSR1 (its pid
      # is in naka-keyboard: an older naka-stream writes no such file, and the signal would end it)
      [[ "$value" =~ ^[a-z0-9,_-]+(:[a-z0-9,_-]*)?$ ]] || { echo "naka-settings: odd layout '$value'" >&2; return 1; }
      save kb_layout "${value%%:*}"; save kb_variant "$( [[ "$value" == *:* ]] && echo "${value#*:}")"
      local pid; pid=$(awk '{ print $4; exit }' "$XDG_RUNTIME_DIR/naka-keyboard" 2>/dev/null)
      [ -n "$pid" ] && [ "$(cat "/proc/$pid/comm" 2>/dev/null)" = naka-stream ] && kill -USR1 "$pid"
      sleep 0.2 ;;
    sensitivity|natural_scroll|touchpad_natural_scroll|follow_mouse|animations)
      save "$key" "$value"; write_lua ;;
    language) # Region & Language: Hyprland's LANG (the apps started from now on), the shells'
      # (~/.config/locale.conf, read by /etc/profile.d/locale.sh), then the bar and the dock again,
      # started by Hyprland so they get the new LANG (the clock's date)
      locale -a 2>/dev/null | grep -qix "${value%%.*}.utf8" || { echo "language not generated: $value" >&2; return 1; }
      save language "$value"; printf 'LANG=%s\n' "$value" > "$HOME/.config/locale.conf"; write_lua
      # Nakaniwa's windows on Windows (Nakaniwa.exe, Nakaniwa Setup) follow it: %LOCALAPPDATA%\Nakaniwa\language
      local wl; wl=$(cd /mnt/c 2>/dev/null && timeout 5 cmd.exe /u /c 'echo %LOCALAPPDATA%' 2>/dev/null | iconv -f UTF-16LE -t UTF-8 | tr -d '\r')
      if [ -n "$wl" ] && wl=$(wslpath -u "$wl" 2>/dev/null) && [ -d "$wl/Nakaniwa" ]; then
        case "$value" in fr*) echo fr ;; *) echo en ;; esac > "$wl/Nakaniwa/language" 2>/dev/null
      fi
      hyprctl dispatch "hl.dsp.exec_cmd(\"$BIN/naka-session restart\")" >/dev/null 2>&1 || true ;;   # no desktop yet: at its start
    night_light|night_level)
      save "$key" "$value"; if [ "$(val night_light 0)" = 1 ]; then night on; else night off; fi ;;
    wallpaper)
      if [ "$value" = rice ]; then rm -f "$FULL/user-wallpaper.conf"
      else [ -f "$value" ] || { echo "no such image: $value" >&2; return 1; }
           printf 'WP=%q\nCYCLE=0\n' "$value" > "$FULL/user-wallpaper.conf"; fi
      "$BIN/naka-session" wallpaper ;;
    rice) setsid "$BIN/rice" apply "$value" >/dev/null 2>&1 < /dev/null & ;;
    terminal) printf 'TERMINAL=%q\n' "$value" > "$FULL/user-apps.conf" ;;
    *) echo "naka-settings: unknown setting '$key'" >&2; return 1 ;;
  esac
}

hypr_env
case "${1:-open}" in
  get) get ;;
  set) shift; set_ "$@" ;;
  night) night "$( [ "$(val night_light 0)" = 1 ] && echo on || echo off)" ;;   # naka-session, at start
  refresh) [ -f "$LUA" ] && grep -q '^-- naka-settings: begin' "$LUA" && write_lua ;;   # setup-wsl.sh: the block again (repairs 2.4.0's)
  open|*)
    page="${1:-}"; [ "$page" = open ] && page="${2:-}"
    # one window: a second call brings it to the front (and opens the page asked for)
    if ! qs ipc -p "$W/box/desktop/settings" call settings open "$page" >/dev/null 2>&1; then
      # Drawn by the CPU: there in 0.2 s. On the GPU, Mesa d3d12 takes 2 to 4 s to prepare each new
      # window's shaders, and such a page scrolls no better there (measured, same picture).
      QS_APP_ID=naka-settings NAKA_SETTINGS_PAGE="$page" QT_QUICK_BACKEND=software setsid qs -n -p "$W/box/desktop/settings" >/dev/null 2>&1 < /dev/null &
    fi ;;
esac
