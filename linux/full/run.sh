#!/usr/bin/env bash
# LARP Full — larp-run terminal | launcher | files | browser | editor [args…]: the program the rice
# chose for the base shortcuts and the LARP menu ([hyprland] terminal / launcher in rice.toml,
# written to apps.conf), else kitty, wofi, Thunar, Firefox, Mousepad.
APPS="$HOME/.config/wsl-desktop/full/apps.conf"
TERMINAL=kitty
LAUNCHER="wofi --show drun --allow-images --insensitive"
FILES=thunar
BROWSER=firefox
EDITOR_APP=mousepad
# shellcheck disable=SC1090
[ -f "$APPS" ] && . "$APPS"
what="${1:-}"; shift
case "$what" in
  terminal) exec sh -c "$TERMINAL \"\$@\"" larp "$@" ;;
  launcher) exec sh -c "$LAUNCHER" ;;
  files) exec sh -c "$FILES \"\$@\"" larp "$@" ;;
  browser) exec sh -c "$BROWSER \"\$@\"" larp "$@" ;;
  editor) exec sh -c "$EDITOR_APP \"\$@\"" larp "$@" ;;
  *) echo "Usage: larp-run terminal | launcher | files | browser | editor [args…]"; exit 1 ;;
esac
