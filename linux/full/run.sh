#!/usr/bin/env bash
# LARP Full — larp-run terminal | launcher: the program the rice chose for the base shortcuts
# (Super+Enter, Super+D), from [hyprland] terminal / launcher (apps.conf), else kitty and wofi.
APPS="$HOME/.config/wsl-desktop/full/apps.conf"
TERMINAL=kitty
LAUNCHER="wofi --show drun"
# shellcheck disable=SC1090
[ -f "$APPS" ] && . "$APPS"
case "${1:-}" in
  terminal) exec sh -c "$TERMINAL" ;;
  launcher) exec sh -c "$LAUNCHER" ;;
  *) echo "Usage: larp-run terminal | launcher"; exit 1 ;;
esac
