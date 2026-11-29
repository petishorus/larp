#!/usr/bin/env bash
# LARP Full — larp-run terminal | launcher | files | browser | editor [args…]: the program the rice
# chose for the base shortcuts and the LARP menu ([hyprland] terminal / launcher in rice.toml,
# written to apps.conf), else Ghostty, wofi, Thunar, Firefox, Mousepad.
APPS="$HOME/.config/wsl-desktop/full/apps.conf"
TERMINAL=ghostty
LAUNCHER="wofi --show drun --allow-images --insensitive"
FILES=thunar
BROWSER=firefox
EDITOR_APP=mousepad
# shellcheck disable=SC1090
[ -f "$APPS" ] && . "$APPS"
what="${1:-}"; shift
case "$what" in
  terminal) exec sh -c "$TERMINAL \"\$@\"" larp "$@" ;;
  launcher)   # Super+D again closes it
    for l in wofi rofi fuzzel; do pgrep -x "$l" >/dev/null && { pkill -x "$l"; exit 0; }; done
    exec sh -c "$LAUNCHER" ;;
  files) exec sh -c "$FILES \"\$@\"" larp "$@" ;;
  browser) exec sh -c "$BROWSER \"\$@\"" larp "$@" ;;
  editor) exec sh -c "$EDITOR_APP \"\$@\"" larp "$@" ;;
  *) echo "Usage: larp-run terminal | launcher | files | browser | editor [args…]"; exit 1 ;;
esac
