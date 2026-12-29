#!/usr/bin/env bash
# Nakaniwa — naka-run terminal | launcher | files | browser | editor [args…] | overview | apps |
# settings | calendar: the program the rice
# chose for the base shortcuts and the Nakaniwa menu ([hyprland] terminal / launcher in rice.toml,
# written to apps.conf), else Ghostty, rofi (wofi if missing), Thunar, Firefox, Text Editor.
APPS="$HOME/.config/nakaniwa/full/apps.conf"
TERMINAL=ghostty
LAUNCHER="rofi -show drun -show-icons"   # the rice's ~/.config/rofi, else the Nakaniwa menu's look
[ -f "$HOME/.config/rofi/config.rasi" ] || LAUNCHER="$LAUNCHER -theme $HOME/.local/share/nakaniwa/box/desktop/menu.rasi"
command -v rofi >/dev/null || LAUNCHER="wofi --show drun --allow-images --insensitive"
FILES=thunar
BROWSER=firefox
EDITOR_APP=gnome-text-editor
# shellcheck disable=SC1090
[ -f "$APPS" ] && . "$APPS"
# shellcheck disable=SC1091
[ -f "${APPS%/*}/user-apps.conf" ] && . "${APPS%/*}/user-apps.conf"   # your choice in Settings › Apps
# Ghostty through naka-terminal: it falls back on CPU drawing, then foot, where Ghostty cannot
# draw (the GPU's OpenGL is too old for it), and keeps a log (naka-terminal --report)
case "$TERMINAL" in
  ghostty|"ghostty "*) [ -x "$HOME/.local/bin/naka-terminal" ] && TERMINAL="$HOME/.local/bin/naka-terminal${TERMINAL#ghostty}" ;;
esac
what="${1:-}"; shift
case "$what" in
  terminal) exec sh -c "$TERMINAL \"\$@\"" nakaniwa "$@" ;;
  launcher)   # the same keys again close it
    for l in wofi rofi fuzzel; do pgrep -x "$l" >/dev/null && { pkill -x "$l"; exit 0; }; done
    exec sh -c "$LAUNCHER" ;;
  files) exec sh -c "$FILES \"\$@\"" nakaniwa "$@" ;;
  browser) exec sh -c "$BROWSER \"\$@\"" nakaniwa "$@" ;;
  editor) exec sh -c "$EDITOR_APP \"\$@\"" nakaniwa "$@" ;;
  # Ubuntu's views (Super, Super+A, Super+S), when the rice's Quickshell offers them (IpcHandler
  # targets overview, apps, control, datemenu); else the launcher, and the Nakaniwa menu for the settings
  overview|apps) qs ipc call "$what" toggle >/dev/null 2>&1 || exec "$0" launcher ;;
  settings) qs ipc call control toggle >/dev/null 2>&1 || exec "$HOME/.local/bin/naka-menu" ;;
  # GNOME's date menu (the clock, Super+M): the notifications and a calendar; else a calendar
  calendar) qs ipc call datemenu toggle >/dev/null 2>&1 || exec "$HOME/.local/bin/naka-menu" calendar ;;
  *) echo "Usage: naka-run terminal | launcher | files | browser | editor [args…] | overview | apps | settings | calendar"; exit 1 ;;
esac
